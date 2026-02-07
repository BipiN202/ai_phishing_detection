#!/bin/bash
# Start server, ngrok, and Flutter app for Mailhooks demo.
# Run from project root: ./start_all.sh
# Requires: Node, ngrok, Flutter in PATH.

set -e
PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"
SERVER_PATH="$PROJECT_ROOT/server"

echo "AI Phishing Detector - Starting server, ngrok, and Flutter..."
echo ""

# 1. Start Node server in background
echo "[1/3] Starting backend server (port 3000)..."
(cd "$SERVER_PATH" && npm start) &
SERVER_PID=$!
sleep 3

# 2. Start ngrok in background (optional: use nohup so it survives)
echo "[2/3] Starting ngrok tunnel..."
ngrok http 3000 &
NGROK_PID=$!
sleep 4

# Trap: kill server and ngrok when script exits (e.g. Ctrl+C after flutter run)
cleanup() {
  echo ""
  echo "Stopping server (PID $SERVER_PID) and ngrok (PID $NGROK_PID)..."
  kill $SERVER_PID 2>/dev/null || true
  kill $NGROK_PID 2>/dev/null || true
  exit 0
}
trap cleanup INT TERM

# 3. Run Flutter app in foreground
echo "[3/3] Running Flutter app..."
echo ""
cd "$PROJECT_ROOT"
flutter run

# After flutter run exits, cleanup
cleanup
