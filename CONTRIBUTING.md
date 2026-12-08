# Contribute an app template

## Write a recipe

1. Start with the [ComfyUI recipe](templates/comfyui/) or [JupyterLab recipe](templates/jupyter/).
2. Fill in `template.yaml` using the [recipe reference](RECIPE.md).
3. Pin the upstream source and dependencies. Include a README with the usage steps, data paths, and licenses for bundled software and models.
4. Write a smoke test that exercises the app on a real GPU. For example, generate an image or run a CUDA tensor operation.

Run the source checks with Python 3.11 or newer.

```sh
python3 -m venv .venv
.venv/bin/pip install -r tools/requirements.txt
.venv/bin/python tools/recipe.py validate templates/comfyui
.venv/bin/python tools/recipe.py validate
```

To check a recipe in another repository, pass the path to its directory to `validate`.

## Preview on a GPU machine

Use an x86-64 Linux GPU machine with NVIDIA driver support for CUDA 13.0. The reference recipes use Python 3.13, uv, curl, and standard Linux command-line tools. Run the commands from the checkout on the GPU machine. Preview executes the selected recipe's scripts with your privileges. Review a third-party recipe before running it.

```sh
.venv/bin/python tools/recipe.py build templates/comfyui \
    --gpu l4 --artifact /data/comfyui-preview/app
.venv/bin/python tools/recipe.py run templates/comfyui \
    --gpu l4 --artifact /data/comfyui-preview/app --data /data/comfyui-preview/state --service web
```

Keep the service running and use a second shell for the smoke test.

```sh
.venv/bin/python tools/recipe.py test templates/comfyui \
    --gpu l4 --artifact /data/comfyui-preview/app --data /data/comfyui-preview/state
```

Use an SSH tunnel to view the loopback service from your laptop. For ComfyUI, forward port 8188 and open `http://127.0.0.1:8188`. For JupyterLab, forward port 8888. For recipes with more than one service, run each service in its own shell before testing.

## Submit a recipe

Open a PR with an entry under `catalog/<namespace>/<slug>.yaml`. For a recipe maintained here, add the recipe under `templates/` and point the entry to its directory. For a recipe maintained elsewhere, give the public GitHub URL, a full commit SHA, and the path relative to that checkout.

```yaml
maintainers: [your-github-login]
source:
  repository: https://github.com/your-github-login/my-gpu-app
  commit: 0000000000000000000000000000000000000000
  path: .instabox
```

Use your GitHub login as the namespace. Use `path: .` for a recipe at the root of a checkout. Include the GPU types you tested and the smoke test results. Submit an updated source commit in a new PR when you release a new version.
