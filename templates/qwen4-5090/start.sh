#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
data=${INSTABOX_DATA_DIR:?}
revision=3260a77d6f04ad2a5b227b1915b6a1d148140fad
model_dir="$data/models/$revision"
if [[ -r /etc/profile.d/instabox-gpu.sh ]]; then
    source /etc/profile.d/instabox-gpu.sh
fi
hf_endpoint=${HF_ENDPOINT:-https://huggingface.co}
model_url="${hf_endpoint%/}/unsloth/Qwen4-35B-A3B-GGUF/resolve/$revision/UD-IQ4_XS"
mkdir -p "$model_dir"

fetch_model() {
    local file=$1 digest=$2 size=$3
    local path="$model_dir/$file"
    if [[ -f "$path" && -f "$path.verified" && $(stat -c '%s' "$path") == "$size" &&
        $(cat "$path.verified") == "$digest" ]]; then
        return
    fi
    local partial_size=0
    if [[ -f "$path.partial" ]]; then
        partial_size=$(stat -c '%s' "$path.partial")
        if (( partial_size > size )); then
            rm -f -- "$path.partial"
            partial_size=0
        fi
    fi
    if (( partial_size < size )); then
        curl -fsSL --retry 5 --retry-all-errors --continue-at - \
            --speed-limit 1048576 --speed-time 60 "$model_url/$file" -o "$path.partial"
    fi
    if ! printf '%s  %s\n' "$digest" "$path.partial" | sha256sum -c -; then
        rm -f -- "$path.partial"
        return 1
    fi
    mv -f -- "$path.partial" "$path"
    printf '%s\n' "$digest" >"$path.verified"
}

fetch_model Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf \
    9ac1d6d207656af457571f7acd06896f0af1a71c40cd14ea1c99d2c1d2bd1832 20516282464 &
first=$!
fetch_model Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf \
    419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4 11520258240 &
second=$!
download_status=0
wait "$first" || download_status=$?
wait "$second" || download_status=$?
if (( download_status != 0 )); then
    exit "$download_status"
fi

# Keep PLE embeddings in host RAM and leave VRAM for the trunk and KV cache.
exec "$artifact/llama-server" \
    --model "$model_dir/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf" \
    --alias qwen4-35b-a3b --host "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}" \
    --ui --path "$artifact/web" \
    --parallel 1 --ctx-size 8192 --n-gpu-layers 99 --fit off \
    --override-tensor per_layer_token_embd=CPU --flash-attn on --reasoning off
