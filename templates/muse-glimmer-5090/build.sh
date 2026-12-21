#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
jade_revision=94cabfb096e12ce87075753b20f7e638dc2a21f3
source_sha=592f8516abc4107cb45e9af3fe2fae3f3267aba000e0107846fc1046f095c67a
python_version=3.13.12
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

curl -fsSL --retry 3 "https://codeload.github.com/c4pt0r/jade/tar.gz/$jade_revision" -o "$scratch/source.tgz"
printf '%s  %s\n' "$source_sha" "$scratch/source.tgz" | sha256sum -c -
mkdir "$scratch/source"
tar -xzf "$scratch/source.tgz" --strip-components=1 -C "$scratch/source"
source_dir="$scratch/source"
patch --batch -d "$source_dir" -p1 < chat-page.patch

nvcc=$(command -v nvcc || true)
if [[ -z $nvcc ]]; then
    nvcc=/usr/local/cuda/bin/nvcc
fi
cuda_root=$(dirname "$(dirname "$(readlink -f "$nvcc")")")
test -x "$cuda_root/bin/nvcc"
make -C "$source_dir" -j"$(nproc)" CUDA="$cuda_root" jade

uv python install --no-bin --install-dir "$scratch/python" "$python_version"
interpreters=("$scratch"/python/cpython-"$python_version"-*/bin/python3)
[[ ${#interpreters[@]} == 1 && -x ${interpreters[0]} ]]
mv "${interpreters[0]%/bin/python3}" "$artifact/python"
uv pip sync --system --break-system-packages --no-build --link-mode copy \
    --python "$artifact/python/bin/python3" requirements.lock

install -m 0755 "$source_dir/jade" start.sh "$artifact/"
install -d "$artifact/server" "$artifact/tools" "$artifact/ref"
install -m 0644 "$source_dir/server/"*.py index.html "$artifact/server/"
install -m 0755 "$source_dir/tools/download.sh" "$artifact/tools/"
cp -a "$source_dir/ref/glimmer" "$artifact/ref/glimmer"
install -m 0644 "$source_dir/LICENSE" "$source_dir/NOTICE" "$artifact/"
printf '%s\n' "$jade_revision" > "$artifact/jade-revision"

# Ship the bytecode. start.sh sets PYTHONDONTWRITEBYTECODE, so without it every
# start compiles modules from source and keeps none. unchecked-hash keeps them
# valid whatever file times the archive restores.
"$artifact/python/bin/python3" -m compileall -q -j0 --invalidation-mode unchecked-hash "$artifact" >/dev/null || true
