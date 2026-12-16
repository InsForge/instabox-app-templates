"""Tests for recipe.py validate against throwaway repository checkouts."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

TOOLS = Path(__file__).resolve().parent

RECIPE = """\
apiVersion: instabox.sh/v1alpha1
title: Demo
description: A demo app.
gpu:
  types: [l4]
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


class Icons(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name) / "repo"
        shutil.copytree(TOOLS.parent / "schema", self.root / "schema")
        (self.root / "tools").mkdir()
        shutil.copy(TOOLS / "recipe.py", self.root / "tools")
        self.write("templates/demo/template.yaml", RECIPE)
        for script in ("build.sh", "smoke.sh"):
            self.write(f"templates/demo/{script}", "#!/bin/sh\n").chmod(0o755)
        self.write("catalog/official/demo.yaml", "maintainers: [A]\nsource:\n  path: templates/demo\n")

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, path, content):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        if isinstance(content, bytes):
            file.write_bytes(content)
        else:
            file.write_text(content)
        return file

    def validate(self):
        return subprocess.run([sys.executable, str(self.root / "tools/recipe.py"), "validate"],
                              capture_output=True, text=True)

    def assertValid(self):
        result = self.validate()
        self.assertEqual(result.returncode, 0, result.stderr)

    def assertInvalid(self, message):
        result = self.validate()
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn(message, result.stderr)

    def test_no_icons(self):
        self.assertValid()

    def test_svg(self):
        self.write("icons/official/demo.svg", "<svg xmlns='http://www.w3.org/2000/svg'/>")
        self.assertValid()

    def test_png(self):
        self.write("icons/official/demo.png", b"\x89PNG\r\n\x1a\n")
        self.assertValid()

    def test_two_icons_for_one_entry(self):
        self.write("icons/official/demo.svg", "<svg/>")
        self.write("icons/official/demo.png", b"\x89PNG\r\n\x1a\n")
        self.assertInvalid("more than one icon")

    def test_no_catalog_entry(self):
        self.write("icons/official/other.svg", "<svg/>")
        self.assertInvalid("for a catalog entry")

    def test_other_extension(self):
        for name in ("demo.jpg", "demo.SVG", "demo.svg.png", "demo"):
            with self.subTest(name=name):
                file = self.write(f"icons/official/{name}", "x")
                self.assertInvalid("for a catalog entry")
                file.unlink()

    def test_wrong_depth(self):
        for path in ("icons/demo.svg", "icons/official/demo/icon.svg", "icons/x/official/demo.svg"):
            with self.subTest(path=path):
                file = self.write(path, "<svg/>")
                self.assertInvalid("for a catalog entry")
                file.unlink()

    def test_size_limit(self):
        self.write("icons/official/demo.png", b"\0" * 256 * 1024)
        self.assertValid()
        self.write("icons/official/demo.png", b"\0" * (256 * 1024 + 1))
        self.assertInvalid("at most 256 KiB")

    def test_symlinked_file(self):
        self.write("outside.svg", "<svg/>")
        (self.root / "icons/official").mkdir(parents=True)
        os.symlink("../../outside.svg", self.root / "icons/official/demo.svg")
        self.assertInvalid("not symlinks")

    def test_symlinked_directory(self):
        self.write("elsewhere/demo.svg", "<svg/>")
        (self.root / "icons").mkdir()
        os.symlink("../elsewhere", self.root / "icons/official")
        self.assertInvalid("not symlinks")


if __name__ == "__main__":
    unittest.main()
