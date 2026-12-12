#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
data=${INSTABOX_DATA_DIR:?}
mkdir -p "$data/input" "$data/output" "$data/user/default/workflows"
workflow="$data/user/default/workflows/Wan 2.2 5B.json"
if [[ ! -e "$workflow" && ! -L "$workflow" ]]; then
    cp "$artifact/workflows/default.json" "$workflow"
fi
cd "$artifact/comfyui"
export PYTHONDONTWRITEBYTECODE=1
exec "$artifact/python/bin/python3" main.py \
    --listen "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}" \
    --input-directory "$data/input" --output-directory "$data/output" \
    --user-directory "$data/user" --temp-directory "$data/temp" \
    --database-url "sqlite:///$data/user/comfyui.db" \
    --disable-auto-launch
