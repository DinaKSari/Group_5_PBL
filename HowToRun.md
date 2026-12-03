# Cara Menjalankan Demo LettuGrow

Flutter tetap menjadi aplikasi Android, sementara **seluruh backend sekarang berjalan di satu Flask API** pada port 8000. Flask menangani autentikasi Firebase, CRUD MySQL, dan inferensi ML.

## Persiapan pertama kali

1. Nyalakan MySQL di Laragon dan pastikan database `smart_farming` tersedia.
2. Buat virtual environment dan pasang dependency:

   ```powershell
   py -m venv ML/api/.venv
   .\ML\api\.venv\Scripts\Activate.ps1
   python -m pip install -r ML/api/requirements.txt
   ```

3. Salin `ML/api/.env.example` menjadi `ML/api/.env`, lalu isi konfigurasi MySQL dan Firebase Admin.
4. Simpan service-account JSON lokal di `ML/api/firebase-service-account.json` atau atur `FIREBASE_CREDENTIALS` ke path yang sesuai. Jangan commit atau kirim file itu.
5. Pastikan model tersedia di `ML/api/artifacts/`. Artefak yang ada di repo tidak perlu dilatih ulang.
6. Siapkan akun dashboard admin secara interaktif. Perintah ini meminta username dan password tanpa menampilkan password, lalu menyimpan hash-nya ke `.env`:

   ```powershell
   .\ML\api\.venv\Scripts\python.exe .\ML\api\setup_admin.py
   ```

## Menjalankan demo

1. Buka Android Studio dan nyalakan emulator, atau sambungkan perangkat dengan USB debugging.
2. Dari root repository, jalankan:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\start_demo.ps1
   ```

Skrip menyalakan Flask di port 8000, mengatur ADB reverse, lalu menjalankan Flutter. Biarkan terminal tetap terbuka. API dapat dicek di [http://127.0.0.1:8000/api/health](http://127.0.0.1:8000/api/health).

Saat Flask berjalan, buka [http://127.0.0.1:8000/admin](http://127.0.0.1:8000/admin) di browser laptop dan masuk memakai akun yang disiapkan di langkah sebelumnya. Dashboard menyediakan ringkasan, daftar prediksi, data sensor, pengguna, dan log aktivitas. Admin dapat mengedit/menghapus prediksi dan data sensor; edit prediksi akan menjalankan ulang ML. Data pengguna Firebase dan log aktivitas hanya-baca dari panel.

## Menjalankan manual

Dari root repository, buka satu terminal untuk backend:

```powershell
.\ML\api\.venv\Scripts\Activate.ps1
python .\ML\api\app.py
```

Di terminal kedua, jalankan Flutter:

```powershell
cd .\smart_farming
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

`start_demo.ps1` menyiapkan `adb reverse` untuk emulator/perangkat USB. Untuk perangkat fisik tanpa USB, gunakan alamat IP laptop yang bisa dijangkau di jaringan yang sama, misalnya `http://IP-LAPTOP:8000/api`.

## Alur demo

1. Masuk dengan akun Firebase. Mode tamu hanya untuk melihat aplikasi dan tidak menyimpan data.
2. Buka Prediksi, isi lokasi dan parameter tanaman, lalu kirim prediksi.
3. Buka Riwayat atau Monitoring untuk melihat data yang tersimpan di MySQL.

## Jika gagal

- **MySQL belum aktif:** buka Laragon, pilih Start All, lalu coba lagi.
- **API tidak merespons:** pastikan Flask berjalan dan port 8000 tidak sedang dipakai proses lain.
- **Login/API membalas 503:** periksa `FIREBASE_CREDENTIALS`, `FIREBASE_PROJECT_ID`, serta konfigurasi MySQL di `ML/api/.env`.
- **Model tidak tersedia:** pastikan file model di `ML/api/artifacts/` ada; jika belum ada, ikuti petunjuk di `ML/README.md` untuk melatih model.
- **Perangkat tidak terdeteksi:** nyalakan emulator atau aktifkan USB debugging, lalu periksa `adb devices`.
