#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}

loopy_revision=a0be70df68a5d0f7ae94386f4730a6395aa1dca5
loopy_sha=503d3c2388d3cbf46ca680b86e7acbf34f0a28efdb58ddbe8493ccefae78ffe8

rust_version=1.88.0
rust_archive="rust-${rust_version}-x86_64-unknown-linux-gnu.tar.xz"
rust_url="https://static.rust-lang.org/dist/${rust_archive}"
rust_sha=7b5437c1d18a174faae253a18eac22c32288dccfc09ff78d5ee99b7467e21bca

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

curl -fsSL --retry 3 \
    "https://codeload.github.com/itsthecsguy/loopy/tar.gz/${loopy_revision}" \
    -o "$scratch/loopy.tar.gz"
printf '%s  %s\n' "$loopy_sha" "$scratch/loopy.tar.gz" | sha256sum -c -

mkdir -p "$scratch/src"
tar -xzf "$scratch/loopy.tar.gz" --strip-components=1 -C "$scratch/src"

curl -fsSL --retry 3 "$rust_url" -o "$scratch/$rust_archive"
printf '%s  %s\n' "$rust_sha" "$scratch/$rust_archive" | sha256sum -c -

mkdir -p "$scratch/rust-unpack" "$scratch/rust"
tar -xJf "$scratch/$rust_archive" --strip-components=1 -C "$scratch/rust-unpack"
"$scratch/rust-unpack/install.sh" \
    --prefix="$scratch/rust" \
    --components=rustc,cargo,rust-std-x86_64-unknown-linux-gnu \
    --disable-ldconfig

nvcc=$(command -v nvcc || true)
if [[ -z $nvcc ]]; then
    nvcc=/usr/local/cuda/bin/nvcc
fi
cuda_root=$(dirname "$(dirname "$(readlink -f "$nvcc")")")
test -x "$cuda_root/bin/nvcc"

export PATH="$scratch/rust/bin:$cuda_root/bin:$PATH"
export CUDA_HOME="$cuda_root"
export CARGO_HOME="$scratch/cargo-home"
export CARGO_TARGET_DIR="$scratch/target"
export LOOPY_CUDA_ARCHS="80,120a"

cargo build --manifest-path "$scratch/src/Cargo.toml" --release --locked -p loopy-cli

install -m 0755 "$scratch/target/release/loopy" "$artifact/loopy"
install -m 0644 "$scratch/src/LICENSE-MIT" "$scratch/src/LICENSE-APACHE" "$artifact/"
install -m 0755 start.sh "$artifact/start.sh"
printf '%s\n' "$loopy_revision" > "$artifact/loopy-revision"
