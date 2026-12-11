#!/usr/bin/env bash
set -euo pipefail

exec "${INSTABOX_ARTIFACT_DIR:?}/python/bin/python3" - "${INSTABOX_SERVICE_WEB_URL:?}" <<'PY'
import json
import sys
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from jupyter_client import KernelManager

url = sys.argv[1]
with urlopen(url + "/api/kernelspecs", timeout=5) as response:
    if "python3" not in json.load(response)["kernelspecs"]:
        raise SystemExit("Jupyter did not expose the Python kernel")
with urlopen(url + "/api/contents?" + urlencode({"content": 0}), timeout=5) as response:
    if json.load(response)["type"] != "directory":
        raise SystemExit("Jupyter did not expose a notebook directory")

kernel = KernelManager(kernel_name="python3")
kernel.start_kernel()
client = kernel.client()
client.start_channels()
try:
    client.wait_for_ready(timeout=30)
    reply = client.execute_interactive(
        "from huggingface_hub import hf_hub_download\nimport torch\n"
        "x = torch.tensor([2, 3], device='cuda')\nassert x.sum().item() == 5",
        timeout=60,
    )
    if reply["content"]["status"] != "ok":
        raise SystemExit("Jupyter's Python kernel could not run a CUDA tensor operation")
finally:
    client.stop_channels()
    kernel.shutdown_kernel(now=True)
PY
