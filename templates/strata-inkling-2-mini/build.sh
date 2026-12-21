#!/usr/bin/env bash
set -euo pipefail

artifact="${INSTABOX_ARTIFACT_DIR:?INSTABOX_ARTIFACT_DIR must be set}"
recipe_dir="$(cd "$(dirname "$0")" && pwd)"

control_release=v0.2.37
control_version=0.1.89
control_url="https://github.com/Niko1221/Strata/releases/download/${control_release}/strata-control-${control_version}-linux-x86_64.tar.gz"
control_sha=f76fff2b277b762dfcae1237a57a59d3e19999c2263652c3d63dec3be849d5c4

engine_release=v0.2.33
engine_version=0.1.83
engine_variant=cuda12
engine_folder="${engine_version}-linux-x86_64-cuda-${engine_variant}"
engine_url="https://github.com/Niko1221/Strata/releases/download/${engine_release}/strata-inkling-${engine_folder}.tar.gz"
engine_sha=a8977153de50c06a6c2e13d72595435db4f7c87c335aadc27e082af5882b1467

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

echo "Downloading Strata Terminal ${control_release} (control ${control_version})..."
curl -fsSL --retry 3 --retry-delay 2 "$control_url" -o "$work/control.tar.gz"
echo "${control_sha}  ${work}/control.tar.gz" | sha256sum -c -

echo "Downloading Strata Inkling engine ${engine_version} (${engine_variant})..."
curl -fsSL --retry 3 --retry-delay 2 "$engine_url" -o "$work/engine.tar.gz"
echo "${engine_sha}  ${work}/engine.tar.gz" | sha256sum -c -

mkdir -p "$artifact/terminal" "$artifact/components/shapes/inkling2/engine/${engine_folder}"
tar -xzf "$work/control.tar.gz" -C "$artifact/terminal"
tar -xzf "$work/engine.tar.gz" -C "$artifact/components/shapes/inkling2/engine/${engine_folder}"

"$artifact/terminal/bin/strata" --version
test -f "$artifact/components/shapes/inkling2/engine/${engine_folder}/engine-component.json"
test -x "$artifact/components/shapes/inkling2/engine/${engine_folder}/strata-inkling"

cp "$recipe_dir/start.sh" "$artifact/start.sh"
chmod +x "$artifact/start.sh"
