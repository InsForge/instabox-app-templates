# ComfyUI

Open the service on port 8188. In the Workflows panel, open `Starter` and queue a generation. The recipe stores inputs, generated images, and user workflows in `input`, `output`, and `user` under the app data directory.

In the sandbox's Files tab, open `/data/.instabox-app/data`. Put checkpoints in `models/checkpoints` and custom nodes in `custom_nodes`. Restart ComfyUI after installing a custom node. Both directories are kept when the app is reinstalled.

For a custom node with Python dependencies, install its requirements into the persistent `plugin-python` directory before restarting ComfyUI:

```sh
cd /data/.instabox-app
"$PWD/artifact/python/bin/python3" -m pip install \
    --prefix "$PWD/data/plugin-python" --constraint "$PWD/artifact/constraints.txt" \
    -r "data/custom_nodes/<node>/requirements.txt"
```

ComfyUI and JupyterLab load bundled packages first. If a node requires a conflicting version, use a node revision compatible with the bundled runtime.

## Models, ComfyUI-Manager and the Drive

ComfyUI finds a model in any of three places: the bundled SDXL base, the box's own `models` directory (`/data/.instabox-app/data/models/<type>`, for example `checkpoints`, `vae`, `loras`, `diffusion_models`, `text_encoders`), and, when the workspace Drive is mounted in the box, `/insta_drive/models/<type>`. A model already in the Drive is used without a download, from every box of the workspace.

ComfyUI-Manager (Manager in the menu) installs custom nodes and downloads models. Settings > InstaBox > **Download models to** picks where a download goes: **This box** (the default) or **Drive (shared)**, which is offered only when the Drive is mounted. A download is written under a temporary name and appears only once complete, so another box never reads half a file. The Missing Models dialog's Download button saves to your computer, not the box: use Manager's Model Manager instead.

Custom nodes Manager installs go to `custom_nodes` above. Python packages it installs for them go into the app's runtime and are lost when the app is reinstalled; for those, use the `plugin-python` steps above.

On a browser's first visit, ComfyUI opens the Starter workflow.

When you create the machine, you can pick the model it starts with. SDXL 1.0 ships with the app. FLUX.1 schnell ([Comfy-Org/Flux-1-Schnell](https://huggingface.co/Comfy-Org/Flux-1-Schnell), about 17 GB), Qwen-Image ([Comfy-Org/Qwen-Image](https://huggingface.co/Comfy-Org/Qwen-Image) with the [Lightning LoRA](https://huggingface.co/lightx2v/Qwen-Image-Lightning), about 32 GB) and Wan 2.2 Video (Wan 2.2 TI2V 5B from [Comfy-Org/Wan_2.2_ComfyUI_Repackaged](https://huggingface.co/Comfy-Org/Wan_2.2_ComfyUI_Repackaged), about 18 GB) are downloaded into `models` while the app is prepared, each under its Apache 2.0 license. The Starter workflow is based on the model's [ComfyUI template](https://github.com/Comfy-Org/workflow_templates), with the Lightning LoRA on for Qwen-Image (8 steps) and a 640×352, 33-frame video for Wan. Qwen-Image needs a GPU with at least 32 GB of memory.

The build includes approximately 6.9 GB of weights for the [SDXL 1.0 base model](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0) under its [CreativeML Open RAIL++-M license](https://huggingface.co/stabilityai/stable-diffusion-xl-base-1.0/blob/462165984030d82259a11f4367a4eed129e94a7b/LICENSE.md). [ComfyUI](https://github.com/Comfy-Org/ComfyUI/tree/30c259cac8c08ff8d015f9aff3151cb525c9b702) and [ComfyUI-Manager](https://github.com/Comfy-Org/ComfyUI-Manager/tree/13da9f7c60227d653c51d1c140269203468ce1fd) have their own software licenses.

The smoke test checks that ComfyUI reports a CUDA device, that models download to the box by default and ComfyUI-Manager answers, submits a short workflow, and verifies the resulting PNG. See [Preview on a GPU machine](../../CONTRIBUTING.md#preview-on-a-gpu-machine).
