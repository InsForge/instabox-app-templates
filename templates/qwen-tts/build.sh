#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
revision=85e237c12c027371202489a0ec509ded67b5e4b5
uv venv --relocatable --no-managed-python --no-python-downloads --python 3.13 "$artifact/.venv"
uv pip sync --only-binary :all: --link-mode copy --python "$artifact/.venv/bin/python" requirements.lock
install -m 0755 start.sh "$artifact/start.sh"
install -m 0644 app.py index.html "$artifact/"
mkdir -p "$artifact/model/speech_tokenizer"
while read -r file; do
    curl -fsSL --retry 4 --retry-all-errors \
        "https://huggingface.co/Qwen/Qwen3-TTS-12Hz-0.6B-CustomVoice/resolve/$revision/$file" -o "$artifact/model/$file"
done <<'FILES'
config.json
generation_config.json
merges.txt
model.safetensors
preprocessor_config.json
speech_tokenizer/config.json
speech_tokenizer/configuration.json
speech_tokenizer/model.safetensors
speech_tokenizer/preprocessor_config.json
tokenizer_config.json
vocab.json
FILES
(
    cd "$artifact/model"
    sha256sum -c - <<'DIGESTS'
bc3c7e785eb961179c25450d1acff03f839e0002f2f3a5aeb67b5735c0fa2adb  model.safetensors
836b7b357f5ea43e889936a3709af68dfe3751881acefe4ecf0dbd30ba571258  speech_tokenizer/model.safetensors
DIGESTS
)
