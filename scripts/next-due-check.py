#!/usr/bin/env python3
"""Has the moment in the published /next-due.json come?

    curl -fsS --max-time 30 <site>/next-due.json | python3 -I scripts/next-due-check.py [--now <RFC 3339>]

Reads the marker (layouts/index.nextdue.json) on standard input:
{"next": "2027-01-11T00:00:00Z"} or {"next": null}. Exit 0 ("due") when
"next" is a moment at or before now: the hourly check in
.github/workflows/deploy.yml then builds the site. Exit 1 ("not due") in
every other case - null, a future moment, an empty input (the file missing,
e.g. 404, or unreachable), invalid JSON, no "next", a value that is not an
RFC 3339 date and time with a time zone - so a broken marker never builds
and never stops the recordings rule. --now replaces the clock (tests).
"""

import argparse
import json
import sys
from datetime import datetime, timezone


def moment(value):
    """An aware datetime from an RFC 3339 string, or None."""
    if not isinstance(value, str):
        return None
    try:
        parsed = datetime.fromisoformat(value)
    except ValueError:
        return None
    return parsed if parsed.tzinfo is not None else None


def decide(text, now):
    """(due, reason) for the marker's text at the aware datetime now."""
    try:
        marker = json.loads(text)
    except ValueError:
        return False, "no readable marker (missing file or invalid JSON)"
    if not isinstance(marker, dict) or "next" not in marker:
        return False, "the marker has no \"next\""
    if marker["next"] is None:
        return False, "nothing is due (\"next\": null)"
    due_at = moment(marker["next"])
    if due_at is None:
        return False, f"\"next\" is not a date and time with a time zone: {marker['next']!r}"
    if due_at <= now:
        return True, f"due since {marker['next']}"
    return False, f"due at {marker['next']}, not yet"


def main():
    if sys.version_info < (3, 11):
        # Older fromisoformat rejects "Z": every marker would read as invalid.
        sys.exit("next-due-check.py needs Python 3.11 or later")
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--now", type=moment, default=datetime.now(timezone.utc),
                        help="the current moment, RFC 3339 with a time zone (default: the clock)")
    args = parser.parse_args()
    if args.now is None:
        parser.error("--now needs an RFC 3339 date and time with a time zone")
    due, reason = decide(sys.stdin.read(), args.now)
    print(("due: " if due else "not due: ") + reason)
    return 0 if due else 1


if __name__ == "__main__":
    sys.exit(main())
