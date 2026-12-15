#!/usr/bin/env bash
# Runs inside the temporary GPU sandbox: validate, build, start every service and
# run the smoke test, the same steps as "Preview on a GPU machine" in CONTRIBUTING.md.
set -euo pipefail

gpu=${1:?expected GPU type}
count=${2:?expected GPU count}
cd "$(dirname "$0")"
for component in recipe tools schema; do
    tar --no-same-owner --no-same-permissions -xf "$component.tar"
done
# exec is a non-login shell. Load the GPU base's environment, such as the host model cache.
if [[ -r /etc/profile.d/instabox-gpu.sh ]]; then
    source /etc/profile.d/instabox-gpu.sh
fi
step() { printf '\n==> %s\n' "$*"; }

step "Install the recipe tools"
python3 -m venv .tools
.tools/bin/pip install --quiet --disable-pip-version-check -r tools/requirements.txt uv==0.11.6
export PATH="$PWD/.tools/bin:$PATH"

step "Validate the recipe"
python tools/recipe.py validate recipe

step "Build on $gpu:$count"
python tools/recipe.py build recipe --gpu "$gpu" --gpu-count "$count" --artifact "$PWD/app"

pids=()
stop_services() {
    if (( ${#pids[@]} )); then
        kill "${pids[@]}" 2>/dev/null || true
        wait "${pids[@]}" 2>/dev/null || true
    fi
}
trap stop_services EXIT
mkdir -p logs
services=$(python -c 'import yaml; print("\n".join(s["name"] for s in yaml.safe_load(open("recipe/template.yaml"))["services"]))')
while IFS= read -r service; do
    step "Start service $service"
    python tools/recipe.py run recipe --gpu "$gpu" --gpu-count "$count" --artifact "$PWD/app" \
        --data "$PWD/state" --service "$service" > "logs/$service.log" 2>&1 &
    pids+=($!)
done <<< "$services"

step "Wait for health checks and run the smoke test"
if ! python tools/recipe.py test recipe --gpu "$gpu" --gpu-count "$count" --artifact "$PWD/app" --data "$PWD/state"; then
    while IFS= read -r service; do
        step "Last lines of service $service"
        tail -n 60 "logs/$service.log" || true
    done <<< "$services"
    exit 1
fi
step "Smoke test passed on $gpu:$count"
