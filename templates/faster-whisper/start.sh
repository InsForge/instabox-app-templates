#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
packages="$artifact/python/lib/python3.13/site-packages"
export LD_LIBRARY_PATH="$packages/nvidia/cublas/lib:$packages/nvidia/cudnn/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export HF_HUB_OFFLINE=1 PYTHONDONTWRITEBYTECODE=1
cd "$artifact"
exec "$artifact/python/bin/python3" -m uvicorn app:app --host "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}"
