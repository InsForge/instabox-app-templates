# Inkling 2 Mini with Strata

Serves Thinking Machines' Inkling 2 Mini using [Strata](https://github.com/Niko1221/Strata)'s native `.strata` engine (`strata-inkling`), with DFlash-2 speculative decoding, vision support, a built-in browser chat UI, and OpenAI- and Anthropic-compatible APIs.

## Services

- **web** (`8080`): Strata web UI at `/`, health endpoint at `/health`, OpenAI-compatible API at `/v1/chat/completions` and `/v1/responses`, and Anthropic-compatible Messages API at `/v1/messages`.

## What happens on first start

On first launch, `strata launch` downloads and verifies the pinned Inkling 2 Mini `SQ-20` `.strata` checkpoint (~19.4 GB), the Vision shard (~0.64 GB), and the DFlash-2 drafter (~0.55 GB) into the persistent `strata` data directory (`INSTABOX_DATA_DIR/strata`). Subsequent starts reuse the saved weights and preset without re-downloading.

## Configuration

Optional environment variables:

- `STRATA_MODEL`: Inkling 2 Mini build to launch (default `SQ-20`; also supports `SQ-15`, `SQ-10`).
- `STRATA_CONTEXT`: Context length in tokens (default `131072`).

## Upstream pins

- Strata Terminal: [`v0.2.37` (`strata-control` `0.1.89`)](https://github.com/Niko1221/Strata/releases/tag/v0.2.37)
- Strata Inkling engine: [`v0.2.33` (`strata-inkling` `0.1.83`, CUDA 12)](https://github.com/Niko1221/Strata/releases/tag/v0.2.33)
- Model weights: [`strata-engine/Inkling-2-Mini-Strata`](https://huggingface.co/strata-engine/Inkling-2-Mini-Strata)
