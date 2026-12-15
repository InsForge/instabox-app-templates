"""Tests for gpu_check_targets.py against throwaway git repositories."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import textwrap
import unittest

SCRIPT = Path(__file__).with_name("gpu_check_targets.py")

RECIPE = """\
apiVersion: instabox.sh/v1alpha1
title: Demo
description: A demo app.
gpu:
  types: [h100, l4, t4]
  minCount: 1
diskGiB: 40
build: build.sh
services:
  - name: web
    command: [start.sh]
    port: 8080
    health: {path: /health, timeoutSeconds: 60}
test: smoke.sh
"""


class Targets(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.repo = Path(self.tmp.name)
        self.git("init", "-q", "-b", "main")
        self.write("templates/demo/template.yaml", RECIPE)
        self.write("templates/other/template.yaml", RECIPE)
        self.write("catalog/official/demo.yaml", "maintainers: [A]\nsource:\n  path: templates/demo\n")
        self.write("catalog/official/other.yaml", "maintainers: [A]\nsource:\n  path: templates/other\n")
        self.base = self.commit()

    def tearDown(self):
        self.tmp.cleanup()

    def git(self, *args):
        env = {**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@t",
               "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@t"}
        return subprocess.check_output(["git", *args], cwd=self.repo, text=True, env=env).strip()

    def write(self, path, text):
        file = self.repo / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(textwrap.dedent(text))

    def commit(self):
        self.git("add", "-A")
        self.git("commit", "-q", "--allow-empty", "-m", "change")
        return self.git("rev-parse", "HEAD")

    def targets(self):
        head = self.commit()
        output = subprocess.check_output([sys.executable, str(SCRIPT), self.base, head], cwd=self.repo, text=True)
        return [json.loads(line) for line in output.splitlines()]

    def test_nothing_changed(self):
        self.assertEqual(self.targets(), [])

    def test_recipe_change_orders_gpus_cheapest_first(self):
        self.write("templates/demo/README.md", "# Demo\n")
        self.assertEqual(self.targets(), [{
            "id": "official/demo", "path": "templates/demo", "gpus": ["t4", "l4", "h100"],
            "count": 1, "diskGiB": 40,
        }])

    def test_file_moved_out_of_a_recipe(self):
        self.git("mv", "templates/demo/template.yaml", "moved.yaml")
        (target,) = self.targets()
        self.assertEqual(target["id"], "official/demo")
        self.assertIn("missing", target["invalid"])

    def test_catalog_only_change(self):
        self.write("catalog/official/other.yaml", "maintainers: [B]\nsource:\n  path: templates/other\n")
        self.assertEqual([t["id"] for t in self.targets()], ["official/other"])

    def test_prefix_of_another_recipe_is_not_touched(self):
        self.write("templates/demo2/README.md", "# Not demo\n")
        self.assertEqual(self.targets(), [])

    def test_non_integer_disk_is_invalid(self):
        self.write("templates/demo/template.yaml", RECIPE.replace("diskGiB: 40", "diskGiB: 'x[$(touch pwned)0]'"))
        (target,) = self.targets()
        self.assertEqual(target["id"], "official/demo")
        self.assertIn("diskGiB", target["invalid"])
        self.assertNotIn("path", target)
        self.assertFalse((self.repo / "pwned").exists())

    def test_gpu_type_outside_slug_is_invalid(self):
        self.write("templates/demo/template.yaml", RECIPE.replace("[h100, l4, t4]", "['l4 $(id)']"))
        (target,) = self.targets()
        self.assertIn("invalid", target)

    def test_malformed_yaml_is_invalid(self):
        self.write("templates/demo/template.yaml", "gpu: [unclosed\n")
        (target,) = self.targets()
        self.assertIn("not valid YAML", target["invalid"])

    def test_bad_catalog_path_is_invalid(self):
        self.write("catalog/official/bad_name.yaml", "maintainers: [A]\nsource:\n  path: templates/demo\n")
        (target,) = self.targets()
        self.assertIn("invalid", target)

    def test_external_recipe_is_skipped(self):
        self.write("catalog/someone/ext.yaml", textwrap.dedent("""\
            maintainers: [S]
            source:
              repository: https://github.com/someone/app
              commit: 0123456789abcdef0123456789abcdef01234567
              path: .
            """))
        self.assertEqual(self.targets(), [{"id": "someone/ext", "skip": "external recipe: test its pinned checkout"}])


if __name__ == "__main__":
    unittest.main()
