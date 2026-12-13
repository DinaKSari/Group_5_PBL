# Cara Menjalankan Project LettuGrow (Lengkap, Step by Step)

Flutter tetap menjadi aplikasi Android, sementara **seluruh backend berjalan di satu Flask API** pada port 8000. Flask menangani autentikasi Firebase, CRUD MySQL, inferensi ML, dan dashboard admin. Laravel tidak diperlukan.

```
[Aplikasi Flutter]  ──HTTP──>  [Flask API :8000]  ──>  [MySQL :3306 (Laragon)]
                                     │
                                     ├──> [Firebase Admin SDK]  (login/verifikasi token)
                                     └──> [Model ML]            (ML/api/artifacts/)
```

## Daftar Isi

1. [Prasyarat](#1-prasyarat)
2. [Setup pertama kali](#2-setup-pertama-kali)
3. [Menjalankan manual (tanpa skrip)](#3-menjalankan-manual-tanpa-skrip)
4. [Alternatif sekali jalan: start_demo.ps1](#4-alternatif-sekali-jalan-start_demops1)
5. [Menjalankan dengan tunnel publik (ngrok)](#5-menjalankan-dengan-tunnel-publik-ngrok)
6. [Dashboard admin](#6-dashboard-admin)
7. [Verifikasi backend hidup](#7-verifikasi-backend-hidup)
8. [Pemecahan masalah](#8-pemecahan-masalah)

---

## 1. Prasyarat

Pastikan semua tool berikut sudah terpasang di laptop:

| Tool | Cara cek | Catatan |
|---|---|---|
| Laragon (MySQL) | `laragon` terbuka, port 3306 hidup | Default user `root`, password kosong |
| Python 3.10+ | `python --version` | Pakai `py` launcher di Windows |
| Flutter SDK | `flutter --version` | Harus ada di PATH |
| Android SDK + adb | `adb version` | Instala lewat Android Studio (Platform-Tools) |
| ngrok (opsional) | `ngrok version` | Hanya perlu untuk akses publik/HP via WiFi |
| Emulator atau HP Android | `adb devices` | HP wajib aktifkan USB debugging |

Database `smart_farming` harus sudah ada di MySQL. Struktur tabel bisa dilihat di `ML/api/migrations/`.

---

## 2. Setup pertama kali

Jalankan dari **root repository**. Cukup sekali, lewati kalau sudah pernah.

### 2.1 Buat virtual environment dan pasang dependency

```powershell
py -m venv ML/api/.venv
.\ML\api\.venv\Scripts\Activate.ps1
python -m pip install -r ML/api/requirements.txt
```

### 2.2 Konfigurasi environment

```powershell
Copy-Item ML\api\.env.example ML\api\.env
notepad ML\api\.env
```

Isi key penting di `ML/api/.env`:

| Key | Contoh isi | Fungsi |
|---|---|---|
| `DB_HOST` / `DB_PORT` | `127.0.0.1` / `3306` | Koneksi MySQL |
| `DB_DATABASE` | `smart_farming` | Nama database |
| `DB_USERNAME` / `DB_PASSWORD` | `root` / (kosong) | Kredensial MySQL |
| `FIREBASE_CREDENTIALS` | `firebase-service-account.json` | Path service-account Firebase |
| `FIREBASE_PROJECT_ID` | `lettgrow` | ID proyek Firebase |
| `FLASK_SECRET_KEY` | hasil `secrets.token_hex(32)` | Session admin panel |

### 2.3 Service-account Firebase

Simpan file JSON service-account dari Firebase Console di `ML/api/firebase-service-account.json` (atau atur path lain via `FIREBASE_CREDENTIALS`). **Jangan commit atau kirim file ini ke siapa pun.**

### 2.4 Artefak model ML

Pastikan file berikut ada (sudah tersedia di repo, tidak perlu training ulang):

- `ML/api/artifacts/model.joblib` (regresi)
- `ML/api/artifacts/classifier.joblib` (klasifikasi)
- `ML/api/artifacts/features.json`

### 2.5 Buat akun dashboard admin

```powershell
.\ML\api\.venv\Scripts\python.exe .\ML\api\setup_admin.py
```

Perintah meminta username & password secara interaktif (password tidak ditampilkan), lalu menyimpan hash-nya ke `.env`.

---

## 3. Menjalankan manual (tanpa skrip)

Butuh **dua terminal**. Buka dari root repository.

### 3.0 Pastikan MySQL hidup

Buka Laragon → **Start All**, atau cek port:

```powershell
Test-NetConnection 127.0.0.1 -Port 3306
```

### 3.1 Terminal 1 — Backend Flask (port 8000)

```powershell
.\ML\api\.venv\Scripts\Activate.ps1
python .\ML\api\app.py
```

Biarkan terminal ini tetap terbuka. Cek di browser: <http://127.0.0.1:8000/api/health>

### 3.2 Terminal 2 — Aplikasi Flutter

Pilih salah satu sesuai target perangkat:

**A. Emulator Android / HP via USB (paling umum)**

```powershell
# beri akses emulator/perangkat USB ke port 8000 laptop
adb reverse tcp:8000 tcp:8000

cd .\smart_farming
flutter pub get
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

**B. HP fisik via WiFi (tanpa USB)**

Cari IP laptop (`ipconfig`, contoh `192.168.1.10`), pastikan HP dan laptop satu jaringan:

```powershell
cd .\smart_farming
flutter run --dart-define=API_BASE_URL=http://IP-LAPTOP:8000/api
```

Tambahkan rule firewall bila perlu:

```powershell
New-NetFirewallRule -DisplayName "Flask 8000" -Direction Inbound -LocalPort 8000 -Protocol TCP -Action Allow
```

**C. HP via tunnel publik (ngrok)**

Ikuti [bagian 5](#5-menjalankan-dengan-tunnel-publik-ngrok) dulu untuk mendapatkan URL, lalu:

```powershell
cd .\smart_farming
flutter run --dart-define=API_BASE_URL=https://xxxx.ngrok-free.dev/api
```

> `API_BASE_URL` tertanam saat build. Kalau URL berubah, wajib rebuild (jalankan ulang `flutter run`).

### 3.3 Alur demo di aplikasi

1. Masuk dengan akun Firebase. Mode tamu hanya untuk melihat, tidak menyimpan data.
2. Buka **Prediksi**, isi lokasi dan parameter tanaman, kirim prediksi.
3. Buka **Riwayat** / **Monitoring** untuk melihat data yang tersimpan di MySQL.

---

## 4. Alternatif sekali jalan: start_demo.ps1

Menggantikan seluruh langkah 3 (cek prasyarat → Flask otomatis → adb reverse → flutter run) dengan satu perintah dari root repository:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\start_demo.ps1
```

Opsional, tentukan perangkat tertentu:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\start_demo.ps1 -Device EQFUD64HBIZDQKTW
```

Yang dilakukan skrip:

1. Memvalidasi `.env`, venv, artefak ML, service-account Firebase, MySQL (3306), dan port 8000 masih kosong.
2. Menyalakan Flask di port 8000 (proses terpisah), menunggu hingga `/api/health` siap.
3. Menjalankan `adb reverse tcp:8000 tcp:8000` ke perangkat pertama yang terhubung (atau `-Device`).
4. `flutter pub get` lalu `flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api`.

Catatan:

- Biarkan terminal tetap terbuka; tekan `q` untuk keluar dari Flutter.
- Skrip memakai `127.0.0.1` (mode USB/emulator), bukan ngrok. Untuk mode ngrok, jalankan manual lewat [bagian 3.2 C](#c-hp-via-tunnel-publik-ngrok).
- Flask diluncurkan sebagai proses tersembunyi. Kalau perlu mematikan: `deploy\start_tunnel.ps1 -Stop`, atau tutup via Task Manager / `Get-Process python | Stop-Process`.

---

## 5. Menjalankan dengan tunnel publik (ngrok)

Untuk akses dari HP via WiFi mana pun (di luar jaringan laptop) atau demo jarak jauh. Dari folder `deploy`:

```powershell
cd .\deploy

.\start_tunnel.ps1              # nyalakan MySQL (bila mati) + Flask + ngrok
.\start_tunnel.ps1 -Status      # cek status port & URL publik saat ini
.\start_tunnel.ps1 -NoNgrok     # Flask saja, tanpa tunnel
.\start_tunnel.ps1 -Stop        # hentikan Flask + ngrok (MySQL tetap hidup)
.\start_tunnel.ps1 -Stop -MySql # hentikan semuanya termasuk MySQL
.\start_tunnel.ps1 -TakeOver    # paksa tutup proses lain yang memakai port 8000
```

Saat berhasil, skrip mencetak **API publik** (contoh `https://xxxx.ngrok-free.dev/api`) dan menyimpannya ke `deploy/last-url.txt`. Log dan PID ada di `deploy/logs/`.

Syarat: `ngrok.exe` ketemu di PATH / `C:\laragon\bin\ngrok\`, authtoken sudah diatur, atau path-nya ditunjuk di `deploy/tunnel.config.json`.

Kemudian build Flutter dengan URL itu (langkah 3.2 C), atau isi `api_base_url` di Firebase Remote Config bila aplikasi membacanya.

Autostart Windows (opsional):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\windows-autostart\install-autostart.ps1
Start-ScheduledTask -TaskName 'LettuGrow Tunnel'
```

---

## 6. Dashboard admin

Saat Flask berjalan, buka <http://127.0.0.1:8000/admin> dan masuk memakai akun dari langkah 2.5.

Fitur: ringkasan, daftar prediksi (edit → menjalankan ulang ML, hapus), data sensor (edit/hapus), pengguna Firebase dan log aktivitas (hanya-baca).

---

## 7. Verifikasi backend hidup

```powershell
curl.exe http://127.0.0.1:8000/api/health
```

Respons sehat:

```json
{"backend":"flask","database":"ok","firebase_project":"lettgrow","models_loaded":{"classification":true,"regression":true},"status":"ok"}
```

---

## 8. Pemecahan masalah

| Gejala | Penyebab & solusi |
|---|---|
| MySQL belum aktif | Buka Laragon → **Start All**, jalankan ulang |
| Port 8000 sudah dipakai | `Get-NetTCPConnection -LocalPort 8000 -State Listen` lalu tutup prosesnya, atau `start_tunnel.ps1 -TakeOver` |
| Login/API balas **503** | Periksa `FIREBASE_CREDENTIALS`, `FIREBASE_PROJECT_ID`, dan konfigurasi MySQL di `ML/api/.env` |
| Model tidak ditemukan | Pastikan file di `ML/api/artifacts/` ada; lihat `ML/README.md` untuk training ulang |
| Perangkat tidak terdeteksi | `adb devices` — authorize dialog "Izinkan debugging USB?" di HP, pastikan mode File Transfer, cabut-pasang kabel |
| `adb reverse` gagal | Emulator belum menyala / USB debugging belum aktif |
| App tak bisa koneksi via ngrok | Pastikan URL masih sama (`deploy/last-url.txt`); ngrok gratis mengganti URL tiap restart tunnel — **rebuild Flutter** dengan URL baru |
| Admin tidak bisa login | Jalankan ulang `setup_admin.py`; cek `FLASK_SECRET_KEY` terisi |
| Flutter build lama/error | `flutter clean` lalu `flutter pub get` di folder `smart_farming` |
