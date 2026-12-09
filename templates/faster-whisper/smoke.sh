#!/usr/bin/env bash
set -euo pipefail

base=${INSTABOX_SERVICE_WEB_URL:?}
curl -fsS "$base/healthz" | jq -e '.ready and .device == "cuda"' >/dev/null
curl -fsS --max-time 180 --form "audio=@$INSTABOX_ARTIFACT_DIR/test/jfk.flac" --form "language=en" "$base/transcribe" |
    jq -e '.language == "en" and (.text | ascii_downcase | contains("ask not"))' >/dev/null
