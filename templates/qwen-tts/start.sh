#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
export HF_HUB_OFFLINE=1 TRANSFORMERS_OFFLINE=1 PYTHONDONTWRITEBYTECODE=1
cd "$artifact"
exec "$artifact/python/bin/python3" -m uvicorn app:app --host "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}"
