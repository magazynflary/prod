"""Tests of scripts/check-decap-config.py that need no Hugo build.

    python3 -m unittest tests/test_check_decap_config.py   (part of make test-decap-config)
"""

import os
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "scripts", "check-decap-config.py")
ENVIRONMENTS = ("production", "test", "development", "preview", "preview-test")


def check(public, environment):
    return subprocess.run([sys.executable, SCRIPT, public, "--environment", environment],
                          capture_output=True, text=True)


class NotABuild(unittest.TestCase):
    """A directory without a build is a setup error (exit 2), never a pass."""

    def test_missing_directory(self):
        with tempfile.TemporaryDirectory() as tmp:
            for env in ENVIRONMENTS:
                with self.subTest(env):
                    res = check(os.path.join(tmp, "typo"), env)
                    self.assertEqual(res.returncode, 2, res.stdout + res.stderr)
                    self.assertNotIn("✓", res.stdout)

    def test_directory_without_index_html(self):
        with tempfile.TemporaryDirectory() as tmp:
            for env in ENVIRONMENTS:
                with self.subTest(env):
                    res = check(tmp, env)
                    self.assertEqual(res.returncode, 2, res.stdout + res.stderr)
                    self.assertIn("index.html", res.stderr)


if __name__ == "__main__":
    unittest.main()
