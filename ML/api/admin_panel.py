"""Small server-rendered admin panel for reviewing and maintaining app data."""
from __future__ import annotations

import hmac
import os
import secrets
from datetime import date, timedelta
from functools import wraps
from typing import Any, Callable

from flask import Blueprint, abort, current_app, flash, redirect, render_template, request, session, url_for
from sqlalchemy import func, select
from werkzeug.security import check_password_hash

try:
    from .backend_api import ActivityLog, AppUser, Prediction, SensorReading, _session_scope
except ImportError:
    from backend_api import ActivityLog, AppUser, Prediction, SensorReading, _session_scope

admin = Blueprint("admin", __name__, url_prefix="/admin", template_folder="templates")


def _configured_credentials() -> tuple[str, str, str] | None:
    username = current_app.config.get("ADMIN_USERNAME") or os.getenv("ADMIN_USERNAME", "")
    password_hash = current_app.config.get("ADMIN_PASSWORD_HASH") or os.getenv("ADMIN_PASSWORD_HASH", "")
    secret_key = current_app.secret_key or current_app.config.get("SECRET_KEY")
    secret_configured = current_app.config.get("ADMIN_SESSION_SECRET_CONFIGURED", False)
    if not username or not password_hash or not secret_key or not secret_configured:
        return None
    return username, password_hash, secret_key


def _csrf_token() -> str:
    token = session.get("admin_csrf_token")
    if not token:
        token = secrets.token_urlsafe(32)
        session["admin_csrf_token"] = token
    return token


def _verify_csrf() -> None:
    expected = session.get("admin_csrf_token", "")
    given = request.form.get("csrf_token", "")
    if not expected or not given or not hmac.compare_digest(expected, given):
        abort(400, description="Token keamanan formulir tidak valid. Muat ulang halaman lalu coba lagi.")


def _admin_required(view: Callable[..., Any]) -> Callable[..., Any]:
    @wraps(view)
    def wrapped(*args: Any, **kwargs: Any):
        if not session.get("admin_authenticated"):
            return redirect(url_for("admin.login", next=request.path))
        return view(*args, **kwargs)
    return wrapped


def register_admin_panel(app, limiter, infer_features) -> None:
    @admin.context_processor
    def inject_admin_template_values():
        return {"admin_csrf_token": _csrf_token}

    @admin.route("/", methods=["GET", "POST"])
    @limiter.limit("5 per minute", methods=["POST"])
    def login():
        if session.get("admin_authenticated"):
            return redirect(url_for("admin.dashboard"))
        configured = _configured_credentials()
        if request.method == "POST":
            _verify_csrf()
            if configured is None:
                flash("Akun admin belum dikonfigurasi di environment Flask.", "error")
                return render_template("admin/login.html", configuration_missing=True), 503
            expected_username, password_hash, _ = configured
            supplied_username = request.form.get("username", "")
            supplied_password = request.form.get("password", "")
            username_ok = hmac.compare_digest(supplied_username, expected_username)
            try:
                password_ok = check_password_hash(password_hash, supplied_password)
            except (ValueError, TypeError):
                password_ok = False
            if not (username_ok and password_ok):
                flash("Nama pengguna atau kata sandi salah.", "error")
                return render_template("admin/login.html", configuration_missing=False), 401
            session.clear()
            session["admin_authenticated"] = True
            session["admin_username"] = expected_username
            _csrf_token()
            next_path = request.args.get("next", "")
            if not next_path.startswith("/admin/") or next_path.startswith("//"):
                next_path = url_for("admin.dashboard")
            return redirect(next_path)
        return render_template("admin/login.html", configuration_missing=configured is None)

    @admin.post("/logout")
    @_admin_required
    def logout():
        _verify_csrf()
        session.clear()
        flash("Kamu sudah keluar dari panel admin.", "success")
        return redirect(url_for("admin.login"))

    @admin.get("/dashboard")
    @_admin_required
    def dashboard():
        with _session_scope() as db:
            stats = {
                "users": db.scalar(select(func.count()).select_from(AppUser)) or 0,
                "predictions": db.scalar(select(func.count()).select_from(Prediction)) or 0,
                "sensors": db.scalar(select(func.count()).select_from(SensorReading)) or 0,
            }
            recent = db.scalars(select(ActivityLog).order_by(
                ActivityLog.created_at.desc(), ActivityLog.id.desc()
            ).limit(10)).all()
        return render_template("admin/dashboard.html", stats=stats, recent=recent)

    @admin.get("/predictions")
    @_admin_required
    def predictions():
        with _session_scope() as db:
            records = db.scalars(select(Prediction).order_by(
                Prediction.created_at.desc(), Prediction.id.desc()
            ).limit(200)).all()
        return render_template("admin/predictions.html", records=records)

    @admin.route("/predictions/<int:record_id>/edit", methods=["GET", "POST"])
    @_admin_required
    def edit_prediction(record_id: int):
        with _session_scope() as db:
            record = db.get(Prediction, record_id)
            if record is None:
                abort(404)
            if request.method == "POST":
                _verify_csrf()
                values, errors = _prediction_form_values(request.form)
                if errors:
                    for message in errors:
                        flash(message, "error")
                    return render_template("admin/edit_prediction.html", record=record, values=request.form), 422
                try:
                    result = infer_features({key: values[key] for key in ("umur_hst", "suhu", "kelembapan", "tds", "ph")})
                except (RuntimeError, ValueError) as exc:
                    flash(f"Prediksi tidak dapat dihitung ulang: {exc}", "error")
                    return render_template("admin/edit_prediction.html", record=record, values=request.form), 503
                harvest_date = values["tanggal_input"] + timedelta(days=max(0, int(result.get("days_left", 0))))
                record.lokasi = values["lokasi"]
                record.tanggal_input = values["tanggal_input"]
                for field in ("umur_hst", "suhu", "kelembapan", "tds", "ph"):
                    setattr(record, field, values[field])
                record.days_left = max(0, int(result.get("days_left", 0)))
                record.estimated_total_hst = int(result.get("estimated_total_hst", round(values["umur_hst"] + record.days_left)))
                record.harvest_date = harvest_date
                result.update({"days_left": record.days_left,
                               "estimated_total_hst": record.estimated_total_hst,
                               "current_umur_hst": values["umur_hst"],
                               "harvest_date": harvest_date.isoformat()})
                record.meta, record.ml_result = result.get("features_used"), result
                db.add(ActivityLog(event="admin.prediction.updated",
                                   description=f"Admin memperbarui prediksi #{record.id}.",
                                   properties={"admin": session.get("admin_username")},
                                   ip_address=request.remote_addr))
                flash(f"Prediksi #{record.id} berhasil diperbarui.", "success")
                return redirect(url_for("admin.predictions"))
            return render_template("admin/edit_prediction.html", record=record, values={})

    @admin.post("/predictions/<int:record_id>/delete")
    @_admin_required
    def delete_prediction(record_id: int):
        _verify_csrf()
        with _session_scope() as db:
            record = db.get(Prediction, record_id)
            if record is None:
                abort(404)
            db.delete(record)
            db.add(ActivityLog(event="admin.prediction.deleted",
                               description=f"Admin menghapus prediksi #{record_id}.",
                               properties={"admin": session.get("admin_username")},
                               ip_address=request.remote_addr))
        flash(f"Prediksi #{record_id} berhasil dihapus.", "success")
        return redirect(url_for("admin.predictions"))

    @admin.get("/sensors")
    @_admin_required
    def sensors():
        with _session_scope() as db:
            records = db.scalars(select(SensorReading).order_by(
                SensorReading.created_at.desc(), SensorReading.id.desc()
            ).limit(200)).all()
        return render_template("admin/sensors.html", records=records)

    @admin.route("/sensors/<int:record_id>/edit", methods=["GET", "POST"])
    @_admin_required
    def edit_sensor(record_id: int):
        with _session_scope() as db:
            record = db.get(SensorReading, record_id)
            if record is None:
                abort(404)
            if request.method == "POST":
                _verify_csrf()
                values, errors = _sensor_form_values(request.form)
                if errors:
                    for message in errors:
                        flash(message, "error")
                    return render_template("admin/edit_sensor.html", record=record, values=request.form), 422
                record.lokasi = values["lokasi"]
                record.source = values["source"]
                for field in ("umur_hst", "suhu", "kelembapan", "tds", "ph"):
                    setattr(record, field, values[field])
                db.add(ActivityLog(event="admin.sensor.updated",
                                   description=f"Admin memperbarui data sensor #{record.id}.",
                                   properties={"admin": session.get("admin_username")},
                                   ip_address=request.remote_addr))
                flash(f"Data sensor #{record.id} berhasil diperbarui.", "success")
                return redirect(url_for("admin.sensors"))
            return render_template("admin/edit_sensor.html", record=record, values={})

    @admin.post("/sensors/<int:record_id>/delete")
    @_admin_required
    def delete_sensor(record_id: int):
        _verify_csrf()
        with _session_scope() as db:
            record = db.get(SensorReading, record_id)
            if record is None:
                abort(404)
            db.delete(record)
            db.add(ActivityLog(event="admin.sensor.deleted",
                               description=f"Admin menghapus data sensor #{record_id}.",
                               properties={"admin": session.get("admin_username")},
                               ip_address=request.remote_addr))
        flash(f"Data sensor #{record_id} berhasil dihapus.", "success")
        return redirect(url_for("admin.sensors"))

    @admin.get("/users")
    @_admin_required
    def users():
        with _session_scope() as db:
            records = db.scalars(select(AppUser).order_by(AppUser.created_at.desc(), AppUser.id.desc()).limit(200)).all()
        return render_template("admin/users.html", records=records)

    @admin.get("/activity")
    @_admin_required
    def activity():
        with _session_scope() as db:
            records = db.scalars(select(ActivityLog).order_by(
                ActivityLog.created_at.desc(), ActivityLog.id.desc()
            ).limit(200)).all()
        return render_template("admin/activity.html", records=records)

    app.register_blueprint(admin)

    @app.after_request
    def set_admin_security_headers(response):
        if request.path.startswith("/admin"):
            response.headers.setdefault("Cache-Control", "no-store")
            response.headers.setdefault("X-Content-Type-Options", "nosniff")
            response.headers.setdefault("X-Frame-Options", "DENY")
            response.headers.setdefault("Referrer-Policy", "same-origin")
        return response


def _prediction_form_values(form) -> tuple[dict[str, Any], list[str]]:
    errors: list[str] = []
    location = form.get("lokasi", "").strip()
    if not location or len(location) > 120:
        errors.append("Lokasi wajib diisi dan maksimal 120 karakter.")
    try:
        input_date = date.fromisoformat(form.get("tanggal_input", ""))
    except ValueError:
        errors.append("Tanggal input harus valid.")
        input_date = date.today()
    values: dict[str, Any] = {"lokasi": location[:120], "tanggal_input": input_date}
    for key, (minimum, maximum) in {"umur_hst": (1, 45), "suhu": (10, 40), "kelembapan": (30, 100), "tds": (200, 1500), "ph": (4, 9)}.items():
        try:
            value = float(form.get(key, ""))
            if not minimum <= value <= maximum:
                raise ValueError
            values[key] = value
        except (TypeError, ValueError):
            errors.append(f"{key} harus angka antara {minimum} sampai {maximum}.")
    return values, errors


def _sensor_form_values(form) -> tuple[dict[str, Any], list[str]]:
    errors: list[str] = []
    location = form.get("lokasi", "").strip()
    if not location or len(location) > 120:
        errors.append("Lokasi wajib diisi dan maksimal 120 karakter.")
    values: dict[str, Any] = {"lokasi": location[:120]}
    for key, (minimum, maximum) in {"umur_hst": (1, 45), "suhu": (10, 40), "kelembapan": (30, 100), "tds": (200, 1500), "ph": (4, 9)}.items():
        try:
            value = float(form.get(key, ""))
            if not minimum <= value <= maximum:
                raise ValueError
            values[key] = value
        except (TypeError, ValueError):
            errors.append(f"{key} harus angka antara {minimum} sampai {maximum}.")
    source = form.get("source", "manual")
    if source not in {"manual", "simulasi"}:
        errors.append("Sumber harus manual atau simulasi.")
    values["source"] = source
    return values, errors
