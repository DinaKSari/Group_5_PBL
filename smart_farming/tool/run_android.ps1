<#
    Menjalankan aplikasi Flutter di Android lewat USB/ADB reverse.
    Backend tunggal: Flask di ML/api, port 8000.

    Contoh:
      .\tool\run_android.ps1                    # cek layanan, lalu jalan
      .\tool\run_android.ps1 -StartBackend      # nyalakan Flask jika mati
      .\tool\run_android.ps1 -CheckOnly         # periksa layanan saja
#>
param(
    [string]$Device = '',
    [int]$Port = 8000,
    [switch]$StartBackend,
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
$flutterDir = Split-Path -Parent $PSScriptRoot
$repoRoot = Split-Path -Parent $flutterDir
$apiDir = Join-Path $repoRoot 'ML\api'
$python = Join-Path $apiDir '.venv\Scripts\python.exe'

function Test-ApiReady {
    try {
        $health = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/api/health" -TimeoutSec 3
        return $health.backend -eq 'flask' -and $health.database -eq 'ok'
    } catch { return $false }
}

function Start-FlaskBackend {
    if (-not (Test-Path -LiteralPath $python)) {
        throw 'Virtual environment Python belum tersedia. Buat ML\api\.venv dan pasang ML\api\requirements.txt.'
    }
    if (-not (Test-Path -LiteralPath (Join-Path $apiDir '.env'))) {
        throw 'ML\api\.env belum ada. Salin dari .env.example dan isi kredensial lokal.'
    }
    Start-Process -FilePath $python -ArgumentList @('app.py') -WorkingDirectory $apiDir | Out-Null
    $deadline = (Get-Date).AddSeconds(30)
    while ((Get-Date) -lt $deadline) {
        if (Test-ApiReady) { return }
        Start-Sleep -Milliseconds 500
    }
    throw 'Flask belum siap. Periksa terminal backend dan konfigurasi ML/api/.env.'
}

if (Test-ApiReady) {
    Write-Host "[OK] Flask API aktif di port $Port"
} elseif ($StartBackend) {
    Write-Host '[..] Menyalakan Flask API ...'
    Start-FlaskBackend
    Write-Host "[OK] Flask API aktif di port $Port"
} else {
    Write-Host "[--] Flask API MATI di port $Port." -ForegroundColor Yellow
    Write-Host "     Jalankan: cd `"$apiDir`" ; .\.venv\Scripts\python.exe app.py"
}

if ($CheckOnly) { return }

$serial = if ($Device) { $Device } else {
    $first = (adb devices) | Where-Object { $_ -match '\sdevice$' } | Select-Object -First 1
    if (-not $first) { throw 'Tidak ada perangkat Android yang terhubung lewat ADB.' }
    ($first -split '\s+')[0]
}
Write-Host "Perangkat : $serial"
adb -s $serial reverse "tcp:$Port" "tcp:$Port" | Out-Null
Write-Host "Forwarding: localhost:$Port (HP) -> localhost:$Port (laptop)"

Push-Location $flutterDir
try {
    flutter run -d $serial --dart-define=API_BASE_URL=http://127.0.0.1:$Port/api
} finally {
    Pop-Location
}
