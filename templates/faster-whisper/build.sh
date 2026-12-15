#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
hf_endpoint=${HF_ENDPOINT:-https://huggingface.co}
revision=edaa852ec7e145841d8ffdb056a99866b5f0a478
fixture_revision=6cb639e70786aea42b9233006ae60eaf07190bdb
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
install -m 0644 app.py index.html "$artifact/"
mkdir -p "$artifact/model" "$artifact/test"
while read -r file digest; do
    curl -fsSL --retry 4 --retry-all-errors \
        "${hf_endpoint%/}/Systran/faster-whisper-large-v3/resolve/$revision/$file" -o "$artifact/model/$file"
    printf '%s  %s\n' "$digest" "$artifact/model/$file" | sha256sum -c -
done <<'MODELS'
config.json a9306624f5ec14270a014b647e5c316b6e03a662c369758d1b90697a7b0655b9
model.bin 69f74147e3334731bc3a76048724833325d2ec74642fb52620eda87352e3d4f1
tokenizer.json 6d8cbd7cd0d8d5815e478dac67b85a26bbe77c1f5e0c6d76d1ce2abc0e5f21ca
vocabulary.json c69260f2ab26d659b7c398f9a2b2b48ed0df16c3b47d7326782fd9cba71690c1
preprocessor_config.json 7ccc62c6f2765af1f3b46c00c9b5894426835a05021c8b9c01eecb6dfb542711
MODELS
curl -fsSL --retry 3 "https://raw.githubusercontent.com/SYSTRAN/faster-whisper/$fixture_revision/tests/data/jfk.flac" -o "$artifact/test/jfk.flac"
printf '%s  %s\n' 63a4b1e4c1dc655ac70961ffbf518acd249df237e5a0152faae9a4a836949715 "$artifact/test/jfk.flac" | sha256sum -c -

# Ship the bytecode. start.sh sets PYTHONDONTWRITEBYTECODE, so without it every
# start compiles thousands of modules from source and keeps none (ComfyUI on an
# L4: 23 s to its GUI, 10 s with the .pyc files). unchecked-hash keeps them
# valid whatever file times the archive restores. A file that does not compile
# (a test fixture written for another Python) is left as source.
"$artifact/python/bin/python3" -m compileall -q -j0 --invalidation-mode unchecked-hash "$artifact" >/dev/null || true
