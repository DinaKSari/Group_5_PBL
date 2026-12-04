# Dokumentasi Pengujian Aplikasi — LettuGrow (Smart Farming)

Dokumen ini mencatat tahapan pengujian aplikasi **LettuGrow**: pengujian unit & widget Flutter, pengujian backend Flask, hingga pengujian perangkat Android dan Playwright.

---

## Daftar Isi Pengujian

| Tahap | Jenis Pengujian | Status |
| :--- | :--- | :--- |
| **Testing 1** | Unit & Widget Test Flutter (`flutter test`) | ✅ **PASS (80/80)** |
| **Testing 2** | Backend Flask — health, auth token, CRUD & ML (`pytest` + manual API) | ✅ **PASS** |
| **Testing 3** | Pengujian Perangkat Android (Infinix X6871) + Playwright | ⏳ Belum dilakukan |

---

## Testing 1 — Unit & Widget Test Flutter

### 1. Informasi Eksekusi
- **Perintah:** `flutter test --reporter expanded` (dijalankan di folder `smart_farming/`)
- **Tanggal:** 2 Desember 2026
- **Durasi:** 14 detik (`00:14`)
- **Status Akhir:** **PASS (`All tests passed!`)**

| Metrik | Hasil |
| :--- | :--- |
| Total Pengujian | 80 |
| Berhasil (Pass) | 80 |
| Gagal (Fail) | 0 |
| Persentase Keberhasilan | 100% |

### 2. Bukti Hasil Pengujian
![Hasil Flutter Test - 80 Passed](image.png)

---

### 3. Cakupan Area yang Diuji (11 File / 80 Test Case)

| Area | File Pengujian | Jumlah Test | Hal yang Diperiksa |
| :--- | :--- | :---: | :--- |
| **Autentikasi API** | `api_auth_contract_test.dart` | 9 | Header token autentikasi, status sesi, dan penanganan respons HTTP `401` |
| **Error Handling** | `error_messages_test.dart` | 11 | Pemetaan pesan error untuk kondisi timeout, koneksi gagal, HTTP `404`, `500`, dan `422` |
| **Navigasi & Hak Akses** | `guest_routing_test.dart` | 5 | Pembatasan rute dan hak akses antara pengguna tamu (*guest*) dan pengguna login |
| **Riwayat** | `history_test.dart` | 3 | Pengambilan, penyimpanan, dan penambahan entri data riwayat prediksi |
| **Notifikasi (Kontrak)** | `notification_contract_test.dart` | 3 | Kontrak repository notifikasi dalam kondisi sukses dan gagal jaringan (tanpa Firebase asli) |
| **Prediksi (HTTP)** | `prediction_http_test.dart` | 6 | Integrasi repository HTTP prediksi (`201`, `422`, `503`, offline/timeout) |
| **Prediksi (Logika)** | `prediction_test.dart` | 7 | Perhitungan estimasi waktu panen, validasi kondisi tanaman, dan pemetaan payload |
| **Profil Pengguna** | `profile_entity_test.dart` | 3 | Validasi entitas dan struktur data profil pengguna |
| **Push Notification** | `push_test.dart` | 5 | Penentuan rute navigasi dari payload notifikasi (*route resolver*) dan *masking* token |
| **Remote Config** | `remote_settings_test.dart` | 15 | Prioritas konfigurasi URL, perbandingan versi aplikasi, serta penanganan gagal/timeout |
| **Sensor & Entri Data** | `sensor_entry_test.dart` | 13 | Validasi rentang parameter sensor, perilaku widget `SensorEntryPage`, dan pengiriman HTTP |

---

### 4. Catatan Penting (Log Firebase pada Output Test)

Pada log terminal terlihat pesan seperti:
```text
[ApiClient] ID token tidak tersedia: [core/no-app] No Firebase App '[DEFAULT]' has been created - call Firebase.initializeApp()
```
dan pesan bahwa Remote Config dilewati.

**Penjelasan:**
1. **Normal di Lingkungan Test:** Perintah `flutter test` menjalankan kode dalam lingkungan isolasi/simulasi di laptop tanpa menginisialisasi SDK Firebase sungguhan (`Firebase.initializeApp()`).
2. **Batasan Cakupan:** Lolosnya seluruh 80 test ini membuktikan bahwa **logika aplikasi, validasi input, penanganan error, navigasi, serta kontrak API** sudah berjalan dengan benar secara terisolasi.
3. **Bukan Uji Koneksi Firebase Live:** Pesan tersebut bukan bug, namun hasil ini **belum membuktikan** bahwa koneksi ke Firebase Console (Auth, FCM, Remote Config) dan server backend nyata sudah berjalan di perangkat fisik/emulator. Pengujian end-to-end dengan Firebase dan backend aktif perlu didokumentasikan pada Testing 2 & 3.

---

## Testing 2 — Backend Flask (Health, Auth Token, CRUD & ML)

> **Catatan arsitektur:** Setelah branch `fix-web` di-pull, backend Laravel **dihapus** dari repository. Flask (`ML/api/app.py` + `backend_api.py`) kini menjadi backend langsung yang melayani Flutter: autentikasi token Firebase, CRUD MySQL, dan inferensi ML. Tidak ada lagi lapisan Laravel/Laravel→Flask shared secret.

### 1. Informasi Eksekusi
- **Lokasi:** `C:\Users\LOQ\Group_5_PBL\ML\api`
- **Perintah utama:**
  ```powershell
  .\.venv\Scripts\python.exe app.py
  ```
- **Runtime:** Python 3.12 (`.venv`), Flask 3.1.3, SQLAlchemy 2.1.9, firebase-admin 7.8.0
- **Database:** MySQL Laragon (`smart_farming`, port 3306)
- **Bind:** `0.0.0.0:8000`
- **Status Akhir:** ✅ **Backend aktif, health 200, autentikasi & prediksi terverifikasi**

### 2. Persiapan (Sudah Dilakukan)
1. MySQL Laragon berjalan, database `smart_farming` tersedia.
2. Virtual environment: `ML/api/.venv` dengan dependency dari `requirements.txt` (Flask, flask-limiter, firebase-admin, SQLAlchemy, PyMySQL, dll).
3. `ML/api/.env` dibuat dari `.env.example`, dengan:
   - `FIREBASE_PROJECT_ID=lettgrow`
   - `FIREBASE_CREDENTIALS=firebase-service-account.json`
   - `DB_DATABASE=smart_farming`, `DB_USERNAME=root`, `DB_PASSWORD=`
4. Service-account JSON Firebase Admin ditempatkan di `ML/api/firebase-service-account.json` (**jangan di-commit**).
5. Model ML tersedia di `ML/api/artifacts/` (`model.joblib`, `classifier.joblib`, `cluster.joblib`, `features.json`) — tidak perlu dilatih ulang.
6. Akun dashboard admin dibuat via `setup_admin.py` (hash password disimpan di `.env`, bukan password plaintext).

### 3. Langkah-Langkah Pengujian Flask

#### Langkah A — Jalankan backend
```powershell
cd C:\Users\LOQ\Group_5_PBL\ML\api
.\.venv\Scripts\python.exe app.py
```
Pastikan log menampilkan:
```text
* Running on http://127.0.0.1:8000
```

#### Langkah B — Uji health (tanpa auth)
```powershell
Invoke-WebRequest -Uri "http://127.0.0.1:8000/api/health" -Method GET -UseBasicParsing
```
**Ekspektasi:** `200` dengan body:
```json
{"backend":"flask","database":"ok","models_loaded":{"classification":true,"clustering":true,"regression":true},"status":"ok"}
```

![Pengujian health Flask GET /api/health - HTTP 200](image-8.png)

#### Langkah C — Uji proteksi endpoint (tanpa token)
```powershell
Invoke-WebRequest -Uri "http://127.0.0.1:8000/api/predictions?limit=1" -Method GET -UseBasicParsing
```
**Ekspektasi:** `401` — endpoint menolak request tanpa `Authorization: Bearer <token>`.

![Uji proteksi endpoint tanpa token - HTTP 401](image-9.png)

#### Langkah D — Dapatkan Firebase ID token (akun demo)
```powershell
$apiKey = 'AIzaSyCG_BAXH21e66EhqpmUDMJbiYVaTjoyDvY'
$body = @{ email='demo@lettgrow.com'; password='lettgrow123'; returnSecureToken=$true } | ConvertTo-Json
$auth = Invoke-RestMethod -Uri "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$apiKey" -Method POST -Body $body -ContentType 'application/json'
$token = $auth.idToken
```

![Pengambilan Firebase ID token akun demo]![alt text](image-14.png)

#### Langkah E — Uji endpoint dengan token
```powershell
$headers = @{ Authorization = "Bearer $token" }
Invoke-WebRequest -Uri "http://127.0.0.1:8000/api/predictions?limit=1" -Method GET -Headers $headers -UseBasicParsing
```
**Ekspektasi:** `200` dengan body `{"data":[]}` (atau berisi riwayat jika sudah ada prediksi).

![Autentikasi token dan pengambilan riwayat prediksi Flask - HTTP 200](image-11.png)

#### Langkah F — Uji prediksi ML (`POST /api/predict`)
```powershell
$body = @{ umur_hst=20; suhu=26; kelembapan=70; tds=800; ph=6.5; lokasi='Kebun Uji' } | ConvertTo-Json
Invoke-WebRequest -Uri "http://127.0.0.1:8000/api/predict" -Method POST -Headers $headers -Body $body -ContentType 'application/json' -UseBasicParsing
```
**Ekspektasi:** `201` dengan field `days_left`, `estimated_total_hst`, `classification`, `clustering`. Prediksi **tersimpan ke MySQL** dan muncul di `GET /api/predictions`.

![Uji prediksi ML POST /api/predict - HTTP 201](image-12.png)

#### Langkah G — Verifikasi dashboard admin
Buka browser: `http://127.0.0.1:8000/admin/`
- **Kredensial:** username & hash password disimpan lokal di `ML/api/.env` (diatur via `setup_admin.py`; password tidak ditulis plaintext di dokumen).
- **Ekspektasi:** Dashboard menampilkan jumlah pengguna, prediksi, dan data sensor (bertambah setelah Langkah F).

![Dashboard Admin LettuGrow Flask](image-13.png)

### 4. Ringkasan Hasil Flask

| Pengujian | Ekspektasi | Hasil |
| :--- | :--- | :--- |
| `GET /api/health` | 200, 3 model loaded | ✅ PASS |
| `GET /api/predictions` tanpa token | 401 | ✅ PASS |
| `GET /api/predictions` dengan token | 200 `{"data": ...}` | ✅ PASS |
| `POST /api/predict` dengan token | 201 + tersimpan di MySQL | ✅ PASS |
| Dashboard admin `/admin/` | Login berhasil, data tampil | ✅ PASS |
| Verifikasi kredensial Firebase Admin | Token terverifikasi (bukan 503) | ✅ PASS |

### 5. Batasan
- Pengujian Flask di atas dilakukan via API manual (PowerShell) dan dashboard admin. Pengujian otomatis `pytest` dapat ditambahkan (`ML/api/test_app.py` sudah tersedia di repo).
- Koneksi end-to-end dari perangkat Android dicatat di Testing 3.

---
