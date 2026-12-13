#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
data=${INSTABOX_DATA_DIR:?}
if [[ -r /etc/profile.d/instabox-gpu.sh ]]; then
    source /etc/profile.d/instabox-gpu.sh
fi

export JADE_ROOT="$artifact"
revision=$(< "$artifact/jade-revision")
export JADE_DATA="$data/models/jade-$revision"
export JADE_GGUF=UD-Q4_K_XL
export JADE_MODEL_ID=qwen4-35b-a3b
export JADE_VISION=0
export QWEN4_MAX_CTX=8192
export QWEN4_DF_WEIGHTS=orig
export CUDA_VISIBLE_DEVICES=0
export PYTHONDONTWRITEBYTECODE=1

weight_state() {
    stat -c '%n:%i:%s:%y' \
        "$JADE_DATA/Qwen4-35B-A3B-$JADE_GGUF-00001-of-00002.gguf" \
        "$JADE_DATA/Qwen4-35B-A3B-$JADE_GGUF-00002-of-00002.gguf" \
        "$JADE_DATA/dflash2/model.safetensors"
}

mkdir -p "$JADE_DATA"
(
    flock 9
    ready="$JADE_DATA/.verified"
    if ! state=$(weight_state 2>/dev/null) || [[ ! -f $ready || $(< "$ready") != "$state" ]]; then
        "$artifact/tools/download.sh" --no-vision
        weight_state > "$ready.tmp"
        mv -f -- "$ready.tmp" "$ready"
    fi
) 9>"$JADE_DATA/.prepare.lock"

# Quote the command for Jade's shlex parser even when the artifact path contains spaces.
JADE_ENGINE_CMD=$("$artifact/python/bin/python3" -c 'import shlex, sys; print(shlex.join(sys.argv[1:]))' "$artifact/jade" --serve)
export JADE_ENGINE_CMD
exec "$artifact/python/bin/python3" -u "$artifact/server/server.py" \
    --host "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}"
