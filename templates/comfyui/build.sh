#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
source_revision=30c259cac8c08ff8d015f9aff3151cb525c9b702
source_sha=d80f38c2d01047d3fe86667cd662ac9f1e220577401aad83d25043d68a330a7b
manager_revision=13da9f7c60227d653c51d1c140269203468ce1fd # ComfyUI-Manager 3.45
manager_sha=34d7da24a67e1c8293e77796518dce9dc3a0bd4e2005a9990cd45b40fe037862
model_revision=462165984030d82259a11f4367a4eed129e94a7b
model_sha=31e35c80fc4829d14f90153f4c74cd59c90b779f6afe05a74cd6120b893f7e5b
source_dir=$(mktemp -d)
trap 'rm -rf -- "$source_dir"' EXIT

curl -fsSL --retry 3 "https://codeload.github.com/Comfy-Org/ComfyUI/tar.gz/$source_revision" -o "$source_dir/comfyui.tar.gz"
printf '%s  %s\n' "$source_sha" "$source_dir/comfyui.tar.gz" | sha256sum -c -
mkdir -p "$artifact/comfyui"
tar -xzf "$source_dir/comfyui.tar.gz" -C "$artifact/comfyui" --strip-components=1

python_version=3.13.12
uv python install --no-bin --install-dir "$source_dir/python" "$python_version"
interpreters=("$source_dir"/python/cpython-"$python_version"-*/bin/python3)
[[ ${#interpreters[@]} == 1 && -x ${interpreters[0]} ]]
mv "${interpreters[0]%/bin/python3}" "$artifact/python"
uv pip sync --system --break-system-packages --no-build --link-mode copy \
    --python "$artifact/python/bin/python3" requirements.lock
"$artifact/python/bin/python3" -m pip --version
site_packages=$("$artifact/python/bin/python3" -c 'import sysconfig; print(sysconfig.get_path("purelib"))')
install -m 0644 app-data-site.pth "$site_packages/instabox-app-data.pth"
"$artifact/python/bin/python3" -I -c '
from importlib.metadata import distributions

constraints = [
    "{}=={}".format(package.metadata["Name"], package.version)
    for package in distributions()
]
print("\n".join(sorted(constraints)))
' > "$artifact/constraints.txt"
install -m 0755 start.sh "$artifact/start.sh"
install -m 0755 jupyter.sh "$artifact/jupyter.sh"
install -m 0644 bundled-models.yaml "$artifact/bundled-models.yaml"
install -D -m 0644 workflows/default.json "$artifact/workflows/default.json"

# ComfyUI-Manager, and the InstaBox node: models in the box's data and the
# workspace Drive, where downloads go, and the Starter workflow on a first visit.
curl -fsSL --retry 3 "https://codeload.github.com/Comfy-Org/ComfyUI-Manager/tar.gz/$manager_revision" -o "$source_dir/manager.tar.gz"
printf '%s  %s\n' "$manager_sha" "$source_dir/manager.tar.gz" | sha256sum -c -
mkdir -p "$artifact/comfyui/custom_nodes/comfyui-manager"
tar -xzf "$source_dir/manager.tar.gz" -C "$artifact/comfyui/custom_nodes/comfyui-manager" --strip-components=1
install -D -m 0644 instabox-node/__init__.py "$artifact/comfyui/custom_nodes/instabox/__init__.py"
install -D -m 0644 instabox-node/web/instabox.js "$artifact/comfyui/custom_nodes/instabox/web/instabox.js"

model="$artifact/comfyui/models/checkpoints/sd_xl_base_1.0.safetensors"
hf_endpoint=${HF_ENDPOINT:-https://huggingface.co}
mkdir -p "$(dirname "$model")"
curl -fsSL --retry 3 "${hf_endpoint%/}/stabilityai/stable-diffusion-xl-base-1.0/resolve/$model_revision/sd_xl_base_1.0.safetensors" -o "$model"
printf '%s  %s\n' "$model_sha" "$model" | sha256sum -c -

# Ship the bytecode. start.sh sets PYTHONDONTWRITEBYTECODE, so without it every
# start compiles thousands of modules from source and keeps none (ComfyUI on an
# L4: 23 s to its GUI, 10 s with the .pyc files). unchecked-hash keeps them
# valid whatever file times the archive restores. A file that does not compile
# (a test fixture written for another Python) is left as source.
"$artifact/python/bin/python3" -m compileall -q -j0 --invalidation-mode unchecked-hash "$artifact" >/dev/null || true
