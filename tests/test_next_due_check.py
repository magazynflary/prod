"""Tests of scripts/next-due-check.py, the hourly check's rule for /next-due.json.

    python3 -m unittest tests/test_next_due_check.py
"""

import os
import subprocess
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "scripts", "next-due-check.py")
NOW = "2027-01-11T00:00:00Z"

# (case, published marker as served - "" when the file is missing, due?)
TABLE = [
    ("null", '{"next":null}', False),
    ("future", '{"next":"2027-01-11T00:00:01Z"}', False),
    ("past", '{"next":"2027-01-10T23:59:59Z"}', True),
    ("exactly now", '{"next":"2027-01-11T00:00:00Z"}', True),
    ("past, another time zone", '{"next":"2027-01-11T00:30:00+01:00"}', True),
    ("missing (404: curl -f prints nothing)", "", False),
    ("invalid JSON", '{"next":', False),
    ("an HTML error page", "<!DOCTYPE html><title>404</title>", False),
    ("an object without next", '{"due":"2027-01-10T00:00:00Z"}', False),
    ("not an object", '["2027-01-10T00:00:00Z"]', False),
    ("a non-time string", '{"next":"soon"}', False),
    ("a date without a time", '{"next":"2027-01-10"}', False),
    ("a time without a time zone", '{"next":"2027-01-10T00:00:00"}', False),
    ("a number", '{"next":1799539200}', False),
]


def run(marker, *args):
    return subprocess.run([sys.executable, "-I", SCRIPT, *args], input=marker,
                          capture_output=True, text=True)


class Decision(unittest.TestCase):
    """Exit 0 (build) only for a moment at or before now; exit 1 otherwise."""

    def test_table(self):
        for case, marker, due in TABLE:
            with self.subTest(case):
                res = run(marker, "--now", NOW)
                self.assertEqual(res.returncode, 0 if due else 1, res.stdout + res.stderr)
                self.assertTrue(res.stdout.startswith("due: " if due else "not due: "), res.stdout)

    def test_clock_by_default(self):
        self.assertEqual(run('{"next":"2000-01-01T00:00:00Z"}').returncode, 0)
        self.assertEqual(run('{"next":"9999-01-01T00:00:00Z"}').returncode, 1)

    def test_bad_now_is_a_usage_error(self):
        self.assertEqual(run('{"next":null}', "--now", "soon").returncode, 2)


if __name__ == "__main__":
    unittest.main()
