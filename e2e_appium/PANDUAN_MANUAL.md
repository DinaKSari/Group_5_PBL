# PANDUAN MANUAL — Aktifkan Backend & Jalankan Test Appium

> Jalankan **satu per satu** di PowerShell. Setiap langkah ada **yang harus muncul** → screenshot.

---

## LANGKAH 1 — Cek HP terhubung (USB / ADB)
```powershell
adb devices
```
**✅ Yang harus muncul:**
```
List of devices attached
1206925443001645    device
```
📸 *Screenshot.*

---

## LANGKAH 2 — Cek WiFi HP satu jaringan dengan laptop
```powershell
adb -s 1206925443001645 shell ip addr show wlan0 | Select-String "inet "
ipconfig | findstr "IPv4"
```
**✅ Yang harus muncul:** keduanya `192.168.1.x`
- Laptop: `192.168.1.24`
- HP: `192.168.1.4`

📸 *Screenshot.*

---

## LANGKAH 3 — Pasang port forwarding USB
```powershell
adb -s 1206925443001645 reverse tcp:8000 tcp:8000
adb -s 1206925443001645 reverse --list
```
**✅ Yang harus muncul:** `UsbFfs tcp:8000 tcp:8000`
📸 *Screenshot.*

---

## LANGKAH 4 — Aktifkan MySQL (jika belum jalan)
```powershell
netstat -an | findstr ":3306"
```
**✅ Yang harus muncul:** `TCP    0.0.0.0:3306    0.0.0.0:0    LISTENING`

Kalau kosong, jalankan:
```powershell
Start-Process "C:\laragon\bin\mysql\mysql-8.0.30-winx64\bin\mysqld.exe" -ArgumentList "--defaults-file=C:\laragon\bin\mysql\mysql-8.0.30-winx64\my.ini" -WorkingDirectory "C:\laragon\bin\mysql\mysql-8.0.30-winx64" -WindowStyle Hidden
```
📸 *Screenshot.*

---

## LANGKAH 5 — Aktifkan Flask backend
```powershell
$env:ANDROID_HOME='C:\Users\LOQ\AppData\Local\Android\Sdk'
Start-Process "C:\Users\LOQ\Group_5_PBL\ML\api\.venv\Scripts\python.exe" -ArgumentList "app.py" -WorkingDirectory "C:\Users\LOQ\Group_5_PBL\ML\api" -WindowStyle Hidden
```
Lalu cek:
```powershell
Invoke-WebRequest http://127.0.0.1:8000/api/health -UseBasicParsing
```
**✅ Yang harus muncul:** `StatusCode : 200` + `{"backend":"flask","database":"ok","status":"ok"}`
📸 *Screenshot.*

---

## LANGKAH 6 — Aktifkan Appium server
```powershell
node "C:\Users\LOQ\AppData\Roaming\npm\node_modules\appium\index.js" --address 127.0.0.1 --port 4723 --base-path /wd/hub
```
> Biarkan terminal ini **terbuka** (jangan ditutup).

Di terminal **baru**, cek:
```powershell
Invoke-WebRequest http://127.0.0.1:4723/wd/hub/status -UseBasicParsing
```
**✅ Yang harus muncul:** `StatusCode : 200` + `"ready":true`
📸 *Screenshot.*

---

## LANGKAH 7 — Jalankan test
```powershell
cd C:\Users\LOQ\Group_5_PBL\e2e_appium
npm test
```
**⏳ Tunggu selesai (~6 menit). Jangan sentuh HP.**
📸 *Screenshot terminal bagian akhir (`11 passing` / `11 failing`).*

---

## LANGKAH 8 — Lihat hasil PASS/FAIL (rapi)
```powershell
node lihat_hasil.js
```
**✅ Yang harus muncul:** tabel:
```
ID        | STATUS | NAMA TEST
TC-001    | PASSED | ...
...
PASS: 11   FAIL: 0   TOTAL: 11
```
📸 **Ini screenshot utama untuk dokumentasi.**

---

## LANGKAH 9 — Lihat bukti screenshot otomatis
```powershell
Get-ChildItem screenshots
Get-ChildItem test-results
```
📸 *Screenshot daftar file bukti.*

---

## ⚠️ ATURAN PENTING
1. **Jangan jalankan `npm test` 2× bersamaan** → session bentrok
2. **Jangan cabut kabel HP** selama test
3. **Jangan sentuh layar HP** saat test berjalan
4. Kalau HP terputus → ulangi **LANGKAH 1 & 3**

---

## Cara Screenshot Windows
- **Win + Shift + S** → pilih area terminal → tersimpan di clipboard
- Atau **Print Screen** → paste ke Paint/Word
