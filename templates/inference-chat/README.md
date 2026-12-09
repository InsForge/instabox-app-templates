# 推理和聊天

Open the private preview and create your Open WebUI account on first launch. Select **qwen2.5:7b** to chat on the sandbox's L4. Open WebUI stores accounts, settings, and chats in the app's data directory.

For scripts on the sandbox, Ollama provides an OpenAI-compatible endpoint at `http://127.0.0.1:11434/v1`. To use an existing InstaBox Managed Inference endpoint in Open WebUI, add it as an OpenAI-compatible connection in **Settings → Connections**.

The recipe pins the Ollama and Open WebUI versions and verifies the bundled model digest. The smoke test checks that the UI starts, generates a reply through Ollama, and verifies GPU memory use.
Ollama runs generation on the GPU. Open WebUI uses the CPU build of PyTorch for optional UI features such as embeddings.

[Open WebUI provider configuration](https://docs.openwebui.com/getting-started/quick-start/connect-a-provider/)

## Bundled licenses

- Ollama uses MIT. Open WebUI 0.14.0 ships under its own license, which includes branding terms. This recipe uses the upstream interface and branding. [Ollama license](https://github.com/ollama/ollama/blob/v0.40.21/LICENSE), [Open WebUI license](https://github.com/open-webui/open-webui/blob/v0.14.0/LICENSE)
- The bundled quantized Qwen2.5 7B model uses Apache-2.0. [Model license](https://huggingface.co/Qwen/Qwen2.5-7B-Instruct/blob/main/LICENSE)
- Python uses the PSF license. The standalone Python distribution and the Ollama archive also include third-party components with their own terms. [Python 3.12 license](https://docs.python.org/3.12/license.html), [Python standalone distribution notices](https://github.com/astral-sh/python-build-standalone/tree/main/licenses)
- The imageio-ffmpeg wrapper uses BSD-2-Clause. The FFmpeg executable it ships has separate terms that depend on its build configuration. Other Python dependencies are pinned in [requirements.lock](requirements.lock). [imageio-ffmpeg license](https://github.com/imageio/imageio-ffmpeg/blob/main/LICENSE), [FFmpeg license information](https://ffmpeg.org/legal.html)
