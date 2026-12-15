#!/usr/bin/env python3
"""List the catalog entries a pull request changes, with the GPU to test each on.

Reads only git objects: nothing from the pull request is executed. Prints one
JSON object per line: id, path, gpus (preferred order), count, diskGiB, or
skip with a reason.
"""

import argparse
import json
import subprocess

import yaml


def git(*args):
    return subprocess.check_output(["git", *args], text=True)


def show(commit, path):
    try:
        return yaml.safe_load(git("show", f"{commit}:{path}"))
    except subprocess.CalledProcessError:
        return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base")
    parser.add_argument("head")
    parser.add_argument("--prefer", default="l4 t4 rtx4090 rtx5090 pro6000 a100 h100",
                        help="GPU types to try, cheapest first")
    args = parser.parse_args()
    changed = git("diff", "--name-only", f"{args.base}...{args.head}").split()
    entries = git("ls-tree", "-r", "--name-only", args.head, "catalog/").split()
    prefer = args.prefer.split()
    for entry_path in entries:
        if not entry_path.endswith(".yaml"):
            continue
        app_id = entry_path.removeprefix("catalog/").removesuffix(".yaml")
        entry = show(args.head, entry_path) or {}
        source = entry.get("source") or {}
        path = source.get("path", "")
        touched = entry_path in changed or (
            path and any(name.startswith(path.rstrip("/") + "/") for name in changed))
        if not touched:
            continue
        if "repository" in source:
            print(json.dumps({"id": app_id, "skip": "external recipe: test its pinned checkout"}))
            continue
        manifest = show(args.head, f"{path}/template.yaml")
        if not isinstance(manifest, dict) or not isinstance(manifest.get("gpu"), dict):
            print(json.dumps({"id": app_id, "path": path, "gpus": [], "count": 1, "diskGiB": 0}))
            continue
        gpu = manifest["gpu"]
        types = [t for t in gpu.get("types", []) if isinstance(t, str)]
        ordered = [t for t in prefer if t in types] + [t for t in types if t not in prefer]
        print(json.dumps({
            "id": app_id,
            "path": path,
            "gpus": ordered,
            "count": gpu.get("minCount", gpu.get("count", 1)),
            "diskGiB": manifest.get("diskGiB", 0),
        }))


if __name__ == "__main__":
    main()
