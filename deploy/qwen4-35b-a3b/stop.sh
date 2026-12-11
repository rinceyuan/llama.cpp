#!/usr/bin/env bash
set -euo pipefail

BASE="/home/j-zhangyiyuan/Qwen4-35B-A3B-UNCENSORED-GGUF"
PID_FILE="$BASE/logs/server.pid"

if [ -f "$PID_FILE" ]; then
  PID="$(cat "$PID_FILE" || true)"
  if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
    echo "Stopping server PID $PID..."
    kill "$PID" || true
    for _ in $(seq 1 20); do
      kill -0 "$PID" 2>/dev/null || break
      sleep 1
    done
    kill -9 "$PID" 2>/dev/null || true
  fi
  rm -f "$PID_FILE"
fi

pkill -f "$BASE/src/llama.cpp/build/bin/llama-server" 2>/dev/null || true
echo "Stopped."
