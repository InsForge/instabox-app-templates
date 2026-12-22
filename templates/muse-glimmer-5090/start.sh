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
export JADE_MODEL=glimmer
export JADE_FAMILY=glimmer
export JADE_MODEL_ID=muse-glimmer-1.5-30b
export JADE_GLIMMER_EFFORT=low
export JADE_VISION=0
export GLIMMER_MAX_CTX=131072
export CUDA_VISIBLE_DEVICES=0
export PYTHONDONTWRITEBYTECODE=1

glimmer_dir="$JADE_DATA/glimmer"
model_dir="$glimmer_dir/Muse-Glimmer-1.5-30B-NVFP4"
draft_file="$glimmer_dir/dflash-Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf"

weight_state() {
    stat -c '%n:%i:%s:%y' \
        "$model_dir/model-00001-of-00005.safetensors" \
        "$model_dir/model-00002-of-00005.safetensors" \
        "$model_dir/model-00003-of-00005.safetensors" \
        "$model_dir/model-00004-of-00005.safetensors" \
        "$model_dir/config.json" \
        "$model_dir/tokenizer.json" \
        "$draft_file"
}

mkdir -p "$JADE_DATA"
(
    flock 9
    ready="$JADE_DATA/.verified-glimmer"
    if ! state=$(weight_state 2>/dev/null) || [[ ! -f $ready || $(< "$ready") != "$state" ]]; then
        "$artifact/tools/download.sh" --model glimmer --no-vision
        weight_state > "$ready.tmp"
        mv -f -- "$ready.tmp" "$ready"
    fi
) 9>"$JADE_DATA/.prepare.lock"

# Quote the command for Jade's shlex parser even when paths contain spaces.
JADE_ENGINE_CMD=$("$artifact/python/bin/python3" -c 'import shlex, sys; print(shlex.join(sys.argv[1:]))' \
    "$artifact/jade" --model "$model_dir" --draft "$draft_file" --serve)
export JADE_ENGINE_CMD
exec "$artifact/python/bin/python3" -u "$artifact/server/server.py" \
    --host "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}"
