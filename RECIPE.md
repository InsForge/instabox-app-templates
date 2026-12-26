# App template reference

A recipe is the directory containing `template.yaml`. A catalog entry gives it a stable ID and identifies the maintainers and source. The schemas define the [recipe fields](schema/app-template.v1alpha1.json) and [catalog fields](schema/catalog-entry.v1alpha1.json).

| Field | Meaning |
| --- | --- |
| `apiVersion` | `instabox.sh/v1alpha1` |
| `title`, `description` | Text for the app catalog |
| `gpu.types`, `gpu.minCount` | Candidate GPU types and the minimum number of cards, chosen from 1, 2, 4, and 8. The catalog offers tested GPU types and uses the minimum when no count is requested. |
| `gpu.maxCount` | Optional integer limit for apps that cannot use larger allocations. It must be at least the minimum. When omitted, the GPU type's offered counts determine the upper limit. |
| `diskGiB` | Minimum disk space the app requests, including the largest of its `models` |
| `build` | Executable path relative to the recipe |
| `services` | Named HTTP services with an executable, arguments, port, and health check. The first starts for every machine. Extra services require `optional: true` and a `title`. |
| `data` | Optional list of directories relative to the app's writable data directory |
| `models` | Optional list of models the user picks one of when creating the machine. See [Models](#models). |
| `test` | Executable path relative to the recipe for the GPU smoke test |

The validator checks source files, service name and port uniqueness, and catalog entries. An external catalog entry is validated as a reference. Validate the recipe itself from the pinned checkout. The platform determines whether the requested GPU types, count, and disk size are available.

Existing recipes may use `gpu.count` in place of `gpu.minCount`. Use only one of these fields. Published releases that predate GPU count limits default to one GPU when no count is selected.

## Icon

A catalog entry's icon is the file `icons/<namespace>/<slug>.svg` or `icons/<namespace>/<slug>.png`, named like `catalog/<namespace>/<slug>.yaml`. Use the upstream project's own logo, square, in a file of at most 256 KiB. The dashboard shows it on the template's card at 24 to 36 px on a dark background and renders it with `<img>`. Check that an SVG has no scripts, event handlers, or external references. The validator checks each icon's name and size and allows one icon per entry.

## Build

The builder runs `build` with the recipe as its working directory. `INSTABOX_GPU_TYPE` names the GPU target. `INSTABOX_ARTIFACT_DIR` is an empty directory where the script writes the application. Include every service entrypoint at the path given by its `command[0]`.

The artifact can be installed at a different absolute path. Portable releases build it once and run the same archive on each tested GPU and pinned base. Keep build output independent of `INSTABOX_GPU_TYPE` for these releases. Reference files relative to `INSTABOX_ARTIFACT_DIR` and use portable launch commands. The reference recipes create a relocatable Python environment and launch modules with its Python interpreter. Keep installed files read-only at runtime and write app state under `INSTABOX_DATA_DIR`.

For public Hugging Face weights, use `HF_ENDPOINT` when the GPU builder supplies it and default to `https://huggingface.co`. Pin the model revision and verify the checksum. Bundled weights are available locally at service startup.

## Models

A recipe that runs more than one set of weights lists them under `models`, at least two. Exactly one has `default: true`: it is used when the user picks none, and usually ships in the artifact with no `files`. Each model has a `name` (a slug), a `title`, an optional one-line `description`, and optional `gpus`, the recipe's GPU types it fits on (all of them when omitted).

`files` lists the weights the platform downloads before the services start. Each file names a public Hugging Face `repo`, a commit `revision`, the file's `path` in the repository, its `sha256` and `size` in bytes, and its `dest` under `$INSTABOX_DATA_DIR/models`. The platform reads it from the GPU host's Hugging Face cache, or from the Hub, writes it under a temporary name, and renames it into place once the checksum matches. A file already at `dest` is kept. Gated and private repositories are not supported.

The catalog shows a model only after an administrator offers it. The smoke test runs the default model; check each other model on a GPU machine before offering it.

## Start a service

The runtime executes `command` as arguments from the artifact directory. Every service receives `INSTABOX_ARTIFACT_DIR`, `INSTABOX_DATA_DIR`, `INSTABOX_GPU_TYPE`, `INSTABOX_GPU_COUNT`, `INSTABOX_BIND_HOST`, and `INSTABOX_PORT`. A recipe with `models` also receives `INSTABOX_APP_MODEL`, the name of the model the machine runs. `INSTABOX_GPU_COUNT` is the number of GPUs allocated to the sandbox. `INSTABOX_PUBLIC_HOST` is the host name of the service's published URL. Requests that reach the service through that URL carry it as `Host`, so add it to the allowed hosts of an app that checks them. It can be absent, for example in a preview, so read it as `${INSTABOX_PUBLIC_HOST:-}`. The service runs in the foreground as an unprivileged user. Seed initial content only when the destination is absent. Keep the service port behind authenticated private ingress when using a non-loopback bind address.

Use `INSTABOX_GPU_COUNT` when the app can use more GPUs, for example to set a supported tensor-parallel size. The same artifact digest serves every count. The platform checks that the app starts at the chosen count. The release smoke test exercises the workload only at `gpu.minCount`, and larger allocations carry no performance guarantee.

The runtime checks the service's HTTP health path during preparation. Use `timeoutSeconds` for ordinary startup and the optional `prepareTimeoutSeconds` for a longer first preparation, such as downloading model weights. A response in the 2xx range indicates readiness. Use a health path that can be checked on the machine without user credentials. Managed portable releases publish ready services in the sandbox's Ports tab with private authenticated access.

## Test a release

Run `test` from the recipe directory against services started from the staged artifact. The test receives the artifact and data directories, the GPU type and count, and one `INSTABOX_SERVICE_<NAME>_URL` per service. The publication pipeline provisions the recipe's minimum GPU count for each target. Uppercase the service name and replace hyphens with underscores to form the environment variable name. Exit nonzero if the app fails its workload.

The publication pipeline should record the recipe commit, base digest, artifact digest, and GPU test result. The catalog can offer a GPU type after that target passes its test.

## Update the reference recipes' Python dependencies

Edit `requirements.in` and regenerate the lock from the recipe directory.

```sh
uv pip compile requirements.in -o requirements.lock --no-header \
    --python-version 3.13 --python-platform x86_64-manylinux_2_28 --only-binary :all:
```

Build the new artifact and run the GPU smoke test for each requested target.
