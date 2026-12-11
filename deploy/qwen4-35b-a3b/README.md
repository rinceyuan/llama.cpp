# Qwen4-35B-A3B deployment

This branch (`qwen4-35b-a3b-deploy`) is the exact source of the production
`llama-server` that serves `Qwen4-35B-A3B-UNCENSORED` (Q8_0 + separate MTP
draft GGUF, 1M context). It is stacked on `qwen4exp-perf`, which holds the
general changes meant for upstream; this branch only adds what is specific to
this deployment:

- `speculative : use top-k 20 for MTP draft sampling` (per-model tuning)
- `chat : optional generation prompt from a short conversation`
  (`LLAMA_GEN_PROMPT_SHORT`, a heuristic that holds for Qwen-style templates
  but not for every template)
- the scripts in this directory

## Layout on the host

```
$BASE=/home/j-zhangyiyuan/Qwen4-35B-A3B-UNCENSORED-GGUF
  Qwen4-35B-A3B-Q8_0.gguf          main model
  mtp-Qwen4-35B-A3B-Q8_0.gguf      MTP draft model (n_layer_nextn = 1)
  mmproj-Qwen4-35B-A3B-BF16.gguf   vision projector
  src/llama.cpp                    this repository
  scripts/                         copies of the scripts below
  logs/server.log                  current log, previous runs archived next to it
```

## Scripts

| script     | purpose |
|------------|---------|
| `build.sh` | CUDA 12.8 build (sm_86, NCCL when present) of llama-server, llama-cli, llama-bench, llama-quantize |
| `serve.sh` | the server command line; every setting can be overridden through the environment |
| `start.sh` | stops any running instance, archives the previous log (10 kept), starts `serve.sh` in the background and waits for `/health` |
| `stop.sh`  | stops the instance started by `start.sh` |
| `status.sh`| process, health and GPU memory |

## Main settings (`serve.sh` defaults)

- GPUs 2,3 (`CUDA_VISIBLE_DEVICES`), layer split 55/45, MTP draft on CUDA1
- `-c 1048576 -np 2 --kv-unified`, f16 K/V, `-b 4096 -ub 1024`, `--cache-ram 98304`
- MTP speculative decoding, `--spec-draft-n-max 2`, probabilistic draft sampling
- `--backend-sampling --no-tool-grammar --no-reasoning-preserve`, `--jinja --reasoning-format deepseek`
- sampling: temp 1.0, top-p 0.95, top-k 20, min-p 0
- `GLIBC_TUNABLES=glibc.malloc.hugetlb=1`, `LLAMA_GEN_PROMPT_SHORT=on`
- CPU threads pinned to NUMA node 1 (cores 12-23)

## Debug switches

- `LLAMA_KPOOL_VERIFY` check the kpool host mirror against a full rebuild
- `LLAMA_TOKENIZE_CACHE_VERIFY` check BPE cache hits against a fresh tokenization
- `LLAMA_GEN_PROMPT_VERIFY` check the generation prompt shortcut against the full computation
- `LLAMA_GEN_PROMPT_SHORT=shadow` compute both generation prompts, use the full one and log mismatches
