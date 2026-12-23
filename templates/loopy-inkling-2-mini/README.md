# Inkling 2 Mini with Loopy

Serves **Inkling 2 Mini** (`NVFP4`) with the **DSpark** speculative assistant (`--assistant inkling2-mini-dspark --spec mtp`) using [Loopy](https://github.com/itsthecsguy/loopy), a self-hosted Rust + CUDA inference engine with a browser chat UI (`/`), health/readiness endpoints (`/health`, `/ready`), and OpenAI (`/v1/models`, `/v1/chat/completions`, `/v1/completions`) + Anthropic (`/v1/messages`) compatible APIs on port `8080`.

## Upstream & Performance

- Upstream repository: [itsthecsguy/loopy](https://github.com/itsthecsguy/loopy) (`71` stars at submission, pinned commit `a0be70df68a5d0f7ae94386f4730a6395aa1dca5`, built from source against the box CUDA toolkit with `LOOPY_CUDA_ARCHS=120a`)
- Target model weights: `inkling2-mini` (`ggml-org/Inkling-2-Mini-GGUF`, `Inkling-2-Mini-NVFP4.gguf`, 16.42 GiB, pinned revision `0bdc580634ceac4c4d921f452777bf44228de9af`, SHA-256 verified by `loopy pull`)
- Speculative assistant weights: `inkling2-mini-dspark` (`unsloth/Inkling-2-Mini-GGUF`, `dspark-Inkling-2-Mini-Q8_0.gguf`, 0.47 GiB, pinned revision `8078d149286eec7193795413b9e0643da6d11fa1`, SHA-256 verified by `loopy pull`)

Best measured upstream performance on **one RTX 5090 (CUDA)** reported in [itsthecsguy/loopy](https://github.com/itsthecsguy/loopy#benchmark-gains):

| Metric | Loopy | vs llama.cpp |
| --- | ---: | ---: |
| Best decode (DSpark, `--spec mtp --assistant`) | **304.9 tok/s** | 2.41x |
| Prefill (`pp2048`) | **20,026 tok/s** | 3.08x |
| Continuous batch (`B=16`) | **1,217 tok/s** | 3.75x |

## GPU Allocation & Persistence

- Requests a single Blackwell NVIDIA GPU (`minCount: 1`, `maxCount: 1`) from `rtx5090` or `pro6000` for native `sm_120a` NVFP4 execution.
- `build.sh` downloads and SHA-256 verifies pinned `itsthecsguy/loopy` source (`a0be70df68a5d0f7ae94386f4730a6395aa1dca5`) and Rust `1.88.0`, builds `loopy-cli` in release mode against the machine's CUDA toolkit, and installs the `loopy` binary into `$INSTABOX_ARTIFACT_DIR`.
- `start.sh` stores both downloaded GGUF weights (`$INSTABOX_DATA_DIR/loopy/models`) and packed weight caches (`$INSTABOX_DATA_DIR/loopy/.cache`) under `$INSTABOX_DATA_DIR` so restarts skip re-downloading. Honors `HF_ENDPOINT` when set.

## Environment Overrides

- `LOOPY_CTX_SIZE`: context window size in tokens (default `16384`)
- `LOOPY_PARALLEL`: number of concurrent request slots (default `1`)
- `LOOPY_API_KEY`: optional bearer / `x-api-key` secret for `/v1/*` and `/metrics`

## Licenses

- Loopy engine and server: MIT OR Apache-2.0 (`itsthecsguy/loopy`)
- Inkling 2 Mini and DSpark weights (`ggml-org/Inkling-2-Mini-GGUF`, `unsloth/Inkling-2-Mini-GGUF`): see the upstream Hugging Face model cards for weight terms
