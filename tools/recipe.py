#!/usr/bin/env python3
"""Validate app templates and preview them on a trusted GPU machine."""

import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
from urllib.error import URLError
from urllib.request import urlopen

from jsonschema import Draft202012Validator
import yaml

ROOT = Path(__file__).resolve().parents[1]
ID_PART = re.compile(r"[a-z0-9]+(?:-[a-z0-9]+)*")
ICON_MAX_BYTES = 256 * 1024


class UniqueKeysLoader(yaml.SafeLoader):
    def construct_mapping(self, node, deep=False):
        self.flatten_mapping(node)
        keys = set()
        for key_node, _ in node.value:
            key = self.construct_object(key_node, deep=deep)
            if not isinstance(key, str) or key in keys:
                raise ValueError(f"expected a unique string key at {key_node.start_mark}")
            keys.add(key)
        return super().construct_mapping(node, deep=deep)


def read_manifest(path, schema_name):
    schema = json.loads((ROOT / "schema" / f"{schema_name}.v1alpha1.json").read_text())
    data = yaml.load(path.read_text(), Loader=UniqueKeysLoader)
    errors = Draft202012Validator(schema).iter_errors(data)
    error = next(errors, None)
    if error:
        raise ValueError(f"{path}: {error.json_path}: {error.message}")
    return data


def resolve_inside(root, relpath):
    path = (root / relpath).resolve()
    if not path.is_relative_to(root):
        raise ValueError(f"{relpath} resolves outside {root}")
    return path


def executable(root, relpath):
    path = resolve_inside(root, relpath)
    if not path.is_file() or not os.access(path, os.X_OK):
        raise ValueError(f"{path} must be an executable file")
    return str(path)


def load_recipe(directory):
    manifest = read_manifest(resolve_inside(directory, "template.yaml"), "app-template")
    gpu = manifest["gpu"]
    minimum = gpu.get("minCount", gpu.get("count"))
    maximum = gpu.get("maxCount")
    if type(minimum) is not int or ("maxCount" in gpu and (type(maximum) is not int or maximum < minimum)):
        raise ValueError(f"{directory}: GPU counts must be integers and maxCount must be at least the minimum")
    gpu.pop("count", None)
    gpu["minCount"] = minimum
    executable(directory, manifest["build"])
    executable(directory, manifest["test"])
    for key in ("name", "port"):
        values = [service[key] for service in manifest["services"]]
        if len(values) != len(set(values)):
            raise ValueError(f"{directory}: duplicate service {key}")
    primary, *extras = manifest["services"]
    if primary.get("optional", False):
        raise ValueError(f"{directory}: the first service is required")
    for service in extras:
        if not service.get("optional", False) or not service.get("title", "").strip():
            raise ValueError(f"{directory}: additional services require optional: true and a title")
    models = manifest.get("models", [])
    if models:
        if len({model["name"] for model in models}) != len(models):
            raise ValueError(f"{directory}: duplicate model name")
        if sum(model.get("default", False) for model in models) != 1:
            raise ValueError(f"{directory}: exactly one model is the default")
    for model in models:
        if not set(model.get("gpus", gpu["types"])) <= set(gpu["types"]):
            raise ValueError(f"{directory}: model {model['name']} names a GPU type the recipe does not")
        if model.get("default") and set(model.get("gpus", gpu["types"])) != set(gpu["types"]):
            raise ValueError(f"{directory}: the default model must run on every GPU type")
        dests = [file["dest"] for file in model.get("files", [])]
        if len(dests) != len(set(dests)):
            raise ValueError(f"{directory}: model {model['name']} saves two files at one dest")
    return manifest


def validate_catalog():
    entries = sorted((ROOT / "catalog").glob("**/*.yaml"))
    if not entries:
        raise ValueError("catalog is empty")
    app_ids = set()
    for path in entries:
        app_id = path.relative_to(ROOT / "catalog").with_suffix("")
        if len(app_id.parts) != 2 or any(not ID_PART.fullmatch(part) for part in app_id.parts):
            raise ValueError(f"{path}: expected catalog/<namespace>/<slug>.yaml")
        app_ids.add(app_id)
        source = read_manifest(path, "catalog-entry")["source"]
        if "repository" in source:
            print(f"{app_id}: source reference valid. Validate the pinned checkout separately.")
        else:
            load_recipe(resolve_inside(ROOT, source["path"]))
            print(f"{app_id}: recipe valid")
    validate_icons(app_ids)


def validate_icons(app_ids):
    icons = ROOT / "icons"
    seen = set()
    for directory, subdirectories, files in os.walk(icons):
        for name in sorted(subdirectories + files):
            path = Path(directory, name)
            if path.is_symlink():
                raise ValueError(f"{path}: icons must be regular files, not symlinks")
            if name in subdirectories:
                continue
            app_id = path.relative_to(icons).with_suffix("")
            if path.suffix not in (".svg", ".png") or app_id not in app_ids:
                raise ValueError(f"{path}: expected icons/<namespace>/<slug>.svg or .png for a catalog entry")
            if app_id in seen:
                raise ValueError(f"{path}: {app_id} has more than one icon")
            seen.add(app_id)
            if not path.is_file() or path.stat().st_size > ICON_MAX_BYTES:
                raise ValueError(f"{path} must be a regular file of at most {ICON_MAX_BYTES // 1024} KiB")
            print(f"{app_id}: icon valid")


def wait_for_http(url, timeout):
    deadline = time.monotonic() + timeout
    while True:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise ValueError(f"service did not become healthy at {url} within {timeout}s")
        try:
            with urlopen(url, timeout=min(2, remaining)) as response:
                if 200 <= response.status < 300:
                    return
        except (URLError, TimeoutError):
            pass
        time.sleep(min(1, max(0, deadline - time.monotonic())))


def preview(args, directory, manifest):
    gpu = manifest["gpu"]
    if args.gpu not in gpu["types"]:
        raise ValueError(f"{args.gpu} is outside the recipe's requested GPU types")
    count = gpu["minCount"] if args.gpu_count is None else args.gpu_count
    if count < gpu["minCount"] or count > gpu.get("maxCount", count):
        raise ValueError(f"{count} GPUs is outside the recipe's requested count range")
    artifact = args.artifact.resolve()
    env = os.environ.copy()
    env["INSTABOX_GPU_TYPE"] = args.gpu
    env["INSTABOX_GPU_COUNT"] = str(count)
    default = next((model["name"] for model in manifest.get("models", []) if model.get("default")), None)
    if default:
        env["INSTABOX_APP_MODEL"] = default
    if args.action == "build":
        if artifact.exists():
            raise ValueError(f"choose a new artifact directory: {artifact}")
        artifact.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=artifact.parent) as temporary:
            output = Path(temporary) / "artifact"
            output.mkdir()
            env["INSTABOX_ARTIFACT_DIR"] = str(output)
            subprocess.run([executable(directory, manifest["build"])], cwd=directory, env=env, check=True)
            for service in manifest["services"]:
                executable(output, service["command"][0])
            output.rename(artifact)
        return

    if not artifact.is_dir():
        raise ValueError(f"build the artifact first: {artifact}")
    data = args.data.resolve()
    if data.is_relative_to(artifact) or artifact.is_relative_to(data):
        raise ValueError("the artifact and data directories must be separate")
    for path in manifest.get("data", []):
        resolve_inside(data, path).mkdir(parents=True, exist_ok=True)
    data.mkdir(parents=True, exist_ok=True)
    env.update(INSTABOX_ARTIFACT_DIR=str(artifact), INSTABOX_DATA_DIR=str(data))
    if args.action == "run":
        service = next((service for service in manifest["services"] if service["name"] == args.service), None)
        if service is None:
            raise ValueError(f"unknown service: {args.service}")
        env.update(INSTABOX_BIND_HOST="127.0.0.1", INSTABOX_PORT=str(service["port"]))
        entrypoint, *command_args = service["command"]
        command = executable(artifact, entrypoint)
        os.chdir(artifact)
        os.execve(command, [command, *command_args], env)

    for service in manifest["services"]:
        url = f"http://127.0.0.1:{service['port']}"
        health = service["health"]
        timeout = max(health["timeoutSeconds"], health.get("prepareTimeoutSeconds", 0))
        wait_for_http(url + health["path"], timeout)
        key = service["name"].upper().replace("-", "_")
        env[f"INSTABOX_SERVICE_{key}_URL"] = url
    subprocess.run([executable(directory, manifest["test"])], cwd=directory, env=env, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    validate = commands.add_parser("validate")
    validate.add_argument("recipe", nargs="?", type=Path)
    for action in ("build", "run", "test"):
        command = commands.add_parser(action)
        command.add_argument("recipe", type=Path)
        command.add_argument("--gpu", required=True)
        command.add_argument("--gpu-count", type=int, choices=(1, 2, 4, 8),
                             help="number of GPUs on this machine (defaults to the recipe minimum)")
        command.add_argument("--artifact", type=Path, required=True)
        if action != "build":
            command.add_argument("--data", type=Path, required=True)
        if action == "run":
            command.add_argument("--service", required=True)
    args = parser.parse_args()

    try:
        if args.recipe is None:
            validate_catalog()
        else:
            directory = args.recipe.resolve()
            manifest = load_recipe(directory)
            if args.action == "validate":
                print(f"{directory}: recipe valid")
            else:
                preview(args, directory, manifest)
    except (ValueError, OSError, subprocess.CalledProcessError, yaml.YAMLError) as error:
        print(f"recipe: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
