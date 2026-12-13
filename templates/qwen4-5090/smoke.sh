#!/usr/bin/env bash
set -euo pipefail

base=${INSTABOX_SERVICE_WEB_URL:?}
nvidia-smi --query-gpu=name --format=csv,noheader | grep -q 'RTX 5090'
curl -fsS --max-time 15 "$base/" | grep -F 'Qwen4 35B' >/dev/null
curl -fsS --max-time 15 "$base/v1/models" |
    jq -e '.data | any(.id == "qwen4-35b-a3b")' >/dev/null
curl -fsS --max-time 15 "$base/props" |
    jq -e '.default_generation_settings.n_ctx == 8192' >/dev/null
curl -fsS --max-time 90 -H 'Content-Type: application/json' \
    --data '{"model":"qwen4-35b-a3b","messages":[{"role":"user","content":"Name a primary color."}],"max_tokens":32,"temperature":0}' \
    "$base/v1/chat/completions" | jq -e '.choices[0].message.content | strings | length > 0' >/dev/null
curl -fsS --max-time 90 -H 'Content-Type: application/json' \
    --data '{"prompt":"Describe the phases of the moon in detail.","n_predict":64,"temperature":0}' \
    "$base/completion" | jq -e '.timings | select(.predicted_n > 0 and .predicted_per_second > 0)'
nvidia-smi --query-compute-apps=process_name,used_gpu_memory --format=csv,noheader,nounits |
    awk -F, '$1 ~ /llama-server/ && $2 + 0 >= 12000 {loaded=1} END {exit !loaded}'
