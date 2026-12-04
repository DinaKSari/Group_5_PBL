<#
.SYNOPSIS
    Jalankan MySQL (bila perlu), Flask API, dan ngrok untuk LettuGrow.
.EXAMPLE
    .\start_tunnel.ps1              # lokal + ngrok
    .\start_tunnel.ps1 -NoNgrok     # lokal saja
    .\start_tunnel.ps1 -Status      # lihat status
    .\start_tunnel.ps1 -Stop        # hentikan Flask/ngrok; MySQL dibiarkan hidup
    .\start_tunnel.ps1 -Stop -MySql # hentikan layanan dan MySQL dengan rapi
#>
[CmdletBinding()]
param(
    [switch]$NoNgrok,
    [switch]$Status,
    [switch]$Stop,
    [switch]$MySql,
    [switch]$TakeOver,
    [int]$WebPort = 8000,
    [int]$MysqlPort = 3306
)

$ErrorActionPreference = 'Stop'
$deployDir = $PSScriptRoot
$root = Split-Path -Parent $deployDir
$apiDir = Join-Path $root 'ML\api'
$envFile = Join-Path $apiDir '.env'
$python = Join-Path $apiDir '.venv\Scripts\python.exe'
$logDir = Join-Path $deployDir 'logs'
$pidDir = Join-Path $logDir 'pids'
$configFile = Join-Path $deployDir 'tunnel.config.json'
$config = @{}
if (Test-Path -LiteralPath $configFile) {
    foreach ($entry in (Get-Content -LiteralPath $configFile -Raw | ConvertFrom-Json).PSObject.Properties) {
        $config[$entry.Name] = $entry.Value
    }
}

function Write-Ok([string]$message) { Write-Host "[OK] $message" -ForegroundColor Green }
function Write-Notice([string]$message) { Write-Host "[!!] $message" -ForegroundColor Yellow }
function Stop-WithError([string]$message) { Write-Host "[X] $message" -ForegroundColor Red; exit 1 }
function Test-Port([int]$port, [int]$timeoutMs = 500) {
    $client = [System.Net.Sockets.TcpClient]::new()
    try { $connect = $client.ConnectAsync('127.0.0.1', $port); return $connect.Wait($timeoutMs) -and $client.Connected }
    catch { return $false }
    finally { $client.Dispose() }
}
function Wait-Port([int]$port, [int]$seconds) {
    for ($i = 0; $i -lt ($seconds * 2); $i++) {
        if (Test-Port $port) { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}
function Get-PortOwner([int]$port) {
    try { return [int](Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction Stop | Select-Object -First 1 -ExpandProperty OwningProcess) }
    catch { return 0 }
}
function Resolve-Tool([string]$name, [string]$fallbackGlob) {
    if ($config.ContainsKey($name) -and (Test-Path -LiteralPath $config[$name])) { return $config[$name] }
    $found = Get-Command $name -ErrorAction SilentlyContinue
    if ($found) { return $found.Source }
    if ($fallbackGlob) {
        $hit = Get-ChildItem -Path $fallbackGlob -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}
function Start-Detached([string]$file, [string]$arguments, [string]$workDir, [string]$tag) {
    if (-not (Test-Path -LiteralPath $pidDir)) { New-Item -ItemType Directory -Force -Path $pidDir | Out-Null }
    $process = Start-Process -FilePath $file -ArgumentList $arguments -WorkingDirectory $workDir -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $logDir "$tag.log") -RedirectStandardError (Join-Path $logDir "$tag.error.log")
    Set-Content -LiteralPath (Join-Path $pidDir "$tag.pid") -Value $process.Id
    return $process
}
function Stop-Tracked([string]$tag) {
    $pidFile = Join-Path $pidDir "$tag.pid"
    if (-not (Test-Path -LiteralPath $pidFile)) { return }
    $targetId = (Get-Content -LiteralPath $pidFile -Raw).Trim()
    Remove-Item -LiteralPath $pidFile -Force -ErrorAction SilentlyContinue
    if (Get-Process -Id $targetId -ErrorAction SilentlyContinue) {
        & taskkill.exe /PID $targetId /T /F 2>&1 | Out-Null
        Write-Ok "$tag dihentikan (PID $targetId)"
    }
}
function Get-NgrokUrl {
    if (-not (Test-Port 4040 300)) { return $null }
    try {
        $api = Invoke-RestMethod -Uri 'http://127.0.0.1:4040/api/tunnels' -TimeoutSec 3
        $https = $api.tunnels | Where-Object { $_.public_url -like 'https://*' } | Select-Object -First 1
        if ($https) { return $https.public_url }
    } catch { return $null }
    return $null
}
function Test-ApiReady {
    try {
        $health = Invoke-RestMethod -Uri "http://127.0.0.1:$WebPort/api/health" -TimeoutSec 4
        if ($health.backend -ne 'flask' -or $health.database -ne 'ok') { return $false }
        $raw = (& curl.exe -s -o 'NUL' -w '%{http_code} %{content_type}' --max-time 4 "http://127.0.0.1:$WebPort/api/sensor/latest") -join ''
        return ($raw -match '^401\s' -and $raw -match 'json')
    } catch { return $false }
}
function Show-Status {
    foreach ($probe in @(@{Port=$MysqlPort;Name='MySQL'}, @{Port=$WebPort;Name='Flask API'}, @{Port=4040;Name='ngrok agent'})) {
        if (Test-Port $probe.Port) { Write-Ok "$($probe.Name) hidup di port $($probe.Port)" }
        else { Write-Host "[--] $($probe.Name) tidak aktif" -ForegroundColor DarkGray }
    }
    $url = Get-NgrokUrl
    if ($url) { Write-Ok "URL publik: $url/api" }
}

if ($Stop) {
    foreach ($tag in @('ngrok', 'flask')) { Stop-Tracked $tag }
    if ($MySql) {
        $admin = Resolve-Tool 'mysqladmin.exe' 'C:\laragon\bin\mysql\*\bin\mysqladmin.exe'
        if ($admin) { & $admin -u root -h 127.0.0.1 shutdown; if ($LASTEXITCODE -eq 0) { Write-Ok 'MySQL berhenti dengan rapi' } }
        else { Write-Notice 'mysqladmin.exe tidak ditemukan; MySQL dibiarkan hidup.' }
    } else { Write-Notice 'MySQL dibiarkan hidup.' }
    exit 0
}
if ($Status) { Show-Status; exit 0 }

if (-not (Test-Path -LiteralPath $envFile)) { Stop-WithError 'ML/api/.env belum ada. Salin .env.example menjadi .env dan isi konfigurasi.' }
if (-not (Test-Path -LiteralPath $python)) { Stop-WithError 'Python venv tidak ditemukan di ML/api/.venv.' }
if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Force -Path $logDir | Out-Null }

# MySQL dapat dipakai aplikasi lain; tidak pernah dihentikan kecuali -Stop -MySql.
if (-not (Test-Port $MysqlPort)) {
    $mysqld = Resolve-Tool 'mysqld.exe' 'C:\laragon\bin\mysql\*\bin\mysqld.exe'
    if (-not $mysqld) { Stop-WithError 'mysqld.exe tidak ditemukan. Nyalakan MySQL di Laragon atau set path di tunnel.config.json.' }
    $process = Start-Process -FilePath $mysqld -ArgumentList "--log-error=`"$(Join-Path $logDir 'mysqld.log')`"" -WindowStyle Hidden -PassThru
    Set-Content -LiteralPath (Join-Path $pidDir 'mysql.pid') -Value $process.Id
    if (-not (Wait-Port $MysqlPort 40)) { Stop-WithError 'MySQL tidak kunjung aktif; periksa deploy/logs/mysqld.log.' }
}
Write-Ok "MySQL aktif di port $MysqlPort"

$owner = Get-PortOwner $WebPort
if ($owner -ne 0 -and -not (Test-ApiReady)) {
    if ($TakeOver) { & taskkill.exe /PID $owner /T /F 2>&1 | Out-Null; Start-Sleep -Seconds 1 }
    else { Stop-WithError "Port $WebPort dipakai proses lain yang bukan Flask API. Periksa pemilik port atau jalankan dengan -TakeOver." }
}
if (-not (Test-ApiReady)) {
    Start-Detached $python 'app.py' $apiDir 'flask' | Out-Null
    if (-not (Wait-Port $WebPort 30)) { Stop-WithError "Flask API tidak kunjung aktif. Periksa deploy/logs/flask.error.log." }
}
if (-not (Test-ApiReady)) { Stop-WithError 'Flask belum menjawab 401 JSON pada endpoint terlindungi; tunnel tidak dibuka.' }
Write-Ok "Flask API siap di http://127.0.0.1:$WebPort"

if ($NoNgrok) { Write-Notice 'Tanpa tunnel (-NoNgrok): hanya perangkat lokal/jaringan yang dapat mengakses.'; exit 0 }
$ngrok = Resolve-Tool 'ngrok.exe' 'C:\laragon\bin\ngrok\ngrok.exe'
if (-not $ngrok) { Stop-WithError 'ngrok.exe tidak ditemukan. Set path pada deploy/tunnel.config.json.' }
$ngrokConfig = $config['ngrok.yml']
if (-not $ngrokConfig) {
    $candidate = Join-Path $env:LOCALAPPDATA 'ngrok\ngrok.yml'
    if (Test-Path -LiteralPath $candidate) { $ngrokConfig = $candidate }
}
if (-not (Test-Port 4040)) {
    $args = "http $WebPort --log=`"$(Join-Path $logDir 'ngrok.log')`" --log-format=json"
    if ($ngrokConfig) { $args += " --config=`"$ngrokConfig`"" }
    Start-Detached $ngrok $args $deployDir 'ngrok' | Out-Null
    if (-not (Wait-Port 4040 25)) { Stop-WithError 'ngrok tidak membuka port lokal 4040; periksa authtoken dan log.' }
}
$url = $null
for ($i = 0; $i -lt 10 -and -not $url; $i++) { $url = Get-NgrokUrl; if (-not $url) { Start-Sleep -Seconds 1 } }
if (-not $url) { Stop-WithError 'URL publik tidak terbaca dari API ngrok.' }
Set-Content -LiteralPath (Join-Path $deployDir 'last-url.txt') -Value "$url/api"
Write-Host "`nAPI publik    : $url/api" -ForegroundColor Green
Write-Host 'Remote Config : isi api_base_url dengan URL di atas' -ForegroundColor DarkGray
Write-Host 'Hentikan      : .\start_tunnel.ps1 -Stop (MySQL tetap hidup)' -ForegroundColor DarkGray
