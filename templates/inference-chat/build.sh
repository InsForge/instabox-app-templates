#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
ollama_version=v0.40.21
python_version=3.12.12
manifest_digest=845dbda0ea48ed749caafd9e6037047aa19acfcfd82e704d7ca97d631a0b697e
registry=https://registry.ollama.ai/v2/library/qwen2.5
model_digest=sha256:2bada8a7450677000f678be90653b85d364de7db25eb5ea54136ada5f3933730
model_revision=730f07224ee89040b808d1991d0ffde012d82aaa
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

fetch() {
    local url=$1 file=$2 digest=$3
    mkdir -p "$(dirname "$file")"
    curl -fsSL --retry 4 --retry-all-errors "$url" -o "$file"
    printf '%s  %s\n' "$digest" "$file" | sha256sum -c -
}

uv python install --no-bin --install-dir "$artifact/runtime" "$python_version"
python="$artifact/runtime/cpython-$python_version-linux-x86_64-gnu/bin/python3.12"
uv pip sync --link-mode copy --target "$artifact/packages" --python "$python" requirements.lock
install -m 0755 start.sh "$artifact/start.sh"

fetch "https://github.com/ollama/ollama/releases/download/$ollama_version/ollama-linux-amd64.tar.zst" \
    "$scratch/ollama.tar.zst" cd138f8e33433ad7d5c227859e7dc04f6333e69fb1ad1729da5d972602064d7b
mkdir -p "$artifact/ollama"
decompress='import sys, zstandard; zstandard.ZstdDecompressor().copy_stream(sys.stdin.buffer, sys.stdout.buffer)'
PYTHONPATH="$artifact/packages" "$python" -c "$decompress" <"$scratch/ollama.tar.zst" | tar -xf - -C "$artifact/ollama"

manifest="$artifact/models/manifests/registry.ollama.ai/library/qwen2.5/7b"
fetch "$registry/manifests/7b" "$manifest" "$manifest_digest"
digests=$(jq -er '.config.digest, .layers[].digest' "$manifest")
while read -r digest; do
    [[ $digest =~ ^sha256:[[:xdigit:]]{64}$ ]]
    file="$artifact/models/blobs/${digest/:/-}"
    if [[ $digest == "$model_digest" && -n ${HF_ENDPOINT:-} ]]; then
        # The mirror contains the exact blob named by Ollama's pinned manifest.
        mkdir -p "$(dirname "$file")"
        model_url="${HF_ENDPOINT%/}/oyi77/qwen2.5-7b-GGUF/resolve/$model_revision/qwen2.5-7b-instruct-Q4_K_M.gguf"
        if curl -fsSL --retry 3 "$model_url" -o "$file"; then
            printf '%s  %s\n' "${digest#sha256:}" "$file" | sha256sum -c -
            continue
        fi
    fi
    fetch "$registry/blobs/$digest" "$file" "${digest#sha256:}"
done <<<"$digests"

# Ship the bytecode. start.sh sets PYTHONDONTWRITEBYTECODE, so without it every
# start compiles thousands of modules from source and keeps none (ComfyUI on an
# L4: 23 s to its GUI, 10 s with the .pyc files). unchecked-hash keeps them
# valid whatever file times the archive restores. A file that does not compile
# (a test fixture written for another Python) is left as source.
"$python" -m compileall -q -j0 --invalidation-mode unchecked-hash "$artifact" >/dev/null || true
