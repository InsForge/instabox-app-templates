# Contribute an app template

Coding agents can follow the [create-app-template skill](.claude/skills/create-app-template/SKILL.md). Claude Code finds it in `.claude/skills/` and Codex in `.agents/skills/`.

## Write a recipe

1. Start with the [ComfyUI recipe](templates/comfyui/) or [JupyterLab recipe](templates/jupyter/).
2. Fill in `template.yaml` using the [recipe reference](RECIPE.md). Set `gpu.minCount` to the smallest allocation on which the app runs. Set `gpu.maxCount` only when the app has a hard upper limit.
3. Pin the upstream source and dependencies. Use the [recipe README template](templates/README.md) to document usage, data paths, licenses, and how the app uses additional GPUs.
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

Preview defaults to the recipe's minimum count. To check a larger allocation, use a machine with that many GPUs and pass `--gpu-count` to both `run` and `test`.

## Submit a recipe

Open a PR with a recipe under `templates/` and an entry under `catalog/<namespace>/<slug>.yaml` pointing to its directory. Optionally add the upstream project's logo as `icons/<namespace>/<slug>.svg` or `.png` for the dashboard card. See [Icon](RECIPE.md#icon).

```yaml
maintainers: [Your Name]
author:
  name: Your Name
  github: https://github.com/your-github-login
source:
  path: templates/my-gpu-app
```

After you open the PR, the GPU check builds each recipe it changes and runs its smoke test at the recipe's minimum GPU count in a temporary InstaBox GPU sandbox. It tries the declared GPU types cheapest first and comments the result on the PR, with the last lines of the log when a step fails. It runs again on every push. For contributors outside InsForge, it runs after a maintainer reviews the recipe and adds the `gpu-check` label; a new push removes the label.

Use a stable lowercase namespace, such as your GitHub login or a hyphenated version of your name. InstaBox reserves the `official` namespace for InsForge-maintained recipes. You can omit `author` to credit the maintainers, or set `author.name` to a display name and optionally provide `author.github` as an HTTPS GitHub profile link. Include the GPU types you tested and the smoke test results. Submit a new PR to update your recipe.

Legacy references to external recipes can still be built from their pinned `source.repository`, `source.commit`, and `source.path`. Dashboard catalog attribution is generated for recipes kept in this repository.
