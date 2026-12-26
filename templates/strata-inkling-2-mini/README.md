# Inkling 2 Mini with Strata

Serves Thinking Machines' Inkling 2 Mini using [Strata](https://github.com/Niko1221/Strata)'s native `.strata` engine (`strata-inkling`), with DFlash-2 speculative decoding, vision support, a built-in browser chat UI, and OpenAI- and Anthropic-compatible APIs.

## Services

- **web** (`8080`): Open the service URL in a browser for the Strata chat UI at `/`, check readiness at `/health`, or call the OpenAI-compatible API (`/v1/models`, `/v1/chat/completions`, `/v1/responses`) and Anthropic-compatible Messages API (`/v1/messages`). Access is protected by InstaBox's private ingress.

## GPU allocation

- Requires **1 GPU** (`minCount: 1`, `maxCount: 1`) on `l4`, `rtx4090`, `rtx5090`, `a100`, or `pro6000`.
- Runs on a single GPU (`CUDA_VISIBLE_DEVICES=0`); multi-GPU allocations are not used by this recipe.
- Release smoke test target: `1 x l4` (first listed GPU type in `template.yaml`).

## Persistent data and first start

All runtime state is stored under the persistent `strata` data directory (`INSTABOX_DATA_DIR/strata`), including:

- `Strata-data/`: downloaded checkpoints, vision shard, DFlash-2 drafter, and conversation cache
- `install/`, `state/`, `config/`, `home/`: Strata presets, run configs, and logs

On first launch, `strata launch` downloads and verifies the pinned Inkling 2 Mini `SQ-20` `.strata` checkpoint (~19.4 GB), the Vision shard (~0.64 GB), and the DFlash-2 drafter (~0.55 GB). Subsequent starts reuse the saved weights and preset without re-downloading.

## Configuration

Optional environment variables:

- `STRATA_MODEL`: Inkling 2 Mini build to launch (default `SQ-20`; also supports `SQ-15`, `SQ-10`).
- `STRATA_CONTEXT`: Context length in tokens (default `131072`).
- `STRATA_ALLOWED_HOSTS`: More host names Strata answers to, comma-separated. The app's published InstaBox host is added to it.

## Upstream pins and licenses

- Strata Terminal: [`v0.2.37` (`strata-control` `0.1.89`)](https://github.com/Niko1221/Strata/releases/tag/v0.2.37) — MIT License
- Strata Inkling engine: [`v0.2.33` (`strata-inkling` `0.1.83`, CUDA 12)](https://github.com/Niko1221/Strata/releases/tag/v0.2.33) — MIT License (bundles NVIDIA CUDA runtime libraries under NVIDIA's redistributable license)
- Model weights: [`strata-engine/Inkling-2-Mini-Strata`](https://huggingface.co/strata-engine/Inkling-2-Mini-Strata) — Apache-2.0
