"""Tests which host names the Strata recipes' start.sh lets Strata answer to."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

TEMPLATES = Path(__file__).resolve().parent.parent / "templates"
PUBLIC = "8080-abc.preview.example.test"

# Stands in for `strata launch`: records what it was given, then fails so start.sh ends.
STRATA = """\
#!/bin/sh
case "$*" in *--list-presets*) echo '[]'; exit 0 ;; esac
echo "args=$*"
echo "hosts=${STRATA_ALLOWED_HOSTS-unset}"
exit 3
"""


class StrataAllowedHosts(unittest.TestCase):
    def launch(self, template, **env):
        with tempfile.TemporaryDirectory() as tmp:
            artifact = Path(tmp) / "artifact"
            (artifact / "terminal/bin").mkdir(parents=True)
            (artifact / "terminal/python/bin").mkdir(parents=True)
            shutil.copy(TEMPLATES / template / "start.sh", artifact)
            strata = artifact / "terminal/bin/strata"
            strata.write_text(STRATA)
            strata.chmod(0o755)
            (artifact / "terminal/python/bin/python3").symlink_to(sys.executable)
            result = subprocess.run(
                [str(artifact / "start.sh")], capture_output=True, text=True, timeout=60,
                env={"PATH": os.environ["PATH"], "INSTABOX_DATA_DIR": f"{tmp}/data",
                     "INSTABOX_BIND_HOST": "127.0.0.1", "INSTABOX_PORT": "8080", **env})
        self.assertIn("--access local", result.stdout, result.stderr)
        return next(line.removeprefix("hosts=") for line in result.stdout.splitlines() if line.startswith("hosts="))

    def test_allowed_hosts(self):
        for template in ("strata-qwen4", "strata-inkling-2-mini"):
            with self.subTest(template):
                self.assertEqual(self.launch(template), "unset")
                self.assertEqual(self.launch(template, INSTABOX_PUBLIC_HOST=PUBLIC), PUBLIC)
                self.assertEqual(self.launch(template, STRATA_ALLOWED_HOSTS="mine.example"), "mine.example")
                self.assertEqual(
                    self.launch(template, STRATA_ALLOWED_HOSTS="mine.example", INSTABOX_PUBLIC_HOST=PUBLIC),
                    f"mine.example,{PUBLIC}")


if __name__ == "__main__":
    unittest.main()
