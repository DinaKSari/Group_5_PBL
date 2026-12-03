[CmdletBinding()]
param(
    [string]$Device = ''
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$flutterDir = Join-Path $root 'smart_farming'
$apiDir = Join-Path $root 'ML\api'
$envFile = Join-Path $apiDir '.env'
$pythonExe = Join-Path $apiDir '.venv\Scripts\python.exe'

function Stop-DemoSetup([string]$Message) {
    Write-Host "`n[PERLU DIBENAHI] $Message" -ForegroundColor Red
    exit 1
}

function Test-ListeningPort([int]$Port) {
    return [bool](Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
}

function Read-EnvValue([string]$Name) {
    $line = Get-Content -LiteralPath $envFile | Where-Object { $_ -match "^\s*$([regex]::Escape($Name))\s*=" } | Select-Object -First 1
    if (-not $line) { return '' }
    $value = ($line -split '=', 2)[1].Trim()
    if ($value.Length -ge 2 -and (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'")))) {
        $value = $value.Substring(1, $value.Length - 2)
    }
    return $value
}

Write-Host '========================================' -ForegroundColor Green
Write-Host ' Demo LettuGrow - Backend Flask' -ForegroundColor Green
Write-Host '========================================' -ForegroundColor Green

if (-not (Test-Path -LiteralPath $envFile)) {
    Stop-DemoSetup 'ML\api\.env belum ada. Salin ML\api\.env.example menjadi .env lalu isi konfigurasi MySQL dan Firebase.'
}
if (-not (Test-Path -LiteralPath $pythonExe)) {
    Stop-DemoSetup 'Virtual environment Python belum tersedia. Buat ML\api\.venv dan pasang ML\api\requirements.txt.'
}
foreach ($artifact in @('model.joblib', 'classifier.joblib', 'cluster.joblib')) {
    if (-not (Test-Path -LiteralPath (Join-Path $apiDir "artifacts\$artifact"))) {
        Stop-DemoSetup "Artefak ML tidak ditemukan: $artifact. Periksa ML\api\artifacts."
    }
}

$firebasePath = Read-EnvValue 'FIREBASE_CREDENTIALS'
if ([string]::IsNullOrWhiteSpace($firebasePath)) {
    Stop-DemoSetup 'FIREBASE_CREDENTIALS belum diisi di ML\api\.env.'
}
if (-not [IO.Path]::IsPathRooted($firebasePath)) { $firebasePath = Join-Path $apiDir $firebasePath }
if (-not (Test-Path -LiteralPath $firebasePath)) {
    Stop-DemoSetup 'Service-account Firebase tidak ditemukan. Jangan kirim file itu ke chat atau commit ke Git.'
}
if (-not (Read-EnvValue 'DB_DATABASE') -and -not (Read-EnvValue 'DATABASE_URL')) {
    Stop-DemoSetup 'Isi DB_DATABASE atau DATABASE_URL di ML\api\.env.'
}
if (-not (Test-ListeningPort 3306)) {
    Stop-DemoSetup 'MySQL belum berjalan. Buka Laragon, klik Start All, lalu jalankan ulang skrip.'
}
if (Test-ListeningPort 8000) {
    Stop-DemoSetup 'Port 8000 sudah dipakai. Tutup backend Flask sebelumnya sebelum menjalankan demo.'
}

$sdkCandidates = @(
    $env:ANDROID_SDK_ROOT,
    $env:ANDROID_HOME,
    (Join-Path $env:LOCALAPPDATA 'Android\Sdk')
) | Where-Object { $_ -and (Test-Path $_) }
$adbExe = $null
foreach ($sdk in $sdkCandidates) {
    $candidate = Join-Path $sdk 'platform-tools\adb.exe'
    if (Test-Path $candidate) { $adbExe = $candidate; break }
}
if (-not $adbExe) { Stop-DemoSetup 'ADB tidak ditemukan. Instal Android SDK Platform-Tools melalui Android Studio.' }
$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutter) { Stop-DemoSetup 'Perintah Flutter tidak ditemukan di PATH.' }

$deviceSerial = $Device
if ([string]::IsNullOrWhiteSpace($deviceSerial)) {
    $connected = @(& $adbExe devices | Where-Object { $_ -match '^\S+\s+device(?:\s|$)' })
    if ($connected.Count -eq 0) { Stop-DemoSetup 'Emulator/perangkat Android belum terhubung.' }
    $deviceSerial = ($connected[0] -split '\s+')[0]
}

Write-Host "`n[1/2] Menyalakan Flask backend di port 8000..."
Start-Process -FilePath $pythonExe -ArgumentList @('app.py') -WorkingDirectory $apiDir -PassThru | Out-Null
$ready = $false
for ($attempt = 0; $attempt -lt 30; $attempt++) {
    try {
        $health = Invoke-RestMethod -Uri 'http://127.0.0.1:8000/api/health' -TimeoutSec 2
        if ($health.backend -eq 'flask' -and $health.database -eq 'ok') { $ready = $true; break }
    } catch { }
    Start-Sleep -Seconds 1
}
if (-not $ready) { Stop-DemoSetup 'Flask belum siap. Periksa konfigurasi dan proses backend.' }

Write-Host '[2/2] Menyiapkan koneksi Android lewat ADB...'
& $adbExe -s $deviceSerial reverse tcp:8000 tcp:8000
if ($LASTEXITCODE -ne 0) { Stop-DemoSetup 'ADB reverse gagal. Pastikan emulator menyala atau USB debugging aktif.' }

Write-Host "`nFlask API: http://127.0.0.1:8000/api/health"
Write-Host "Menjalankan Flutter pada perangkat $deviceSerial. Tekan q untuk mengakhiri sesi Flutter."
Push-Location $flutterDir
try {
    & $flutter.Source pub get
    if ($LASTEXITCODE -ne 0) { Stop-DemoSetup 'flutter pub get gagal.' }
    & $flutter.Source run -d $deviceSerial --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
} finally {
    Pop-Location
}
