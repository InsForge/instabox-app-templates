# Faster Whisper

Open Faster Whisper from the sandbox's Ports tab on port 8080. Upload audio up to 100 MiB and select **Transcribe**. Leave the language blank to detect it automatically, or enter a Whisper language code such as `en` or `zh`. The app runs Whisper large-v3 with CTranslate2 on the selected GPU and displays copyable text.

The model is bundled at a pinned revision. The smoke test transcribes the upstream JFK test fixture and checks the returned text.

[Upstream Faster Whisper](https://github.com/SYSTRAN/faster-whisper)

## Bundled licenses

- Faster Whisper, CTranslate2, and the converted Whisper large-v3 weights use MIT. [Faster Whisper](https://github.com/SYSTRAN/faster-whisper/blob/master/LICENSE), [CTranslate2](https://github.com/OpenNMT/CTranslate2/blob/master/LICENSE), [Whisper model card](https://huggingface.co/Systran/faster-whisper-large-v3/tree/edaa852ec7e145841d8ffdb056a99866b5f0a478)
- NVIDIA cuBLAS and cuDNN are distributed under their respective NVIDIA agreements. [CUDA Toolkit EULA](https://docs.nvidia.com/cuda/eula/index.html), [cuDNN license](https://docs.nvidia.com/cudnn/reference/eula/)
- The smoke fixture is an excerpt from JFK's inaugural address, a U.S. public-domain recording. [JFK Library recording](https://www.youtube.com/watch?v=5C3gqIR8RoI)
- Other Python dependencies are pinned in [requirements.lock](requirements.lock). Their distributions carry their own license notices, including notices for native libraries bundled in wheels.
