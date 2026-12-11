#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
python_version=3.13.12
uv python install --no-bin --install-dir "$scratch/python" "$python_version"
interpreters=("$scratch"/python/cpython-"$python_version"-*/bin/python3)
[[ ${#interpreters[@]} == 1 && -x ${interpreters[0]} ]]
mv "${interpreters[0]%/bin/python3}" "$artifact/python"
uv pip sync --system --break-system-packages --no-build --link-mode copy \
    --python "$artifact/python/bin/python3" requirements.lock
install -m 0755 start.sh "$artifact/start.sh"
