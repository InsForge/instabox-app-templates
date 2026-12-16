#!/usr/bin/env python3
"""List the catalog entries a pull request changes, with the GPU to test each on.

Reads only git objects: nothing from the pull request is executed. Every value
taken from the pull request is checked against this checkout's schemas before
it is printed, because the CI runner uses the output in shell commands. Prints
one JSON object per line: id, path, gpus (preferred order), count and diskGiB;
or id with skip or invalid and a reason.
"""

import argparse
import json
from pathlib import Path
import re
import subprocess

from jsonschema import Draft202012Validator
import yaml

ROOT = Path(__file__).resolve().parents[1]
ID_PART = re.compile(r"[a-z0-9]+(?:-[a-z0-9]+)*")
# Cheapest first, by price per GPU-hour (production gpuTypes, checked 2026-12-15):
# t4 $0.49, rtx4090 $0.59, l4 $0.64, rtx5090 $0.99, a100 $2.09, pro6000 $2.69.
# h100 is last: production has no H100 machines now, so it is only a fallback name.
DEFAULT_PREFER = "t4 rtx4090 l4 rtx5090 a100 pro6000 h100"


def validator(name):
    return Draft202012Validator(json.loads((ROOT / "schema" / f"{name}.v1alpha1.json").read_text()))


def git(*args):
    return subprocess.check_output(["git", *args], text=True)


def read(commit, path):
    """Parse a YAML file from a commit, or raise ValueError."""
    try:
        text = git("show", f"{commit}:{path}")
    except subprocess.CalledProcessError:
        raise ValueError(f"{path} is missing") from None
    try:
        return yaml.safe_load(text)
    except yaml.YAMLError as error:
        raise ValueError(f"{path} is not valid YAML: {error}") from None


def check(schema, data, path):
    error = next(schema.iter_errors(data), None)
    if error:
        raise ValueError(f"{path}: {error.json_path}: {error.message}")


def targets(base, head, prefer):
    changed = git("diff", "--name-only", "--no-renames", f"{base}...{head}").splitlines()
    catalog_schema, recipe_schema = validator("catalog-entry"), validator("app-template")
    for entry_path in git("ls-tree", "-r", "--name-only", head, "catalog/").splitlines():
        if not entry_path.endswith(".yaml"):
            continue
        parts = entry_path.removeprefix("catalog/").removesuffix(".yaml").split("/")
        if len(parts) != 2 or not all(ID_PART.fullmatch(part) for part in parts):
            if entry_path in changed:
                yield {"id": "(catalog)", "invalid": f"expected catalog/<namespace>/<slug>.yaml, not {entry_path}"}
            continue
        app_id = "/".join(parts)
        try:
            entry = read(head, entry_path)
            check(catalog_schema, entry, entry_path)
        except ValueError as error:
            if entry_path in changed:
                yield {"id": app_id, "invalid": str(error)}
            continue
        source = entry["source"]
        path = source["path"]
        if path == "." and "repository" not in source:
            if entry_path in changed:
                yield {"id": app_id, "invalid": "a recipe in this repository needs its own directory"}
            continue
        touched = entry_path in changed or any(name.startswith(path + "/") for name in changed)
        if not touched:
            continue
        if "repository" in source:
            yield {"id": app_id, "skip": "external recipe: test its pinned checkout"}
            continue
        try:
            manifest = read(head, f"{path}/template.yaml")
            check(recipe_schema, manifest, f"{path}/template.yaml")
        except ValueError as error:
            yield {"id": app_id, "invalid": str(error)}
            continue
        gpu = manifest["gpu"]
        types = gpu["types"]
        yield {
            "id": app_id,
            "path": path,
            "gpus": [t for t in prefer if t in types] + [t for t in types if t not in prefer],
            "count": gpu.get("minCount", gpu.get("count")),
            "diskGiB": manifest["diskGiB"],
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base")
    parser.add_argument("head")
    parser.add_argument("--prefer", default=DEFAULT_PREFER, help="GPU types to try, cheapest first")
    args = parser.parse_args()
    for target in targets(args.base, args.head, args.prefer.split()):
        print(json.dumps(target))


if __name__ == "__main__":
    main()
