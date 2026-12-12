# InstaBox app templates

App templates package an application for an InstaBox GPU machine. Each recipe describes what to build, how to start it, and how to test it on a GPU. Authors can maintain recipes here or link to a pinned revision in their own public GitHub repository.

| Reference recipe | What it runs |
| --- | --- |
| [ComfyUI](templates/comfyui/) | ComfyUI with a starter workflow and a pinned SDXL checkpoint |
| [JupyterLab](templates/jupyter/) | JupyterLab with a CUDA-enabled PyTorch kernel |
| [Wan 2.2 Video](templates/wan-video/) | Text-to-video and image-to-video in ComfyUI |
| [Faster Whisper](templates/faster-whisper/) | Audio transcription with Whisper large-v3 |
| [Qwen3 Text-to-Speech](templates/qwen-tts/) | Text-to-speech with built-in voices and WAV download |
| [Inference & Chat](templates/inference-chat/) | Local Ollama inference and Open WebUI chat |

The catalog in this repository is a source index. Production listings depend on InstaBox building and passing a GPU test for each advertised GPU type. The `v1alpha1` interface is experimental.

See [Contributing](CONTRIBUTING.md) to validate, preview, or submit a recipe. See the [recipe reference](RECIPE.md) for the build and runtime contract.
