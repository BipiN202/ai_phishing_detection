# Start server, ngrok, and Flutter app for Mailhooks demo.
# Run from project root: .\start_all.ps1
# Requires: Node, Flutter in PATH. ngrok path is set below.
# To stop: close the Server and ngrok windows; press Ctrl+C here to stop Flutter.

$ProjectRoot = if ($PSScriptRoot) { $PSScriptRoot } else { Get-Location }
$ServerPath = Join-Path $ProjectRoot "server"
$ModelPkl = Join-Path $ProjectRoot "model_artifacts\best_lgb_model.pkl"
# ngrok location (change if you move the folder)
$NgrokExe = "C:\Users\DELL\Downloads\ngrok-v3-stable-windows-amd64\ngrok.exe"

Write-Host "AI Phishing Detector - Starting server, ngrok, and Flutter..." -ForegroundColor Cyan
Write-Host ""

# 0. Ensure Python ML artifacts exist (Node calls http://localhost:5000/predict)
$TrainScript = Join-Path $ProjectRoot "model_training\quick_train_server_ml.py"
if (-not (Test-Path $ModelPkl)) {
  Write-Host "[0] Server ML model not found. Training quick LightGBM pipeline (one-time)..." -ForegroundColor Yellow
  Push-Location $ProjectRoot
  $trained = $false
  if (Get-Command python -ErrorAction SilentlyContinue) {
    python $TrainScript
    if ($LASTEXITCODE -eq 0) { $trained = $true }
  }
  if (-not $trained -and (Get-Command py -ErrorAction SilentlyContinue)) {
    py -3 $TrainScript
    if ($LASTEXITCODE -eq 0) { $trained = $true }
  }
  Pop-Location
  if (-not $trained) {
    Write-Host "Python 3 required. Install Python, then:" -ForegroundColor Red
    Write-Host "  pip install -r server/requirements.txt" -ForegroundColor Red
    Write-Host "  python model_training/quick_train_server_ml.py" -ForegroundColor Red
    exit 1
  }
}

# 0b. Python ML inference service (port 5000) — must be up before / after Node; Node will retry per request
Write-Host "[0b] Starting Python ML service (port 5000) in new window..."
$MlCmd = @"
Set-Location '$ServerPath'
Write-Host 'ML service (Flask) - close this window to stop' -ForegroundColor Cyan
pip install -q -r requirements.txt 2>`$null
if (Get-Command python -ErrorAction SilentlyContinue) { python ml_service.py } else { py -3 ml_service.py }
"@
Start-Process powershell -ArgumentList @("-NoExit", "-Command", $MlCmd)
Start-Sleep -Seconds 4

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
