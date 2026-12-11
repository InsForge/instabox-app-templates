# Wan 2.2 Video

Open Wan 2.2 Video from the sandbox's Ports tab on port 8188 and load the seeded **Wan 2.2 5B** workflow in ComfyUI. Enter a prompt for text-to-video, or enable **Load Image** and upload a starting frame. For a quick first run on an L4, start with 640 × 352 and 33 frames. Generated videos are written under the app's output directory.

The recipe bundles the diffusion model, VAE, text encoder, and upstream workflow at pinned revisions. The GPU smoke test renders a small MP4 through the same ComfyUI service.

[Upstream workflow and model instructions](https://docs.comfy.org/tutorials/video/wan/wan2_2)

## Bundled licenses

- ComfyUI uses GPL-3.0. The bundled starter workflow uses MIT and this recipe adjusts its default resolution and frame count. [Pinned ComfyUI license](https://github.com/Comfy-Org/ComfyUI/blob/30c259cac8c08ff8d015f9aff3151cb525c9b702/LICENSE), [pinned workflow license](https://github.com/Comfy-Org/workflow_templates/blob/3e3621bf0c7753293735cca0337e60607d329e19/LICENSE)
- The repackaged Wan 2.2 5B diffusion weights, VAE, and text encoder are distributed under the model repository's Apache-2.0 license. [Comfy Org model card](https://huggingface.co/Comfy-Org/Wan-2.2)
- PyTorch uses BSD-3-Clause. Bundled NVIDIA CUDA libraries, including cuDNN, have separate NVIDIA terms. [PyTorch license](https://github.com/pytorch/pytorch/blob/v2.9.1/LICENSE), [CUDA Toolkit EULA](https://docs.nvidia.com/cuda/eula/index.html), [cuDNN license](https://docs.nvidia.com/cudnn/reference/eula/)
- Other Python dependencies are pinned in [requirements.lock](requirements.lock). Their distributions carry their own license notices.
