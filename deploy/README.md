# Deployment LettuGrow (Flask)

Backend aplikasi dan ML sekarang satu proses Flask pada port 8000. MySQL tetap menjadi penyimpanan; ngrok opsional untuk akses luar jaringan.

## Perintah

| Aksi | Perintah |
|---|---|
| Menyalakan Flask dan tunnel | `deploy\start_tunnel.bat` atau ` .\deploy\start_tunnel.ps1` |
| Lokal tanpa tunnel | ` .\deploy\start_tunnel.ps1 -NoNgrok` |
| Lihat status | ` .\deploy\start_tunnel.ps1 -Status` |
| Hentikan Flask dan ngrok, MySQL dibiarkan aktif | ` .\deploy\start_tunnel.ps1 -Stop` |
| Hentikan juga MySQL secara normal | ` .\deploy\start_tunnel.ps1 -Stop -MySql` |

Sebelum menjalankan, siapkan `ML/api/.env`, Python venv di `ML/api/.venv`, artefak ML, serta MySQL. Log dan PID tersimpan di `deploy/logs/`.

## Perilaku pemeriksaan

- Flask harus merespons `401` JSON pada endpoint terlindungi tanpa Firebase token; ini memverifikasi API dan middleware aktif sebelum tunnel dibuka.
- Flask membutuhkan Firebase Admin service-account lokal dan koneksi MySQL untuk operasi CRUD.
- Jika port 8000 dipakai server lain, skrip berhenti. `-TakeOver` menutup pemilik port tersebut.
- MySQL tidak dihentikan kecuali opsi `-Stop -MySql` diberikan.
- Gunakan `deploy/tunnel.config.json` lokal hanya untuk path `mysqld.exe`, `ngrok.exe`, atau konfigurasi ngrok bila pencarian otomatis tidak cocok.

## Autostart Windows (opsional)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\windows-autostart\install-autostart.ps1
Start-ScheduledTask -TaskName 'LettuGrow Tunnel'
Get-Content deploy\logs\autostart.log -Tail 20
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\windows-autostart\uninstall-autostart.ps1
```

Task berjalan saat boot dan mengulang jika layanan gagal. Pastikan konfigurasi Flask, Firebase, MySQL, dan ngrok telah siap sebelum mengaktifkannya.
