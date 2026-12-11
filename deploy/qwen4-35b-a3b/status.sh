#!/usr/bin/env bash
set -euo pipefail
PORT="${PORT:-8012}"
ps -ef | grep -E "Qwen4-35B-A3B-UNCENSORED-GGUF.*llama-server" | grep -v grep || echo "Not running"
curl -sS "http://127.0.0.1:${PORT}/health" && echo "" || true
nvidia-smi --query-gpu=index,name,memory.used,memory.total,utilization.gpu --format=csv,noheader
