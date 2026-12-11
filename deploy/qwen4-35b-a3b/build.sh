#!/usr/bin/env bash
set -euo pipefail

BASE="/home/j-zhangyiyuan/Qwen4-35B-A3B-UNCENSORED-GGUF"
SRC="$BASE/src/llama.cpp"
BUILD="$SRC/build"
NCCL_DST="$BASE/deps/nccl"

export PATH="/usr/local/cuda-12.8/bin:$PATH"
export CUDACXX="/usr/local/cuda-12.8/bin/nvcc"

if [ -f "$BUILD/CMakeCache.txt" ] && ! grep -q "$SRC" "$BUILD/CMakeCache.txt"; then
  rm -rf "$BUILD"
fi

NCCL_ARGS=()
if [ -f "$NCCL_DST/include/nccl.h" ] && [ -f "$NCCL_DST/lib/libnccl.so.2" ]; then
  NCCL_ARGS+=(
    -DGGML_CUDA_NCCL=ON
    -DNCCL_INCLUDE_DIR="$NCCL_DST/include"
    -DNCCL_LIBRARY="$NCCL_DST/lib/libnccl.so.2"
    -DCMAKE_BUILD_RPATH="$NCCL_DST/lib:/usr/local/cuda-12.8/lib64"
  )
fi

cmake -S "$SRC" -B "$BUILD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER_LAUNCHER=ccache \
  -DCMAKE_CXX_COMPILER_LAUNCHER=ccache \
  -DCMAKE_CUDA_COMPILER_LAUNCHER=ccache \
  -DGGML_CUDA=ON \
  -DCMAKE_CUDA_ARCHITECTURES=86 \
  -DGGML_CUDA_FA_ALL_QUANTS=ON \
  -DGGML_CUDA_GRAPHS=ON \
  -DGGML_NATIVE=ON \
  -DLLAMA_OPENSSL=ON \
  -DBUILD_SHARED_LIBS=OFF \
  "${NCCL_ARGS[@]}"

cmake --build "$BUILD" -j "$(nproc)" --target llama-server llama-cli llama-bench llama-quantize
echo "=== BUILD COMPLETE ==="
ls -lh "$BUILD/bin/"{llama-server,llama-cli,llama-bench,llama-quantize}
