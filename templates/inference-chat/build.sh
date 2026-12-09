#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
ollama_version=v0.40.21
python_version=3.12.12
manifest_digest=845dbda0ea48ed749caafd9e6037047aa19acfcfd82e704d7ca97d631a0b697e
registry=https://registry.ollama.ai/v2/library/qwen2.5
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
    fetch "$registry/blobs/$digest" "$artifact/models/blobs/${digest/:/-}" "${digest#sha256:}"
done <<<"$digests"
