"""Tests of the guard for live pages: scripts/next-future.py --live, and the
step of .github/actions/site-build that runs it.

    python3 -m unittest tests/test_live_pages_guard.py

The guarantee: a page that is live (its content file path is in the live
site's /live-pages.json) and is not a draft is never left out of a production
build because of its date: the build stops before Hugo builds, and the error
names the file, its date on the live site and its new date. An unreadable live
list only warns.

Rows 1-13: the sequences of saving a date twice, each row a case here or in
scripts/test-release-by-date.sh, which builds them.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import textwrap
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "scripts", "next-future.py")
ACTION = os.path.join(ROOT, ".github", "actions", "site-build", "action.yml")
HEADER = "path,slug,title,date,expiryDate,publishDate,draft,permalink,kind,section\n"

ARTICLE = "content/artykuly/młodych-nie-ma-na-prowincji.md"
CALL = "content/cfp/szanse-przyszłości-–-nabór-tekstów-do-nr-2-2026.md"
ISSUE = "content/wydania/2-1.md"
OLD, MARCH, APRIL = ("2026-12-01T12:00:00+01:00", "2027-03-01T07:00:00+01:00",
                     "2027-04-01T06:00:00+02:00")
MARCH_UTC, APRIL_UTC = "2027-03-01T06:00:00Z", "2027-04-01T04:00:00Z"


def row(path, publish, draft="false"):
    """One line as "hugo list future" prints it (Hugo v0.174.0)."""
    return (f'"{path}",,Tytuł,{publish},0001-01-01T00:00:00Z,{publish},{draft},'
            "https://magazynflary.pl/a/,page,artykuly\n")


LIVE = {ARTICLE: OLD, CALL: OLD, ISSUE: OLD}

# (case, live list, rows of the future list, the printed dates)
BUILDS = [
    ("nothing in the future", LIVE, "", ""),
    ("row 1: never live, a future date", {ISSUE: OLD}, row(ARTICLE, MARCH), MARCH_UTC),
    ("row 1: never live, then a later date", {ISSUE: OLD}, row(ARTICLE, APRIL), APRIL_UTC),
    ("row 9: draft and a future date in one save", LIVE, row(ARTICLE, MARCH, "true"), ""),
    ("row 13, known limitation: renamed, with a future date", LIVE,
     row("content/artykuly/nowa-nazwa.md", MARCH), MARCH_UTC),
]

# (case, rows of the future list, [(file, new date in the message)])
STOPS = [
    ("row 3: a live article, a future date",
     row(ARTICLE, MARCH), [(ARTICLE, "2027-03-01 07:00:00")]),
    ("row 4: then another future date",
     row(ARTICLE, APRIL), [(ARTICLE, "2027-04-01 06:00:00")]),
    ("row 10: among pages that may wait",
     row("content/artykuly/nowy.md", APRIL) + row(ARTICLE, MARCH), [(ARTICLE, "2027-03-01 07:00:00")]),
    ("row 11: a call and an issue page, each named",
     row(CALL, MARCH) + row(ISSUE, APRIL),
     [(CALL, "2027-03-01 07:00:00"), (ISSUE, "2027-04-01 06:00:00")]),
]

# (case, the text of the live list; None = no file): a warning, the build goes on
UNREADABLE = [
    ("row 12: no file (first build, site unreachable)", None),
    ("empty file", ""),
    ("not JSON", "<!doctype html><title>404</title>"),
    ("cut in the middle", json.dumps(LIVE)[:40]),
    ("not an object", json.dumps(list(LIVE))),
    ("no pages", "{}"),
    ("a date that is not text", json.dumps({ARTICLE: None})),
    ("not UTF-8", b'{"\xff": "x"}'),
]


class Guard(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)

    def run_script(self, rows, live, env=None, header=HEADER, options=()):
        path = os.path.join(self.dir, "live.json")
        if os.path.exists(path):
            os.remove(path)
        if live is not None:
            with open(path, "wb") as f:
                f.write(live if isinstance(live, bytes) else live.encode())
        res = subprocess.run([sys.executable, *options, "-I", SCRIPT, "--live", path], env=env,
                             input=(header + rows).encode(), capture_output=True)
        res.stdout, res.stderr = res.stdout.decode(), res.stderr.decode(errors="replace")
        return res

    def test_builds(self):
        for case, live, rows, expected in BUILDS:
            with self.subTest(case):
                res = self.run_script(rows, json.dumps(live, ensure_ascii=False))
                self.assertEqual((res.returncode, res.stdout, res.stderr), (0, expected + "\n", ""))

    def test_a_live_page_with_a_future_date_stops_the_build(self):
        for case, rows, pages in STOPS:
            with self.subTest(case):
                res = self.run_script(rows, json.dumps(LIVE, ensure_ascii=False))
                self.assertEqual((res.returncode, res.stdout), (1, ""), res.stderr)
                errors = res.stderr.splitlines()
                self.assertEqual(len(errors), len(pages), errors)
                for line, (path, new) in zip(errors, pages):
                    self.assertTrue(line.startswith(f"::error::{path} "), line)
                    for part in ("already published", "2026-12-01 12:00:00", new,
                                 "restore the date", "publish it as a draft (\"Wersja robocza\"), wait until it "
                                 "is gone from the site, then set the future date and switch "
                                 "\"Wersja robocza\" off."):
                        self.assertIn(part, line)

    def test_an_unreadable_live_list_warns_and_builds(self):
        for case, live in UNREADABLE:
            with self.subTest(case):
                res = self.run_script(row(ARTICLE, MARCH), live)
                self.assertEqual((res.returncode, res.stdout), (0, MARCH_UTC + "\n"), res.stderr)
                self.assertEqual(len(res.stderr.splitlines()), 1, res.stderr)
                self.assertTrue(res.stderr.startswith("::warning::"), res.stderr)

    def test_an_unreadable_future_list_stops_the_build(self):
        for header in ("", HEADER.replace("path", "file")):
            with self.subTest(header):
                res = self.run_script(row(ARTICLE, MARCH), json.dumps(LIVE), header=header)
                self.assertEqual((res.returncode, res.stdout), (2, ""), res.stderr)

    def test_polish_names_match_whatever_the_encoding_of_the_runner(self):
        # utf8=0: Python before 3.15 takes the encoding from the locale.
        res = self.run_script(row(ARTICLE, MARCH), json.dumps(LIVE),
                              env={"LC_ALL": "en_US.ISO-8859-1"}, options=("-X", "utf8=0"))
        self.assertEqual(res.returncode, 1, res.stderr)
        self.assertIn(ARTICLE, res.stderr)

    def test_a_percent_sign_survives_the_workflow_command(self):
        path = "content/artykuly/50%0A.md"
        res = self.run_script(row(path, MARCH), json.dumps({path: OLD}))
        self.assertEqual(res.returncode, 1)
        self.assertIn("50%250A.md", res.stderr)


class BuildStep(unittest.TestCase):
    """The step "Build with Hugo" as written in the action, with a stub hugo."""

    def run_step(self, environment, live, rows):
        work = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, work)
        with open(ACTION, encoding="utf-8") as f:
            step = re.search(r"(?ms)^    - name: Build with Hugo$.*?^      run: \|\n(.*?)(?=^    \S|\Z)", f.read())[1]
        step = re.sub(r"\$\{\{.*?\}\}", "https://magazynflary.pl", textwrap.dedent(step))
        os.mkdir(os.path.join(work, "scripts"))
        os.mkdir(os.path.join(work, "site"))
        shutil.copy(SCRIPT, os.path.join(work, "scripts"))
        files = {
            "scripts/check-production-mounts.py": "",
            "list.csv": HEADER + rows,
            "hugo": '#!/bin/sh\nif [ "$1" = list ]; then exec cat list.csv; fi\n'
                    'echo "$HUGO_PARAMS_FUTUREDATES|$*" > built\n',
            # What an earlier run may have left must not count as the live list.
            "live-pages.json": json.dumps({"content/artykuly/stary.md": OLD}),
        }
        if live is not None:
            files["site/live-pages.json"] = json.dumps(live)
        for name, text in files.items():
            with open(os.path.join(work, name), "w", encoding="utf-8") as f:
                f.write(text)
        os.chmod(os.path.join(work, "hugo"), 0o755)
        res = subprocess.run(
            ["bash", "--noprofile", "--norc", "-eo", "pipefail", "-c", step], cwd=work,
            capture_output=True, text=True, encoding="utf-8",
            env={"PATH": work + os.pathsep + os.environ["PATH"], "RUNNER_TEMP": work,
                 "HUGO_ENVIRONMENT": environment,
                 "LIVE_PAGES_URL": f"file://{work}/site/live-pages.json"})
        built = os.path.join(work, "built")
        if not os.path.exists(built):
            return res, None
        with open(built, encoding="utf-8") as f:
            return res, f.read()

    def test_production_stops_before_hugo_builds(self):
        res, built = self.run_step("production", LIVE, row(ARTICLE, MARCH))
        self.assertNotEqual(res.returncode, 0)
        self.assertIsNone(built)
        self.assertIn(ARTICLE, res.stderr)

    def test_production_builds_a_page_that_is_not_live(self):
        res, built = self.run_step("production", {ISSUE: OLD}, row(ARTICLE, MARCH))
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertTrue(built.startswith(MARCH_UTC + "|"), built)
        self.assertNotIn("--buildFuture", built)
        self.assertNotIn("::", res.stderr)

    def test_production_builds_without_a_live_list(self):
        res, built = self.run_step("production", None, row("content/artykuly/stary.md", MARCH))
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIsNotNone(built)
        self.assertIn("::warning::", res.stderr)

    def test_other_environments_need_no_guard(self):
        res, built = self.run_step("test", LIVE, row(ARTICLE, MARCH))
        self.assertEqual(res.returncode, 0, res.stderr)
        self.assertIn("--buildFuture", built)

    def test_the_live_list_is_the_replaced_sites(self):
        with open(ACTION, encoding="utf-8") as f:
            self.assertIn("LIVE_PAGES_URL: ${{ steps.pages.outputs.base_url }}/live-pages.json\n", f.read())


if __name__ == "__main__":
    unittest.main()
