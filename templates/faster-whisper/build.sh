#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
revision=edaa852ec7e145841d8ffdb056a99866b5f0a478
fixture_revision=6cb639e70786aea42b9233006ae60eaf07190bdb
uv venv --relocatable --no-managed-python --no-python-downloads --python 3.13 "$artifact/.venv"
uv pip sync --only-binary :all: --link-mode copy --python "$artifact/.venv/bin/python" requirements.lock
install -m 0755 start.sh "$artifact/start.sh"
install -m 0644 app.py index.html "$artifact/"
mkdir -p "$artifact/model" "$artifact/test"
for file in config.json model.bin tokenizer.json vocabulary.json preprocessor_config.json; do
    curl -fsSL --retry 4 --retry-all-errors \
        "https://huggingface.co/Systran/faster-whisper-large-v3/resolve/$revision/$file" -o "$artifact/model/$file"
done
printf '%s  %s\n' 69f74147e3334731bc3a76048724833325d2ec74642fb52620eda87352e3d4f1 "$artifact/model/model.bin" | sha256sum -c -
curl -fsSL --retry 3 "https://raw.githubusercontent.com/SYSTRAN/faster-whisper/$fixture_revision/tests/data/jfk.flac" -o "$artifact/test/jfk.flac"
printf '%s  %s\n' 63a4b1e4c1dc655ac70961ffbf518acd249df237e5a0152faae9a4a836949715 "$artifact/test/jfk.flac" | sha256sum -c -
