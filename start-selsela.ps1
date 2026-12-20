# Selsela one-click demo launcher: seed + backend + emulator + install + open.
$ErrorActionPreference = 'Continue'
Set-Location $PSScriptRoot
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$apk = 'build\app\outputs\flutter-apk\app-debug.apk'

Write-Host '== 1/5 Building APK if needed (before emulator, to save RAM) =='
if (-not (Test-Path $apk)) {
    flutter build apk --debug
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

Write-Host '== 4/5 Launching emulator if needed =='
$devices = & $adb devices
if ($devices -notmatch 'emulator-\d+\s+device') {
    Start-Process "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -ArgumentList '-avd Medium_Phone_API_37.0 -no-snapshot-load'
}
& $adb wait-for-device
while (((& $adb shell getprop sys.boot_completed 2>$null) -join '').Trim() -ne '1') {
    Start-Sleep -Seconds 5
}
Start-Sleep -Seconds 20

Write-Host '== 5/5 Installing and opening the app =='
& $adb install -r $apk
& $adb shell am force-stop com.selsela.selsela
& $adb shell am start -n com.selsela.selsela/.MainActivity

Write-Host ''
Write-Host 'Done. Login: demo@selsela.app / Demo1234'
Read-Host 'Press Enter to close'
