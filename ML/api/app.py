"""Flask backend Smart Farming: Firebase auth, CRUD MySQL, and ML inference."""
from __future__ import annotations

import json
import os
import secrets
from datetime import date, timedelta
from pathlib import Path

import joblib
import numpy as np
import pandas as pd
from flask import Flask, jsonify
from flask_cors import CORS
from dotenv import load_dotenv

try:
    from .cosine_kmeans import SphericalKMeans  # noqa: F401 - register artifact class for package imports
except ImportError:
    try:
        from .cosine_kmeans import SphericalKMeans  # noqa: F401 - package import fallback
    except ImportError:
        from cosine_kmeans import SphericalKMeans  # noqa: F401 - script execution from ML/api

BASE_DIR = Path(__file__).resolve().parent
# Backend configuration is kept local to this Flask service.
load_dotenv(BASE_DIR / ".env")
ARTIFACTS = BASE_DIR / "artifacts"
REG_MODEL_PATH = ARTIFACTS / "model.joblib"
CLS_MODEL_PATH = ARTIFACTS / "classifier.joblib"
CLUSTER_MODEL_PATH = ARTIFACTS / "cluster.joblib"
META_PATH = ARTIFACTS / "features.json"

DEFAULT_RANGES = {
    "umur_hst": (1, 48),
    "suhu": (15, 38),
    "kelembapan": (40, 95),
    "tds": (300, 1400),
    "ph": (4.5, 8.5),
}

DEFAULT_STAGE_LABELS = {
    "0": "Semai (Nursery)",
    "1": "Vegetatif (Pembesaran)",
    "2": "Siap Panen (Mature)",
}

app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET_KEY") or secrets.token_hex(32)
app.config.update(
    ADMIN_USERNAME=os.getenv("ADMIN_USERNAME", ""),
    ADMIN_PASSWORD_HASH=os.getenv("ADMIN_PASSWORD_HASH", ""),
    ADMIN_SESSION_SECRET_CONFIGURED=bool(os.getenv("FLASK_SECRET_KEY")),
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    SESSION_COOKIE_SECURE=os.getenv("SESSION_COOKIE_SECURE", "false").lower() == "true",
)
# Default: tidak ada CORS sama sekali. Isi API_CORS_ORIGINS bila Flutter Web
# atau dashboard browser memang dijalankan dari origin yang berbeda.
_cors_origins = os.getenv("API_CORS_ORIGINS", os.getenv("ML_CORS_ORIGINS", ""))
if _cors_origins:
    CORS(app, resources={r"/*": {"origins": [o.strip() for o in _cors_origins.split(",") if o.strip()]}})

reg_model = joblib.load(REG_MODEL_PATH) if REG_MODEL_PATH.exists() else None
cls_model = joblib.load(CLS_MODEL_PATH) if CLS_MODEL_PATH.exists() else None
cluster_model = joblib.load(CLUSTER_MODEL_PATH) if CLUSTER_MODEL_PATH.exists() else None

meta = json.loads(META_PATH.read_text(encoding="utf-8")) if META_PATH.exists() else {}
FEATURES = meta.get("features", list(DEFAULT_RANGES))
ENV_FEATURES = meta.get("env_features", ["suhu", "kelembapan", "tds", "ph"])
RANGES = meta.get("ranges", DEFAULT_RANGES)
STAGE_LABELS = meta.get("stage_labels", DEFAULT_STAGE_LABELS)
CLUSTER_PROFILES = meta.get("clustering", {}).get("profiles", {})


def validate(payload) -> tuple[dict | None, list[str]]:
    if not isinstance(payload, dict):
        return None, ["Body harus berupa JSON object."]
    clean, errors = {}, []
    for feat in FEATURES:
        if feat not in payload or payload[feat] is None:
            errors.append(f"Field '{feat}' wajib diisi.")
            continue
        raw = payload[feat]
        if isinstance(raw, bool) or not isinstance(raw, (int, float, str)):
            errors.append(f"Field '{feat}' harus angka.")
            continue
        try:
            val = float(raw)
        except (TypeError, ValueError):
            errors.append(f"Field '{feat}' harus angka.")
            continue
        if not np.isfinite(val):
            errors.append(f"Field '{feat}' tidak valid.")
            continue
        lo, hi = RANGES.get(feat, (-np.inf, np.inf))
        if val < lo or val > hi:
            errors.append(f"Field '{feat}' di luar rentang [{lo}, {hi}].")
            continue
        clean[feat] = val
    return (clean if not errors else None), errors


@app.get("/health")
def health():
    return jsonify(
        {
            "status": "ok" if reg_model is not None else "no_model",
            "models_loaded": {
                "regression": reg_model is not None,
                "classification": cls_model is not None,
                "clustering": cluster_model is not None,
            },
            "dataset_source": meta.get("dataset_source"),
            "n_rows": meta.get("n_rows"),
            "features": FEATURES,
            "regression_meta": meta.get("regression"),
            "classification_meta": meta.get("classification"),
            "clustering_meta": meta.get("clustering"),
        }
    )


def infer_features(clean: dict) -> dict:
    if reg_model is None:
        raise RuntimeError("Model belum dilatih. Jalankan 'python train.py'.")
    _, model_errors = validate(clean)
    if model_errors:
        raise ValueError(" ".join(model_errors))

    feature_df = pd.DataFrame([[clean[f] for f in FEATURES]], columns=FEATURES)

    # 1. Regresi: sisa hari menuju panen
    days_pred = float(reg_model.predict(feature_df)[0])
    days_left = max(0, int(round(days_pred)))
    harvest = date.today() + timedelta(days=days_left)

    # 2. Klasifikasi: fase pertumbuhan / kesiapan panen
    if cls_model is not None:
        stage_id = int(cls_model.predict(feature_df)[0])
    else:
        stage_id = 0 if clean["umur_hst"] <= 14 else (1 if clean["umur_hst"] <= 35 else 2)
    stage_label = STAGE_LABELS.get(str(stage_id), STAGE_LABELS.get(stage_id, "Tidak Diketahui"))

    # 3. Klusterisasi: profil lingkungan & mikroklimat
    cluster_id = None
    cluster_info = None
    if cluster_model is not None:
        env_df = pd.DataFrame([[clean[f] for f in ENV_FEATURES]], columns=ENV_FEATURES)
        cluster_id = int(cluster_model.predict(env_df)[0])
        cluster_info = CLUSTER_PROFILES.get(str(cluster_id), {
            "description": f"Cluster {cluster_id}"
        })

    is_ready = days_left <= 0 or stage_id == 2

    return {
        "days_left": days_left,
        "estimated_total_hst": int(round(clean["umur_hst"] + days_left)),
        "current_umur_hst": clean["umur_hst"],
        "harvest_date": harvest.isoformat(),
        "ready": is_ready,
        "classification": {
            "stage_id": stage_id,
            "growth_stage": stage_label,
        },
        "clustering": {
            "cluster_id": cluster_id,
            "profile": cluster_info,
        },
        "features_used": {f: clean[f] for f in FEATURES},
    }


app.config.update(
    REGRESSION_MODEL_LOADED=reg_model is not None,
    CLASSIFICATION_MODEL_LOADED=cls_model is not None,
    CLUSTER_MODEL_LOADED=cluster_model is not None,
)

try:
    from .backend_api import register_backend_routes  # noqa: E402
except ImportError:
    from backend_api import register_backend_routes  # noqa: E402

register_backend_routes(app, infer_features)


if __name__ == "__main__":
    host = os.getenv("HOST", "0.0.0.0")
    port = int(os.getenv("PORT", 8000))
    app.run(host=host, port=port, debug=False)
