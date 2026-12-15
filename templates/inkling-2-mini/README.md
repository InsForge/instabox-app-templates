# Inkling 2 Mini

Serves [Thinking Machines' Inkling 2 Mini](https://huggingface.co/thinkingmachines/Inkling-2-Mini) (26.4B parameters, 3.4B active) with vLLM and DSpark speculative decoding, the draft head shipped in the checkpoint. Open **Inkling 2 Mini API** on port 8000 in the sandbox's Ports tab. The API is OpenAI-compatible at `/v1` and the model ID is `inkling-2-mini`.

```sh
curl "$URL/v1/chat/completions" -H 'Content-Type: application/json' -d '{
  "model": "inkling-2-mini",
  "messages": [{"role": "user", "content": "Write a Python function that reverses a string."}]
}'
```

Thinking is on: the reasoning comes back in `reasoning_content` and the answer in `content`. Tool calls use the OpenAI `tools` field. Image input is off (`--language-model-only`).

On first start the server downloads about 20 GB of weights at the pinned revision, through the host's Hugging Face cache when there is one, and compiles its Triton kernels. That takes 5 to 10 minutes. Later starts take about 2 minutes.

## GPUs

| GPU | Settings | Measured, one request at a time |
| --- | --- | --- |
| 1x A100 40 GB | 8k context, 3 draft tokens, sm_80 patches | about 230 tok/s on code, 157 on prose |
| 2x A100 40 GB | model split over both, 32k context, 4 draft tokens | about 320 tok/s on code, 200 on prose |
| 1x H100 80 GB | 32k context, 4 draft tokens | about 300 tok/s on code, 190 on prose |

These are the numbers InstaBox measured for the same runtime in its gpu-inference template. On A100s the server splits the model over every GPU of the sandbox. On an H100 it uses one GPU, and more GPUs do not make it faster. The release smoke test runs on one GPU: it lists the model, checks an arithmetic answer and makes a tool call. Up to 8 requests run at once. Larger batches and sampling above temperature 0 have not been measured.

## Data and licenses

The weights live in `huggingface/` and the compiled kernels in `cache/` in the app data directory. Both are reused after a restart.

- Model: [thinkingmachines/Inkling-2-Mini at b85c3cfa](https://huggingface.co/thinkingmachines/Inkling-2-Mini/tree/b85c3cfa615fc413cc9af3379f491b963f3b586a), Apache License 2.0.
- [vLLM](https://github.com/vllm-project/vllm): release 0.35.0 and the nightly `0.34.0rc1.dev1161+g8399da378` that serves the model, Apache License 2.0.
- The Inkling patch and the sm_80 stand-ins come from [inkling-2-mini-sm80](https://github.com/snailbrainx/inkling-2-mini-sm80/tree/23dbf478a5b9fc4dd314b26c9d58c94692c06395), Apache License 2.0. [inkling/NOTICE](inkling/NOTICE) lists each file.
- Python packages: [requirements.lock](requirements.lock) and [inkling/requirements-inkling.txt](inkling/requirements-inkling.txt), each pinned by sha256.
