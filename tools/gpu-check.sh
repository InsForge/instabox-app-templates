#!/usr/bin/env bash
# Build and smoke test the recipes a pull request changes, each in a temporary GPU
# sandbox in the InstaBox QA workspace. Runs on the CI runner from the base branch's
# tools; the pull request's files only travel into the sandbox as a git archive.
#
#   tools/gpu-check.sh <base-sha> <head-sha> <pr-number> <output-dir>
#
# Needs instabox on PATH, INSTABOX_QA_API_KEY and INSTABOX_QA_ORG_ID. Writes
# <output-dir>/summary.md and one log per recipe; exits 1 when a recipe fails.
set -euo pipefail

base=${1:?expected base commit}
head=${2:?expected head commit}
pr=${3:?expected pull request number}
out=${4:?expected output directory}
tools=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$tools")
remote=/data/gpu-check
run=${GITHUB_RUN_ID:-local}-${GITHUB_RUN_ATTEMPT:-1}
index=0
mkdir -p "$out"
stage=$(mktemp -d)

export INSTABOX_API_KEY=${INSTABOX_QA_API_KEY:?}
org=$(instabox whoami --json </dev/null | jq -r '.orgId // empty')
if [[ "$org" != "${INSTABOX_QA_ORG_ID:?}" ]]; then
    echo "The API key does not belong to the QA workspace" >&2
    exit 2
fi

id=
cleanup() {
    if [[ -n "$id" ]]; then
        instabox rm --yes "$id" </dev/null >/dev/null || echo "Sandbox $id expires at its delete-after deadline" >&2
    fi
    rm -rf -- "$stage"
}
trap cleanup EXIT

# A cancelled earlier run of this pull request can leave sandboxes behind.
instabox ls --json --meta "gpu-check-pr=$pr" </dev/null | jq -r '.[].id' | while read -r stale; do
    instabox rm --yes "$stale" </dev/null >/dev/null || true
done

git -C "$root" archive --format=tar HEAD tools -o "$stage/tools.tar"
git -C "$root" archive --format=tar HEAD schema -o "$stage/schema.tar"

start_job() {
    instabox exec "$id" -- mkdir -p "$remote" </dev/null >/dev/null &&
    for file in "$stage/recipe.tar" "$stage/tools.tar" "$stage/schema.tar" "$tools/gpu-guest.sh"; do
        instabox cp "$file" "$id:$remote/${file##*/}" </dev/null >/dev/null || return 1
    done &&
    instabox exec --background --json "$id" -- bash "$remote/gpu-guest.sh" "$1" "$2" </dev/null | jq -er .jobId
}

log_details() {
    {
        echo
        echo "<details><summary><code>$1</code> on $2, last 80 lines</summary>"
        echo
        echo '```'
        tail -n 80 "$3" | sed 's/```/` ` `/g'
        echo '```'
        echo "</details>"
    } >> "$details"
}

failed=0
{
    echo "<!-- gpu-check -->"
    echo "### GPU check for ${head:0:8}"
    echo
    echo "Each changed recipe was built and smoke tested at its minimum GPU count in a temporary InstaBox GPU sandbox, as in [Preview on a GPU machine](${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-InsForge/instabox-app-templates}/blob/main/CONTRIBUTING.md#preview-on-a-gpu-machine)."
    echo
    echo "| Recipe | GPU | Result |"
    echo "| --- | --- | --- |"
} > "$out/summary.md"
details=$out/details.md
: > "$details"

targets=$(python3 "$tools/gpu_check_targets.py" "$base" "$head")
if [[ -z "$targets" ]]; then
    echo "| (none) | | No recipe or catalog entry changed |" >> "$out/summary.md"
    exit 0
fi

while IFS= read -r target; do
    app=$(jq -r .id <<< "$target")
    skip=$(jq -r '.skip // empty' <<< "$target")
    if [[ -n "$skip" ]]; then
        echo "| \`$app\` | | Skipped: $skip |" >> "$out/summary.md"
        continue
    fi
    invalid=$(jq -r '.invalid // empty' <<< "$target")
    if [[ -n "$invalid" ]]; then
        failed=1
        echo "| \`$app\` | | ❌ Invalid: run \`tools/recipe.py validate\` |" >> "$out/summary.md"
        printf '%s\n' "$invalid" > "$out/invalid.log"
        log_details "$app" "validation" "$out/invalid.log"
        continue
    fi
    # gpu_check_targets.py checked these against the schemas. Check again before the
    # shell uses them: pull request data must never reach arithmetic or word splitting.
    path=$(jq -r .path <<< "$target")
    count=$(jq -r .count <<< "$target")
    disk=$(jq -r .diskGiB <<< "$target")
    gpus=$(jq -r '.gpus | join(" ")' <<< "$target")
    if ! [[ "$app" =~ ^[a-z0-9-]+/[a-z0-9-]+$ && "$path" =~ ^[A-Za-z0-9_./-]+$ && "$count" =~ ^[1248]$ &&
            "$disk" =~ ^[0-9]{1,6}$ && "$gpus" =~ ^[a-z0-9-]+( [a-z0-9-]+)*$ ]]; then
        echo "Unexpected target from gpu_check_targets.py: $target" >&2
        exit 2
    fi
    log=$out/${app//\//--}.log
    git -C "$root" archive --format=tar --prefix=recipe/ "$head:$path" -o "$stage/recipe.tar"

    gpu=
    index=$((index + 1))
    : > "$log"
    for candidate in $gpus; do
        echo "Creating a $candidate:$count sandbox" | tee -a "$log"
        if machine=$(instabox create --json --name "gpu-check-pr$pr-$run-$index" --gpu "$candidate:$count" \
            --meta "gpu-check-pr=$pr" --no-vault --secrets none --auto-suspend 0 \
            --ready-timeout 15m --delete-after 4h </dev/null 2>"$stage/create.err"); then
            id=$(jq -er .id <<< "$machine")
            gpu=$candidate
            size=$(jq -r '.storage.sizeGiB // 0 | floor' <<< "$machine")
            break
        fi
        # Only a failed create's output goes into the public log; a successful one names the QA account.
        cat "$stage/create.err" >> "$log"
        # A create that timed out can leave its sandbox behind.
        instabox rm --yes "gpu-check-pr$pr-$run-$index" </dev/null >/dev/null 2>&1 || true
    done
    if [[ -z "$gpu" ]]; then
        echo "| \`$app\` | $(jq -r '.gpus | join(", ")' <<< "$target") | Not run: no sandbox could start, usually for lack of GPU capacity. Push again or ask a maintainer to rerun. |" >> "$out/summary.md"
        log_details "$app" "no sandbox" "$log"
        continue
    fi

    # GPU sandboxes come with a fixed disk; a recipe that asks for more cannot be offered.
    if [[ "$size" =~ ^[0-9]+$ ]] && (( 10#$size < 10#$disk )); then
        instabox rm --yes "$id" </dev/null >/dev/null || true
        id=
        failed=1
        echo "| \`$app\` | $gpu:$count | ❌ diskGiB $disk is more than the $size GiB a $gpu sandbox has |" >> "$out/summary.md"
        continue
    fi

    status=0
    if job=$(start_job "$gpu" "$count" 2>>"$log"); then
        instabox jobs wait --timeout 170m "$id" "$job" </dev/null || status=$?
        instabox jobs logs "$id" "$job" </dev/null >> "$log" 2>&1 || true
    else
        status=$?
        echo "==> Copy the recipe into the sandbox" >> "$log"
    fi
    instabox rm --yes "$id" </dev/null >/dev/null || true
    id=

    if (( status == 0 )); then
        echo "| \`$app\` | $gpu:$count | ✅ Passed |" >> "$out/summary.md"
    else
        failed=1
        step=$({ grep -E '^==> ' "$log" || true; } | { grep -v '^==> Last lines' || true; } | tail -1 | sed 's/^==> //')
        (( status == 124 )) && step="$step (timed out)"
        echo "| \`$app\` | $gpu:$count | ❌ Failed at: ${step:-setup} |" >> "$out/summary.md"
        log_details "$app" "$gpu:$count" "$log"
    fi
done <<< "$targets"

cat "$details" >> "$out/summary.md"
exit "$failed"
