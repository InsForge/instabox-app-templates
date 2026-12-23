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

if [[ -n "${HF_ENDPOINT:-}" ]]; then
    hf_endpoint="${HF_ENDPOINT%/}"
    if [[ -z "${LOOPY_INKLING2_URL:-}" ]]; then
        export LOOPY_INKLING2_URL="${hf_endpoint}/ggml-org/Inkling-2-Mini-GGUF/resolve/0bdc580634ceac4c4d921f452777bf44228de9af/Inkling-2-Mini-NVFP4.gguf"
    fi
    if [[ -z "${LOOPY_INKLING2_DSPARK_URL:-}" ]]; then
        export LOOPY_INKLING2_DSPARK_URL="${hf_endpoint}/unsloth/Inkling-2-Mini-GGUF/resolve/8078d149286eec7193795413b9e0643da6d11fa1/dspark-Inkling-2-Mini-Q8_0.gguf"
    fi
fi

inkling2_sha="d4fcaf47c7f3efbbe057bcf2e516076b7a517017308284b2032c92851edfbd37"
dspark_sha="3da00cf7c31bbe5662b3c0d373ecf782d74d32ef43990acc158ce60c2add72e0"

if [[ ! -f "$models_dir/Inkling-2-Mini-NVFP4.gguf" ]]; then
    echo "Downloading Inkling-2-Mini-NVFP4.gguf via loopy pull..."
    "$here/loopy" pull inkling2-mini --sha256 "$inkling2_sha"
fi

if [[ ! -f "$models_dir/dspark-Inkling-2-Mini-Q8_0.gguf" ]]; then
    echo "Downloading dspark-Inkling-2-Mini-Q8_0.gguf via loopy pull..."
    "$here/loopy" pull inkling2-mini-dspark --sha256 "$dspark_sha"
fi

ctx_size="${LOOPY_CTX_SIZE:-16384}"
parallel="${LOOPY_PARALLEL:-1}"

exec "$here/loopy" serve inkling2-mini \
    --assistant inkling2-mini-dspark \
    --spec mtp \
    --host "$bind_host" \
    --port "$port" \
    --ctx-size "$ctx_size" \
    --parallel "$parallel"
