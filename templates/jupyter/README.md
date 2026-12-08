# JupyterLab with PyTorch

Open the service on port 8888. Create a Python notebook and run a CUDA tensor operation.

```python
import torch
torch.tensor([2, 3], device="cuda").sum()
```

JupyterLab stores notebooks under `notebooks` in the app data directory. The preview serves JupyterLab over loopback. A managed deployment requires InstaBox private ingress for authentication.

See [Preview on a GPU machine](../../CONTRIBUTING.md#preview-on-a-gpu-machine).
