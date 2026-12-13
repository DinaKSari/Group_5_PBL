# Backend Flask dan Model ML LettuGrow

`ML/api` berisi backend tunggal untuk aplikasi Flutter: REST API, verifikasi token Firebase, CRUD MySQL, serta inferensi model regresi dan klasifikasi. Laravel tidak diperlukan.

## Setup lokal (Windows)

```powershell
py -m venv ML/api/.venv
.\ML\api\.venv\Scripts\Activate.ps1
python -m pip install -r ML/api/requirements.txt
Copy-Item ML/api/.env.example ML/api/.env
```

Isi konfigurasi database MySQL dan Firebase Admin di `ML/api/.env`. Service account Firebase disimpan lokal, tidak boleh dimasukkan Git. Pastikan MySQL hidup dan database `smart_farming` tersedia.

## Jalankan backend

```powershell
.\ML\api\.venv\Scripts\Activate.ps1
python ML/api/app.py
```

Flask mendengarkan pada port 8000 secara default. Endpoint `GET /api/health` menampilkan status backend dan model. Prefix `/api` menjadi API untuk Flutter; request CRUD membutuhkan `Authorization: Bearer <Firebase ID token>`.

Endpoint utama:

- `POST /api/predict` — hitung prediksi dan simpan hasilnya.
- `GET /api/predictions?limit=50` — riwayat prediksi pengguna; detail per ID mendukung GET, PUT, PATCH, DELETE.
- `/api/sensor` — simpan dan baca pembacaan sensor; detail per ID mendukung GET, PUT, PATCH, DELETE.
- `GET /api/sensor/latest` — sensor terbaru pengguna.
- `/api/notifications` — mailbox notifikasi; GET, POST, dan PATCH untuk status dibaca, selalu dibatasi pada UID token Firebase.
- `POST /api/devices` — daftarkan token FCM perangkat (upsert per fingerprint).

Data antar pengguna dipisahkan berdasarkan UID yang diambil dari Firebase ID token yang telah diverifikasi server. Client tidak dapat memilih UID target lewat payload.

## Push reminder panen (APScheduler)

Saat backend dijalankan via `python app.py`, scheduler reminder otomatis aktif:

- Job cron harian pada `REMINDER_HOUR`:`REMINDER_MINUTE` (default 07:00) ditambah job catch-up 15 detik setelah start.
- `check_harvest_reminders` memindai prediksi dengan `harvest_date` hari ini ("Saatnya Panen Selada") dan `harvest_date` H-`REMINDER_HARI_SEBELUM` (default 7; "Menuju Panen: 7 Hari Lagi"), membuat entri `notification_mailbox_entries` (anti-duplikat per UID/notification-id), lalu mengirim FCM `MulticastMessage` ke seluruh token di `device_tokens` milik user tersebut.
- Token yang dibalas FCM dengan error `UNREGISTERED` dihapus otomatis dari `device_tokens`.
- Tanpa `FIREBASE_CREDENTIALS` yang valid, push dilewati dengan peringatan log; entri mailbox tetap tersimpan sehingga aplikasi tetap melihat reminder via `GET /api/notifications`.
- Matikan dengan `REMINDER_ENABLED=0`.

Client Flutter wajib: mengirim token FCM ke `POST /api/devices` setelah login, dan menampilkan notifikasi dari `/api/notifications` (push hanya pemicu, isi pesan di-deliver lewat mailbox).

Tabel `notification_mailbox_entries` dibuat otomatis oleh metadata SQLAlchemy saat backend terhubung ke database. Untuk deploy database MySQL secara eksplisit, tersedia migrasi [2026_12_07_create_notification_mailbox.sql](api/migrations/2026_12_07_create_notification_mailbox.sql). Migrasi menambahkan tabel mailbox, indeks UID/tanggal, dan constraint unik per UID/notifikasi agar pengiriman ulang tidak membuat duplikat.

## Jalankan tes

```powershell
.\ML\api\.venv\Scripts\python.exe -m unittest ML.api.test_app -v
```

Tes memakai SQLite sementara dan verifier/predictor tiruan; tes tidak memerlukan Firebase credential atau MySQL aktif.

## Artefak ML

Model regresi dan klasifikasi terlatih berada di `ML/api/artifacts/*.joblib`. Versi numpy/scikit-learn/xgboost dipin dalam `requirements.txt`; gunakan versi tersebut saat memuat artefak. Untuk melatih ulang, ikuti instruksi di `train.py` dan verifikasi hasil sebelum mengganti artefak repository.
