---
name: create-app-template
description: Create, port or update an InstaBox GPU app template (a recipe under templates/ plus its catalog entry) in the instabox-app-templates repository, check it on a real GPU, and open the pull request. Use when someone asks to add, package, write, fix or submit an app template, recipe or GPU app for InstaBox, such as "make a template for ComfyUI/vLLM/Whisper/my model".
---

# Create an InstaBox app template

An app template is a recipe directory (`templates/<slug>/`) and a catalog entry (`catalog/<namespace>/<slug>.yaml`). InstaBox builds the recipe once into a portable artifact, starts its services on each GPU type the recipe lists, runs its smoke test, and lists the app only on GPU types that pass.

[RECIPE.md](../../../RECIPE.md) is the contract and [the schemas](../../../schema/) are what CI checks. Read RECIPE.md before writing files. This skill is the order of work and the mistakes reviews keep finding.

## 1. Pick a reference recipe and copy it

| The app is | Start from |
| --- | --- |
| A Python web UI or notebook | `templates/jupyter` |
| A small HTTP API around a model, with bundled weights | `templates/qwen-tts` or `templates/faster-whisper` |
| A large upstream app with optional extra services | `templates/comfyui` |
| An LLM server that downloads weights on first start | `templates/qwen4-5090` or `templates/inference-chat` |

```sh
cp -R templates/jupyter templates/<slug>
```

Use a lowercase hyphenated slug (`my-gpu-app`). Replace every file you copied; do not leave another app's pins, ports or test.

## 2. Write `template.yaml`

- `title` (≤ 80 chars) and `description` (≤ 240 chars, one sentence) show on the dashboard card. Say what the user gets, not how it is built.
- `gpu.types`: only types you expect to work. Current slugs in the reference recipes: `t4`, `l4`, `a100`, `rtx4090`, `rtx5090`, `h100`, `pro6000`. A type that fails its GPU test is simply not offered.
- `gpu.minCount`: 1, 2, 4 or 8, the smallest allocation the app runs on. Set `gpu.maxCount` only for a hard upper limit. Do not use the old `gpu.count`.
- `diskGiB`: artifact + bundled weights + first-start downloads + headroom.
- `services`: the first service starts on every machine and must not be `optional`. Every extra service needs `optional: true` and a `title`. Names and ports must be unique; ports are 1024–65535.
- `health.path` must return 2xx without credentials once the app can serve. Use `timeoutSeconds` (≤ 900) for a normal start and add `prepareTimeoutSeconds` (≤ 3600) only when the first start downloads or converts weights.
- `data`: directories under the app's writable data directory that hold user state (outputs, notebooks, downloaded models).

## 3. Write `build.sh`

Runs from the recipe directory with `INSTABOX_ARTIFACT_DIR` (empty output directory) and `INSTABOX_GPU_TYPE`. `uv`, `curl`, Python 3 and standard Linux tools are available.

- **Portable output.** One build serves every GPU type and is installed at a different absolute path. Do not branch on `INSTABOX_GPU_TYPE`, do not bake absolute build paths into scripts, and launch through the artifact's own interpreter (`"$artifact/python/bin/python3" -m ...`). The reference recipes install a relocatable CPython with `uv python install` and `uv pip sync --link-mode copy`; copy that block.
- **Pin everything.** Python dependencies go through `requirements.in` → `requirements.lock` (command in RECIPE.md; `--only-binary :all:`). Upstream git sources are pinned to a commit. Model files are pinned to a Hugging Face revision and each file is checked with `sha256sum -c` (see `templates/qwen-tts/build.sh`).
- **Hugging Face downloads** use `${HF_ENDPOINT:-https://huggingface.co}` so the builder's cache is used.
- Install every service entrypoint at the path its `command[0]` names, mode 0755. The build fails if one is missing.
- Use `set -euo pipefail` and clean temporary directories with a trap.

## 4. Write the service scripts (`start.sh` and friends)

The runtime runs `command` from the artifact directory, in the foreground, as an unprivileged user, with `INSTABOX_ARTIFACT_DIR`, `INSTABOX_DATA_DIR`, `INSTABOX_GPU_TYPE`, `INSTABOX_GPU_COUNT`, `INSTABOX_BIND_HOST` and `INSTABOX_PORT`.

- Bind to `"$INSTABOX_BIND_HOST"` and `"$INSTABOX_PORT"`; never hard-code `0.0.0.0` or the port. InstaBox puts the port behind authenticated private ingress, so the app should not add its own login token (see `templates/jupyter/start.sh`).
- If the app refuses unknown `Host` headers, append `INSTABOX_PUBLIC_HOST`, the published URL's host name, to its allowed hosts and keep any the user set. Do it only when the variable is set: a preview has none, and `set -u` stops on it (see `templates/strata-qwen4/start.sh`).
- `exec` the server so it is the foreground process.
- The artifact is read-only at runtime. Write everything (caches, databases, config, outputs) under `$INSTABOX_DATA_DIR`. Create the directories with `mkdir -p` and seed starter files only when the destination is absent, so a restart never overwrites user work.
- Source `/etc/profile.d/instabox-gpu.sh` when it is readable and default `HF_HOME` to a directory under the data dir, as the references do, so the host model cache is used.
- If the app can use more GPUs, read `INSTABOX_GPU_COUNT` (for example as the tensor-parallel size). The smoke test only runs at `gpu.minCount`.

## 5. Write `smoke.sh`

Runs from the recipe directory after every service is healthy, with `INSTABOX_SERVICE_<NAME>_URL` per service (name uppercased, `-` → `_`), plus the artifact and data directories and the GPU type and count.

It must exercise the real workload on the GPU and exit nonzero on failure: generate an image, transcribe a bundled clip, synthesize audio and check it is not silent, run a CUDA tensor op, complete a chat request. A health or homepage check alone is not a smoke test. Assert the device is CUDA where the app reports it. Keep test inputs small and bundle them in the artifact.

## 6. Write `README.md`

Follow [templates/README.md](../../../templates/README.md): what the app starts and how to open it (Ports tab, port number), the first workload to try, how it uses more GPUs and what the smoke test covers, the files it keeps in the data directory, and links to the licenses of bundled software and models (pinned revisions). The dashboard's View details shows this file, so write it for the user of the app.

## 7. Add the catalog entry

`catalog/<namespace>/<slug>.yaml`, where the namespace is the author's GitHub login or hyphenated name. `official` is reserved for InsForge.

```yaml
maintainers: [Your Name]
author:
  name: Your Name
  github: https://github.com/your-github-login
source:
  path: templates/<slug>
```

Optionally add the card icon `icons/<namespace>/<slug>.svg` or `.png`: the upstream project's own square logo, from its repository or GitHub avatar, at most 256 KiB. The dashboard renders it with `<img>` at 24–36 px on a dark background. Check that an SVG has no scripts, event handlers or external references.

## 8. Validate (required, no GPU needed)

```sh
python3 -m venv .venv
.venv/bin/pip install -r tools/requirements.txt
.venv/bin/python tools/recipe.py validate templates/<slug>
.venv/bin/python tools/recipe.py validate        # the whole catalog, as CI runs it
bash -n templates/<slug>/*.sh
```

Fix every error before going further. The validator checks the schema, that `build` and `test` are executable, service names and ports, the catalog path, and icon names and sizes.

## 9. Preview on a real GPU

Use an x86-64 Linux NVIDIA machine. An InstaBox GPU sandbox works (paid organization): `instabox create --name <slug>-preview --gpu l4`, then copy the checkout to `/data` and run the commands there. Follow "Preview on a GPU machine" in [CONTRIBUTING.md](../../../CONTRIBUTING.md):

```sh
.venv/bin/python tools/recipe.py build templates/<slug> --gpu l4 --artifact /data/<slug>-preview/app
.venv/bin/python tools/recipe.py run templates/<slug> --gpu l4 \
    --artifact /data/<slug>-preview/app --data /data/<slug>-preview/state --service <first-service>
# in a second shell, with every service running:
.venv/bin/python tools/recipe.py test templates/<slug> --gpu l4 \
    --artifact /data/<slug>-preview/app --data /data/<slug>-preview/state
```

`build` needs a new artifact directory each time. To check that state survives a restart, stop the service, start it again with the same `--data`, and rerun `test`. Delete the preview sandbox when done (`instabox delete <slug>-preview`); GPU time is billed while it runs.

If no GPU is available, say so in the PR and leave the GPU types untested; do not claim a smoke result you did not run.

## 10. Open the pull request

One PR per recipe, from a branch, touching only `templates/<slug>/`, `catalog/<namespace>/<slug>.yaml` and its icon in `icons/<namespace>/`. In the PR body include:

- what the app is and the upstream project and model links, with licenses;
- the GPU types and counts you ran `build`, `run` and `test` on, and the smoke result for each (copy the last lines of output);
- anything that downloads on first start, and how long the first start took.

CI runs `tools/recipe.py validate`. Then the GPU check builds the recipe and runs its `smoke.sh` at the minimum GPU count in a temporary InstaBox GPU sandbox, and comments the result on the PR (the failing step and the last lines of its log). It tries the declared GPU types cheapest first and tests only the first one whose sandbox starts; the other declared types are not tested by it, so list in the PR body the ones you tested yourself. For InsForge members it runs again on every push. From outside InsForge it starts only after a maintainer adds the `gpu-check` label, and a new push removes the label, so after pushing a fix ask a maintainer to add it again. If it fails, read the comment, fix the recipe and push; do not ask for a merge while it is red. A passing check is not yet an offer: a maintainer publishes the build and adds it to the catalog. To update a recipe later, open a new PR.

## Checklist before opening the PR

- [ ] `validate` passes for the recipe and the whole catalog.
- [ ] Every dependency, upstream commit and model revision is pinned; model files are checksummed.
- [ ] The build does not depend on `INSTABOX_GPU_TYPE` or on absolute build paths.
- [ ] Services bind to `INSTABOX_BIND_HOST:INSTABOX_PORT`, run in the foreground, and write only under `INSTABOX_DATA_DIR`.
- [ ] The health path answers without credentials; timeouts cover a cold first start.
- [ ] `smoke.sh` runs a real GPU workload and fails loudly.
- [ ] README follows the template and links licenses.
- [ ] The PR body lists the GPU types tested and their smoke results.
- [ ] After opening it: the GPU check comment on the PR is green (or its failure is fixed in a new push).
