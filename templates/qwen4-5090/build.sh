#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
jade_revision=acac251ae4686fc7a6cd549a60e6ed862c56e7d7
source_sha=f934c9ac5951134c25c29768dbf2cdf98373352d643a76ebfab6c453ec1aa596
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
install -d "$artifact/server" "$artifact/tools" "$artifact/data/dflash2"
install -m 0644 "$source_dir/server/"*.py index.html "$artifact/server/"
install -m 0755 "$source_dir/tools/download.sh" "$artifact/tools/"
install -m 0644 "$source_dir/data/dflash2/"*.txt "$artifact/data/dflash2/"
cp -a "$source_dir/ref" "$artifact/ref"
install -m 0644 "$source_dir/LICENSE" "$source_dir/NOTICE" "$artifact/"
printf '%s\n' "$jade_revision" > "$artifact/jade-revision"

# Ship the bytecode. start.sh sets PYTHONDONTWRITEBYTECODE, so without it every
# start compiles thousands of modules from source and keeps none (ComfyUI on an
# L4: 23 s to its GUI, 10 s with the .pyc files). unchecked-hash keeps them
# valid whatever file times the archive restores. A file that does not compile
# (a test fixture written for another Python) is left as source.
"$artifact/python/bin/python3" -m compileall -q -j0 --invalidation-mode unchecked-hash "$artifact" >/dev/null || true
