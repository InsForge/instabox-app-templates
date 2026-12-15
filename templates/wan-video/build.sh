#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
hf_endpoint=${HF_ENDPOINT:-https://huggingface.co}
comfy_revision=30c259cac8c08ff8d015f9aff3151cb525c9b702
workflow_revision=3e3621bf0c7753293735cca0337e60607d329e19
model_revision=5df3a4a3ed0628002308022198249dbbbd045d09
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

fetch() {
    local url=$1 file=$2 digest=$3
    mkdir -p "$(dirname "$file")"
    curl -fsSL --retry 4 --retry-all-errors "$url" -o "$file"
    printf '%s  %s\n' "$digest" "$file" | sha256sum -c -
}

fetch "https://codeload.github.com/Comfy-Org/ComfyUI/tar.gz/$comfy_revision" \
    "$scratch/comfyui.tar.gz" d80f38c2d01047d3fe86667cd662ac9f1e220577401aad83d25043d68a330a7b
mkdir -p "$artifact/comfyui"
tar -xzf "$scratch/comfyui.tar.gz" -C "$artifact/comfyui" --strip-components=1
python_version=3.13.12
uv python install --no-bin --install-dir "$scratch/python" "$python_version"
interpreters=("$scratch"/python/cpython-"$python_version"-*/bin/python3)
[[ ${#interpreters[@]} == 1 && -x ${interpreters[0]} ]]
mv "${interpreters[0]%/bin/python3}" "$artifact/python"
uv pip sync --system --break-system-packages --no-build --link-mode copy \
    --python "$artifact/python/bin/python3" requirements.lock
install -m 0755 start.sh "$artifact/start.sh"

fetch "https://raw.githubusercontent.com/Comfy-Org/workflow_templates/$workflow_revision/templates/video_wan2_2_5B_ti2v.json" \
    "$scratch/workflow.json" 53241db4041f6d181f929281dfe9678a92802a4c10208b7d6230985d8c810b78
mkdir -p "$artifact/workflows"
jq '(.nodes[] | select(.type == "Wan22ImageToVideoLatent").widgets_values[0:3]) = [640, 352, 33]' \
    "$scratch/workflow.json" >"$artifact/workflows/default.json"
while read -r path sha; do
    fetch "${hf_endpoint%/}/Comfy-Org/Wan_2.2_ComfyUI_Repackaged/resolve/$model_revision/split_files/$path" \
        "$artifact/comfyui/models/$path" "$sha"
done <<'MODELS'
diffusion_models/wan2.2_ti2v_5B_fp16.safetensors 456f901338bd9eadbded3828b819109a9b68e8a525ca5cf8d0049a69fcfeca1e
text_encoders/umt5_xxl_fp8_e4m3fn_scaled.safetensors c3355d30191f1f066b26d93fba017ae9809dce6c627dda5f6a66eaa651204f68
vae/wan2.2_vae.safetensors e40321bd36b9709991dae2530eb4ac303dd168276980d3e9bc4b6e2b75fed156
MODELS

# Ship the bytecode. start.sh sets PYTHONDONTWRITEBYTECODE, so without it every
# start compiles thousands of modules from source and keeps none (ComfyUI on an
# L4: 23 s to its GUI, 10 s with the .pyc files). unchecked-hash keeps them
# valid whatever file times the archive restores. A file that does not compile
# (a test fixture written for another Python) is left as source.
"$artifact/python/bin/python3" -m compileall -q -j0 --invalidation-mode unchecked-hash "$artifact" >/dev/null || true
