# Start server, ngrok, and Flutter app for Mailhooks demo.
# Run from project root: .\start_all.ps1
# Requires: Node, Flutter in PATH. ngrok path is set below.
# To stop: close the Server and ngrok windows; press Ctrl+C here to stop Flutter.

$ProjectRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Get-Location }
$ServerPath = Join-Path $ProjectRoot "server"
# ngrok location (change if you move the folder)
$NgrokExe = "C:\Users\DELL\Downloads\ngrok-v3-stable-windows-amd64\ngrok.exe"

Write-Host "AI Phishing Detector - Starting server, ngrok, and Flutter..." -ForegroundColor Cyan
Write-Host ""

# 1. Start Node server in a new window (keeps running)
Write-Host "[1/3] Starting backend server (port 3000) in new window..."
Start-Process powershell -ArgumentList @(
  "-NoExit",
  "-Command",
  "Set-Location '$ServerPath'; Write-Host 'Server running - close this window to stop' -ForegroundColor Green; npm start"
)
Start-Sleep -Seconds 3

# 2. Start ngrok in a new window (keeps tunnel open)
Write-Host "[2/3] Starting ngrok tunnel in new window..."
if (-not (Test-Path $NgrokExe)) {
  Write-Host "WARNING: ngrok not found at $NgrokExe - edit start_all.ps1 and set NgrokExe, or add ngrok to PATH." -ForegroundColor Yellow
}
Start-Process powershell -ArgumentList @(
  "-NoExit",
  "-Command",
  "Write-Host 'ngrok - copy the HTTPS URL to Mailhooks webhook if needed' -ForegroundColor Yellow; & '$NgrokExe' http 3000"
)
Start-Sleep -Seconds 4

# 3. Run Flutter app in this window
Write-Host "[3/3] Running Flutter app..."
Write-Host ""
Set-Location $ProjectRoot
flutter run
