#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
data=${INSTABOX_DATA_DIR:?}
# The checkpoint revision the runtime was measured with. DSpark's draft head is its mtp.safetensors.
revision=b85c3cfa615fc413cc9af3379f491b963f3b586a
if [[ -r /etc/profile.d/instabox-gpu.sh ]]; then
    source /etc/profile.d/instabox-gpu.sh
fi
mkdir -p "$data/huggingface" "$data/cache"
export HF_HOME="${HF_HOME:-$data/huggingface}"
export XDG_CACHE_HOME="$data/cache" VLLM_CACHE_ROOT="$data/cache/vllm"
export TRITON_CACHE_DIR="$data/cache/triton" TORCHINDUCTOR_CACHE_DIR="$data/cache/inductor"
export PYTHONDONTWRITEBYTECODE=1 PYTHONNOUSERSITE=1

cap=$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader | head -n 1 | tr -d ' ')
count=${INSTABOX_GPU_COUNT:-1}
path=$artifact/inkling/site
env_vars=()
extra=()
case "$cap" in
    9.*)
        # Hopper: the nightly's kernels and its low-row matmul kernels. One GPU serves the model.
        env_vars+=(INKLING_SM90_LLGEMM=1)
        draft=4 context=32768
        ;;
    8.0)
        # Ampere: the sm_80 patches and Triton stand-ins. Decoding reads the experts at memory
        # speed, so the model is split over every GPU. One A100 40 GB holds an 8k context.
        path=$path:$artifact/inkling/sm80site
        env_vars+=(INKLING_SM80=1 PYTORCH_CUDA_ALLOC_CONF=expandable_segments:False)
        extra+=(--max-num-batched-tokens 8192)
        if (( count > 1 )); then
            extra+=(--tensor-parallel-size "$count")
            draft=4 context=32768
        else
            draft=3 context=8192
        fi
        ;;
    *)
        echo "Inkling 2 Mini runs on A100 (8.0) and H100 (9.0) here, not compute capability $cap" >&2
        exit 1
        ;;
esac

cd "$data"
exec env ${env_vars[@]+"${env_vars[@]}"} PYTHONPATH="$path" \
    "$artifact/python/bin/python3" -m vllm.entrypoints.cli.main serve thinkingmachines/Inkling-2-Mini \
    --revision "$revision" --served-model-name inkling-2-mini \
    --host "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}" \
    --max-model-len "$context" --gpu-memory-utilization 0.90 --max-num-seqs 8 \
    --language-model-only --reasoning-parser inkling --enable-auto-tool-choice --tool-call-parser inkling \
    --speculative-config "{\"method\":\"dspark\",\"num_speculative_tokens\":$draft,\"draft_sample_method\":\"probabilistic\"}" \
    ${extra[@]+"${extra[@]}"}
