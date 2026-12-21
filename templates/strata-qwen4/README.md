# Qwen4-35B-A3B with Strata

Serves Qwen4-35B-A3B using [Strata](https://github.com/Niko1221/Strata)'s native `.strata` engine (`q4_lite` main `strata` build), with MTP speculative decoding, vision support, a built-in browser chat UI, and OpenAI- and Anthropic-compatible APIs.

## Services

- **web** (`8080`): Strata web UI at `/`, health endpoint at `/health`, OpenAI-compatible API at `/v1/chat/completions` and `/v1/responses`, and Anthropic-compatible Messages API at `/v1/messages`.

## What happens on first start

On first launch, `strata launch` downloads and verifies the pinned Qwen4-35B-A3B `Compact` `.strata` checkpoint (~15.3 GB), the PLE n-gram table (~11.5 GB, kept in host RAM), the MTP drafter (~0.38 GB), and the Vision shard (~0.89 GB), and performs the one-time dense-half preparation under the persistent `strata` data directory (`INSTABOX_DATA_DIR/strata`). Subsequent starts reuse the prepared files and preset without re-downloading.

## Configuration

Optional environment variables:

- `STRATA_MODEL`: Qwen4-35B-A3B build to launch (default `Compact`; also supports `Balanced` and `Ultra` on larger GPUs).
- `STRATA_CONTEXT`: Context length in tokens (default `131072`).

## Upstream pins

- Strata Terminal: [`v0.2.37` (`strata-control` `0.1.89`)](https://github.com/Niko1221/Strata/releases/tag/v0.2.37)
- Strata Qwen4 engine: [`v0.2.37` (`strata-q4-lite` `0.1.89`, CUDA 12)](https://github.com/Niko1221/Strata/releases/tag/v0.2.37)
- Model weights: [`strata-engine/Qwen4-35B-A3B-Strata`](https://huggingface.co/strata-engine/Qwen4-35B-A3B-Strata)
