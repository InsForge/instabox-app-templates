# Qwen4-35B-A3B with Loopy

Serves **Qwen4-35B-A3B** (`Q4_K_M`) using [Loopy](https://github.com/itsthecsguy/loopy), a self-hosted Rust + CUDA inference engine with built-in speculative decoding, a browser chat UI (`/`), health/readiness endpoints (`/health`, `/ready`), and OpenAI (`/v1/models`, `/v1/chat/completions`, `/v1/completions`) + Anthropic (`/v1/messages`) compatible APIs on port `8080`.

## Upstream & Performance

- Upstream repository: [itsthecsguy/loopy](https://github.com/itsthecsguy/loopy) (`71` stars at submission, pinned commit `a0be70df68a5d0f7ae94386f4730a6395aa1dca5`, built from source against the box CUDA toolkit with `LOOPY_CUDA_ARCHS=80,120a`)
- Model weights: `qwen4-35b` (`bartowski/Qwen4-35B-A3B-GGUF`, `Qwen4-35B-A3B-Q4_K_M.gguf`, 34.75 GiB, pinned revision `beca70cfdea28322e3ed11e224848936fb0ccfc6`, SHA-256 verified by `loopy pull`)

Best measured upstream performance on **one RTX 5090 (CUDA)** reported in [itsthecsguy/loopy](https://github.com/itsthecsguy/loopy#benchmark-gains):

| Metric | Loopy | vs llama.cpp | vs Ollama |
| --- | ---: | ---: | ---: |
| Best decode (DFlash2, 3x3,000-tok greedy) | **713.4 tok/s** | 3.56x | 3.49x |
| Single-user decode (built-in MTP, 4-prompt) | **504.6 tok/s** | 2.51x | 2.47x |
| Prefill (`pp2048`) | **14,720 tok/s** | 2.12x | n/a |
| Continuous batch (`B=16`) | **1,373 tok/s** | 2.72x | n/a |

## GPU Allocation & Persistence

- Requests a single NVIDIA GPU (`minCount: 1`, `maxCount: 1`) from `rtx5090`, `a100`, or `pro6000`.
- `build.sh` downloads and SHA-256 verifies pinned `itsthecsguy/loopy` source (`a0be70df68a5d0f7ae94386f4730a6395aa1dca5`) and Rust `1.88.0`, builds `loopy-cli` in release mode against the machine's CUDA toolkit, and installs the `loopy` binary into `$INSTABOX_ARTIFACT_DIR`.
- `start.sh` stores both downloaded GGUF weights (`$INSTABOX_DATA_DIR/loopy/models`) and packed weight caches (`$INSTABOX_DATA_DIR/loopy/.cache`) under `$INSTABOX_DATA_DIR` so restarts skip re-downloading. Honors `HF_ENDPOINT` when set.

## Environment Overrides

- `LOOPY_CTX_SIZE`: context window size in tokens (default `16384`)
- `LOOPY_PARALLEL`: number of concurrent request slots (default `1`)
- `LOOPY_API_KEY`: optional bearer / `x-api-key` secret for `/v1/*` and `/metrics`

## Licenses

- Loopy engine and server: MIT OR Apache-2.0 (`itsthecsguy/loopy`)
- Qwen4-35B-A3B weights (`bartowski/Qwen4-35B-A3B-GGUF`): see the upstream Hugging Face model card for weight terms
