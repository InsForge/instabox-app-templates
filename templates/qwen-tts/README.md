# Qwen3 Text-to-Speech

Open Qwen3 Text-to-Speech from the sandbox's Ports tab on port 8080. Enter up to 500 characters, select a built-in voice and language, then choose **Generate speech**. Play the result or download the WAV.

This recipe uses the 0.6B CustomVoice model with its shipped speakers. The model and speech tokenizer are bundled at a pinned revision. The GPU smoke test generates speech and verifies the PCM WAV.

[Upstream Qwen3-TTS](https://github.com/QwenLM/Qwen3-TTS)

## Bundled licenses

- Qwen3-TTS, the 0.6B CustomVoice weights, and the bundled speech tokenizer use Apache-2.0. [Qwen3-TTS license](https://github.com/QwenLM/Qwen3-TTS/blob/main/LICENSE), [pinned model card](https://huggingface.co/Qwen/Qwen3-TTS-12Hz-0.6B-CustomVoice/tree/85e237c12c027371202489a0ec509ded67b5e4b5)
- PyTorch uses BSD-3-Clause and TorchAudio uses BSD-2-Clause. Bundled NVIDIA CUDA libraries, including cuDNN, have separate NVIDIA terms. [PyTorch license](https://github.com/pytorch/pytorch/blob/v2.9.1/LICENSE), [TorchAudio license](https://github.com/pytorch/audio/blob/v2.9.1/LICENSE), [CUDA Toolkit EULA](https://docs.nvidia.com/cuda/eula/index.html), [cuDNN license](https://docs.nvidia.com/cudnn/reference/eula/)
- Other Python dependencies are pinned in [requirements.lock](requirements.lock). Their distributions carry their own license notices.
