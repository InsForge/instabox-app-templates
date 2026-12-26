# Qwen4-35B-A3B with Strata

Serves Qwen4-35B-A3B using [Strata](https://github.com/Niko1221/Strata)'s native `.strata` engine (`q4_lite` main `strata` build), with MTP speculative decoding, vision support, a built-in browser chat UI, and OpenAI- and Anthropic-compatible APIs.

## Services

- **web** (`8080`): Open the service URL in a browser for the Strata chat UI at `/`, check readiness at `/health`, or call the OpenAI-compatible API (`/v1/models`, `/v1/chat/completions`, `/v1/responses`) and Anthropic-compatible Messages API (`/v1/messages`). Access is protected by InstaBox's private ingress.

## GPU allocation

- Requires **1 GPU** (`minCount: 1`, `maxCount: 1`) on `l4`, `rtx4090`, `rtx5090`, `a100`, or `pro6000`.
- Runs on a single GPU (`CUDA_VISIBLE_DEVICES=0`); multi-GPU allocations are not used by this recipe.
- Release smoke test target: `1 x l4` (first listed GPU type in `template.yaml`).

## Persistent data and first start

All runtime state is stored under the persistent `strata` data directory (`INSTABOX_DATA_DIR/strata`), including:

- `Strata-data/`: downloaded checkpoints, PLE n-gram table, dense-half conversion cache, and conversation cache
- `install/`, `state/`, `config/`, `home/`: Strata presets, run configs, and logs

On first launch, `strata launch` downloads and verifies the pinned Qwen4-35B-A3B `Compact` `.strata` checkpoint (~15.3 GB), the PLE n-gram table (~11.5 GB, kept in host RAM), the MTP drafter (~0.38 GB), and the Vision shard (~0.89 GB), and performs the one-time dense-half preparation. Subsequent starts reuse the prepared files and preset without re-downloading.

## Configuration

Optional environment variables:

- `STRATA_MODEL`: Qwen4-35B-A3B build to launch (default `Compact`; also supports `Balanced` and `Ultra` on larger GPUs).
- `STRATA_CONTEXT`: Context length in tokens (default `131072`).
- `STRATA_ALLOWED_HOSTS`: More host names Strata answers to, comma-separated. The app's published InstaBox host is added to it.

## Upstream pins and licenses

- Strata Terminal: [`v0.2.37` (`strata-control` `0.1.89`)](https://github.com/Niko1221/Strata/releases/tag/v0.2.37) — MIT License
- Strata Qwen4 engine: [`v0.2.37` (`strata-q4-lite` `0.1.89`, CUDA 12)](https://github.com/Niko1221/Strata/releases/tag/v0.2.37) — MIT License (bundles NVIDIA CUDA runtime libraries under NVIDIA's redistributable license)
- Model weights: [`strata-engine/Qwen4-35B-A3B-Strata`](https://huggingface.co/strata-engine/Qwen4-35B-A3B-Strata) — Apache-2.0
