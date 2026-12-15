import sys
import tempfile
import unittest
from pathlib import Path
import re
from unittest.mock import patch

from werkzeug.security import generate_password_hash

sys.path.insert(0, str(Path(__file__).resolve().parent))

from app import app
from backend_api import verify_firebase_id_token


class FlaskBackendTestCase(unittest.TestCase):
    def setUp(self):
        self.temp_dir = tempfile.TemporaryDirectory()
        self.app = app
        self.app.extensions["app_rate_limiter"].reset()
        self.app.config.update(
            TESTING=True,
            DATABASE_URL=f"sqlite:///{Path(self.temp_dir.name) / 'test.sqlite3'}",
            FIREBASE_TOKEN_VERIFIER=self.verify_test_token,
            PREDICTOR=self.fake_predict,
            ADMIN_USERNAME="test-admin",
            ADMIN_PASSWORD_HASH=generate_password_hash("test-admin-password"),
            ADMIN_SESSION_SECRET_CONFIGURED=True,
            RATELIMIT_ENABLED=False,
        )
        self.app.secret_key = "unit-test-session-secret"
        self.client = self.app.test_client()

    def tearDown(self):
        database = self.app.extensions.pop("smart_farming_db", None)
        if database is not None:
            database[1].kw["bind"].dispose()
        self.app.config.pop("DATABASE_URL", None)
        self.app.config.pop("FIREBASE_TOKEN_VERIFIER", None)
        self.app.config.pop("PREDICTOR", None)
        self.app.config.pop("ADMIN_USERNAME", None)
        self.app.config.pop("ADMIN_PASSWORD_HASH", None)
        self.app.config.pop("ADMIN_SESSION_SECRET_CONFIGURED", None)
        self.app.config.pop("RATELIMIT_ENABLED", None)
        self.temp_dir.cleanup()

    @staticmethod
    def fake_predict(features):
        return {
            "days_left": 6,
            "estimated_total_hst": round(features["umur_hst"] + 6),
            "current_umur_hst": features["umur_hst"],
            "harvest_date": "2026-01-08",
            "ready": False,
            "classification": {"stage_id": 1, "growth_stage": "Vegetatif (Pembesaran)"},
            "features_used": features,
        }

    @staticmethod
    def verify_test_token(token):
        if token == "expired":
            raise ValueError("invalid token")
        return {"uid": token, "email": f"{token}@example.test", "name": "Test Farmer"}

    def auth(self, uid="farmer-a"):
        return {"Authorization": f"Bearer {uid}"}

    def test_health_reports_flask_backend(self):
        response = self.client.get("/api/health")
        self.assertEqual(response.status_code, 200)
        body = response.get_json()
        self.assertEqual(body["backend"], "flask")
        self.assertEqual(set(body["models_loaded"]), {"regression", "classification"})

    def test_firebase_project_mismatch_is_server_configuration_error(self):
        credentials = Path(self.temp_dir.name) / "service-account.json"
        credentials.write_text('{"project_id":"lettgrow"}', encoding="utf-8")

        with patch.dict("os.environ", {
            "FIREBASE_CREDENTIALS": str(credentials),
            "FIREBASE_PROJECT_ID": "smart-farming-683ec",
        }):
            with self.assertRaisesRegex(RuntimeError, "firebase_project_mismatch"):
                verify_firebase_id_token("not-a-real-token")

    def test_protected_api_requires_firebase_bearer_token(self):
        response = self.client.get("/api/predictions")
        self.assertEqual(response.status_code, 401)
        self.assertIn("message", response.get_json())

    def test_expired_token_is_rejected(self):
        response = self.client.get("/api/predictions", headers=self.auth("expired"))
        self.assertEqual(response.status_code, 401)

    def test_predict_persists_prediction_and_sensor_and_returns_contract(self):
        response = self.client.post(
            "/api/predict",
            headers=self.auth(),
            json={
                "umur_hst": 20,
                "suhu": 25,
                "kelembapan": 70,
                "tds": 650,
                "ph": 6.2,
                "lokasi": "Greenhouse A",
                "tanggal_input": "2026-01-02",
            },
        )
        self.assertEqual(response.status_code, 201)
        body = response.get_json()
        self.assertEqual(body["harvest_date"], "2026-01-08")
        self.assertEqual(body["lokasi"], "Greenhouse A")
        self.assertIn("classification", body)
        self.assertNotIn("clustering", body)
        self.assertIn("id", body)

        history = self.client.get("/api/predictions", headers=self.auth()).get_json()["data"]
        self.assertEqual(len(history), 1)
        self.assertEqual(history[0]["params"]["umur_hst"], 20)
        self.assertEqual(history[0]["tanggal_input"], "2026-01-02")

        sensor = self.client.get("/api/sensor/latest", headers=self.auth()).get_json()["data"]
        self.assertEqual(sensor["lokasi"], "Greenhouse A")
        self.assertEqual(sensor["source"], "manual")

    def test_prediction_validation_matches_flutter_api_error_shape(self):
        response = self.client.post(
            "/api/predict",
            headers=self.auth(),
            json={"umur_hst": 99, "suhu": 25, "kelembapan": 70, "tds": 650, "ph": 6},
        )
        self.assertEqual(response.status_code, 422)
        self.assertIn("errors", response.get_json())
        self.assertIn("umur_hst", response.get_json()["errors"])

    def test_prediction_crud_is_scoped_to_authenticated_user(self):
        created = self.client.post(
            "/api/predict", headers=self.auth(),
            json={"umur_hst": 20, "suhu": 25, "kelembapan": 70, "tds": 650, "ph": 6},
        ).get_json()
        record_id = created["id"]

        self.assertEqual(self.client.get(f"/api/predictions/{record_id}", headers=self.auth()).status_code, 200)
        self.assertEqual(self.client.get(f"/api/predictions/{record_id}", headers=self.auth("farmer-b")).status_code, 404)
        self.assertEqual(self.client.patch(
            f"/api/predictions/{record_id}", headers=self.auth("farmer-b"), json={"lokasi": "Other"}
        ).status_code, 404)

        updated = self.client.patch(
            f"/api/predictions/{record_id}", headers=self.auth(), json={"lokasi": "Updated garden"}
        )
        self.assertEqual(updated.status_code, 200)
        self.assertEqual(updated.get_json()["data"]["lokasi"], "Updated garden")

        deleted = self.client.delete(f"/api/predictions/{record_id}", headers=self.auth())
        self.assertEqual(deleted.status_code, 200)
        self.assertEqual(self.client.get(f"/api/predictions/{record_id}", headers=self.auth()).status_code, 404)

    def test_sensor_crud_and_latest_are_user_scoped(self):
        created = self.client.post(
            "/api/sensor", headers=self.auth(),
            json={"umur_hst": 10, "suhu": 23, "kelembapan": 75, "tds": 700, "ph": 6},
        )
        self.assertEqual(created.status_code, 201)
        reading_id = created.get_json()["data"]["id"]
        self.assertEqual(self.client.get(f"/api/sensor/{reading_id}", headers=self.auth("farmer-b")).status_code, 404)

        updated = self.client.patch(
            f"/api/sensor/{reading_id}", headers=self.auth(), json={"lokasi": "Bed 2", "source": "simulasi"}
        )
        self.assertEqual(updated.status_code, 200)
        self.assertEqual(updated.get_json()["data"]["lokasi"], "Bed 2")
        latest = self.client.get("/api/sensor/latest", headers=self.auth()).get_json()["data"]
        self.assertEqual(latest["lokasi"], "Bed 2")

        deleted = self.client.delete(f"/api/sensor/{reading_id}", headers=self.auth())
        self.assertEqual(deleted.status_code, 200)
        self.assertIsNone(self.client.get("/api/sensor/latest", headers=self.auth()).get_json()["data"])

    def test_device_registration_uses_flask_backend(self):
        response = self.client.post(
            "/api/devices", headers=self.auth(),
            json={"fcm_token": "fcm-token-test", "platform": "android"},
        )
        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.get_json()["message"], "Device terdaftar.")

    def test_notification_mailbox_is_scoped_to_verified_firebase_uid(self):
        notification = {
            "id": "fcm-shared-id",
            "title": "Pengingat panen",
            "body": "Periksa kebun.",
            "createdAt": "2026-12-07T10:00:00Z",
            "route": "/riwayat",
            # Client-supplied identity must never choose the owner.
            "user_uid": "farmer-b",
        }
        created_a = self.client.post(
            "/api/notifications", headers=self.auth("farmer-a"), json=notification
        )
        self.assertEqual(created_a.status_code, 201)
        self.assertEqual(created_a.get_json()["data"]["isRead"], False)

        created_b = self.client.post(
            "/api/notifications", headers=self.auth("farmer-b"), json=notification
        )
        self.assertEqual(created_b.status_code, 201)

        # Duplicate delivery for one account is idempotent.
        self.client.post(
            "/api/notifications", headers=self.auth("farmer-a"), json=notification
        )
        mailbox_a = self.client.get(
            "/api/notifications", headers=self.auth("farmer-a")
        ).get_json()["data"]
        mailbox_b = self.client.get(
            "/api/notifications", headers=self.auth("farmer-b")
        ).get_json()["data"]
        self.assertEqual(len(mailbox_a), 1)
        self.assertEqual(len(mailbox_b), 1)
        self.assertEqual(mailbox_a[0]["title"], "Pengingat panen")

        self.assertEqual(
            self.client.patch(
                "/api/notifications/fcm-shared-id/read",
                headers=self.auth("farmer-b"),
                json={},
            ).status_code,
            200,
        )
        mailbox_a = self.client.get(
            "/api/notifications", headers=self.auth("farmer-a")
        ).get_json()["data"]
        mailbox_b = self.client.get(
            "/api/notifications", headers=self.auth("farmer-b")
        ).get_json()["data"]
        self.assertFalse(mailbox_a[0]["isRead"])
        self.assertTrue(mailbox_b[0]["isRead"])

    def test_notification_mailbox_requires_firebase_authentication(self):
        self.assertEqual(self.client.get("/api/notifications").status_code, 401)
        self.assertEqual(
            self.client.post(
                "/api/notifications",
                json={"id": "x", "title": "x", "body": "x"},
            ).status_code,
            401,
        )

    def test_unconfigured_auth_verifier_returns_service_unavailable(self):
        self.app.config["FIREBASE_TOKEN_VERIFIER"] = lambda _token: (_ for _ in ()).throw(
            RuntimeError("firebase config missing")
        )
        response = self.client.get("/api/predictions", headers={"Authorization": "Bearer token"})
        self.assertEqual(response.status_code, 503)

    def _login_admin(self):
        page = self.client.get("/admin/")
        token = re.search(rb'name="csrf_token" value="([^"]+)"', page.data).group(1).decode()
        return self.client.post("/admin/", data={
            "csrf_token": token,
            "username": "test-admin",
            "password": "test-admin-password",
        }, follow_redirects=True)

    def test_admin_dashboard_requires_login(self):
        response = self.client.get("/admin/dashboard")
        self.assertEqual(response.status_code, 302)
        self.assertIn("/admin/", response.location)

    def test_admin_login_with_correct_credentials_opens_dashboard(self):
        response = self._login_admin()
        self.assertEqual(response.status_code, 200)
        self.assertIn(b"Dashboard", response.data)
        self.assertIn(b"Total prediksi", response.data)

    def test_admin_login_rejects_wrong_password(self):
        page = self.client.get("/admin/")
        token = re.search(rb'name="csrf_token" value="([^"]+)"', page.data).group(1).decode()
        response = self.client.post("/admin/", data={
            "csrf_token": token,
            "username": "test-admin",
            "password": "wrong-password",
        })
        self.assertEqual(response.status_code, 401)
        self.assertIn("Nama pengguna atau kata sandi salah".encode(), response.data)

    def test_admin_logout_requires_csrf_token(self):
        self._login_admin()
        rejected = self.client.post("/admin/logout")
        self.assertEqual(rejected.status_code, 400)
        page = self.client.get("/admin/dashboard")
        token = re.search(rb'name="csrf_token" value="([^"]+)"', page.data).group(1).decode()
        logged_out = self.client.post("/admin/logout", data={"csrf_token": token})
        self.assertEqual(logged_out.status_code, 302)
        self.assertEqual(self.client.get("/admin/dashboard").status_code, 302)

    def test_admin_can_edit_and_delete_prediction(self):
        created = self.client.post(
            "/api/predict", headers=self.auth(),
            json={"umur_hst": 20, "suhu": 25, "kelembapan": 70, "tds": 650, "ph": 6},
        ).get_json()
        record_id = created["id"]
        self._login_admin()
        page = self.client.get(f"/admin/predictions/{record_id}/edit")
        self.assertEqual(page.status_code, 200)
        csrf = re.search(rb'name="csrf_token" value="([^"]+)"', page.data).group(1).decode()
        updated = self.client.post(f"/admin/predictions/{record_id}/edit", data={
            "csrf_token": csrf,
            "lokasi": "Panel Admin",
            "tanggal_input": "2026-01-02",
            "umur_hst": "21",
            "suhu": "25",
            "kelembapan": "70",
            "tds": "650",
            "ph": "6",
        })
        self.assertEqual(updated.status_code, 302)
        self.assertEqual(self.client.get("/admin/predictions").status_code, 200)
        self.assertEqual(self.client.get(f"/api/predictions/{record_id}", headers=self.auth()).get_json()["data"]["lokasi"], "Panel Admin")

        page = self.client.get("/admin/predictions")
        csrf = re.search(rb'name="csrf_token" value="([^"]+)"', page.data).group(1).decode()
        deleted = self.client.post(f"/admin/predictions/{record_id}/delete", data={"csrf_token": csrf})
        self.assertEqual(deleted.status_code, 302)
        self.assertEqual(self.client.get(f"/api/predictions/{record_id}", headers=self.auth()).status_code, 404)

    def test_admin_can_edit_and_delete_sensor_reading(self):
        created = self.client.post("/api/sensor", headers=self.auth(), json={
            "umur_hst": 10, "suhu": 23, "kelembapan": 75, "tds": 700, "ph": 6,
        }).get_json()
        record_id = created["data"]["id"]
        self._login_admin()
        page = self.client.get(f"/admin/sensors/{record_id}/edit")
        self.assertEqual(page.status_code, 200)
        csrf = re.search(rb'name="csrf_token" value="([^"]+)"', page.data).group(1).decode()
        updated = self.client.post(f"/admin/sensors/{record_id}/edit", data={
            "csrf_token": csrf,
            "lokasi": "Panel Admin",
            "umur_hst": "11",
            "suhu": "24",
            "kelembapan": "76",
            "tds": "710",
            "ph": "6.2",
            "source": "simulasi",
        })
        self.assertEqual(updated.status_code, 302)
        sensor = self.client.get(f"/api/sensor/{record_id}", headers=self.auth()).get_json()["data"]
        self.assertEqual(sensor["lokasi"], "Panel Admin")
        self.assertEqual(sensor["source"], "simulasi")

        page = self.client.get("/admin/sensors")
        csrf = re.search(rb'name="csrf_token" value="([^"]+)"', page.data).group(1).decode()
        deleted = self.client.post(f"/admin/sensors/{record_id}/delete", data={"csrf_token": csrf})
        self.assertEqual(deleted.status_code, 302)
        self.assertEqual(self.client.get(f"/api/sensor/{record_id}", headers=self.auth()).status_code, 404)

    def test_admin_panel_is_disabled_without_explicit_configuration(self):
        self.app.config["ADMIN_SESSION_SECRET_CONFIGURED"] = False
        page = self.client.get("/admin/")
        csrf = re.search(rb'name="csrf_token" value="([^"]+)"', page.data).group(1).decode()
        response = self.client.post("/admin/", data={"csrf_token": csrf})
        self.assertEqual(response.status_code, 503)
        self.assertIn(b"Akun admin belum dikonfigurasi", response.data)


if __name__ == "__main__":
    unittest.main()
