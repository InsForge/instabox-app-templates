#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
uv venv --relocatable --no-managed-python --no-python-downloads --python 3.13 "$artifact/.venv"
uv pip sync --only-binary :all: --link-mode copy --python "$artifact/.venv/bin/python" requirements.lock
install -m 0755 start.sh "$artifact/start.sh"
