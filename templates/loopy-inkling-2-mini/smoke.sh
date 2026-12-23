#!/usr/bin/env bash
set -euo pipefail

base_url="${INSTABOX_SERVICE_WEB_URL:?INSTABOX_SERVICE_WEB_URL must be set}"

gpu_name="$(nvidia-smi --query-gpu=name --format=csv,noheader | head -n 1)"
echo "GPU: $gpu_name"

root_html="$(curl -fsS --max-time 30 "$base_url/")"
printf '%s' "$root_html" | grep -qi "loopy"

health="$(curl -fsS --max-time 30 "$base_url/health")"
echo "Health: $health"
python3 - "$health" <<'PY'
import json, sys
h = json.loads(sys.argv[1])
assert h.get("status") == "ok", h
assert h.get("ready") is True, h
assert h.get("model"), h
assert h.get("assistant"), h
PY

models="$(curl -fsS --max-time 30 "$base_url/v1/models")"
echo "Models: $models"
model_id="$(python3 - "$models" <<'PY'
import json, sys
m = json.loads(sys.argv[1])
data = m.get("data") or []
assert data, m
print(data[0]["id"])
PY
)"
echo "Using model ID: $model_id"

resp="$(curl -fsS --max-time 180 \
  -H 'Content-Type: application/json' \
  -d "{\"model\":\"${model_id}\",\"messages\":[{\"role\":\"user\",\"content\":\"Reply with the single word: PONG\"}],\"max_tokens\":64,\"temperature\":0}" \
  "$base_url/v1/chat/completions")"
echo "Chat completion: $resp"
python3 - "$resp" <<'PY'
import json, sys
r = json.loads(sys.argv[1])
choices = r.get("choices") or []
assert choices, r
msg = choices[0].get("message") or {}
text = (msg.get("content") or msg.get("reasoning_content") or "").strip()
assert text, r
assert (r.get("usage") or {}).get("completion_tokens", 0) > 0, r
PY

stream="$(curl -fsS -N --max-time 180 \
  -H 'Content-Type: application/json' \
  -d "{\"model\":\"${model_id}\",\"messages\":[{\"role\":\"user\",\"content\":\"Count from 1 to 3.\"}],\"max_tokens\":64,\"temperature\":0,\"stream\":true}" \
  "$base_url/v1/chat/completions")"
printf '%s\n' "$stream" | grep -q '^data: \[DONE\]'
printf '%s\n' "$stream" | grep -q '"choices"'

nvidia-smi --query-gpu=name,memory.used,memory.total --format=csv,noheader
