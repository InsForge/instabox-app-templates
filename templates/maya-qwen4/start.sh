#!/usr/bin/env bash
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
bind_host="${INSTABOX_BIND_HOST:-0.0.0.0}"
port="${INSTABOX_PORT:-8080}"
data_root="${INSTABOX_DATA_DIR:?INSTABOX_DATA_DIR must be set}/maya"

python_bin="$here/python/bin/python3"
maya_root="$here/maya"
maya_bin="$maya_root/build/maya"

hf_repo="unsloth/Qwen4-35B-A3B-GGUF"
hf_rev="3260a77d6f04ad2a5b227b1915b6a1d148140fad"

shard1_name="Qwen4-35B-A3B-UD-Q4_K_M-00001-of-00002.gguf"
shard1_path="UD-Q4_K_M/${shard1_name}"
shard1_sha="d37d19099ff3c2eebc58c0bea9e0919fb4a1a4697d61e6081660762489b5f433"

shard2_name="Qwen4-35B-A3B-UD-Q4_K_M-00002-of-00002.gguf"
shard2_path="UD-Q4_K_M/${shard2_name}"
shard2_sha="419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4"

dflash_name="dflash-Qwen4-35B-A3B-Q8_0.gguf"
dflash_path="MTP/${dflash_name}"
dflash_sha="641fb7844ce537112ac48b6a73d24dc5069eddb206e8a4f9e2fe21511640546c"

model_dir="$data_root/models/qwen4-35b-a3b-ud-q4_k_m"
pack_dir="$data_root/pack/qwen4-35b-a3b-ud-q4_k_m"
cfg_file="$data_root/maya-qwen4.json"

max_ctx="${MAYA_MAX_CTX:-65536}"
kv_mode="${MAYA_KV:-int8}"
ple_io="${MAYA_PLE_IO:-direct}"
spec_tokens="${MAYA_SPEC:-8}"

mkdir -p "$model_dir" "$pack_dir"

hf_endpoint="${HF_ENDPOINT:-https://huggingface.co}"
hf_endpoint="${hf_endpoint%/}"

download_verified() {
    local remote_path="$1"
    local dest="$2"
    local expected_sha="$3"
    local url="${hf_endpoint}/${hf_repo}/resolve/${hf_rev}/${remote_path}"
    local marker="${dest}.sha256.ok"

    if [[ -f "$dest" && -f "$marker" ]] && [[ "$(cat "$marker")" == "$expected_sha" ]]; then
        return 0
    fi

    echo "Downloading ${remote_path}..."
    curl -fL --retry 5 --retry-delay 5 -C - -o "${dest}.part" "$url"
    printf '%s  %s\n' "$expected_sha" "${dest}.part" | sha256sum -c -
    mv -f "${dest}.part" "$dest"
    printf '%s\n' "$expected_sha" > "$marker"
}

download_verified "$shard1_path" "$model_dir/$shard1_name" "$shard1_sha"
download_verified "$shard2_path" "$model_dir/$shard2_name" "$shard2_sha"
download_verified "$dflash_path" "$model_dir/$dflash_name" "$dflash_sha"

export PYTHONDONTWRITEBYTECODE=1
export MAYA_UPDATE_CHECK=0
export MAYA_GGUF_PY="$maya_root/third_party/llama.cpp/gguf-py"
export PYTHONPATH="$maya_root${PYTHONPATH:+:$PYTHONPATH}"

pack_marker="$pack_dir/.pack.ok"
if [[ ! -f "$pack_marker" ]] || [[ "$(cat "$pack_marker")" != "$shard1_sha" ]]; then
    (
        flock 9
        if [[ ! -f "$pack_marker" ]] || [[ "$(cat "$pack_marker")" != "$shard1_sha" ]]; then
            echo "Indexing Qwen4-35B-A3B UD-Q4_K_M pack..."
            pack_stage="${pack_dir}.tmp"
            rm -rf -- "$pack_stage" "${pack_dir}.tmp".*
            trap 'rm -rf -- "$pack_stage"' EXIT
            mkdir -p "$pack_stage"
            "$python_bin" "$maya_root/tools/iq_pack.py" \
                --gguf "$model_dir/$shard1_name" \
                --compat-bf16 \
                --out "$pack_stage"
            printf '%s\n' "$shard1_sha" > "$pack_stage/.pack.ok"
            rm -rf -- "$pack_dir"
            mv "$pack_stage" "$pack_dir"
            trap - EXIT
        fi
    ) 9>"${pack_dir}.lock"
fi

# The engine's speculative verify (--serve with --spec) refuses to start without an expert-cache profile
# ("verify: needs the profile-filled VRAM expert tier"), and upstream ships none for Qwen4. A fill profile
# ranks all 40 x 256 (layer, expert) pairs in order: where every expert fits in VRAM (A100, PRO 6000) the
# order does not matter. It lives in the pack, so a re-index writes it again.
profile="$pack_dir/expert-profile.bin"
if [[ ! -s "$profile" ]]; then
    (
        flock 9
        if [[ ! -s "$profile" ]]; then
            "$python_bin" "$maya_root/tools/make_profile.py" --no-base --n-layer 40 --n-expert 256 \
                --out "$profile.tmp"
            mv "$profile.tmp" "$profile"
        fi
    ) 9>"${pack_dir}.lock"
fi

"$python_bin" - "$cfg_file" "$maya_bin" "$maya_root" "$pack_dir" \
    "$model_dir/$shard1_name" "$model_dir/$shard2_name" "$model_dir/$dflash_name" \
    "$max_ctx" "$kv_mode" "$ple_io" "$spec_tokens" "$profile" <<'PY'
import json
import os
import sys
from pathlib import Path

(
    cfg_file,
    maya_bin,
    maya_root,
    pack_dir,
    shard1,
    shard2,
    dflash,
    max_ctx,
    kv_mode,
    ple_io,
    spec_tokens,
    profile,
) = sys.argv[1:]

cfg_path = Path(cfg_file)
default_args = [
    "--pack", pack_dir,
    "--native", shard1,
    "--ple-gguf", shard2,
    "--ple-io", ple_io,
    "--dflash", dflash,
    "--spec", str(spec_tokens),
    "--prefill", "auto",
    "--expert-cache", "auto",
    "--expert-profile", profile,
    "--kv", kv_mode,
    "--max-context", str(max_ctx),
]

cfg = {}
if cfg_path.is_file():
    try:
        loaded = json.loads(cfg_path.read_text(encoding="utf-8"))
        if isinstance(loaded, dict):
            cfg = loaded
    except (OSError, json.JSONDecodeError):
        cfg = {}

if not cfg:
    cfg = {
        "exe": maya_bin,
        "args": default_args,
        "cwd": maya_root,
        "tokenizer": str(Path(pack_dir) / "tokenizer"),
        "model_name": "qwen4-35b-a3b",
        "gpu": [0],
        "installer": {
            "family": "qwen",
            "quant": "Qwen4-35B-A3B-UD-Q4_K_M",
            "qwen_quant": "ud_q4_k_m",
        },
    }
else:
    # Preserve user-saved settings (context size, thinking budget, sampling, etc.)
    # while refreshing artifact/data paths after container or template updates.
    cfg["exe"] = maya_bin
    cfg["cwd"] = maya_root
    cfg["tokenizer"] = str(Path(pack_dir) / "tokenizer")
    args = list(cfg.get("args") or default_args)

    def set_flag(flag: str, value: str) -> None:
        if flag in args:
            idx = args.index(flag)
            if idx + 1 < len(args):
                args[idx + 1] = value
                return
        args.extend([flag, value])

    set_flag("--pack", pack_dir)
    set_flag("--native", shard1)
    set_flag("--ple-gguf", shard2)
    set_flag("--dflash", dflash)
    # Keep a profile the user pointed at (for example one learned with --expert-profile-save) while it exists.
    current = args[args.index("--expert-profile") + 1] if "--expert-profile" in args[:-1] else ""
    if not current or not Path(current).is_file():
        set_flag("--expert-profile", profile)
    if "MAYA_MAX_CTX" in os.environ:
        set_flag("--max-context", str(max_ctx))
    if "MAYA_KV" in os.environ:
        set_flag("--kv", kv_mode)
    if "MAYA_PLE_IO" in os.environ:
        set_flag("--ple-io", ple_io)
    if "MAYA_SPEC" in os.environ:
        set_flag("--spec", str(spec_tokens))
    cfg["args"] = args

tmp_path = cfg_path.with_suffix(".json.tmp")
tmp_path.write_text(json.dumps(cfg, indent=2) + "\n", encoding="utf-8")
tmp_path.replace(cfg_path)
PY

cd "$maya_root"
exec "$python_bin" -m serve.server \
    --engine maya \
    --config "$cfg_file" \
    --host "$bind_host" \
    --port "$port"
