#!/usr/bin/env bash
set -euo pipefail

artifact="$(cd "$(dirname "$0")" && pwd)"
data="${INSTABOX_DATA_DIR:?INSTABOX_DATA_DIR must be set}/strata"
bind_host="${INSTABOX_BIND_HOST:-127.0.0.1}"
port="${INSTABOX_PORT:-8080}"
model="${STRATA_MODEL:-SQ-20}"
context="${STRATA_CONTEXT:-131072}"
model_slug="$(printf '%s' "$model" | tr '[:upper:]' '[:lower:]' | tr -cs 'a-z0-9-' '-' | sed 's/^-//;s/-$//')"
preset="instabox-${model_slug:-default}"

export STRATA_COMPONENTS_DIR="$artifact/components"
export STRATA_INSTALL_DIR="$data/install"
export XDG_STATE_HOME="$data/state"
export XDG_CONFIG_HOME="$data/config"
export HOME="$data/home"
export LANG=C.UTF-8
export PYTHONUNBUFFERED=1
export PYTHONNOUSERSITE=1
export CUDA_VISIBLE_DEVICES="${CUDA_VISIBLE_DEVICES:-0}"

# Strata answers only the host names it knows. The published URL's requests carry
# the public one, which an older control plane does not pass.
if [ -n "${INSTABOX_PUBLIC_HOST:-}" ]; then
  export STRATA_ALLOWED_HOSTS="${STRATA_ALLOWED_HOSTS:+$STRATA_ALLOWED_HOSTS,}$INSTABOX_PUBLIC_HOST"
fi

strata="$artifact/terminal/bin/strata"
pybin="$artifact/terminal/python/bin/python3"

mkdir -p "$STRATA_INSTALL_DIR" "$XDG_STATE_HOME" "$XDG_CONFIG_HOME" "$HOME" "$data/Strata-data"

# Drop saved run configs that point at a removed artifact path across updates.
for cfg in "$STRATA_INSTALL_DIR"/strata-*.json; do
  [ -f "$cfg" ] || continue
  stale="$("$pybin" -c '
import json, os, sys
def walk(v):
    if isinstance(v, str):
        yield v
    elif isinstance(v, dict):
        for x in v.values():
            yield from walk(x)
    elif isinstance(v, list):
        for x in v:
            yield from walk(x)
try:
    data = json.load(open(sys.argv[1], encoding="utf-8-sig"))
except (OSError, ValueError):
    sys.exit(0)
for s in walk(data):
    if "/components/" in s and not os.path.exists(s):
        print(s)
        break
' "$cfg" 2>/dev/null || true)"
  if [ -n "$stale" ]; then
    echo "Regenerating stale run config $(basename "$cfg") (missing $stale)."
    rm -f "$cfg"
  fi
done

args=(
  launch
  --no-tui
  --yes
  --family inkling-2-mini
  --model "$model"
  --context "$context"
  --port "$port"
  --data-dir "$data/Strata-data"
)

case "$bind_host" in
  127.0.0.1|localhost|::1)
    args+=(--access local)
    ;;
  0.0.0.0|::)
    args+=(--access lan --no-api-key)
    ;;
  *)
    args+=(--access address --listen "$bind_host" --no-api-key)
    ;;
esac

if "$strata" launch --list-presets --output json 2>/dev/null | grep -q "\"name\": *\"$preset\""; then
  args+=(--preset "$preset" --save-preset "$preset")
else
  args+=(--save-preset "$preset")
fi

stopping=""
launch_pid=""
on_term() {
  stopping=1
  echo "Stop requested: shutting down Strata..."
  if [ -n "$launch_pid" ] && kill -0 "$launch_pid" 2>/dev/null; then
    kill -INT "$launch_pid" 2>/dev/null || true
    for _ in $(seq 1 30); do
      kill -0 "$launch_pid" 2>/dev/null || break
      sleep 1
    done
    kill -TERM "$launch_pid" 2>/dev/null || true
  fi
  "$strata" launch --stop --preset "$preset" || true
  exit 0
}
trap on_term TERM INT

reset_int='import os, signal, sys; signal.signal(signal.SIGINT, signal.SIG_DFL); os.execv(sys.argv[1], sys.argv[1:])'

echo "Starting Strata Inkling 2 Mini ($model, context $context) on ${bind_host}:${port}..."
"$pybin" -c "$reset_int" "$strata" "${args[@]}" &
launch_pid=$!
wait "$launch_pid"
rc=$?
launch_pid=""
[ -n "$stopping" ] && exit 0
if [ "$rc" -ne 0 ]; then
  echo "strata launch exited with status $rc" >&2
  exit "$rc"
fi

echo "Strata Inkling 2 Mini is serving on ${bind_host}:${port}."

bad=0
while [ -z "$stopping" ]; do
  sleep 10 &
  wait $! || true
  [ -n "$stopping" ] && break
  if "$strata" launch --status --output json 2>/dev/null | grep -q '"state": *"ready"'; then
    bad=0
  else
    bad=$((bad + 1))
  fi
  if [ "$bad" -ge 3 ]; then
    echo "Strata server is no longer ready; exiting." >&2
    exit 1
  fi
done
