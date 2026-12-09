#!/usr/bin/env bash
set -euo pipefail

base=${INSTABOX_SERVICE_WEB_URL:?}
curl -fsS "$base/healthz" | jq -e '.ready and .device == "cuda"' >/dev/null
curl -fsS --max-time 180 --data-binary "@$INSTABOX_ARTIFACT_DIR/test/jfk.flac" "$base/transcribe?language=en" |
    jq -e '.language == "en" and (.text | ascii_downcase | contains("ask not"))' >/dev/null
