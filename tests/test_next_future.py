"""Tests of scripts/next-future.py, the future publication dates for /next-due.json.

    python3 -m unittest tests/test_next_future.py
"""

import os
import subprocess
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "scripts", "next-future.py")
HEADER = "path,slug,title,date,expiryDate,publishDate,draft,permalink,kind,section\n"


def row(publish, draft="false", date="2027-01-01T00:00:00Z", title="Tytuł"):
    """One line as "hugo list future" prints it (Hugo v0.170.1)."""
    return (f"content/artykuly/a.md,,{title},{date},0001-01-01T00:00:00Z,{publish},{draft},"
            "https://magazynflary.pl/a/,page,artykuly\n")


MARCH, APRIL = "2027-03-01T06:00:00Z", "2027-04-01T04:00:00Z"

# (case, Hugo's output, the printed line)
TABLE = [
    ("no future page", HEADER, ""),
    ("one page", HEADER + row(MARCH), MARCH),
    ("earliest first", HEADER + row(APRIL) + row(MARCH), f"{MARCH},{APRIL}"),
    ("an issue: one date, many pages", HEADER + row(MARCH) * 3, MARCH),
    ("a time zone becomes UTC", HEADER + row("2027-04-01T06:00:00+02:00"), APRIL),
    ("one moment in two zones", HEADER + row("2027-04-01T06:00:00+02:00") + row(APRIL), APRIL),
    ("a draft does not count", HEADER + row(MARCH, draft="true") + row(APRIL), APRIL),
    ("publishDate, not date", HEADER + row(APRIL, date=MARCH), APRIL),
    ("quotes, a comma and a line break in the title",
     HEADER + row(MARCH, title='"Przyszły, ""cudzysłów""\ni druga linia"'), MARCH),
    ("a warning before the header", "WARN  something\n" + HEADER + row(MARCH), MARCH),
]

# (case, output that is not Hugo's list): exit 2, nothing printed
BROKEN = [
    ("empty output", ""),
    ("no header", row(MARCH)),
    ("a renamed column", HEADER.replace("publishDate", "published") + row(MARCH)),
    ("a line that is not a row", HEADER + row(MARCH) + "WARN  something\n"),
    ("not a date", HEADER + row("soon")),
    ("a date without a time zone", HEADER + row("2027-03-01T06:00:00")),
    ("draft neither true nor false", HEADER + row(MARCH, draft="")),
]


def run(listing):
    return subprocess.run([sys.executable, "-I", SCRIPT], input=listing,
                          capture_output=True, text=True, encoding="utf-8")


class Dates(unittest.TestCase):
    def test_table(self):
        for case, listing, expected in TABLE:
            with self.subTest(case):
                res = run(listing)
                self.assertEqual((res.returncode, res.stdout), (0, expected + "\n"), res.stderr)

    def test_broken_list_stops_the_build(self):
        for case, listing in BROKEN:
            with self.subTest(case):
                res = run(listing)
                self.assertEqual((res.returncode, res.stdout), (2, ""), res.stderr)
                self.assertIn("::error::", res.stderr)


if __name__ == "__main__":
    unittest.main()
