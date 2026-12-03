@echo off
REM Menyalakan Flask backend dan (opsional) aplikasi Flutter.
REM Jalankan dari root repo: .\run_all.bat [flutter|apk|none]
setlocal
set "ROOT=%~dp0"
set "MODE=%~1"
if "%MODE%"=="" set "MODE=flutter"
set "API_DIR=%ROOT%ML\api"
set "PYTHON=%API_DIR%\.venv\Scripts\python.exe"

echo ========================================
echo  Kelompok 5 - Smart Farming Selada
echo  Backend: Flask  |  Mode: %MODE%
echo ========================================

if not exist "%API_DIR%\.env" (
  echo ERROR: ML\api\.env belum ada. Salin .env.example menjadi .env dan isi konfigurasi.
  exit /b 1
)
if not exist "%PYTHON%" (
  echo ERROR: virtual environment belum ada di ML\api\.venv.
  exit /b 1
)

echo.
echo [1/2] Menyalakan Flask API di http://127.0.0.1:8000 ...
start "Flask Backend" cmd /k "cd /d "%API_DIR%" ^&^& "%PYTHON%" app.py"
timeout /t 3 /nobreak >nul
curl -s http://127.0.0.1:8000/api/health 1>nul 2>nul && (echo   OK: Flask API hidup) || (echo   WARN: periksa jendela Flask Backend)

echo.
echo [2/2] Mode Flutter = %MODE%
if /I "%MODE%"=="none" goto done
if /I "%MODE%"=="flutter" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%ROOT%smart_farming\tool\run_android.ps1" -StartBackend
) else if /I "%MODE%"=="apk" (
  cd /d "%ROOT%smart_farming" && flutter install build\app\outputs\flutter-apk\app-release.apk
) else (
  echo Mode tidak dikenal: %MODE%. Gunakan flutter, apk, atau none.
)

:done
echo.
echo Flask berjalan pada port 8000. Tutup jendela Flask Backend untuk menghentikannya.
endlocal
