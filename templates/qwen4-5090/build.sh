#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
revision=0528f5a21c8410eeccc66fa0b998c06f1f02d169
source_sha=97648b47a2090ce3a3e050ff3a611bfcc931ada49773291aac82afa5298284fe
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

curl -fsSL --retry 3 "https://codeload.github.com/ggml-org/llama.cpp/tar.gz/$revision" -o "$scratch/source.tgz"
printf '%s  %s\n' "$source_sha" "$scratch/source.tgz" | sha256sum -c -
mkdir "$scratch/source"
tar -xzf "$scratch/source.tgz" --strip-components=1 -C "$scratch/source"

uv tool run --from cmake==4.2.3 cmake -S "$scratch/source" -B "$scratch/build" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_CUDA_ARCHITECTURES=120 \
    -DGGML_CUDA=ON -DGGML_NATIVE=OFF -DGGML_BACKEND_DL=OFF \
    -DBUILD_SHARED_LIBS=OFF -DLLAMA_OPENSSL=OFF -DLLAMA_BUILD_TESTS=OFF \
    -DLLAMA_BUILD_UI=OFF -DLLAMA_USE_PREBUILT_UI=OFF
uv tool run --from cmake==4.2.3 cmake --build "$scratch/build" --target llama-server --parallel 4
install -m 0755 "$scratch/build/bin/llama-server" start.sh "$artifact/"
install -m 0644 "$scratch/source/LICENSE" "$artifact/LICENSE.llama.cpp"
install -D -m 0644 index.html "$artifact/web/index.html"
