# Qwen4-35B-A3B with Project Maya

Serves **Qwen4-35B-A3B** (`UD-Q4_K_M`) using [Project Maya](https://github.com/Ajay9o9/project-maya) with RadixArk DFlash2 block speculative decoding (`--dflash`, `--spec 8`), direct-IO per-layer n-gram embedding tables (`--ple-gguf`, `--ple-io direct`), automatic VRAM expert caching (`--expert-cache auto`), and INT8 KV cache (`--kv int8`).

Exposes Project Maya's browser chat UI (`/`), health endpoint (`/health`), OpenAI-compatible API (`/v1/models`, `/v1/chat/completions`), and Anthropic-compatible API (`/v1/messages`) on port `8080`.

## Upstream & Performance

- Upstream repository: [Ajay9o9/project-maya](https://github.com/Ajay9o9/project-maya) (pinned commit `df4db0351a9a02f346fef3ec0f3cd2dc3b05c50e`)
- Model weights: [unsloth/Qwen4-35B-A3B-GGUF](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF) (`UD-Q4_K_M` shards + `MTP/dflash-Qwen4-35B-A3B-Q8_0.gguf`, pinned revision `3260a77d6f04ad2a5b227b1915b6a1d148140fad`)

Upstream benchmarks reported in [Ajay9o9/project-maya](https://github.com/Ajay9o9/project-maya) (`maya.py --bench`, 3 greedy 256-token answers after warmup, 16K context, INT8 KV, `UD-Q4_K_M` with DFlash2 `--spec 8`):

| Hardware | Decode | Prompt 2K / 8K | Draft acceptance | Experts in VRAM |
| --- | --- | --- | --- | --- |
| RTX PRO 6000 Blackwell 96 GB | 349.9 tok/s | 5,056 / 6,518 tok/s | 70% | 10,240 / 10,240 |
| RTX 3090 24 GB | 204.5 tok/s | 2,307 / 3,012 tok/s | 69% | 9,854 / 10,240 |

## GPU Allocation & Persistence

- Requests a single NVIDIA GPU (`minCount: 1`, `maxCount: 1`) from `l4`, `rtx4090`, `rtx5090`, `a100`, or `pro6000`.
- `start.sh` writes an expert-cache profile into the pack (`tools/make_profile.py`) and passes `--expert-profile`: the engine's speculative verify needs one, and upstream ships none for Qwen4. On a 24 GB GPU (`l4`, `rtx4090`) about 7,000 of the 10,240 experts fit in VRAM and the rest are computed on the CPU, so decode is slower than on a larger GPU.
- `build.sh` compiles the native CUDA `maya` engine (`CMAKE_CUDA_ARCHITECTURES="80;86;89;120"`) and installs a self-contained Python 3.13 runtime into `$INSTABOX_ARTIFACT_DIR`.
- `start.sh` downloads and SHA-256 verifies the GGUF shards and DFlash2 drafter (~33.2 GiB total) into `$INSTABOX_DATA_DIR/maya/models/`, indexes the pack once under `$INSTABOX_DATA_DIR/maya/pack/`, and writes `$INSTABOX_DATA_DIR/maya/maya-qwen4.json`. Model weights and indexed packs persist across restarts.

## Environment Overrides

- `MAYA_MAX_CTX`: KV/state context length (default `65536`)
- `MAYA_KV`: KV cache format (`int8`, `fp16`, `q4_0`, `k8v4`; default `int8`)
- `MAYA_PLE_IO`: PLE n-gram table I/O mode (`direct` or `mmap`; default `direct`)
- `MAYA_SPEC`: speculative window size for DFlash2 (default `8`)

## Licenses

- Project Maya engine and server: MIT License (`Ajay9o9/project-maya`)
- Qwen4-35B-A3B weights (`unsloth/Qwen4-35B-A3B-GGUF`) and DFlash2 drafter: Apache-2.0
