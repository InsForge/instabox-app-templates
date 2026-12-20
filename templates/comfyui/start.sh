#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
data=${INSTABOX_DATA_DIR:?}
mkdir -p "$data/input" "$data/output" "$data/user/default/workflows" \
    "$data/models/checkpoints" "$data/custom_nodes" "$data/plugin-python"
workflow="$data/user/default/workflows/Starter.json"
starter="$artifact/workflows/${INSTABOX_APP_MODEL:-default}.json"
[[ -f $starter ]] || starter="$artifact/workflows/default.json"
if [[ ! -e "$workflow" && ! -L "$workflow" ]]; then
    cp "$starter" "$workflow"
fi
# ComfyUI-Manager's settings, written once so a user's own changes stay.
manager_config="$data/user/__manager/config.ini"
if [[ ! -e $manager_config ]]; then
    install -D -m 0644 /dev/null "$manager_config"
    printf '[default]\nsecurity_level = normal\nnetwork_mode = public\nfile_logging = False\n' >"$manager_config"
fi
cd "$artifact/comfyui"
export PYTHONDONTWRITEBYTECODE=1 PYTHONNOUSERSITE=1
exec "$artifact/python/bin/python3" main.py \
    --listen "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}" \
    --base-directory "$data" --extra-model-paths-config "$artifact/bundled-models.yaml" \
    --database-url "sqlite:///$data/user/comfyui.db" \
    --disable-auto-launch
