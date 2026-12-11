#!/usr/bin/env bash
set -euo pipefail

BASE="/home/j-zhangyiyuan/Qwen4-35B-A3B-UNCENSORED-GGUF"
BIN="$BASE/src/llama.cpp/build/bin/llama-server"
MODEL="$BASE/Qwen4-35B-A3B-Q8_0.gguf"
DFLASH2_MODEL="$BASE/dflash2/Qwen4-35B-A3B-Dflash2-BF16.gguf"
MTP_MODEL="$BASE/mtp-Qwen4-35B-A3B-Q8_0.gguf"
MMPROJ="$BASE/mmproj-Qwen4-35B-A3B-BF16.gguf"

export CUDA_VISIBLE_DEVICES="${CUDA_VISIBLE_DEVICES:-2,3}"
# large host allocations (context checkpoints, prompt cache) on transparent huge pages: far fewer page faults
export GLIBC_TUNABLES="${GLIBC_TUNABLES:-glibc.malloc.hugetlb=1}"
# compute the generation prompt from a short conversation instead of re-rendering the whole history (off|shadow|on)
export LLAMA_GEN_PROMPT_SHORT="${LLAMA_GEN_PROMPT_SHORT:-on}"
HOST="${HOST:-0.0.0.0}"
PORT="${PORT:-8012}"
CTX_SIZE="${CTX_SIZE:-1048576}"
PARALLEL="${PARALLEL:-2}"
KV_UNIFIED="${KV_UNIFIED:-1}"
BATCH_SIZE="${BATCH_SIZE:-4096}"
UBATCH_SIZE="${UBATCH_SIZE:-1024}"
CACHE_RAM="${CACHE_RAM:-98304}"
CACHE_TYPE_K="${CACHE_TYPE_K:-f16}"
CACHE_TYPE_V="${CACHE_TYPE_V:-f16}"
DRAFT_CACHE_TYPE_K="${DRAFT_CACHE_TYPE_K:-f16}"
DRAFT_CACHE_TYPE_V="${DRAFT_CACHE_TYPE_V:-f16}"
DRAFT_UBATCH="${DRAFT_UBATCH:-512}"
SPLIT_MODE="${SPLIT_MODE:-layer}"
TENSOR_SPLIT="${TENSOR_SPLIT:-55,45}"
SPEC_MODE="${SPEC_MODE:-mtp}"
DFLASH2_DRAFT_MAX="${DFLASH2_DRAFT_MAX:-7}"
MTP_DRAFT_MAX="${MTP_DRAFT_MAX:-2}"
MTP_DRAFT_P_MIN="${MTP_DRAFT_P_MIN:-0.0}"
SPEC_DRAFT_SAMPLING="${SPEC_DRAFT_SAMPLING:-probabilistic}"
SPEC_DRAFT_DEVICE="${SPEC_DRAFT_DEVICE:-CUDA1}"
ENGRAM_ON_CPU="${ENGRAM_ON_CPU:-0}"
LOAD_MODE="${LOAD_MODE:-none}"
ENABLE_VISION="${ENABLE_VISION:-1}"
MMPROJ_OFFLOAD="${MMPROJ_OFFLOAD:-1}"
IMAGE_MIN_TOKENS="${IMAGE_MIN_TOKENS:-1024}"
NO_REASONING_PRESERVE="${NO_REASONING_PRESERVE:-1}"
BACKEND_SAMPLING="${BACKEND_SAMPLING:-1}"
NO_TOOL_GRAMMAR="${NO_TOOL_GRAMMAR:-1}"
NUMA_NODE="${NUMA_NODE:-1}"
THREADS="${THREADS:-12}"
THREADS_BATCH="${THREADS_BATCH:-12}"
ALIAS="${ALIAS:-Qwen4-35B-A3B-Uncensored}"

EXTRA_ARGS=()
if [ "$KV_UNIFIED" = "1" ]; then
  EXTRA_ARGS+=(--kv-unified)
fi

if [ -n "$TENSOR_SPLIT" ] && [ "$TENSOR_SPLIT" != "none" ] && [ "$SPLIT_MODE" != "tensor" ]; then
  EXTRA_ARGS+=(-ts "$TENSOR_SPLIT")
fi

if [ "$ENGRAM_ON_CPU" = "1" ]; then
  EXTRA_ARGS+=(-ot "per_layer_token_embd=CPU" -lm "$LOAD_MODE" -lzm off)
else
  EXTRA_ARGS+=(-lm "$LOAD_MODE" -lzm off)
fi

if [ "$ENABLE_VISION" = "1" ] && [ -f "$MMPROJ" ]; then
  EXTRA_ARGS+=(--mmproj "$MMPROJ" --image-min-tokens "$IMAGE_MIN_TOKENS")
  if [ "$MMPROJ_OFFLOAD" = "0" ]; then
    EXTRA_ARGS+=(--no-mmproj-offload)
  fi
else
  EXTRA_ARGS+=(--no-mmproj)
fi

if [ "$NO_REASONING_PRESERVE" = "1" ]; then
  EXTRA_ARGS+=(--no-reasoning-preserve)
fi

if [ "$BACKEND_SAMPLING" = "1" ]; then
  EXTRA_ARGS+=(--backend-sampling)
fi

if [ "$NO_TOOL_GRAMMAR" = "1" ]; then
  EXTRA_ARGS+=(--no-tool-grammar)
fi

case "$SPEC_MODE" in
  dflash2)
    if [ -f "$DFLASH2_MODEL" ]; then
      EXTRA_ARGS+=(--spec-type draft-dflash2 --spec-draft-model "$DFLASH2_MODEL" --spec-draft-n-max "$DFLASH2_DRAFT_MAX" -ctkd "$DRAFT_CACHE_TYPE_K" -ctvd "$DRAFT_CACHE_TYPE_V" --spec-draft-n-ubatch "$DRAFT_UBATCH")
    fi
    ;;
  mtp)
    if [ -f "$MTP_MODEL" ]; then
      EXTRA_ARGS+=(--spec-type draft-mtp --spec-draft-model "$MTP_MODEL" --spec-draft-n-max "$MTP_DRAFT_MAX" --spec-draft-p-min "$MTP_DRAFT_P_MIN" --spec-draft-sampling "$SPEC_DRAFT_SAMPLING" -ctkd "$DRAFT_CACHE_TYPE_K" -ctvd "$DRAFT_CACHE_TYPE_V" --spec-draft-n-ubatch "$DRAFT_UBATCH")
      if [ -n "$SPEC_DRAFT_DEVICE" ]; then
        EXTRA_ARGS+=(-devd "$SPEC_DRAFT_DEVICE")
      fi
    fi
    ;;
  none)
    ;;
  *)
    echo "Unknown SPEC_MODE: $SPEC_MODE (expected dflash2|mtp|none)" >&2
    exit 1
    ;;
esac

CMD=(
  "$BIN"
  -m "$MODEL"
  --alias "$ALIAS"
  --host "$HOST"
  --port "$PORT"
  -ngl 999
  -sm "$SPLIT_MODE"
  -fit off
  -c "$CTX_SIZE"
  -np "$PARALLEL"
  -b "$BATCH_SIZE"
  -ub "$UBATCH_SIZE"
  -cb
  -fa on
  -ctk "$CACHE_TYPE_K"
  -ctv "$CACHE_TYPE_V"
  --cache-ram "$CACHE_RAM"
  -t "$THREADS"
  -tb "$THREADS_BATCH"
  --jinja
  --reasoning-format deepseek
  --temp 1.0
  --top-p 0.95
  --top-k 20
  --min-p 0.0
  --metrics
  --slots
  "${EXTRA_ARGS[@]}"
)

if [ -n "$NUMA_NODE" ] && command -v numactl >/dev/null 2>&1; then
  exec numactl --cpunodebind="$NUMA_NODE" --membind="$NUMA_NODE" "${CMD[@]}" --numa numactl
elif [ "$NUMA_NODE" = "1" ] && command -v taskset >/dev/null 2>&1; then
  exec taskset -c 12-23 "${CMD[@]}"
else
  exec "${CMD[@]}"
fi
