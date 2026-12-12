#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
data=${INSTABOX_DATA_DIR:?}
mkdir -p "$data/notebooks" "$data/jupyter-config" "$data/jupyter-runtime"
if [[ -r /etc/profile.d/instabox-gpu.sh ]]; then
    source /etc/profile.d/instabox-gpu.sh
fi
export HF_HOME="${HF_HOME:-$data/huggingface}"
export JUPYTER_CONFIG_DIR="$data/jupyter-config"
export JUPYTER_RUNTIME_DIR="$data/jupyter-runtime"
export PYTHONDONTWRITEBYTECODE=1

# The preview binds to loopback. On InstaBox, the private port authenticates browser requests.
exec "$artifact/python/bin/python3" -m jupyterlab \
    --no-browser --ServerApp.ip="${INSTABOX_BIND_HOST:?}" --ServerApp.port="${INSTABOX_PORT:?}" \
    --ServerApp.port_retries=0 --ServerApp.root_dir="$data/notebooks" \
    --ServerApp.allow_remote_access=True --IdentityProvider.token=
