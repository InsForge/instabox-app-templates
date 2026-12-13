# Qwen4 35B on RTX 5090

Open **Qwen4 Chat and API** in Ports. The same private endpoint serves browser chat and the OpenAI-compatible API at `/v1`. The model ID is `qwen4-35b-a3b`. Jade handles one request at a time, uses 8,192 tokens of context, and defaults to direct responses. API callers can request reasoning with `reasoning_effort`.

The recipe uses Jade's CUDA engine with the published RadixArk DFlash2 draft and prompt lookup. On first start it downloads and verifies about 37 GB of Q4_K_XL model and draft weights through the host Hugging Face cache when available. Jade also builds about 11 GB of repacked expert weights. The files live under the app's persistent `models/` directory and are reused after restart.

The pinned app artifact includes the engine and its HTTP server and uses the verified GPU base's CUDA runtime. The smoke test checks the chat page, model listing, streaming and regular chat, engine throughput, and GPU allocation.

[Jade source and license](https://github.com/c4pt0r/jade/tree/acac251ae4686fc7a6cd549a60e6ed862c56e7d7) · [Qwen model and license](https://huggingface.co/Qwen/Qwen4-35B-A3B) · [Pinned Unsloth GGUF weights](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/tree/85a51187d937d87d799be9a10fa30732ee31432c) · [Pinned DFlash2 draft](https://huggingface.co/RadixArk/Qwen4-35B-A3B-Dflash2/tree/162f0a55c9d0649a91eaf7d4514df15f6c5c95c8)
