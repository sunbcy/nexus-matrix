#!/usr/bin/env bash
# ============================================================
# Nexus Matrix backend startup script (macOS / Linux)
# Equivalent to start_backend.ps1 on Windows
# Usage:
#   cd backend && ./start_backend.sh
# Notes:
#   - Stops only this project's backend via PID file + port/cmd check
#   - Starts detached in background; survives terminal close
#   - Logs to backend.log
#   - Follows logs live; Ctrl+C stops viewing, backend keeps running
#   - Re-view logs: tail -f backend.log
#   - Stop backend: kill $(cat backend/nexus-backend.pid)
# ============================================================

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

VENV_PY="$SCRIPT_DIR/venv/bin/python3"
LOG_PATH="$SCRIPT_DIR/backend.log"
PID_FILE="$SCRIPT_DIR/nexus-backend.pid"
BACKEND_PORT="${BACKEND_PORT:-8010}"

is_nexus_backend() {
  local p="$1" cmd cwd
  cmd="$(ps -p "$p" -o command= 2>/dev/null || true)"
  [[ "$cmd" == *"main.py"* ]] || return 1
  cwd="$(lsof -a -p "$p" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -1)"
  [[ "$cwd" == "$SCRIPT_DIR" || "$cmd" == *"$SCRIPT_DIR"* ]]
}

stop_nexus_backend() {
  local p
  if [[ -f "$PID_FILE" ]]; then
    p="$(cat "$PID_FILE" 2>/dev/null || true)"
    if [[ "$p" =~ ^[0-9]+$ ]] && kill -0 "$p" 2>/dev/null && is_nexus_backend "$p"; then
      echo "Stopping old instance: $p"
      kill "$p" 2>/dev/null || true
      sleep 2
    fi
  fi
  for p in $(lsof -nP -iTCP:"$BACKEND_PORT" -sTCP:LISTEN -t 2>/dev/null || true); do
    if is_nexus_backend "$p"; then
      echo "Stopping old instance on $BACKEND_PORT: $p"
      kill "$p" 2>/dev/null || true
    fi
  done
  rm -f "$PID_FILE"
}

export NEXUS_API_KEY="${NEXUS_API_KEY:-Xz2lZyHjnAuYCzR_cPffdsaEdcIAYQcB7CHzfm428bw}"
export STATIC_DIR="${STATIC_DIR:-$SCRIPT_DIR/../frontend/dist}"
export PYTHONUTF8=1
export LANG="${LANG:-en_US.UTF-8}"

stop_nexus_backend

if [ ! -x "$VENV_PY" ]; then
  echo "venv not found, creating..."
  python3 -m venv "$SCRIPT_DIR/venv"
  "$SCRIPT_DIR/venv/bin/pip" install -r "$SCRIPT_DIR/requirements.txt" -q
fi

echo "Starting backend (log -> $LOG_PATH)..."
nohup "$VENV_PY" main.py > "$LOG_PATH" 2>&1 &
BACKEND_PID=$!
echo "$BACKEND_PID" > "$PID_FILE"
echo "Backend PID=$BACKEND_PID"

sleep 8
if curl -fsS "http://127.0.0.1:8010/api/health" >/dev/null 2>&1; then
  echo "Health check: OK"
else
  echo "Health check not passed (may still be starting), recent log:"
  tail -n 20 "$LOG_PATH"
fi

echo ""
echo "===== Live log (Ctrl+C stops viewing, backend keeps running) ====="
exec tail -F "$LOG_PATH"
