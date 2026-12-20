# Selsela tablet demo launcher: seed + backend + USB tunnel (adb reverse) + install + open.
# Use this on defense morning instead of start-selsela.bat when presenting from the tablet.
# NOTE: the USB tunnel dies whenever the cable is unplugged or the tablet/laptop restarts.
# If the app suddenly cannot reach the server, just run this file again.
$ErrorActionPreference = 'Continue'
Set-Location $PSScriptRoot
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$tabletApk = 'selsela-tablet.apk'

Write-Host '== 1/5 Building tablet APK if needed =='
if (-not (Test-Path $tabletApk)) {
    flutter build apk --debug --dart-define=API_BASE_URL=http://localhost:3000
    Copy-Item 'build\app\outputs\flutter-apk\app-debug.apk' $tabletApk
}

Write-Host '== 2/5 Seeding demo data =='
Push-Location backend
npm run seed
Pop-Location

Write-Host '== 3/5 Starting backend if not running =='
$backendUp = $false
try {
    Invoke-RestMethod -Uri 'http://localhost:3000/health' -TimeoutSec 2 | Out-Null
    $backendUp = $true
} catch { }
if (-not $backendUp) {
    Start-Process powershell -ArgumentList '-NoExit', '-Command', "Set-Location '$PSScriptRoot\backend'; npm start"
    for ($i = 0; $i -lt 15; $i++) {
        Start-Sleep -Seconds 2
        try {
            Invoke-RestMethod -Uri 'http://localhost:3000/health' -TimeoutSec 2 | Out-Null
            $backendUp = $true
            break
        } catch { }
    }
}
Write-Host "Backend up: $backendUp"

Write-Host '== 4/5 Waiting for the tablet over USB =='
$serial = $null
for ($i = 0; $i -lt 24; $i++) {
    foreach ($line in (& $adb devices)) {
        if ($line -match '^(\S+)\s+device$' -and $Matches[1] -notmatch '^emulator-') {
            $serial = $Matches[1]
        }
    }
    if ($serial) { break }
    Write-Host 'Tablet not seen yet: unlock it, allow USB debugging, choose File transfer, use a data cable...'
    Start-Sleep -Seconds 5
}
if (-not $serial) {
    Write-Host 'STOP: tablet not found after 2 minutes. Fix the cable/debugging prompt, then run this file again.'
    Read-Host 'Press Enter to close'
    exit 1
}
Write-Host "Tablet: $serial"

Write-Host '== 5/5 USB tunnel + install + open =='
& $adb -s $serial reverse tcp:3000 tcp:3000
& $adb -s $serial reverse --list
& $adb -s $serial install -r $tabletApk
& $adb -s $serial shell am force-stop com.selsela.selsela
& $adb -s $serial shell am start -n com.selsela.selsela/.MainActivity

Write-Host ''
Write-Host 'Done. Login: demo@selsela.app / Demo1234'
Write-Host 'Keep the USB cable connected during the demo - it carries the server connection.'
Write-Host 'If the cable is unplugged, reconnect and run this file again.'
Read-Host 'Press Enter to close'
