#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
data=${INSTABOX_DATA_DIR:?}
mkdir -p "$data/input" "$data/output" "$data/user/default/workflows" \
    "$data/models/checkpoints" "$data/custom_nodes" "$data/site-packages"
workflow="$data/user/default/workflows/Starter.json"
if [[ ! -e "$workflow" && ! -L "$workflow" ]]; then
    cp "$artifact/workflows/default.json" "$workflow"
fi
cd "$artifact/comfyui"
export PYTHONDONTWRITEBYTECODE=1 PYTHONNOUSERSITE=1
export PYTHONPATH="$data/site-packages${PYTHONPATH:+:$PYTHONPATH}"
exec "$artifact/python/bin/python3" main.py \
    --listen "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}" \
    --base-directory "$data" --extra-model-paths-config "$artifact/bundled-models.yaml" \
    --database-url "sqlite:///$data/user/comfyui.db" \
    --disable-auto-launch
