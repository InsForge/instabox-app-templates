#!/usr/bin/env bash
set -euo pipefail

base=${INSTABOX_SERVICE_WEB_URL:?}
curl -fsS "$base/system_stats" | jq -e '.devices | any(.type == "cuda")' >/dev/null
prompt_id=$(curl -fsS -H 'Content-Type: application/json' --data-binary @smoke-prompt.json "$base/prompt" | jq -er '.prompt_id')
for ((i=0; i<180; i++)); do
    history=$(curl -fsS "$base/history/$prompt_id")
    if jq -e --arg id "$prompt_id" '.[$id].status.status_str == "error"' <<<"$history" >/dev/null; then
        jq -c --arg id "$prompt_id" '.[$id].status' <<<"$history" >&2
        exit 1
    fi
    if jq -e --arg id "$prompt_id" '.[$id].status.completed == true' <<<"$history" >/dev/null; then
        output="$INSTABOX_DATA_DIR/output/video"
        find "$output" -type f -name 'smoke_*.mp4' -size +0c | grep -F 'smoke_' >/dev/null
        exit
    fi
    sleep 5
done
echo "Wan 2.2 did not produce a video before the smoke test deadline." >&2
exit 1
