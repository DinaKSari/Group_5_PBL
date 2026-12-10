# Dokumentasi Pengujian Aplikasi — LettuGrow (Smart Farming)

Dokumen ini mencatat tahapan pengujian aplikasi **LettuGrow**: pengujian unit & widget Flutter, pengujian backend Flask, hingga pengujian perangkat Android dan Playwright.

---

## Daftar Isi Pengujian

| Tahap | Jenis Pengujian | Status |
| :--- | :--- | :--- |
| **Testing 1** | Unit & Widget Test Flutter (`flutter test`) | **PASS (80/80)** |
| **Testing 2** | Backend Flask — Health, Autentikasi, CRUD & ML (`pytest` + Manual API) | **PASS** |
| **Testing 3** | Pengujian Aplikasi Android Menggunakan Appium dan ADB (Infinix X6871) | **9 PASS, 1 FAILED teknis** |
| **Testing 4** | Pengujian Web / Dashboard Admin Menggunakan Playwright | **Belum Dilakukan** |

**Keterangan Status Pengujian:**
- **Testing 1** dan **Testing 2** telah selesai berdasarkan hasil yang tercatat dalam dokumentasi.
- **Testing 3** telah menyelesaikan pengujian utama Android, tetapi masih memiliki satu kegagalan teknis pada `TC-NAV-001` yang perlu dievaluasi.
- **Testing 4** belum dilaksanakan.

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

![Pengambilan Firebase ID token akun demo](image-10.png)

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

## Testing 3 — Pengujian Aplikasi Android Menggunakan Appium

### 1. Informasi Pengujian

| Atribut | Keterangan |
| :--- | :--- |
| **Nama Aplikasi** | Smart Farming (LettuGrow) |
| **Platform** | Android |
| **Perangkat** | Infinix X6871 |
| **Package** | `com.lettgrow.app` |
| **Tools** | Appium 4.0.2, WebdriverIO, UiAutomator2 *(serta ADB untuk pemeriksaan manual terpisah)* |
| **Tujuan Pengujian** | Memverifikasi koneksi Appium ke perangkat Android serta menguji tampilan Dashboard, Form Prediksi, dan navigasi antar-halaman secara otomatis. |

---

### 2. Ringkasan Hasil Pengujian

| ID Test Case | Nama Pengujian | Metode | Status | Keterangan Singkat |
| :--- | :--- | :--- | :---: | :--- |
| `TC-CONN-001` | Koneksi Appium dan pembacaan Dashboard | Otomatis (`connection.spec.js`) | **PASS** | Perangkat terhubung, package `com.lettgrow.app` dan Dashboard terbaca (5,2 detik). |
| `TC-DASH-001` | Memastikan komponen utama Dashboard ditampilkan | Otomatis (`dashboard.spec.js`) | **PASS** | Komponen utama Dashboard ditemukan seluruhnya (3,4 detik). |
| `TC-NAV-001` | Navigasi otomatis Dashboard ke Prediksi | Otomatis (`navigation.spec.js`) | **FAILED** | Timeout saat memeriksa `displayed` dan `screenshot`; sesi WebDriver terputus. |
| `TC-PRED-001` | Memastikan Form Prediksi ditampilkan | Otomatis (`prediction-form.spec.js`) | **PASS** | Seluruh elemen utama Form Prediksi Panen ditemukan (3,3 detik). |
| `TC-PRED-002` | Pengujian Input Form Prediksi | Otomatis (`prediction-input.spec.js`) | **PASS** | Lokasi `Kebun Percobaan 1` terisi dan 2 slider parameter terdeteksi (4,2 detik). |
| `TC-PRED-003` | Pengujian Proses Prediksi Panen | E2E Aplikasi & Dashboard Admin | **PASS** | Estimasi panen 25 hari lagi dan aktivitas `prediction.created` tercatat di dashboard admin. |
| `TC-HIST-001` | Pengujian Riwayat Prediksi | Verifikasi UI Android (Infinix X6871) | **PASS** | Data `Kebun Percobaan 1` tampil di Riwayat (Input: 6 Des 2026, Panen: Kamis, 31 Des 2026, 25 hari lagi). |
| `TC-PROF-001` | Pengujian Halaman Profil | Perintah ADB & Verifikasi HP | **PASS** | Halaman Profil menampilkan nama, email, informasi akun, dan pengaturan profil. |
| `TC-PROF-002` | Pengujian Edit Profil | Perintah ADB & Verifikasi HP | **PASS** *(Catatan)* | Sempat ada kendala singkat saat menyimpan, namun nama `Demo User Testing` tampil setelah refresh. |
| `TC-LOG-001` | Pengujian Logout | Perintah ADB & Verifikasi HP | **PASS** | Dialog konfirmasi `Keluar Akun?` tampil; memilih `Ya, Keluar` mengarahkan kembali ke login. |

> **Catatan:** `inspect-ui.spec.js` merupakan pemeriksaan tambahan terhadap elemen navigasi bawah dan halaman Prediksi (inspeksi XML hierarchy), bukan test case fungsional tersendiri.

---

### 3. Detail Hasil Pengujian

#### `TC-CONN-001` — Koneksi Appium dan Pembacaan Dashboard
- **Tujuan:** Memastikan Appium dapat terhubung dengan perangkat Android, membuka aplikasi `com.lettgrow.app`, dan membaca halaman Dashboard.
- **Skenario / Langkah Pengujian (`connection.spec.js`):**
  1. Mengaktifkan aplikasi `com.lettgrow.app` ke *foreground*.
  2. Menunggu 3 detik hingga aplikasi siap.
  3. Memeriksa nama package aktif melalui `getCurrentPackage()`.
  4. Mengambil struktur UI (`getPageSource()`) dan memeriksa teks Dashboard (`PARAMETER KRITIS`, `Mulai Prediksi Baru`, atau `Catat Parameter Kebun`).
- **Hasil yang Diharapkan:** Package terdeteksi sebagai `com.lettgrow.app` dan elemen Dashboard berhasil dibaca.
- **Hasil Aktual:**
  - Appium berhasil terhubung dengan perangkat.
  - Package `com.lettgrow.app` berhasil dideteksi.
  - Dashboard berhasil dibaca oleh Appium (1 passing, durasi 5,2 detik).
- **Status:** **PASS**
- **Bukti Screenshot:** Hasil eksekusi `connection.spec.js` pada terminal.

![TC-CONN-001 Koneksi Appium dan pembacaan Dashboard](image-20.png)

---

#### `TC-DASH-001` — Memastikan Komponen Utama Dashboard Ditampilkan
- **Tujuan:** Memastikan seluruh komponen utama pada halaman Dashboard ditampilkan dengan benar.
- **Skenario / Langkah Pengujian (`dashboard.spec.js`):**
  1. Mengaktifkan aplikasi `com.lettgrow.app` ke *foreground* dan menunggu 2 detik.
  2. Mengambil struktur UI halaman menggunakan `getPageSource()`.
  3. Memeriksa keberadaan teks `PARAMETER KRITIS`, `Mulai Prediksi Baru`, dan `Catat Parameter Kebun`.
- **Hasil yang Diharapkan:** Ketiga komponen utama Dashboard ditemukan pada tampilan aplikasi.
- **Hasil Aktual:**
  - Appium berhasil menemukan `PARAMETER KRITIS`.
  - Appium berhasil menemukan `Mulai Prediksi Baru`.
  - Appium berhasil menemukan `Catat Parameter Kebun`.
  - Hasil terminal: 1 passing, durasi test 3,4 detik.
- **Status:** **PASS**
- **Bukti Screenshot:** Hasil eksekusi `dashboard.spec.js` pada terminal.

![TC-DASH-001 Komponen utama Dashboard berhasil ditampilkan](image-23.png)

---

#### `TC-NAV-001` — Navigasi Otomatis Dashboard ke Prediksi
- **Tujuan:** Menguji apakah pengguna dapat berpindah dari halaman Dashboard ke tab/halaman Prediksi secara otomatis.
- **Skenario / Langkah Pengujian (`navigation.spec.js`):**
  1. Mengaktifkan aplikasi `com.lettgrow.app`.
  2. Menemukan dan menekan tab `Beranda\nTab 1 of 4`.
  3. Menemukan dan menekan tab `Prediksi\nTab 2 of 4`.
  4. Memverifikasi tampilan `Form Prediksi Panen`.
- **Hasil yang Diharapkan:** Navigasi otomatis menekan tab Prediksi dan menampilkan halaman Form Prediksi Panen.
- **Hasil Aktual:**
  - Appium berhasil membuat WebDriver session.
  - Terjadi `Request timed out` ketika menjalankan pemeriksaan elemen `displayed`.
  - Perintah `screenshot` juga mengalami *timeout*.
  - Session WebDriver akhirnya terputus (`Timeout of 45000ms exceeded`).
  - Pemeriksaan ADB secara terpisah berhasil menunjukkan halaman Prediksi dengan tab Prediksi berstatus `selected="true"`.
- **Status:** **FAILED**
- **Bukti Screenshot:** Hasil eksekusi `navigation.spec.js` dan inspeksi halaman Prediksi melalui `inspect-ui.spec.js`.

![TC-NAV-001 Error timeout pada navigasi otomatis Appium](image-24.png)

![Pemeriksaan tambahan UI Form Prediksi melalui inspect-ui.spec.js](image-26.png)

---

#### `TC-PRED-001` — Memastikan Form Prediksi Ditampilkan
- **Tujuan:** Memastikan halaman Form Prediksi beserta elemen-elemen utamanya tampil dengan benar.
- **Skenario / Langkah Pengujian (`prediction-form.spec.js`):**
  1. Mengaktifkan aplikasi `com.lettgrow.app` dan menunggu 2 detik.
  2. Mengambil struktur UI halaman menggunakan `getPageSource()`.
  3. Memeriksa keberadaan teks `Form Prediksi Panen`, `Info Penanaman`, `Tanggal Input Prediksi`, dan `Prediksi Waktu Panen`.
- **Hasil yang Diharapkan:** Keempat teks/komponen utama Form Prediksi ditemukan pada UI aplikasi.
- **Hasil Aktual:**
  - Appium berhasil menemukan `Form Prediksi Panen`.
  - Appium berhasil menemukan `Info Penanaman`.
  - Appium berhasil menemukan `Tanggal Input Prediksi`.
  - Appium berhasil menemukan `Prediksi Waktu Panen`.
  - Hasil terminal: 1 passing, durasi test 3,3 detik.
- **Status:** **PASS**
- **Bukti Screenshot:** Hasil eksekusi `prediction-form.spec.js` pada terminal.

![TC-PRED-001 Form Prediksi berhasil ditampilkan](image-27.png)

---

#### `TC-PRED-002` — Pengujian Input Form Prediksi
- **Tujuan:** Memastikan kolom input Lokasi Tanam dapat diisi dan komponen slider parameter prediksi terdeteksi pada Form Prediksi.
- **Skenario / Langkah Pengujian (`prediction-input.spec.js`):**
  1. Mengaktifkan aplikasi `com.lettgrow.app` ke *foreground* dan menunggu 1,5 detik.
  2. Memastikan halaman `Form Prediksi Panen` terbuka.
  3. Memeriksa kolom input Lokasi Tanam (`android.widget.EditText`) dan mengisi nilai `Kebun Percobaan 1`.
  4. Memeriksa keberadaan komponen slider parameter prediksi (`android.widget.SeekBar`).
  5. Memastikan tombol `Prediksi Waktu Panen` ditampilkan.
- **Hasil yang Diharapkan:** Kolom Lokasi Tanam dapat menerima input `Kebun Percobaan 1`, minimal dua slider parameter terdeteksi, dan tombol prediksi tampil.
- **Hasil Aktual:**
  - Kolom Lokasi Tanam berhasil diisi dengan nilai `Kebun Percobaan 1`.
  - Dua slider parameter prediksi berhasil terdeteksi (`Jumlah slider ditemukan: 2`).
  - Tombol `Prediksi Waktu Panen` tampil di layar.
  - Hasil terminal: 1 passing, durasi test 4,2 detik.
- **Status:** **PASS**
- **Bukti Screenshot:** Hasil eksekusi `prediction-input.spec.js` pada terminal.

![TC-PRED-002 Pengujian input Lokasi Tanam dan deteksi 2 slider](image-28.png)

---

#### `TC-PRED-003` — Pengujian Proses Prediksi Panen
- **Tujuan:** Memastikan pengiriman data prediksi dari aplikasi memproses estimasi waktu panen di backend dan mencatat log aktivitas pada dashboard admin.
- **Skenario / Langkah Pengujian:**
  1. Mengisi parameter tanaman dan lokasi `Kebun Percobaan 1` pada Form Prediksi.
  2. Mengirimkan data prediksi melalui tombol `Prediksi Waktu Panen`.
  3. Memeriksa hasil estimasi panen dan mengecek tabel **Aktivitas terbaru** pada dashboard admin Flask.
- **Hasil yang Diharapkan:** Data prediksi diproses dan menghasilkan estimasi hari menuju panen, serta tercatat sebagai aktivitas `prediction.created` pada dashboard admin.
- **Hasil Aktual:**
  - Pengiriman data prediksi untuk lokasi `Kebun Percobaan 1` berhasil diproses.
  - Hasil estimasi panen yang dihasilkan adalah **25 hari lagi**.
  - Pada dashboard admin tercatat aktivitas `prediction.created` dengan deskripsi: `Prediksi panen untuk Kebun Percobaan 1: 25 hari lagi.` (Total prediksi dan data sensor tercatat berjumlah `6`).
- **Status:** **PASS**
- **Bukti Screenshot:** Tampilan dashboard admin yang mencatat aktivitas `prediction.created` untuk `Kebun Percobaan 1`.

![TC-PRED-003 Bukti aktivitas prediction.created pada dashboard admin](image-29.png)

---

#### `TC-HIST-001` — Pengujian Riwayat Prediksi
- **Tujuan:** Memastikan hasil prediksi yang baru dikirim tersimpan dan ditampilkan dengan benar pada halaman Riwayat Prediksi di aplikasi Android.
- **Skenario / Langkah Pengujian:**
  1. Membuka tab **Riwayat** pada navigasi bawah aplikasi di perangkat Android (Infinix X6871).
  2. Memeriksa daftar riwayat untuk memastikan entri `Kebun Percobaan 1` muncul beserta tanggal input, estimasi panen, dan sisa harinya.
- **Hasil yang Diharapkan:** Entri riwayat prediksi `Kebun Percobaan 1` tampil pada halaman Riwayat dengan data yang sesuai hasil pengiriman sebelumnya.
- **Hasil Aktual:**

| Data Riwayat Prediksi | Nilai yang Ditampilkan |
| :--- | :--- |
| **Lokasi** | `Kebun Percobaan 1` |
| **Tanggal Input** | 6 Desember 2026 (`Input: 6 Des 2026`) |
| **Estimasi Panen** | Kamis, 31 Desember 2026 (`Panen: Kamis, 31 Des 2026`) |
| **Sisa Waktu** | 25 hari lagi (`25 HARI LAGI`) |

- **Status:** **PASS**
- **Bukti Screenshot:** Tampilan halaman **Riwayat Prediksi** pada aplikasi Android (screenshot WhatsApp: `WhatsApp Image 2026-12-06 at 23.04.27.jpeg`).

![TC-HIST-001 Tampilan halaman Riwayat Prediksi untuk Kebun Percobaan 1](WhatsApp%20Image%202026-12-06%20at%2023.04.27.jpeg)

---

#### `TC-PROF-001` — Pengujian Halaman Profil

1. **Judul dan ID Pengujian:** `TC-PROF-001` — Pengujian Halaman Profil
2. **Tujuan Pengujian:** Memastikan halaman Profil dapat dibuka dan informasi pengguna ditampilkan dengan benar.
3. **Skenario Pengujian:**
   1. Membuka tab **Profil** pada aplikasi Android melalui perangkat Infinix X6871.
   2. Memeriksa komponen informasi pengguna pada halaman Profil menggunakan dump UI (`uiautomator dump`) dan verifikasi visual di perangkat.
4. **Kode Pengujian:**  
   *Kode Pengujian merupakan contoh script atau perintah yang digunakan untuk menjalankan atau memeriksa kondisi pengujian. Kode ini membantu menunjukkan bagaimana pengujian dilakukan.*

   ![TC-PROF-001 Contoh perintah ADB pemeriksaan halaman Profil](image-30.png)

5. **Hasil Pengujian pada HP:**  
   *Hasil Pengujian pada HP merupakan bukti visual aktual dari aplikasi yang dijalankan pada perangkat Android. Screenshot ini digunakan untuk menunjukkan kondisi aplikasi setelah skenario pengujian dilakukan.*

   ![TC-PROF-001 Tampilan aktual halaman Profil pada perangkat Android](image-34.png)

6. **Hasil Aktual dan Analisis Singkat:**  
   Halaman **Profil Pengguna** berhasil dibuka dan ditampilkan pada perangkat, mencakup nama pengguna (`Demo User`), alamat email (`demo@lettgrow.com`), status akun (`Petani Hidroponik Aktif`), serta menu pengaturan dan ubah profil. Hasil ini menunjukkan bahwa tampilan dan data profil pengguna dapat diakses sesuai harapan.
7. **Status Pengujian:** **PASS**

---

#### `TC-PROF-002` — Pengujian Edit Profil

1. **Judul dan ID Pengujian:** `TC-PROF-002` — Pengujian Edit Profil
2. **Tujuan Pengujian:** Memastikan pengguna dapat mengubah nama profil pada aplikasi.
3. **Skenario Pengujian:**
   1. Membuka menu **Edit Profil** / modal **Ubah Profil** pada halaman Profil.
   2. Mengubah isi kolom nama pengguna menjadi `Demo User Testing`.
   3. Menyimpan perubahan, kemudian memuat ulang (*refresh*) halaman Profil untuk memverifikasi apakah nama baru tersimpan dan tampil.
4. **Kode Pengujian & Bukti Perintah Perubahan:**  
   *Kode Pengujian merupakan contoh script atau perintah yang digunakan untuk menjalankan atau memeriksa kondisi pengujian. Kode ini membantu menunjukkan bagaimana pengujian dilakukan.*

   ![TC-PROF-002 Contoh perintah membuka dan memeriksa form Edit Profil](image-31.png)

   ![TC-PROF-002 Contoh perintah pengubahan nama menjadi Demo User Testing dan verifikasi input](image-32.png)

5. **Hasil Pengujian pada HP:**  
   *Hasil Pengujian pada HP merupakan bukti visual aktual dari aplikasi yang dijalankan pada perangkat Android. Screenshot ini digunakan untuk menunjukkan kondisi aplikasi setelah skenario pengujian dilakukan.*

   ![TC-PROF-002 Tampilan form Ubah Profil dengan nama Demo User Testing di HP](image-35.png)

   ![TC-PROF-002 Tampilan halaman Profil setelah refresh menunjukkan nama Demo User Testing](image-36.png)

6. **Hasil Aktual dan Analisis Singkat:**  
   Kolom nama pada form **Ubah Profil** berhasil diisi dengan `Demo User Testing`. Ketika menyimpan perubahan, **sempat terjadi kendala/error singkat** pada proses penyimpanan atau pembaruan tampilan langsung. Namun, setelah halaman Profil dimuat ulang (*refresh*), nama pengguna berhasil tersimpan dan ditampilkan sebagai `Demo User Testing` beserta menu **Akun & Keamanan** dan **Tampilan & Preferensi**. Perubahan nama akhirnya berhasil disimpan di sistem, meskipun mekanisme *refresh* UI setelah simpan masih perlu diperhatikan.
7. **Status Pengujian:** **PASS** *(dengan catatan terdapat kendala sementara saat proses penyimpanan/tampilan yang berhasil teratasi setelah refresh)*

---

#### `TC-LOG-001` — Pengujian Logout

1. **Judul dan ID Pengujian:** `TC-LOG-001` — Pengujian Logout
2. **Tujuan Pengujian:** Memastikan pengguna dapat keluar dari akun (*logout*) dengan aman dan diarahkan kembali ke halaman login.
3. **Skenario Pengujian:**
   1. Membuka halaman **Profil** pada perangkat Android.
   2. Memilih tombol **Keluar dari Akun (Sign Out)**.
   3. Memeriksa tampilan dialog konfirmasi keluar akun.
   4. Memilih tombol **Ya, Keluar** dan memverifikasi halaman tujuan setelah keluar.
4. **Kode Pengujian:**  
   *Kode Pengujian merupakan contoh script atau perintah yang digunakan untuk menjalankan atau memeriksa kondisi pengujian. Kode ini membantu menunjukkan bagaimana pengujian dilakukan.*

   ![TC-LOG-001 Contoh perintah ADB pemeriksaan halaman Profil dan tombol logout](image-33.png)

5. **Hasil Pengujian pada HP:**  
   *Hasil Pengujian pada HP merupakan bukti visual aktual dari aplikasi yang dijalankan pada perangkat Android. Screenshot ini digunakan untuk menunjukkan kondisi aplikasi setelah skenario pengujian dilakukan.*

   ![TC-LOG-001 Dialog konfirmasi Keluar Akun pada perangkat Android](image-37.png)

   ![TC-LOG-001 Halaman Login tampil setelah memilih Ya, Keluar](image-38.png)

6. **Hasil Aktual dan Analisis Singkat:**  
   Dialog konfirmasi **Keluar Akun?** berhasil ditampilkan dengan pilihan **Batal** dan **Ya, Keluar**. Setelah pengguna memilih **Ya, Keluar**, sesi akun berakhir dan aplikasi berhasil kembali ke halaman login (`Selamat Datang, Petani!`) yang menampilkan form **Email Petani**, **Kata Sandi**, serta tombol **Masuk ke Kebun**.
7. **Status Pengujian:** **PASS**

---

### 4. Analisis Kendala Pengujian

Pada `TC-NAV-001`, kegagalan terjadi saat skrip otomatis melakukan pemeriksaan visibilitas elemen (`displayed`) dan pengambilan tangkapan layar (`screenshot`). Terdapat indikasi gangguan komunikasi atau respons pada interaksi antara **WebdriverIO (WDIO)**, **Appium**, dan **UiAutomator2** ketika mengakses elemen interaktif di perangkat Android. Penyebab spesifik dari *timeout* tersebut belum teridentifikasi dari log yang tersedia.

Perbedaan kondisi antara lapisan otomasi dan fungsi aplikasi perlu dibedakan secara tegas:

| Aspek | Kondisi Aktual | Kesimpulan |
| :--- | :--- | :--- |
| **Otomasi Appium (`TC-NAV-001`)** | Mengalami `Request timed out` pada perintah `displayed` dan `screenshot` hingga session terputus. | **FAILED** (kendala teknis otomasi). |
| **Pemeriksaan Manual via ADB** | Halaman Prediksi berhasil dibuka dan inspeksi UI menampilkan tab Prediksi dalam status `selected="true"`. | **Berhasil** diakses secara manual. |
| **Fungsional Navigasi Aplikasi** | Tidak ditemukan error aplikasi saat halaman Prediksi dibuka maupun diperiksa lewat ADB/UI hierarchy. | **Belum terbukti rusak**; kegagalan Appium bukan bukti kerusakan fitur aplikasi. |

---

### 5. Kesimpulan Sementara

1. Pengujian koneksi Appium ke perangkat Android (`TC-CONN-001`) **berhasil** (`PASS`).
2. Pengujian tampilan komponen utama Dashboard (`TC-DASH-001`) **berhasil** (`PASS`).
3. Pengujian tampilan Form Prediksi (`TC-PRED-001`) dan pemeriksaan input Form Prediksi (`TC-PRED-002`) **berhasil** (`PASS`).
4. Pengujian proses pengiriman prediksi panen (`TC-PRED-003`) **berhasil** (`PASS`), ditunjukkan oleh estimasi 25 hari lagi dan log `prediction.created` pada dashboard admin.
5. Pengujian tampilan data pada halaman Riwayat Prediksi (`TC-HIST-001`) **berhasil** (`PASS`) dengan rincian lokasi `Kebun Percobaan 1`, input 6 Desember 2026, dan estimasi panen Kamis, 31 Desember 2026.
6. Pengujian halaman Profil (`TC-PROF-001`) **berhasil** (`PASS`), menampilkan nama pengguna, email, dan informasi akun.
7. Pengujian Edit Profil (`TC-PROF-002`) **berhasil** (`PASS`) setelah refresh, dengan catatan sempat terjadi kendala sementara saat menyimpan perubahan sebelum nama `Demo User Testing` tampil.
8. Pengujian Logout (`TC-LOG-001`) **berhasil** (`PASS`), menampilkan dialog konfirmasi dan mengembalikan aplikasi ke halaman login.
9. Pengujian navigasi otomatis dari Dashboard ke halaman Prediksi (`TC-NAV-001`) **masih mengalami kendala teknis** *timeout* pada lapisan Appium/WDIO/UiAutomator2 (`FAILED`), namun fitur navigasi aplikasi belum terbukti bermasalah karena pemeriksaan manual tetap menunjukkan halaman dapat diakses.

---

### 6. Rencana Pengujian Selanjutnya

| ID Test Case | Nama Pengujian | Status | Keterangan |
| :--- | :--- | :---: | :--- |
| `TC-NAV-001` *(Ulang)* | Investigasi dan uji ulang navigasi otomatis | **BELUM DIUJI** | Menyelidiki penyebab *timeout* `displayed`/`screenshot` pada WDIO–Appium–UiAutomator2. |
| Pengujian Lanjutan Android | Pengujian validasi error login, ubah sandi, dan skenario negatif | **BELUM DIUJI** | Melengkapi cakupan pengujian perangkat Android di luar alur utama. |
| `Testing 4` (Playwright) | Pengujian Web / Dashboard Admin via Playwright | **BELUM DIUJI** | Tahap pengujian otomatis antarmuka web setelah pengujian Android selesai. |

---

## Kesimpulan Akhir Pengujian Aplikasi LettuGrow

| No. | Tahap Pengujian | Cakupan | Hasil | Status |
| :---: | :--- | :--- | :--- | :---: |
| 1 | **Testing 1 — Flutter** | Unit Test dan Widget Test | 80 dari 80 pengujian berhasil | **PASS** |
| 2 | **Testing 2 — Backend Flask** | Health API, autentikasi Firebase, pengambilan riwayat, prediksi ML, dan dashboard admin | Seluruh pengujian yang tercatat berhasil | **PASS** |
| 3 | **Testing 3 — Android** | Koneksi Appium, Dashboard, navigasi, Form Prediksi, proses prediksi, riwayat, profil, edit profil, dan logout | 9 PASS, 1 FAILED teknis (`TC-NAV-001`) | **SEBAGIAN SELESAI** |
| 4 | **Testing 4 — Playwright** | Pengujian antarmuka web/dashboard admin | Belum dilaksanakan | **BELUM DILAKUKAN** |

### Rincian Hasil Pengujian Android

| No. | Test Case | Pengujian | Hasil | Keterangan |
| :---: | :--- | :--- | :---: | :--- |
| 1 | `TC-CONN-001` | Koneksi Appium dan pembacaan Dashboard | **PASS** | Appium berhasil terhubung dengan perangkat Infinix X6871 dan halaman Dashboard dapat diperiksa. |
| 2 | `TC-DASH-001` | Komponen utama Dashboard | **PASS** | Komponen utama Dashboard berhasil ditemukan dan diperiksa. |
| 3 | `TC-NAV-001` | Navigasi Dashboard ke Prediksi | **FAILED teknis** | Otomatisasi mengalami *timeout* pada lapisan Appium/WDIO/UiAutomator2. Pemeriksaan navigasi secara manual menggunakan ADB berhasil, sehingga belum membuktikan fitur navigasi aplikasi rusak. |
| 4 | `TC-PRED-001` | Tampilan Form Prediksi | **PASS** | Form Prediksi berhasil ditampilkan dan elemen utamanya ditemukan. |
| 5 | `TC-PRED-002` | Input Form Prediksi | **PASS** | Pengisian lokasi berhasil dan elemen input serta SeekBar berhasil ditemukan. Catatan: pengujian ini belum mencakup manipulasi nilai slider dan batas nilainya. |
| 6 | `TC-PRED-003` | Pengiriman Prediksi | **PASS** | Prediksi berhasil diproses dan hasilnya tercatat pada Dashboard Admin, termasuk data prediksi dan sensor. |
| 7 | `TC-HIST-001` | Riwayat Prediksi | **PASS** | Riwayat prediksi berhasil diperiksa dan menampilkan data lokasi, tanggal input, estimasi panen, serta sisa hari panen. |
| 8 | `TC-PROF-001` | Tampilan Profil | **PASS** | Informasi dan komponen utama halaman Profil berhasil ditemukan melalui pemeriksaan UI Android. |
| 9 | `TC-PROF-002` | Edit Profil | **PASS dengan catatan** | Perubahan nama berhasil disimpan dan tampil setelah halaman Profil dibuka kembali atau di-*refresh*. Sempat terjadi kendala tampilan/error sesaat setelah penyimpanan. |
| 10 | `TC-LOG-001` | Logout | **PASS** | Dialog konfirmasi logout berhasil ditampilkan. Setelah memilih `Ya, Keluar`, aplikasi kembali ke halaman Login. |

### Ringkasan Angka Hasil Pengujian
- **Flutter:** 80 PASS, 0 FAILED.
- **Backend Flask:** seluruh skenario yang tercatat PASS.
- **Android:** 9 PASS, 1 FAILED teknis.
- **Playwright:** belum dilakukan.

### Penjelasan Hasil Keseluruhan
1. Pengujian Flutter menunjukkan unit dan widget yang diuji berjalan sesuai harapan.
2. Pengujian Backend Flask menunjukkan endpoint, autentikasi, pemrosesan prediksi ML, dan dashboard admin berhasil berdasarkan skenario yang telah dilakukan.
3. Pengujian Android menunjukkan fungsi utama aplikasi telah berhasil diperiksa pada perangkat Infinix X6871.
4. `TC-NAV-001` masih mengalami *timeout* pada lapisan Appium/WDIO/UiAutomator2. Kegagalan ini belum membuktikan bahwa fitur navigasi aplikasi rusak karena pemeriksaan manual menggunakan ADB berhasil.
5. `TC-PROF-002` berhasil dengan catatan perubahan nama baru tampil setelah halaman Profil di-*refresh*.
6. Pengujian Playwright masih menjadi tahap lanjutan yang belum dilaksanakan.

### Penutup
Secara keseluruhan, proses pengujian aplikasi **LettuGrow (Smart Farming)** telah mencakup lapisan aplikasi mobile Flutter, layanan backend Flask beserta integrasi Machine Learning dan Firebase, serta verifikasi fungsionalitas utama langsung pada perangkat Android Infinix X6871. Namun demikian, keseluruhan rangkaian pengujian belum sepenuhnya selesai karena masih terdapat satu kendala teknis otomasi Appium pada `TC-NAV-001` yang memerlukan evaluasi lanjutan serta tahap pengujian web/dashboard admin menggunakan Playwright (`Testing 4`) yang belum dilaksanakan.

# TESTING 4 – WEB DASHBOARD FLASK ADMIN

Pengujian ini dilakukan untuk memastikan dashboard administrasi berbasis Flask dapat digunakan dengan baik, termasuk pengelolaan data, tampilan informasi, serta keamanan akses admin.

---

## 1. Pengujian Halaman Login Web Flask

**Gambar:** `image-39.png`

![Halaman login admin web Flask](image-39.png)

**Penjelasan:** Memastikan halaman login admin dapat dibuka dan menampilkan form nama pengguna serta kata sandi.

## 2. Pengujian Login Admin

**Gambar:** `image-40.png`

![Dashboard admin setelah login berhasil](image-40.png)

**Penjelasan:** Memastikan akun admin yang valid dapat melakukan autentikasi dan diarahkan ke halaman dashboard.

## 3. Pengujian Halaman Data Prediksi

**Gambar:** `image-41.png`

![Halaman data prediksi](image-41.png)

**Penjelasan:** Memastikan halaman prediksi dapat menampilkan data prediksi yang tersimpan di sistem.

## 4. Pengujian Fitur Edit Prediksi

**Gambar:** `image-42.png`, `image-43.png`, dan `image-44.png`

![Form edit prediksi](image-42.png)
![Hasil perubahan data prediksi](image-43.png)
![Tampilan data setelah proses pengeditan](image-44.png)

**Penjelasan:**
- Menguji kemampuan admin dalam membuka dan mengedit data prediksi.
- Pada pengujian ini dilakukan perubahan pada parameter suhu dan pH.
- Sistem berhasil memproses perubahan yang dilakukan.
- Terdapat validasi rentang suhu, yaitu 15–38°C. Nilai di luar rentang tersebut tidak boleh dianggap sebagai input valid.
- Gambar di atas menjadi bukti proses pengeditan dan hasilnya.

## 5. Pengujian Fitur Edit Data Sensor

**Gambar:** `image-45.png`

![Hasil edit data sensor](image-45.png)

**Penjelasan:** Memeriksa halaman dan fitur pengeditan data sensor pada dashboard admin. Berdasarkan hasil pengujian, halaman data sensor dapat dibuka dan perubahan data sensor berhasil disimpan. Pengujian ini hanya membahas data sensor, tanpa mengasumsikan bahwa perubahan data prediksi otomatis mengubah data sensor.

## 6. Pengujian Halaman Pengguna

**Gambar:** `image-47.png`

![Halaman pengguna](image-47.png)

**Penjelasan:** Memastikan halaman pengguna dapat dibuka dan menampilkan informasi pengguna yang tersimpan.

## 7. Pengujian Log Aktivitas

**Gambar:** `image-46.png`

![Halaman log aktivitas](image-46.png)

**Penjelasan:** Memastikan sistem dapat menampilkan riwayat aktivitas admin dan aktivitas lain yang tercatat, termasuk waktu, jenis aktivitas, deskripsi, dan alamat IP.

## 8. Pengujian Keamanan Akses Tanpa Login

**Gambar:** `image-48.png` dan `image-49.png`

![Halaman login saat dashboard diakses tanpa autentikasi](image-48.png)
![Dashboard dapat diakses setelah login](image-49.png)

**Penjelasan:**
- Membuka URL dashboard secara langsung melalui browser Incognito tanpa melakukan login.
- Sistem mengarahkan pengguna ke halaman login admin.
- Setelah login berhasil, dashboard dapat diakses kembali.
- Hal ini menunjukkan bahwa akses dashboard memerlukan autentikasi admin.

## 9. Pengujian Tombol Logout

**Gambar:** `image-50.png`

![Kembali ke halaman login setelah logout](image-50.png)

**Penjelasan:**
- Menguji tombol Keluar untuk mengakhiri sesi admin.
- Setelah logout, pengguna diarahkan kembali ke halaman login.
- Ketika URL dashboard dibuka kembali, sistem meminta autentikasi ulang.

---

### Rekapitulasi Hasil Pengujian

| ID Pengujian | Skenario Pengujian | Hasil |
| :--- | :--- | :--- |
| TC-ADMIN-001 | Membuka halaman login | PASS |
| TC-ADMIN-002 | Login admin | PASS |
| TC-ADMIN-003 | Melihat data prediksi | PASS |
| TC-ADMIN-004 | Membuka form edit prediksi | PASS |
| TC-ADMIN-005 | Melihat data sensor | PASS |
| TC-ADMIN-006 | Edit data sensor | PASS |
| TC-ADMIN-007 | Melihat data pengguna | PASS |
| TC-ADMIN-008 | Melihat log aktivitas | PASS |
| TC-ADMIN-009 | Akses dashboard tanpa login | PASS |
| TC-ADMIN-010 | Logout dan pembatasan akses kembali | PASS |

Berdasarkan pengujian yang dilakukan, fitur utama Web Dashboard Flask Admin berhasil dijalankan sesuai skenario pengujian.