#!/usr/bin/env bash
set -euo pipefail

base=${INSTABOX_SERVICE_WEB_URL:?}
nvidia-smi --query-gpu=name --format=csv,noheader | grep -F 'RTX 5090' >/dev/null
curl -fsS --max-time 15 "$base/" | grep -F 'Muse Glimmer 1.5 30B' >/dev/null
curl -fsS --max-time 15 "$base/health" |
    jq -e '.status == "ok" and .max_ctx == 131072 and .engine_starts == 1' >/dev/null
curl -fsS --max-time 15 "$base/v1/models" |
    jq -e '.data | any(.id == "muse-glimmer-1.5-30b" and .owned_by == "jade" and .max_model_len == 131072)' >/dev/null
curl -fsS --max-time 90 -H 'Content-Type: application/json' \
    --data '{"model":"muse-glimmer-1.5-30b","messages":[{"role":"user","content":"Name a primary color."}],"reasoning_effort":"low","max_tokens":256,"temperature":0}' \
    "$base/v1/chat/completions" |
    jq -e '(.choices[0].message.content | strings | length > 0) and (.usage.completion_tokens > 0)' >/dev/null
curl -fsS --max-time 90 -N -H 'Content-Type: application/json' \
    --data '{"model":"muse-glimmer-1.5-30b","messages":[{"role":"user","content":"Write a numbered list of 20 things to pack for a camping trip."}],"reasoning_effort":"low","stream":true,"max_tokens":512,"temperature":0}' \
    "$base/v1/chat/completions" |
    awk '/^data: / && /"content":[[:space:]]*"[^"]/ { content=1 }
          /^data: \[DONE\]/ { done=1 }
          END { exit !(content && done) }'
curl -fsS --max-time 15 "$base/metrics" |
    awk '$1 == "jade_last_decode_tokens_per_second" { print; speed=$2 } END { exit !(speed > 0) }'

nvidia-smi --query-compute-apps=process_name,used_gpu_memory --format=csv,noheader,nounits |
    awk -F, '$1 ~ /(^|\/)jade[[:space:]]*$/ {
        printf "Jade VRAM: %d MiB\n", $2
        if ($2 + 0 >= 12000) loaded=1
    } END {exit !loaded}'

pid=$(pgrep -xo jade)
awk '/^VmHWM:/ {printf "Jade peak RSS: %s %s\n", $2, $3}' "/proc/$pid/status"
awk '/^MemAvailable:/ {printf "Guest MemAvailable after inference: %s %s\n", $2, $3}' /proc/meminfo
if kernel_log=$(dmesg 2>/dev/null) || kernel_log=$(sudo -n dmesg 2>/dev/null); then
    if ! grep -Ei 'oom-kill|out of memory|killed process' <<< "$kernel_log"; then
        echo 'No OOM messages in guest kernel log'
    fi
else
    echo 'Guest kernel log unavailable for OOM check'
fi
