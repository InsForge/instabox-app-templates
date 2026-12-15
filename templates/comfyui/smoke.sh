#!/usr/bin/env bash
set -euo pipefail

exec python3 - "${INSTABOX_SERVICE_COMFYUI_URL:?}" "${INSTABOX_SERVICE_JUPYTER_URL:?}" <<'PY'
import json
from pathlib import Path
import sys
import time
from urllib.parse import urlencode
from urllib.request import Request, urlopen

url = sys.argv[1]
with urlopen(url + "/system_stats", timeout=5) as response:
    devices = json.load(response)["devices"]
if not any(device["type"] == "cuda" for device in devices):
    raise SystemExit("ComfyUI did not start with a CUDA device")

with urlopen(url + "/instabox/models", timeout=5) as response:
    models = json.load(response)
if models["location"] != "local":
    raise SystemExit(f"Models download to {models['location']} by default, not to the box")
with urlopen(url + "/api/manager/version", timeout=5) as response:
    print("ComfyUI-Manager", response.read().decode().strip())

with urlopen(sys.argv[2] + "/api/status", timeout=5) as response:
    if "kernels" not in json.load(response):
        raise SystemExit("JupyterLab did not return its server status")
print("JupyterLab API is ready")

prompt = Path("workflows/smoke-prompt.json").read_bytes()
request = Request(url + "/prompt", data=prompt, headers={"Content-Type": "application/json"})
with urlopen(request, timeout=10) as response:
    prompt_id = json.load(response)["prompt_id"]

deadline = time.monotonic() + 240
while time.monotonic() < deadline:
    with urlopen(f"{url}/history/{prompt_id}", timeout=5) as response:
        result = json.load(response).get(prompt_id)
    if result is not None:
        if result["status"]["status_str"] != "success":
            raise SystemExit(f"ComfyUI generation failed: {result['status']}")
        images = [image for output in result["outputs"].values() for image in output.get("images", [])]
        if not images:
            raise SystemExit("ComfyUI produced no images")
        with urlopen(url + "/view?" + urlencode(images[0]), timeout=10) as response:
            if response.read(8) != b"\x89PNG\r\n\x1a\n":
                raise SystemExit("ComfyUI output is not a PNG")
        print("ComfyUI generated a PNG on CUDA")
        break
    time.sleep(2)
else:
    raise SystemExit("ComfyUI did not generate an image within 240 seconds")
PY
