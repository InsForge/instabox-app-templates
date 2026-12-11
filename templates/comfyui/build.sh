#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
source_revision=30c259cac8c08ff8d015f9aff3151cb525c9b702
source_sha=d80f38c2d01047d3fe86667cd662ac9f1e220577401aad83d25043d68a330a7b
model_revision=462165984030d82259a11f4367a4eed129e94a7b
model_sha=31e35c80fc4829d14f90153f4c74cd59c90b779f6afe05a74cd6120b893f7e5b
source_dir=$(mktemp -d)
trap 'rm -rf -- "$source_dir"' EXIT

curl -fsSL --retry 3 "https://codeload.github.com/Comfy-Org/ComfyUI/tar.gz/$source_revision" -o "$source_dir/comfyui.tar.gz"
printf '%s  %s\n' "$source_sha" "$source_dir/comfyui.tar.gz" | sha256sum -c -
mkdir -p "$artifact/comfyui"
tar -xzf "$source_dir/comfyui.tar.gz" -C "$artifact/comfyui" --strip-components=1

uv venv --relocatable --no-managed-python --no-python-downloads --python 3.13 "$artifact/.venv"
uv pip sync --only-binary :all: --link-mode copy --python "$artifact/.venv/bin/python" requirements.lock
install -m 0755 start.sh "$artifact/start.sh"
install -m 0755 jupyter.sh "$artifact/jupyter.sh"
install -D -m 0644 workflows/default.json "$artifact/workflows/default.json"

model="$artifact/comfyui/models/checkpoints/sd_xl_base_1.0.safetensors"
hf_endpoint=${HF_ENDPOINT:-https://huggingface.co}
mkdir -p "$(dirname "$model")"
curl -fsSL --retry 3 "${hf_endpoint%/}/stabilityai/stable-diffusion-xl-base-1.0/resolve/$model_revision/sd_xl_base_1.0.safetensors" -o "$model"
printf '%s  %s\n' "$model_sha" "$model" | sha256sum -c -
