#!/usr/bin/env bash
set -euo pipefail

base=${INSTABOX_SERVICE_WEB_URL:?}
wave=$(mktemp)
trap 'rm -f "$wave"' EXIT
curl -fsS "$base/healthz" | jq -e '.ready and .device == "cuda"' >/dev/null
curl -fsS --max-time 180 -H 'Content-Type: application/json' \
    --data '{"text":"Welcome to InstaBox.","speaker":"Ryan","language":"English"}' "$base/speech" -o "$wave"
"$INSTABOX_ARTIFACT_DIR/python/bin/python3" - "$wave" <<'PY'
import sys
import wave

with wave.open(sys.argv[1]) as wav:
    assert wav.getframerate() >= 16000 and wav.getnframes() >= 10000
    assert wav.getsampwidth() == 2
    samples = memoryview(wav.readframes(wav.getnframes())).cast("h")
    assert max(abs(sample) for sample in samples) > 32, "The generated WAV is silent."
PY
