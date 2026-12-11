# JupyterLab with PyTorch

Open JupyterLab from the sandbox's Ports tab on port 8888. Create a Python notebook and run a CUDA tensor operation.

```python
import torch
torch.tensor([2, 3], device="cuda").sum()
```

JupyterLab stores notebooks under `notebooks` in the app data directory. The bundled Hugging Face Hub client uses the host cache when available and stores downloaded files under `huggingface`. The preview serves JupyterLab over loopback. A managed deployment uses InstaBox private ingress for authentication.

See [Preview on a GPU machine](../../CONTRIBUTING.md#preview-on-a-gpu-machine).
