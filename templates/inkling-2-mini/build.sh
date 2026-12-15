#!/usr/bin/env bash
set -euo pipefail

artifact=${INSTABOX_ARTIFACT_DIR:?}
# What `import vllm` must report with the Inkling runtime first on the path.
inkling_vllm=0.34.0rc1.dev1161+g8399da378
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

# Python and the locked vLLM 0.35.0 environment (PyTorch 2.14.0, CUDA 13), the same set as
# InstaBox's gpu-inference template.
python_version=3.13.12
uv python install --no-bin --install-dir "$scratch/python" "$python_version"
interpreters=("$scratch"/python/cpython-"$python_version"-*/bin/python3)
[[ ${#interpreters[@]} == 1 && -x ${interpreters[0]} ]]
mv "${interpreters[0]%/bin/python3}" "$artifact/python"
python=$artifact/python/bin/python3
uv pip sync --system --break-system-packages --no-build --link-mode copy --python "$python" requirements.lock

# The Inkling runtime beside it: the measured vLLM nightly and the four packages it pins
# differently, each by sha256, then the Inkling patch and the sm_80 stand-ins.
site=$artifact/inkling/site
uv pip install --python "$python" --target "$site" --no-deps --require-hashes --no-build --link-mode copy \
    -r inkling/requirements-inkling.txt
rm -rf "$site/bin"
if command -v patch >/dev/null; then
    patch -d "$site" -p1 -s --no-backup-if-mismatch < inkling/inkling2-instabox.patch
else
    git -C "$site" apply --unsafe-paths -p1 "$PWD/inkling/inkling2-instabox.patch"
fi
install -d "$artifact/inkling/sm80site"
install -m 0644 inkling/sm80site/*.py "$artifact/inkling/sm80site/"
install -m 0644 inkling/NOTICE "$artifact/inkling/NOTICE"

got=$(PYTHONPATH=$site "$python" -B -c 'import vllm; print(vllm.__version__)' | tail -n 1)
[[ $got == "$inkling_vllm" ]] || { echo "The Inkling runtime imports vLLM $got, expected $inkling_vllm" >&2; exit 1; }
install -m 0755 start.sh "$artifact/start.sh"

# Ship the bytecode. start.sh sets PYTHONDONTWRITEBYTECODE, so without it every
# start compiles thousands of modules from source and keeps none (ComfyUI on an
# L4: 23 s to its GUI, 10 s with the .pyc files). unchecked-hash keeps them
# valid whatever file times the archive restores. A file that does not compile
# (a test fixture written for another Python) is left as source.
"$python" -m compileall -q -j0 --invalidation-mode unchecked-hash "$artifact" >/dev/null || true
