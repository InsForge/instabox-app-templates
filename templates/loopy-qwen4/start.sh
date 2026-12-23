#!/usr/bin/env bash
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
bind_host="${INSTABOX_BIND_HOST:-0.0.0.0}"
port="${INSTABOX_PORT:-8080}"
data_root="${INSTABOX_DATA_DIR:?INSTABOX_DATA_DIR must be set}/loopy"

models_dir="$data_root/models"
mkdir -p "$models_dir"

# Keep both downloaded GGUFs and packed weight caches under INSTABOX_DATA_DIR.
export HOME="$data_root"
export XDG_CACHE_HOME="$data_root/.cache"
export LOOPY_MODELS_DIR="$models_dir"

if [[ -n "${HF_ENDPOINT:-}" && -z "${LOOPY_QWEN4_URL:-}" ]]; then
    hf_endpoint="${HF_ENDPOINT%/}"
    export LOOPY_QWEN4_URL="${hf_endpoint}/bartowski/Qwen4-35B-A3B-GGUF/resolve/beca70cfdea28322e3ed11e224848936fb0ccfc6/Qwen4-35B-A3B-Q4_K_M.gguf"
fi

qwen4_sha="e460b427a02773d2efb8f7c267460763333991ef46fb7e6db632894f7a2da3e7"

if [[ ! -f "$models_dir/Qwen4-35B-A3B-Q4_K_M.gguf" ]]; then
    echo "Downloading Qwen4-35B-A3B-Q4_K_M.gguf via loopy pull..."
    "$here/loopy" pull qwen4-35b --sha256 "$qwen4_sha"
fi

ctx_size="${LOOPY_CTX_SIZE:-16384}"
parallel="${LOOPY_PARALLEL:-1}"

exec "$here/loopy" serve qwen4-35b \
    --host "$bind_host" \
    --port "$port" \
    --ctx-size "$ctx_size" \
    --parallel "$parallel"
