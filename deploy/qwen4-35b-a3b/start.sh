#!/usr/bin/env bash
set -euo pipefail

BASE="/home/j-zhangyiyuan/Qwen4-35B-A3B-UNCENSORED-GGUF"
LOG="$BASE/logs/server.log"
PID_FILE="$BASE/logs/server.pid"
PORT="${PORT:-8012}"

"$BASE/scripts/stop.sh" >/dev/null 2>&1 || true

# keep the previous run's log for troubleshooting instead of overwriting it, the 10 newest are kept
if [ -s "$LOG" ]; then
  mv "$LOG" "$LOG.$(date +%Y%m%d-%H%M%S)"
  ls -1t "$LOG".2* 2>/dev/null | tail -n +11 | xargs -r rm -f
fi

nohup "$BASE/scripts/serve.sh" > "$LOG" 2>&1 < /dev/null &
PID=$!
echo "$PID" > "$PID_FILE"
echo "Started llama-server PID=$PID on port $PORT (log: $LOG)"

for i in $(seq 1 120); do
  if ! kill -0 "$PID" 2>/dev/null; then
    echo "ERROR: server exited early. Last 40 log lines:" >&2
    tail -n 40 "$LOG" >&2
    exit 1
  fi
  if curl -fsS "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
    echo "READY after ${i}s"
    exit 0
  fi
  sleep 1
done

echo "ERROR: timed out waiting for /health" >&2
tail -n 40 "$LOG" >&2
exit 1
