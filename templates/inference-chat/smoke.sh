#!/usr/bin/env bash
set -euo pipefail

base=${INSTABOX_SERVICE_WEB_URL:?}
ollama=http://127.0.0.1:11434
curl -fsS "$base/health" | jq -e '.status == true' >/dev/null
curl -fsS --max-time 180 -H 'Content-Type: application/json' \
    --data '{"model":"qwen2.5:7b","messages":[{"role":"user","content":"Name a primary color."}],"stream":false,"keep_alive":"2m","options":{"num_predict":20}}' \
    "$ollama/api/chat" | jq -e '.done and (.message.content | length > 0)' >/dev/null
curl -fsS "$ollama/api/ps" | jq -e '.models | any(.name == "qwen2.5:7b" and .size_vram > 0)' >/dev/null
