"""Authenticated REST API for the Flutter app, implemented with Flask."""
from __future__ import annotations

import hashlib
import json
import math
import os
import threading
from contextlib import contextmanager
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal
from functools import wraps
from pathlib import Path
from typing import Any, Callable

from flask import Flask, current_app, g, jsonify, request
from flask_limiter import Limiter
from flask_limiter.util import get_remote_address
from sqlalchemy import (
    Boolean,
    Date,
    DateTime,
    Index,
    Integer,
    JSON,
    Numeric,
    String,
    Text,
    UniqueConstraint,
    create_engine,
    select,
    update,
)
from sqlalchemy.engine import URL
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, sessionmaker


class Base(DeclarativeBase):
    pass


def _utcnow() -> datetime:
    return datetime.now(timezone.utc).replace(tzinfo=None)


class AppUser(Base):
    __tablename__ = "app_users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    uid: Mapped[str] = mapped_column(String(128), unique=True, nullable=False)
    email: Mapped[str | None] = mapped_column(String(255))
    name: Mapped[str | None] = mapped_column(String(255))
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow, onupdate=_utcnow)


class Prediction(Base):
    __tablename__ = "predictions"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int | None] = mapped_column(Integer)
    user_uid: Mapped[str | None] = mapped_column(String(128), index=True)
    lokasi: Mapped[str] = mapped_column(String(255), default="Kebun")
    tanggal_input: Mapped[date | None] = mapped_column(Date)
    umur_hst: Mapped[Decimal] = mapped_column(Numeric(5, 2))
    suhu: Mapped[Decimal] = mapped_column(Numeric(5, 2))
    kelembapan: Mapped[Decimal] = mapped_column(Numeric(5, 2))
    tds: Mapped[Decimal] = mapped_column(Numeric(6, 2))
    ph: Mapped[Decimal] = mapped_column(Numeric(4, 2))
    days_left: Mapped[int] = mapped_column(Integer)
    estimated_total_hst: Mapped[int] = mapped_column(Integer)
    harvest_date: Mapped[date] = mapped_column(Date)
    ml_model: Mapped[str | None] = mapped_column(String(255))
    meta: Mapped[dict[str, Any] | None] = mapped_column(JSON)
    ml_result: Mapped[dict[str, Any] | None] = mapped_column(JSON)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow, onupdate=_utcnow)


class SensorReading(Base):
    __tablename__ = "sensor_readings"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_uid: Mapped[str | None] = mapped_column(String(128), index=True)
    lokasi: Mapped[str | None] = mapped_column(String(255))
    umur_hst: Mapped[Decimal] = mapped_column(Numeric(5, 2))
    suhu: Mapped[Decimal] = mapped_column(Numeric(5, 2))
    kelembapan: Mapped[Decimal] = mapped_column(Numeric(5, 2))
    tds: Mapped[Decimal] = mapped_column(Numeric(6, 2))
    ph: Mapped[Decimal] = mapped_column(Numeric(4, 2))
    source: Mapped[str] = mapped_column(String(255), default="manual")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow, onupdate=_utcnow)


class ActivityLog(Base):
    __tablename__ = "activity_logs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    subject_type: Mapped[str | None] = mapped_column(String(255))
    subject_id: Mapped[int | None] = mapped_column(Integer)
    user_id: Mapped[int | None] = mapped_column(Integer)
    event: Mapped[str] = mapped_column(String(255))
    description: Mapped[str] = mapped_column(Text)
    properties: Mapped[dict[str, Any] | None] = mapped_column(JSON)
    ip_address: Mapped[str | None] = mapped_column(String(45))
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow, onupdate=_utcnow)


class NotificationMailboxEntry(Base):
    __tablename__ = "notification_mailbox_entries"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_uid: Mapped[str] = mapped_column(String(128), nullable=False)
    notification_id: Mapped[str] = mapped_column(String(255), nullable=False)
    title: Mapped[str] = mapped_column(String(255), nullable=False)
    body: Mapped[str] = mapped_column(Text, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow)
    route: Mapped[str] = mapped_column(String(255), default="/riwayat")
    is_read: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)

    __table_args__ = (
        # FCM delivery can be observed through more than one app lifecycle callback.
        # The same notification may only exist once per verified Firebase user.
        UniqueConstraint(
            "user_uid", "notification_id", name="uq_notification_mailbox_user_id"
        ),
        Index("idx_notification_mailbox_user_created", "user_uid", "created_at"),
    )


class DeviceToken(Base):
    __tablename__ = "device_tokens"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_uid: Mapped[str] = mapped_column(String(128), index=True, nullable=False)
    token_fingerprint: Mapped[str] = mapped_column(String(64), unique=True, nullable=False)
    fcm_token: Mapped[str] = mapped_column(Text, nullable=False)
    platform: Mapped[str | None] = mapped_column(String(32))
    created_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow)
    last_seen_at: Mapped[datetime] = mapped_column(DateTime, default=_utcnow, onupdate=_utcnow)


RANGES = {
    "umur_hst": (1, 45),
    "suhu": (10, 40),
    "kelembapan": (30, 100),
    "tds": (200, 1500),
    "ph": (4, 9),
}
_DB_INIT_LOCK = threading.Lock()


def _database_url() -> str:
    configured = os.getenv("DATABASE_URL")
    if configured:
        return configured
    database = os.getenv("DB_DATABASE")
    if database:
        return URL.create(
            "mysql+pymysql",
            username=os.getenv("DB_USERNAME", "root"),
            password=os.getenv("DB_PASSWORD", ""),
            host=os.getenv("DB_HOST", "127.0.0.1"),
            port=int(os.getenv("DB_PORT", "3306")),
            database=database,
            query={"charset": "utf8mb4"},
        ).render_as_string(hide_password=False)
    raise RuntimeError("Database belum dikonfigurasi. Isi DATABASE_URL atau DB_DATABASE pada ML/api/.env.")


def _session_factory():
    app = current_app._get_current_object()
    url = app.config.get("DATABASE_URL") or _database_url()
    extension = app.extensions.get("smart_farming_db")
    if extension is None or extension[0] != url:
        with _DB_INIT_LOCK:
            extension = app.extensions.get("smart_farming_db")
            if extension is None or extension[0] != url:
                options: dict[str, Any] = {"pool_pre_ping": True, "hide_parameters": True}
                if url.startswith("sqlite:"):
                    options["connect_args"] = {"check_same_thread": False}
                engine = create_engine(url, **options)
                Path(__file__).resolve().parent.joinpath("data").mkdir(parents=True, exist_ok=True)
                Base.metadata.create_all(engine)
                extension = (url, sessionmaker(bind=engine, expire_on_commit=False))
                app.extensions["smart_farming_db"] = extension
    return extension[1]


@contextmanager
def _session_scope():
    session = _session_factory()()
    try:
        yield session
        session.commit()
    except Exception:
        session.rollback()
        raise
    finally:
        session.close()


def _identity() -> dict[str, str | None]:
    return g.firebase_identity


def verify_firebase_id_token(token: str) -> dict[str, str | None]:
    """Verify a Firebase ID token with Admin SDK; never trust a client-supplied UID."""
    credentials_path = os.getenv("FIREBASE_CREDENTIALS") or os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
    if not credentials_path:
        raise RuntimeError("firebase_config_missing")
    path = Path(credentials_path).expanduser()
    if not path.is_absolute():
        candidates = (Path(__file__).resolve().parent / path, Path.cwd() / path)
        path = next((candidate for candidate in candidates if candidate.is_file()), candidates[0])
    if not path.is_file():
        raise RuntimeError("firebase_config_missing")

    configured_project_id = os.getenv("FIREBASE_PROJECT_ID")
    try:
        service_account_project_id = json.loads(path.read_text(encoding="utf-8")).get("project_id")
    except (OSError, json.JSONDecodeError, AttributeError) as exc:
        raise RuntimeError("firebase_config_invalid") from exc
    if (
        configured_project_id
        and service_account_project_id
        and configured_project_id != service_account_project_id
    ):
        raise RuntimeError("firebase_project_mismatch")

    try:
        import firebase_admin
        from firebase_admin import auth, credentials
    except Exception as exc:
        raise RuntimeError("firebase_admin_unavailable") from exc

    try:
        firebase_app = firebase_admin.get_app()
    except ValueError:
        try:
            options = {"projectId": os.getenv("FIREBASE_PROJECT_ID")} if os.getenv("FIREBASE_PROJECT_ID") else None
            firebase_app = firebase_admin.initialize_app(credentials.Certificate(str(path)), options=options)
        except Exception as exc:
            raise RuntimeError("firebase_config_invalid") from exc
    try:
        claims = auth.verify_id_token(token, app=firebase_app, check_revoked=True)
    except Exception as exc:
        raise ValueError("invalid_firebase_token") from exc

    uid = claims.get("uid") or claims.get("sub")
    if not isinstance(uid, str) or not uid or len(uid) > 128:
        raise ValueError("invalid_firebase_token")
    return {"uid": uid, "email": claims.get("email"), "name": claims.get("name")}


def _json_object() -> dict[str, Any] | None:
    body = request.get_json(silent=True)
    return body if isinstance(body, dict) else None


def _validate_features(payload: dict[str, Any] | None, *, partial: bool = False,
                       existing: dict[str, float] | None = None) -> tuple[dict[str, float], dict[str, list[str]]]:
    clean = dict(existing or {})
    errors: dict[str, list[str]] = {}
    if payload is None:
        return clean, {"body": ["Body harus berupa JSON object."]}
    for key, (minimum, maximum) in RANGES.items():
        if key not in payload:
            if not partial and key not in clean:
                errors[key] = [f"Field {key} wajib diisi."]
            continue
        value = payload[key]
        if isinstance(value, bool):
            errors[key] = [f"Field {key} harus berupa angka."]
            continue
        try:
            number = float(value)
        except (TypeError, ValueError):
            errors[key] = [f"Field {key} harus berupa angka."]
            continue
        if not math.isfinite(number) or not (minimum <= number <= maximum):
            errors[key] = [f"Field {key} harus berada di antara {minimum} dan {maximum}."]
            continue
        clean[key] = number
    return clean, errors


def _validate_location_date(payload: dict[str, Any], errors: dict[str, list[str]],
                            *, default_location: str = "Kebun") -> tuple[str, date]:
    location = payload.get("lokasi", default_location)
    if location is None:
        location = default_location
    if not isinstance(location, str) or len(location) > 120:
        errors["lokasi"] = ["Field lokasi harus berupa teks maksimal 120 karakter."]
        location = default_location
    input_date = payload.get("tanggal_input")
    if input_date is None or input_date == "":
        parsed_date = date.today()
    else:
        try:
            parsed_date = date.fromisoformat(str(input_date))
        except ValueError:
            errors["tanggal_input"] = ["Field tanggal_input harus berupa tanggal YYYY-MM-DD."]
            parsed_date = date.today()
    return location, parsed_date


def _number(value: Decimal | float | int | None) -> float | None:
    return float(value) if value is not None else None


def _sensor_json(reading: SensorReading) -> dict[str, Any]:
    return {
        "id": reading.id, "lokasi": reading.lokasi,
        "umur_hst": _number(reading.umur_hst), "suhu": _number(reading.suhu),
        "kelembapan": _number(reading.kelembapan), "tds": _number(reading.tds),
        "ph": _number(reading.ph), "source": reading.source,
        "created_at": reading.created_at.isoformat() if reading.created_at else None,
    }


def _prediction_json(record: Prediction) -> dict[str, Any]:
    return {
        "id": record.id,
        "lokasi": record.lokasi,
        "tanggal_input": record.tanggal_input.isoformat() if record.tanggal_input else None,
        "harvest_date": record.harvest_date.isoformat() if record.harvest_date else None,
        "days_left": record.days_left,
        "estimated_total_hst": record.estimated_total_hst,
        "ready": bool((record.ml_result or {}).get("ready", record.days_left <= 0)),
        "params": {
            "umur_hst": _number(record.umur_hst), "suhu": _number(record.suhu),
            "kelembapan": _number(record.kelembapan), "tds": _number(record.tds),
            "ph": _number(record.ph),
        },
        "created_at": record.created_at.isoformat() if record.created_at else None,
    }


def _record_activity(session, *, uid: str, event: str, description: str,
                     subject: Prediction | SensorReading | None = None,
                     properties: dict[str, Any] | None = None) -> None:
    session.add(ActivityLog(
        subject_type=type(subject).__name__ if subject is not None else None,
        subject_id=subject.id if subject is not None else None,
        event=event, description=description, properties=properties,
        ip_address=request.remote_addr,
    ))


def register_backend_routes(app: Flask, infer_features: Callable[[dict[str, float]], dict[str, Any]]) -> None:
    """Attach the authenticated public API and CRUD routes to the model service."""
    app.extensions["_api_current_app"] = app
    limiter = Limiter(get_remote_address, app=app, storage_uri="memory://")
    app.extensions["app_rate_limiter"] = limiter
    try:
        from .admin_panel import register_admin_panel
    except ImportError:
        from admin_panel import register_admin_panel
    register_admin_panel(app, limiter, infer_features)

    def authenticated(fn):
        @wraps(fn)
        def wrapped(*args, **kwargs):
            header = request.headers.get("Authorization", "")
            scheme, _, token = header.partition(" ")
            if scheme.lower() != "bearer" or not token.strip():
                return jsonify({"message": "Sesi tidak valid: token autentikasi tidak dikirim."}), 401
            verifier = app.config.get("FIREBASE_TOKEN_VERIFIER", verify_firebase_id_token)
            try:
                identity = verifier(token.strip())
            except RuntimeError:
                return jsonify({"message": "Autentikasi server belum terkonfigurasi."}), 503
            except Exception:
                return jsonify({"message": "Sesi tidak valid, silakan masuk kembali."}), 401
            g.firebase_identity = identity
            g._flask_app = current_app._get_current_object()
            return fn(*args, **kwargs)
        return wrapped

    def db_error_response(exc: Exception):
        app.logger.exception("Flask backend database operation failed", exc_info=exc)
        return jsonify({"message": "Database backend tidak tersedia."}), 503

    def upsert_user(session, identity: dict[str, str | None]) -> None:
        user = session.scalar(select(AppUser).where(AppUser.uid == identity["uid"]))
        if user is None:
            user = AppUser(uid=identity["uid"])
            session.add(user)
        if identity.get("email"):
            user.email = identity["email"]
        if identity.get("name"):
            user.name = identity["name"]

    def create_prediction(payload: dict[str, Any], identity: dict[str, str | None]):
        features, errors = _validate_features(payload)
        location, input_date = _validate_location_date(payload or {}, errors)
        if errors:
            return None, (jsonify({"message": "Data yang diberikan tidak valid.", "errors": errors}), 422)
        try:
            predictor = app.config.get("PREDICTOR", infer_features)
            result = predictor(features)
        except RuntimeError as exc:
            return None, (jsonify({"message": str(exc)}), 503)
        except ValueError as exc:
            return None, (jsonify({"message": "Data tidak sesuai dengan rentang model.", "errors": {"ml": [str(exc)]}}), 422)
        except Exception:
            app.logger.exception("Prediction inference failed")
            return None, (jsonify({"message": "Layanan prediksi gagal memproses data."}), 503)

        days_left = max(0, int(result.get("days_left", 0)))
        harvest_date = input_date.fromordinal(input_date.toordinal() + days_left)
        result["days_left"] = days_left
        result["estimated_total_hst"] = int(result.get("estimated_total_hst", round(features["umur_hst"] + days_left)))
        result["current_umur_hst"] = features["umur_hst"]
        result["harvest_date"] = harvest_date.isoformat()
        with _session_scope() as session:
            upsert_user(session, identity)
            record = Prediction(
                user_uid=identity["uid"], lokasi=location, tanggal_input=input_date,
                umur_hst=features["umur_hst"], suhu=features["suhu"],
                kelembapan=features["kelembapan"], tds=features["tds"], ph=features["ph"],
                days_left=days_left, estimated_total_hst=result["estimated_total_hst"],
                harvest_date=harvest_date, ml_model=result.get("selected_model"),
                meta=result.get("features_used"), ml_result=result,
            )
            session.add(record)
            session.flush()
            session.add(SensorReading(
                user_uid=identity["uid"], lokasi=location, source="manual",
                umur_hst=features["umur_hst"], suhu=features["suhu"],
                kelembapan=features["kelembapan"], tds=features["tds"], ph=features["ph"],
            ))
            _record_activity(session, uid=identity["uid"], event="prediction.created",
                             description=f"Prediksi panen untuk {location}: {days_left} hari lagi.",
                             subject=record, properties={"days_left": days_left, "harvest_date": harvest_date.isoformat()})
            session.flush()
            response_data = {**result, "id": record.id, "lokasi": location, "harvest_date": harvest_date.isoformat()}
        return response_data, None

    @app.get("/api/health")
    def api_health():
        try:
            with _session_scope() as session:
                session.execute(select(1))
        except Exception:
            return jsonify({"status": "unavailable", "backend": "flask", "database": "unavailable",
                            "message": "Database backend tidak tersedia."}), 503
        return jsonify({"status": "ok", "backend": "flask", "models_loaded": {
            "regression": app.config.get("REGRESSION_MODEL_LOADED", False),
            "classification": app.config.get("CLASSIFICATION_MODEL_LOADED", False),
        }, "database": "ok",
        # Token yang diterbitkan project lain (mis. google-services.json lama)
        # akan ditolak auth; field ini membuat project yang diharapkan terlihat dari luar.
        "firebase_project": os.getenv("FIREBASE_PROJECT_ID")})

    @app.post("/api/predict")
    @limiter.limit("30 per minute")
    @authenticated
    def api_predict():
        try:
            data, error = create_prediction(_json_object(), _identity())
        except Exception as exc:
            return db_error_response(exc)
        return error if error else (jsonify(data), 201)

    @app.get("/api/predictions")
    @limiter.limit("60 per minute")
    @authenticated
    def predictions_list():
        try:
            limit = min(100, max(1, int(request.args.get("limit", "50"))))
        except ValueError:
            limit = 50
        try:
            with _session_scope() as session:
                records = session.scalars(select(Prediction).where(
                    Prediction.user_uid == _identity()["uid"]
                ).order_by(Prediction.created_at.desc(), Prediction.id.desc()).limit(limit)).all()
                return jsonify({"data": [_prediction_json(record) for record in records]})
        except Exception as exc:
            return db_error_response(exc)

    @app.get("/api/predictions/<int:record_id>")
    @limiter.limit("60 per minute")
    @authenticated
    def prediction_detail(record_id: int):
        try:
            with _session_scope() as session:
                record = session.scalar(select(Prediction).where(
                    Prediction.id == record_id, Prediction.user_uid == _identity()["uid"]
                ))
                if record is None:
                    return jsonify({"message": "Data prediksi tidak ditemukan."}), 404
                return jsonify({"data": _prediction_json(record)})
        except Exception as exc:
            return db_error_response(exc)

    @app.route("/api/predictions/<int:record_id>", methods=["PUT", "PATCH"])
    @limiter.limit("30 per minute")
    @authenticated
    def prediction_update(record_id: int):
        body = _json_object()
        if body is None:
            return jsonify({"message": "Body harus berupa JSON object.", "errors": {"body": ["Body harus berupa JSON object."]}}), 422
        try:
            with _session_scope() as session:
                record = session.scalar(select(Prediction).where(
                    Prediction.id == record_id, Prediction.user_uid == _identity()["uid"]
                ))
                if record is None:
                    return jsonify({"message": "Data prediksi tidak ditemukan."}), 404
                current = {key: float(getattr(record, key)) for key in RANGES}
                features, errors = _validate_features(body, partial=True, existing=current)
                location, input_date = _validate_location_date(
                    {"lokasi": body.get("lokasi", record.lokasi),
                     "tanggal_input": body.get("tanggal_input", record.tanggal_input.isoformat() if record.tanggal_input else None)}, errors,
                    default_location=record.lokasi,
                )
                if errors:
                    return jsonify({"message": "Data yang diberikan tidak valid.", "errors": errors}), 422
                try:
                    predictor = app.config.get("PREDICTOR", infer_features)
                    result = predictor(features)
                except RuntimeError as exc:
                    return jsonify({"message": str(exc)}), 503
                except ValueError as exc:
                    return jsonify({"message": "Data tidak sesuai dengan rentang model.", "errors": {"ml": [str(exc)]}}), 422
                days_left = max(0, int(result.get("days_left", 0)))
                harvest_date = input_date.fromordinal(input_date.toordinal() + days_left)
                result.update({"days_left": days_left, "estimated_total_hst": int(result.get("estimated_total_hst", round(features["umur_hst"] + days_left))),
                               "current_umur_hst": features["umur_hst"], "harvest_date": harvest_date.isoformat()})
                record.lokasi, record.tanggal_input = location, input_date
                for key, value in features.items():
                    setattr(record, key, value)
                record.days_left = days_left
                record.estimated_total_hst = result["estimated_total_hst"]
                record.harvest_date = harvest_date
                record.meta, record.ml_result = result.get("features_used"), result
                _record_activity(session, uid=_identity()["uid"], event="prediction.updated",
                                 description=f"Prediksi panen untuk {location} diperbarui.", subject=record)
                session.flush()
                return jsonify({"data": _prediction_json(record)})
        except Exception as exc:
            return db_error_response(exc)

    @app.delete("/api/predictions/<int:record_id>")
    @limiter.limit("30 per minute")
    @authenticated
    def prediction_delete(record_id: int):
        try:
            with _session_scope() as session:
                record = session.scalar(select(Prediction).where(
                    Prediction.id == record_id, Prediction.user_uid == _identity()["uid"]
                ))
                if record is None:
                    return jsonify({"message": "Data prediksi tidak ditemukan."}), 404
                session.delete(record)
                return jsonify({"message": "Data prediksi berhasil dihapus."})
        except Exception as exc:
            return db_error_response(exc)

    @app.post("/api/sensor")
    @limiter.limit("30 per minute")
    @authenticated
    def sensor_create():
        body = _json_object()
        features, errors = _validate_features(body)
        location, _ = _validate_location_date(body or {}, errors)
        source = (body or {}).get("source", "manual")
        if source not in ("manual", "simulasi"):
            errors["source"] = ["Field source harus manual atau simulasi."]
        if errors:
            return jsonify({"message": "Data yang diberikan tidak valid.", "errors": errors}), 422
        try:
            with _session_scope() as session:
                reading = SensorReading(user_uid=_identity()["uid"], lokasi=location, source=source, **features)
                session.add(reading)
                session.flush()
                return jsonify({"data": _sensor_json(reading)}), 201
        except Exception as exc:
            return db_error_response(exc)

    @app.get("/api/sensor")
    @limiter.limit("60 per minute")
    @authenticated
    def sensor_list():
        try:
            limit = min(100, max(1, int(request.args.get("limit", "50"))))
        except ValueError:
            limit = 50
        try:
            with _session_scope() as session:
                records = session.scalars(select(SensorReading).where(
                    SensorReading.user_uid == _identity()["uid"]
                ).order_by(SensorReading.created_at.desc(), SensorReading.id.desc()).limit(limit)).all()
                return jsonify({"data": [_sensor_json(item) for item in records]})
        except Exception as exc:
            return db_error_response(exc)

    @app.get("/api/sensor/latest")
    @limiter.limit("60 per minute")
    @authenticated
    def sensor_latest():
        try:
            with _session_scope() as session:
                reading = session.scalar(select(SensorReading).where(
                    SensorReading.user_uid == _identity()["uid"]
                ).order_by(SensorReading.created_at.desc(), SensorReading.id.desc()).limit(1))
                if reading is None:
                    return jsonify({"data": None, "message": "Belum ada data sensor."})
                return jsonify({"data": _sensor_json(reading)})
        except Exception as exc:
            return db_error_response(exc)

    @app.route("/api/sensor/<int:reading_id>", methods=["GET", "PUT", "PATCH", "DELETE"])
    @limiter.limit("60 per minute")
    @authenticated
    def sensor_detail(reading_id: int):
        try:
            with _session_scope() as session:
                reading = session.scalar(select(SensorReading).where(
                    SensorReading.id == reading_id, SensorReading.user_uid == _identity()["uid"]
                ))
                if reading is None:
                    return jsonify({"message": "Data sensor tidak ditemukan."}), 404
                if request.method == "GET":
                    return jsonify({"data": _sensor_json(reading)})
                if request.method == "DELETE":
                    session.delete(reading)
                    return jsonify({"message": "Data sensor berhasil dihapus."})
                body = _json_object()
                current = {key: float(getattr(reading, key)) for key in RANGES}
                features, errors = _validate_features(body, partial=True, existing=current)
                location, _ = _validate_location_date({"lokasi": (body or {}).get("lokasi", reading.lokasi)}, errors,
                                                       default_location=reading.lokasi or "Kebun")
                source = (body or {}).get("source", reading.source)
                if source not in ("manual", "simulasi"):
                    errors["source"] = ["Field source harus manual atau simulasi."]
                if errors:
                    return jsonify({"message": "Data yang diberikan tidak valid.", "errors": errors}), 422
                for key, value in features.items():
                    setattr(reading, key, value)
                reading.lokasi, reading.source = location, source
                return jsonify({"data": _sensor_json(reading)})
        except Exception as exc:
            return db_error_response(exc)

    def notification_json(entry: NotificationMailboxEntry) -> dict[str, Any]:
        created_at = entry.created_at
        if created_at.tzinfo is None:
            created_at = created_at.replace(tzinfo=timezone.utc)
        return {
            "id": entry.notification_id,
            "title": entry.title,
            "body": entry.body,
            "createdAt": created_at.isoformat(),
            "route": entry.route,
            "isRead": entry.is_read,
        }

    @app.get("/api/notifications")
    @limiter.limit("60 per minute")
    @authenticated
    def notification_mailbox_list():
        try:
            limit = min(100, max(1, int(request.args.get("limit", "100"))))
        except ValueError:
            limit = 100
        try:
            with _session_scope() as session:
                entries = session.scalars(
                    select(NotificationMailboxEntry)
                    .where(NotificationMailboxEntry.user_uid == _identity()["uid"])
                    .order_by(
                        NotificationMailboxEntry.created_at.desc(),
                        NotificationMailboxEntry.id.desc(),
                    )
                    .limit(limit)
                ).all()
                return jsonify({"data": [notification_json(entry) for entry in entries]})
        except Exception as exc:
            return db_error_response(exc)

    @app.post("/api/notifications")
    @limiter.limit("60 per minute")
    @authenticated
    def notification_mailbox_create():
        body = _json_object()
        errors: dict[str, list[str]] = {}
        if body is None:
            return jsonify({"message": "Body harus berupa JSON object.", "errors": {"body": ["Body harus berupa JSON object."]}}), 422

        notification_id = body.get("id")
        title = body.get("title")
        message_body = body.get("body")
        route = body.get("route", "/riwayat")
        created_at_value = body.get("createdAt")
        if not isinstance(notification_id, str) or not notification_id.strip() or len(notification_id) > 255:
            errors["id"] = ["Field id wajib diisi dan maksimal 255 karakter."]
        if not isinstance(title, str) or not title.strip() or len(title) > 255:
            errors["title"] = ["Field title wajib diisi dan maksimal 255 karakter."]
        if not isinstance(message_body, str) or not message_body.strip() or len(message_body) > 10000:
            errors["body"] = ["Field body wajib diisi dan maksimal 10000 karakter."]
        if not isinstance(route, str) or len(route) > 255:
            errors["route"] = ["Field route tidak valid."]

        allowed_routes = {"/home", "/prediksi", "/riwayat", "/profile", "/notifications"}
        route = route if isinstance(route, str) and route in allowed_routes else "/riwayat"
        if created_at_value is None:
            created_at = _utcnow()
        elif isinstance(created_at_value, str):
            try:
                created_at = datetime.fromisoformat(created_at_value.replace("Z", "+00:00"))
                if created_at.tzinfo is not None:
                    created_at = created_at.astimezone(timezone.utc).replace(tzinfo=None)
            except ValueError:
                created_at = _utcnow()
                errors["createdAt"] = ["Field createdAt harus berupa tanggal ISO-8601."]
        else:
            created_at = _utcnow()
            errors["createdAt"] = ["Field createdAt harus berupa teks ISO-8601."]
        if errors:
            return jsonify({"message": "Data notifikasi tidak valid.", "errors": errors}), 422

        try:
            with _session_scope() as session:
                uid = _identity()["uid"]
                entry = session.scalar(
                    select(NotificationMailboxEntry).where(
                        NotificationMailboxEntry.user_uid == uid,
                        NotificationMailboxEntry.notification_id == notification_id,
                    )
                )
                if entry is None:
                    entry = NotificationMailboxEntry(
                        user_uid=uid,
                        notification_id=notification_id,
                        title=title.strip(),
                        body=message_body.strip(),
                        created_at=created_at,
                        route=route,
                        is_read=False,
                    )
                    session.add(entry)
                    session.flush()
                return jsonify({"data": notification_json(entry)}), 201
        except Exception as exc:
            return db_error_response(exc)

    @app.patch("/api/notifications/<string:notification_id>/read")
    @limiter.limit("60 per minute")
    @authenticated
    def notification_mailbox_mark_read(notification_id: str):
        try:
            with _session_scope() as session:
                entry = session.scalar(
                    select(NotificationMailboxEntry).where(
                        NotificationMailboxEntry.user_uid == _identity()["uid"],
                        NotificationMailboxEntry.notification_id == notification_id,
                    )
                )
                if entry is None:
                    return jsonify({"message": "Notifikasi tidak ditemukan."}), 404
                entry.is_read = True
                session.flush()
                return jsonify({"data": notification_json(entry)})
        except Exception as exc:
            return db_error_response(exc)

    @app.patch("/api/notifications/read-all")
    @limiter.limit("30 per minute")
    @authenticated
    def notification_mailbox_mark_all_read():
        try:
            with _session_scope() as session:
                session.execute(
                    update(NotificationMailboxEntry)
                    .where(NotificationMailboxEntry.user_uid == _identity()["uid"])
                    .values(is_read=True)
                )
                return jsonify({"message": "Notifikasi berhasil ditandai dibaca."})
        except Exception as exc:
            return db_error_response(exc)

    @app.post("/api/devices")
    @limiter.limit("30 per minute")
    @authenticated
    def register_device():
        body = _json_object() or {}
        token = body.get("fcm_token")
        platform = body.get("platform")
        errors: dict[str, list[str]] = {}
        if not isinstance(token, str) or not token.strip():
            errors["fcm_token"] = ["Field fcm_token wajib diisi."]
        elif len(token) > 4096:
            errors["fcm_token"] = ["Field fcm_token terlalu panjang."]
        if platform is not None and (not isinstance(platform, str) or len(platform) > 32):
            errors["platform"] = ["Field platform maksimal 32 karakter."]
        if errors:
            return jsonify({"message": "Data yang diberikan tidak valid.", "errors": errors}), 422
        fingerprint = hashlib.sha256(token.encode("utf-8")).hexdigest()[:16]
        try:
            with _session_scope() as session:
                uid = _identity()["uid"]
                device = session.scalar(
                    select(DeviceToken).where(DeviceToken.token_fingerprint == fingerprint)
                )
                if device is None:
                    session.add(DeviceToken(
                        user_uid=uid, token_fingerprint=fingerprint,
                        fcm_token=token.strip(), platform=platform,
                    ))
                else:
                    device.user_uid = uid
                    device.fcm_token = token.strip()
                    device.platform = platform or device.platform
                _record_activity(session, uid=uid, event="device.registered",
                                 description="Perangkat notifikasi didaftarkan.",
                                 properties={"user_uid": uid,
                                             "token_fingerprint": fingerprint, "platform": platform})
            return jsonify({"message": "Device terdaftar."}), 201
        except Exception as exc:
            return db_error_response(exc)

    @app.errorhandler(429)
    def rate_limit_exceeded(_error):
        return jsonify({"message": "Terlalu banyak permintaan. Coba lagi sebentar."}), 429


# --------------------------------------------------------------------------
# Scheduler pengingat panen: mailbox (in-app) + push FCM ke perangkat terdaftar.
# --------------------------------------------------------------------------

def _firebase_admin_app():
    credentials_path = os.getenv("FIREBASE_CREDENTIALS") or os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
    if not credentials_path:
        raise RuntimeError("firebase_config_missing")
    path = Path(credentials_path).expanduser()
    if not path.is_absolute():
        candidates = (Path(__file__).resolve().parent / path, Path.cwd() / path)
        path = next((candidate for candidate in candidates if candidate.is_file()), candidates[0])
    if not path.is_file():
        raise RuntimeError("firebase_config_missing")
    try:
        import firebase_admin
        from firebase_admin import credentials as fa_credentials
    except Exception as exc:
        raise RuntimeError("firebase_admin_unavailable") from exc
    try:
        return firebase_admin.get_app()
    except ValueError:
        options = {"projectId": os.getenv("FIREBASE_PROJECT_ID")} if os.getenv("FIREBASE_PROJECT_ID") else None
        return firebase_admin.initialize_app(fa_credentials.Certificate(str(path)), options=options)


def _push_reminders_to_users(app: Flask, messages: dict[str, tuple[str, str]]) -> int:
    """Kirim satu MulticastMessage per user; token mati (UNREGISTERED) dibuang."""
    tokens_by_uid: dict[str, list[str]] = {}
    try:
        with _session_scope() as session:
            rows = session.scalars(
                select(DeviceToken).where(DeviceToken.user_uid.in_(list(messages)))
            ).all()
        for row in rows:
            tokens_by_uid.setdefault(row.user_uid, []).append(row.fcm_token)
    except Exception:
        app.logger.exception("Gagal membaca device token untuk push")
        return 0
    if not any(tokens_by_uid.values()):
        return 0
    try:
        firebase_app = _firebase_admin_app()
        from firebase_admin import messaging
    except RuntimeError as exc:
        app.logger.warning("Push FCM dilewati (%s); entri mailbox tetap tersimpan.", exc)
        return 0
    pushed = 0
    invalid_tokens: list[str] = []
    for uid, (title, body) in messages.items():
        tokens = tokens_by_uid.get(uid) or []
        if not tokens:
            continue
        message = messaging.MulticastMessage(
            tokens=tokens,
            notification=messaging.Notification(title=title, body=body),
            data={"route": "/riwayat"},
        )
        try:
            response = messaging.send_each_for_multicast(message, app=firebase_app)
        except Exception:
            app.logger.exception("messaging.send_each_for_multicast gagal untuk user %s", uid)
            continue
        for index, result in enumerate(response.responses):
            if getattr(result, "success", False):
                continue
            exc = getattr(result, "exception", None)
            code = str(getattr(exc, "code", "") or "")
            if code.upper() == "UNREGISTERED":
                invalid_tokens.append(tokens[index])
        if getattr(response, "success_count", 0):
            pushed += 1
    if invalid_tokens:
        try:
            with _session_scope() as session:
                session.query(DeviceToken).filter(
                    DeviceToken.fcm_token.in_(invalid_tokens)
                ).delete(synchronize_session=False)
        except Exception:
            app.logger.exception("Gagal membersihkan token FCM mati")
    return pushed


def check_harvest_reminders(app: Flask) -> dict[str, int]:
    """Scan prediksi panen hari ini & H-N, isi mailbox (anti-duplikat), lalu push FCM."""
    horizon = max(1, int(os.getenv("REMINDER_HARI_SEBELUM", "7")))
    today = date.today()
    created = 0
    pending: dict[str, tuple[str, str]] = {}
    try:
        with _session_scope() as session:
            groups = (
                ("due", session.scalars(select(Prediction).where(
                    Prediction.harvest_date == today,
                    Prediction.user_uid.is_not(None),
                )).all()),
                (f"soon{horizon}", session.scalars(select(Prediction).where(
                    Prediction.harvest_date == today + timedelta(days=horizon),
                    Prediction.user_uid.is_not(None),
                )).all()),
            )
            for kind, records in groups:
                for record in records:
                    if kind == "due":
                        title = "Saatnya Panen Selada"
                        body = (f"Selada di {record.lokasi} diperkirakan siap panen hari ini "
                                f"(estimasi {record.estimated_total_hst} HST).")
                    else:
                        title = f"Menuju Panen: {horizon} Hari Lagi"
                        body = (f"Selada di {record.lokasi} diperkirakan panen pada "
                                f"{record.harvest_date.isoformat()} (estimasi "
                                f"{record.estimated_total_hst} HST).")
                    notification_id = f"harvest-reminder-{record.id}-{kind}"
                    exists = session.scalar(
                        select(NotificationMailboxEntry).where(
                            NotificationMailboxEntry.user_uid == record.user_uid,
                            NotificationMailboxEntry.notification_id == notification_id,
                        )
                    )
                    if exists is not None:
                        continue
                    session.add(NotificationMailboxEntry(
                        user_uid=record.user_uid, notification_id=notification_id,
                        title=title, body=body, route="/riwayat", is_read=False,
                    ))
                    session.flush()
                    created += 1
                    pending[record.user_uid] = (title, body)
    except Exception:
        app.logger.exception("Pemeriksaan reminder panen gagal")
        return {"created": 0, "pushed_users": 0}
    pushed = _push_reminders_to_users(app, pending) if pending else 0
    app.logger.info("Reminder panen: %d entri mailbox baru, %d user dikirim push.", created, pushed)
    return {"created": created, "pushed_users": pushed}


def start_harvest_reminders(app: Flask) -> None:
    """Pasang APScheduler: cron harian (REMINDER_HOUR:REMINDER_MINUTE) + catch-up saat start."""
    if os.getenv("REMINDER_ENABLED", "1").lower() in {"0", "false", "no"}:
        app.logger.info("Scheduler reminder panen dinonaktifkan (REMINDER_ENABLED).")
        return
    if "harvest_scheduler" in app.extensions:
        return
    try:
        from apscheduler.schedulers.background import BackgroundScheduler
        from apscheduler.triggers.cron import CronTrigger
        from apscheduler.triggers.date import DateTrigger
    except ImportError:
        app.logger.warning("APScheduler tidak terpasang; reminder terjadwal nonaktif.")
        return
    hour = int(os.getenv("REMINDER_HOUR", "7"))
    minute = int(os.getenv("REMINDER_MINUTE", "0"))

    def job() -> None:
        # APScheduler menjalankan job di thread sendiri tanpa app context;
        # _session_scope() butuh current_app, jadi context di-push di sini.
        with app.app_context():
            check_harvest_reminders(app)

    scheduler = BackgroundScheduler(daemon=True)
    scheduler.add_job(job, CronTrigger(hour=hour, minute=minute),
                      id="harvest-reminder-harian", replace_existing=True)
    scheduler.add_job(job, DateTrigger(run_date=datetime.now() + timedelta(seconds=15)),
                      id="harvest-reminder-saat-start", replace_existing=True)
    scheduler.start()
    app.extensions["harvest_scheduler"] = scheduler
    app.logger.info("Scheduler reminder panen aktif (harian %02d:%02d + catch-up 15s saat start).",
                    hour, minute)
