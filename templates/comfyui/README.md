# ComfyUI

Open the service on port 8188. In the Workflows panel, open `Starter` and queue a generation. The recipe stores inputs, generated images, and user workflows in `input`, `output`, and `user` under the app data directory.

In the sandbox's Files tab, open `/data/.instabox-app/data`. Put checkpoints in `models/checkpoints` and custom nodes in `custom_nodes`. Restart ComfyUI after installing a custom node. Both directories are kept when the app is reinstalled.

For a custom node with Python dependencies, install its requirements into the persistent `site-packages` directory before restarting ComfyUI:

```sh
cd /data/.instabox-app
uv pip install --python "$PWD/artifact/python/bin/python3" \
    --target "$PWD/data/site-packages" -r "data/custom_nodes/<node>/requirements.txt"
```

The build includes approximately 6.9 GB of weights for the [SDXL 1.0 base model](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0) under its [CreativeML Open RAIL++-M license](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/blob/462165984030d82259a11f4367a4eed129e94a7b/LICENSE.md). [ComfyUI](https://github.com/Comfy-Org/ComfyUI/tree/30c259cac8c08ff8d015f9aff3151cb525c9b702) has its own software license.

The smoke test checks that ComfyUI reports a CUDA device, submits a short workflow, and verifies the resulting PNG. See [Preview on a GPU machine](../../CONTRIBUTING.md#preview-on-a-gpu-machine).
