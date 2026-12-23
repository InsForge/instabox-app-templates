#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}

maya_revision=df4db0351a9a02f346fef3ec0f3cd2dc3b05c50e
maya_sha=bc5c87292e0bccbe5b5193e8f16d3a8d53a254a3015d0b29867ddc607d5e159a

llama_revision=3cf03257f219afbe7334045ff7c6a06ac68c627d
llama_sha=c076d7534afa0e5d0ec2a0d425b11e791c16f3de0d727221aea071cef156a280

python_version=3.13.12
cuda_archs="${MAYA_CUDA_ARCHITECTURES:-80;86;89;120}"

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

curl -fsSL --retry 3 "https://github.com/Ajay9o9/project-maya/archive/${maya_revision}.tar.gz" -o "$scratch/maya.tgz"
printf '%s  %s\n' "$maya_sha" "$scratch/maya.tgz" | sha256sum -c -
mkdir -p "$scratch/maya"
tar -xzf "$scratch/maya.tgz" --strip-components=1 -C "$scratch/maya"

curl -fsSL --retry 3 "https://github.com/ggml-org/llama.cpp/archive/${llama_revision}.tar.gz" -o "$scratch/llama.tgz"
printf '%s  %s\n' "$llama_sha" "$scratch/llama.tgz" | sha256sum -c -
mkdir -p "$scratch/llama.cpp"
tar -xzf "$scratch/llama.tgz" --strip-components=1 -C "$scratch/llama.cpp"

uv python install --no-bin --install-dir "$scratch/python" "$python_version"
interpreters=("$scratch"/python/cpython-"$python_version"-*/bin/python3)
[[ ${#interpreters[@]} == 1 && -x ${interpreters[0]} ]]
mv "${interpreters[0]%/bin/python3}" "$artifact/python"
uv pip sync --system --break-system-packages --no-build --link-mode copy \
    --python "$artifact/python/bin/python3" requirements.lock

# Ensure cmake and ninja are available for the native CUDA build without
# bloating the runtime Python installation.
if ! command -v cmake >/dev/null 2>&1 || ! command -v ninja >/dev/null 2>&1; then
    uv venv --python "$artifact/python/bin/python3" "$scratch/build-venv"
    uv pip install --python "$scratch/build-venv/bin/python" cmake ninja
    export PATH="$scratch/build-venv/bin:$PATH"
fi

nvcc=$(command -v nvcc || true)
if [[ -z $nvcc ]]; then
    nvcc=/usr/local/cuda/bin/nvcc
fi
cuda_root=$(dirname "$(dirname "$(readlink -f "$nvcc")")")
test -x "$cuda_root/bin/nvcc"
export PATH="$cuda_root/bin:$PATH"

jobs=$(( $(nproc) / 2 ))
if (( jobs < 1 )); then
    jobs=1
fi

cmake -S "$scratch/maya" -B "$scratch/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_CUDA_COMPILER="$cuda_root/bin/nvcc" \
    -DCMAKE_CUDA_ARCHITECTURES="$cuda_archs" \
    -DMAYA_ENABLE_CUDA=ON \
    -DMAYA_NATIVE_EXPERTS=ON \
    -DMAYA_BUILD_TESTS=OFF \
    -DMAYA_PORTABLE=ON \
    -DMAYA_GGML_DIR="$scratch/llama.cpp"
cmake --build "$scratch/build" --target maya -j "$jobs"

install -d "$artifact/maya/build" "$artifact/maya/data" "$artifact/maya/third_party/llama.cpp"
install -m 0755 "$scratch/build/maya" "$artifact/maya/build/maya"
install -m 0644 "$scratch/maya/data/draft_vocab-qwen4.bin" "$artifact/maya/data/"
install -m 0644 "$scratch/maya/VERSION" "$scratch/maya/LICENSE" "$artifact/maya/"
cp -a "$scratch/maya/serve" "$artifact/maya/serve"
cp -a "$scratch/maya/tools" "$artifact/maya/tools"
cp -a "$scratch/llama.cpp/gguf-py" "$artifact/maya/third_party/llama.cpp/gguf-py"
rm -rf "$artifact/maya/serve/fixtures" "$artifact/maya/serve"/test_*.py "$artifact/maya/serve"/fake_*.py

install -m 0755 start.sh "$artifact/start.sh"
printf '%s\n' "$maya_revision" > "$artifact/maya-revision"

"$artifact/python/bin/python3" -m compileall -q -j0 --invalidation-mode unchecked-hash "$artifact/maya" >/dev/null || true
