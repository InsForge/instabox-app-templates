# Inference & Chat

Open Inference & Chat from the sandbox's Ports tab on port 8080 and create your Open WebUI account on first launch. Select **qwen2.5:7b** to chat on the selected GPU. Open WebUI stores accounts, settings, and chats in the app's data directory.

For scripts on the sandbox, Ollama provides an OpenAI-compatible endpoint at `http://127.0.0.1:11434/v1`. To use an existing InstaBox Managed Inference endpoint in Open WebUI, add it as an OpenAI-compatible connection in **Settings → Connections**.

The recipe pins the Ollama and Open WebUI versions and verifies the bundled model digest. When a host cache is available, the builder fetches the same model blob from a [pinned Hugging Face mirror](https://huggingface.co/oyi77/qwen2.5-7b-GGUF/blob/730f07224ee89040b808d1991d0ffde012d82aaa/qwen2.5-7b-instruct-Q4_K_M.gguf). The smoke test checks that the UI starts, generates a reply through Ollama, and verifies GPU memory use.
Ollama runs generation on the GPU. Open WebUI uses the CPU build of PyTorch for optional UI features such as embeddings.

[Open WebUI provider configuration](https://docs.openwebui.com/getting-started/quick-start/connect-a-provider/)

## Bundled licenses

- Ollama uses MIT. Open WebUI 0.14.0 ships under its own license, which includes branding terms. This recipe uses the upstream interface and branding. [Ollama license](https://github.com/ollama/ollama/blob/v0.40.21/LICENSE), [Open WebUI license](https://github.com/open-webui/open-webui/blob/v0.14.0/LICENSE)
- The bundled quantized Qwen2.5 7B model uses Apache-2.0. [Model license](https://huggingface.co/Qwen/Qwen2.5-7B-Instruct/blob/main/LICENSE)
- CPython uses the PSF license. The build tooling for the standalone Python distribution uses MPL-2.0. Bundled third-party libraries carry their own notices. [Python 3.12 license](https://docs.python.org/3.12/license.html), [Python Build Standalone license](https://github.com/astral-sh/python-build-standalone/blob/main/LICENSE)
- The Ollama NVIDIA runtime includes third-party CUDA libraries under NVIDIA's terms. [CUDA Toolkit EULA](https://docs.nvidia.com/cuda/eula/index.html)
- The imageio-ffmpeg wrapper uses BSD-2-Clause. The FFmpeg executable it ships has separate terms that depend on its build configuration. Other Python dependencies are pinned in [requirements.lock](requirements.lock). [imageio-ffmpeg license](https://github.com/imageio/imageio-ffmpeg/blob/main/LICENSE), [FFmpeg license information](https://ffmpeg.org/legal.html)
