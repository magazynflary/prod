#!/usr/bin/env python3
"""Guard S1: a production build never mounts the test content.

    scripts/check-production-mounts.py --environment ENV [--source DIR]

Run immediately before every production build (.github/actions/site-build,
scripts/test-production-build.sh, tests/test-guards.sh). In production it
asks Hugo for the effective mounts - `${HUGO:-hugo} config mounts -e
production [--source DIR]`, with this process's environment, so HUGO_*
variables count as they do for the build - and refuses any mount whose
source has a path component content-test or assets-test (any letter case,
backslashes read as slashes, normalised). A deny-list on purpose: it says
exactly what S1 says, and a new default mount from Hugo does not stop
deploys.

Fails closed: if Hugo fails, its output has no JSON object, no content
mount, or a mount without a source, nothing was checked and the exit code
is 2. Text before and between the JSON objects is skipped.

Known limitations (the check reads mount source names, not resolved paths):
- a mount of the project root, or of another directory that contains
  content-test/ or assets-test/, narrowed by a files filter, is not
  detected; nor is a module or theme whose dir lies inside a test directory;
- symbolic links from content/ to test files are not detected;
- flags added to the hugo command line of the build itself (e.g.
  --contentDir in .github/actions/site-build/action.yml) are not seen: the
  check asks Hugo without them. Today's build line has only --minify,
  --buildFuture and --baseURL. Other environments: "skipped", exit 0.
Exit codes: 0 ok or skipped, 1 test content mounted, 2 not checked.
Standard library only.
"""

import argparse
import json
import os
import posixpath
import subprocess
import sys

DENIED = ("content-test", "assets-test")


def modules(text):
    """The JSON objects Hugo prints one after another (one per module).

    Text before the first "{" and between objects (a WARN line, say) is
    skipped; a "{" that does not start a valid JSON value raises ValueError,
    so the caller fails closed rather than miss a module."""
    decoder = json.JSONDecoder()
    i = 0
    while True:
        i = text.find("{", i)
        if i < 0:
            return
        obj, i = decoder.raw_decode(text, i)
        yield obj


def normalised(source):
    return posixpath.normpath(str(source).replace("\\", "/")).lower()


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--environment", required=True)
    p.add_argument("--source", help="the site directory (hugo --source)")
    args = p.parse_args()

    if args.environment != "production":
        print(f"S1 mount check skipped: environment {args.environment!r} is not production")
        return 0

    cmd = [os.environ.get("HUGO") or "hugo", "config", "mounts", "-e", "production"]
    if args.source:
        cmd += ["--source", args.source]
    try:
        res = subprocess.run(cmd, capture_output=True, text=True)
    except OSError as e:
        print(f"::error::S1 NOT checked: cannot run {' '.join(cmd)}: {e}")
        return 2
    if res.returncode != 0:
        sys.stderr.write(res.stderr)
        print(f"::error::S1 NOT checked: {' '.join(cmd)} exited {res.returncode}")
        return 2

    try:
        found = [m for m in modules(res.stdout) if isinstance(m, dict)]
    except ValueError as e:
        print(f"::error::S1 NOT checked: the output of {' '.join(cmd)} is not JSON objects ({e})")
        return 2
    mounts = [(m.get("path", "?"), mount) for m in found for mount in (m.get("mounts") or [])]
    unreadable = [mount for _, mount in mounts
                  if not isinstance(mount, dict) or not isinstance(mount.get("source"), str)
                  or not mount["source"].strip()]
    if unreadable:
        print(f"::error::S1 NOT checked: a mount without a source in the output of {' '.join(cmd)}: {unreadable[0]!r}")
        return 2
    if not any(str(mount.get("target", "")).replace("\\", "/").strip("/") == "content"
               for _, mount in mounts):
        print(f"::error::S1 NOT checked: no content mount in the output of {' '.join(cmd)}")
        return 2

    bad = [(path, mount) for path, mount in mounts
           if set(normalised(mount.get("source", "")).split("/")) & set(DENIED)]
    for path, mount in bad:
        print(f"::error::S1: production mounts {mount.get('source')} -> {mount.get('target')} (module {path})")
    if bad:
        return 1

    print("✓ S1: no content-test/ or assets-test/ in the production mounts:")
    for path, mount in mounts:
        print(f"    {mount.get('source')} -> {mount.get('target')} (module {path})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
