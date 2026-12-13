# Qwen4 35B on RTX 5090

Open **Qwen4 Chat and API** in Ports. The same endpoint serves the browser chat and the OpenAI-compatible API at `/v1`. The server handles one request at a time and defaults to 8,192 tokens of context.

The first start downloads about 32 GB of pinned GGUF weights through the host Hugging Face cache when available. Verified files are kept in the app’s `models/` directory for subsequent starts. The artifact includes the engine binary and uses the verified GPU base's CUDA runtime. Weight files are downloaded separately from the artifact.

The recipe puts the quantized model trunk on the RTX 5090 and keeps per-layer embeddings in CPU memory to leave room for the context cache. It serves text. The smoke test verifies the GPU model, model listing, chat, active GPU memory, and reports a completion throughput sample.

[Qwen model and license](https://huggingface.co/Qwen/Qwen4-35B-A3B) · [Pinned Unsloth GGUF weights](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/tree/3260a77d6f04ad2a5b227b1915b6a1d148140fad) · [llama.cpp source and license](https://github.com/ggml-org/llama.cpp/tree/0528f5a21c8410eeccc66fa0b998c06f1f02d169)
