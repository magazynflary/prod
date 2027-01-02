#!/usr/bin/env python3
"""The future publication dates a production build leaves out, for /next-due.json.

    hugo list future | python3 -I scripts/next-future.py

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

Fails closed: no CSV header or an unreadable row means exit code 2, and the
build stops, rather than a page that never appears on its date.
Standard library only.
"""

import csv
import sys
from datetime import datetime, timezone

COLUMNS = {"publishDate", "draft"}


def dates(lines):
    """The sorted, distinct moments (aware datetimes, UTC) from Hugo's CSV."""
    rows = csv.reader(lines)
    header = next((row for row in rows if COLUMNS <= set(row)), None)
    if header is None:
        raise ValueError("no CSV header with the columns " + ", ".join(sorted(COLUMNS)))
    found = set()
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
            found.add(moment.astimezone(timezone.utc))
    return sorted(found)


def main():
    if sys.version_info < (3, 11):
        # Older fromisoformat rejects "Z": every date would read as invalid.
        sys.exit("next-future.py needs Python 3.11 or later")
    try:
        found = dates(sys.stdin)
    except (ValueError, csv.Error) as e:
        print(f"::error::next-future.py cannot read 'hugo list future': {e}", file=sys.stderr)
        return 2
    print(",".join(moment.strftime("%Y-%m-%dT%H:%M:%SZ") for moment in found))
    return 0


if __name__ == "__main__":
    sys.exit(main())
