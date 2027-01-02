#!/usr/bin/env python3
"""The future publication dates a production build leaves out, for /next-due.json.

    hugo list future | python3 -I scripts/next-future.py [--live <file>]

A production build runs without --buildFuture, so its templates cannot see
future-dated pages. This step before the build (.github/actions/site-build)
reads Hugo's own list of them (CSV on standard input) and prints their dates,
earliest first, without repeats, RFC 3339 in UTC, separated by commas:
2027-03-01T06:00:00Z,2027-04-01T04:00:00Z. The build gets the line as
HUGO_PARAMS_FUTUREDATES (layouts/index.nextdue.json). Nothing to publish
later: an empty line.

All the dates, not only the earliest: when the earliest one passes between
this step and the build, the build publishes that page and its marker needs
the next date.

The date is the column publishDate: what Hugo compares with its clock; it is
the page's "date" unless the front matter sets publishDate. Drafts are left
out (Hugo lists them, a production build never publishes them); expired pages
are not in Hugo's list. Lines before the CSV header (a WARN, say) are skipped.

--live: a copy of the live site's /live-pages.json (layouts/index.livepages.json),
content file path -> date. A page that is live and is not a draft is never left
out of a production build because of its date: exit code 1, an error for each
such page with its file, its date on the live site and its new date, and the
build stops before Hugo builds; the site stays on its last version. The file
path is the key because an article's address changes with its date. A file
renamed by hand is a new page here (known limitation). When the live list
cannot be read (first build, site unreachable, not JSON), the guard is off:
a warning, and the build goes on.

Fails closed: no CSV header or an unreadable row means exit code 2, and the
build stops, rather than a page that never appears on its date.
Standard library only.
"""

import argparse
import csv
import json
import sys
from datetime import datetime, timezone

COLUMNS = {"path", "publishDate", "draft"}


def future_pages(lines):
    """[(content file path, aware datetime)] of the non-draft pages in Hugo's CSV."""
    rows = csv.reader(lines)
    header = next((row for row in rows if COLUMNS <= set(row)), None)
    if header is None:
        raise ValueError("no CSV header with the columns " + ", ".join(sorted(COLUMNS)))
    found = []
    for row in rows:
        if len(row) != len(header):
            raise ValueError(f"not a row of the list: {row!r}")
        page = dict(zip(header, row))
        if page["draft"] not in ("true", "false"):
            raise ValueError(f"draft is neither true nor false: {row!r}")
        moment = datetime.fromisoformat(page["publishDate"])
        if moment.tzinfo is None:
            raise ValueError(f"publishDate without a time zone: {row!r}")
        if page["draft"] == "false":
            found.append((page["path"], moment))
    return found


def read_live(path):
    """{content file path: aware datetime} from a copy of /live-pages.json."""
    with open(path, encoding="utf-8") as f:
        live = json.load(f)
    if not isinstance(live, dict) or not live:
        raise ValueError("not an object with pages")
    if not all(isinstance(date, str) for date in live.values()):
        raise ValueError("a date that is not text")
    return {page: datetime.fromisoformat(date) for page, date in live.items()}


def typed(moment):
    """The date as typed in the CMS: the site's wall clock, without a zone."""
    return moment.strftime("%Y-%m-%d %H:%M:%S")


def command(name, message):
    """A GitHub workflow command: one line in the log, shown on the run's page."""
    message = message.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
    print(f"::{name}::{message}", file=sys.stderr)


def main():
    if sys.version_info < (3, 11):
        # Older fromisoformat rejects "Z": every date would read as invalid.
        sys.exit("next-future.py needs Python 3.11 or later")
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--live", metavar="FILE",
                        help="a copy of the live site's /live-pages.json; its pages must not be in the list")
    args = parser.parse_args()
    # File names have Polish letters; the match must not depend on the locale.
    sys.stdin.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")
    try:
        future = future_pages(sys.stdin)
    except (ValueError, csv.Error) as e:
        command("error", f"next-future.py cannot read 'hugo list future': {e}")
        return 2
    live = {}
    if args.live is not None:
        try:
            live = read_live(args.live)
        except (OSError, ValueError) as e:
            command("warning", "The list of the pages on the live site (/live-pages.json) cannot be read, so "
                    f"this build does not check whether a published page got a future date: {e}")
    redated = [(path, moment) for path, moment in future if path in live]
    for path, moment in redated:
        command("error", f"{path} is already published with the date {typed(live[path])}, and its new date "
                f"{typed(moment)} is in the future: the page would disappear from the site. The site was not "
                "built and stays on its last version. In the CMS, restore the date, or, to reschedule the page, "
                "first publish it as a draft (\"Wersja robocza\"), wait until it is gone from the site, then set "
                "the future date and switch \"Wersja robocza\" off.")
    if redated:
        return 1
    moments = sorted({moment.astimezone(timezone.utc) for _, moment in future})
    print(",".join(moment.strftime("%Y-%m-%dT%H:%M:%SZ") for moment in moments))
    return 0


if __name__ == "__main__":
    sys.exit(main())
