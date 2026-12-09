# Wan 2.2 Video

Open the seeded **Wan 2.2 5B** workflow in ComfyUI. Enter a prompt for text-to-video, or enable **Load Image** and upload a starting frame. For a quick first run on an L4, start with 640 × 352 and 33 frames. Generated videos are written under the app's output directory.

The recipe bundles the diffusion model, VAE, text encoder, and upstream workflow at pinned revisions. The GPU smoke test renders a small MP4 through the same ComfyUI service.

[Upstream workflow and model instructions](https://docs.comfy.org/tutorials/video/wan/wan2_2)
