# Muse Glimmer 1.5 30B on RTX 5090

Open **Muse Glimmer Chat and API** in Ports (port 8080). The same private endpoint serves browser chat and the OpenAI-compatible API at `/v1`. The model ID is `muse-glimmer-1.5-30b`. Jade handles one request at a time, uses 131,072 tokens (128K) of context, and defaults to `low` reasoning effort. API callers can pass `reasoning_effort` (`low`, `medium`, `high`, or `xhigh`).

The recipe uses Jade's CUDA engine (`sm_120a` NVFP4 kernels) with Meta's published DFlash-2 INT4 draft model and prompt lookup. On first start it downloads and verifies about 18 GB of NVFP4 language-model shards and draft weights through the host Hugging Face cache when available. The files live under the app's persistent `models/` directory and are reused after restart.

The pinned app artifact includes the engine and its HTTP server and uses the verified GPU base's CUDA runtime. Jade uses a single RTX 5090 (`minCount: 1`). The smoke test checks the chat page, model listing, streaming and regular chat completions, engine decode throughput, and GPU VRAM allocation.

[Jade source and license](https://github.com/c4pt0r/jade/tree/94cabfb096e12ce87075753b20f7e638dc2a21f3) · [Pinned Muse Glimmer 1.5 30B NVFP4 weights and license](https://huggingface.co/meta-models/Muse-Glimmer-1.5-30B-NVFP4/tree/10be8b0abc62ea899ac715f7d9ad29517b203604) · [Pinned DFlash-2 draft](https://huggingface.co/meta-models/Muse-Glimmer-1.5-30B-GGUF/tree/916bf4e6737f6e99751310a7d4c569f21da516aa)
