#!/usr/bin/env bash
set -euo pipefail
umask 077

artifact=${INSTABOX_ARTIFACT_DIR:?}
data=${INSTABOX_DATA_DIR:?}
python="$artifact/runtime/cpython-3.12.12-linux-x86_64-gnu/bin/python3.12"
export OLLAMA_MODELS="$data/models" OLLAMA_HOST=127.0.0.1:11434 OLLAMA_NO_CLOUD=1
export DATA_DIR="$data/webui" OLLAMA_BASE_URL="http://$OLLAMA_HOST"
export OFFLINE_MODE=true HF_HUB_OFFLINE=1 ENABLE_VERSION_UPDATE_CHECK=false
export WEBUI_AUTH=true PYTHONPATH="$artifact/packages" PYTHONDONTWRITEBYTECODE=1
mkdir -p "$OLLAMA_MODELS" "$DATA_DIR" "$data/bin"
manifest=manifests/registry.ollama.ai/library/qwen2.5/7b
if [[ ! -f "$OLLAMA_MODELS/$manifest" ]]; then
    cp -a "$artifact/models/blobs" "$OLLAMA_MODELS/"
    install -D -m 0644 "$artifact/models/$manifest" "$OLLAMA_MODELS/$manifest.staging"
    mv -f "$OLLAMA_MODELS/$manifest.staging" "$OLLAMA_MODELS/$manifest"
fi
if [[ ! -s "$DATA_DIR/secret-key" ]]; then
    openssl rand -hex 32 >"$DATA_DIR/secret-key"
fi
WEBUI_SECRET_KEY=$(cat "$DATA_DIR/secret-key")
export WEBUI_SECRET_KEY
ffmpeg=$("$python" -c 'import imageio_ffmpeg; print(imageio_ffmpeg.get_ffmpeg_exe())')
ln -sfn "$ffmpeg" "$data/bin/ffmpeg"
export PATH="$data/bin:$PATH"

"$artifact/ollama/bin/ollama" serve &
ollama_pid=$!
web_pid=
cleanup() {
    if [[ -n $web_pid ]]; then kill "$web_pid" 2>/dev/null || true; fi
    kill "$ollama_pid" 2>/dev/null || true
}
trap cleanup EXIT
trap 'exit 143' TERM
trap 'exit 130' INT
for ((attempt=0; attempt<60; attempt++)); do
    if curl -fsS --max-time 2 "$OLLAMA_BASE_URL/api/tags" >/dev/null; then break; fi
    kill -0 "$ollama_pid"
    sleep 1
done
curl -fsS --max-time 3 "$OLLAMA_BASE_URL/api/tags" >/dev/null
cd "$DATA_DIR"
"$python" -c 'from open_webui import app; app()' serve \
    --host "${INSTABOX_BIND_HOST:?}" --port "${INSTABOX_PORT:?}" &
web_pid=$!
wait -n "$ollama_pid" "$web_pid"
