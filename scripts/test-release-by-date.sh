#!/usr/bin/env bash
# Release by date: a future-dated page stays out of the production build until
# its date, and /next-due.json asks the scheduled check for a build then. Dates
# are typed without a zone and mean Polish time (timeZone in hugo.toml).
#
# The feeds are frozen (layouts/partials/feed-date.html): built from the same
# content with the same Hugo at the same --clock, podcast-index.json and every
# index.xml are byte-identical to a site without the time zone, and the sorted
# <loc> list of the sitemap is identical. No feed item published before the
# time zone changes its guid, its pubDate or its place.
#
# Text pages (content/pages/): no field an editor sees can hide one, except
# "Wersja robocza"; it is built whatever its "Ostatnia zmiana" (lastmod) is.
#
# Copies the working tree into tmp/release.*/ (git-ignored), adds one article
# dated in the future to content/ and content-test/, and builds the copy the
# way .github/actions/site-build does. Called by scripts/test-production-build.sh.
#
# Needs hugo (HUGO=... to use another binary) and python3.

set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
HUGO=${HUGO:-hugo}
PROD_URL=https://magazynflary.pl/
TEST_URL=https://magazynflary.github.io/test/
NAME=future-dated-fixture
# The constant of layouts/partials/feed-date.html, repeated here on purpose:
# moving it would re-date published feed items, so it must fail a case.
FROZEN_BEFORE=2026-12-15T11:04:00

mkdir -p "$ROOT/tmp"
WORK=$(mktemp -d "$ROOT/tmp/release.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
SITE="$WORK/site"
mkdir "$SITE"
tar -C "$ROOT" --exclude=./.git --exclude=./tmp --exclude=./public --exclude=./resources \
    --exclude=./node_modules --exclude=./backstop_data --exclude=./.hugo_build.lock \
    -cf - . | tar -C "$SITE" -xf -

cases=0
failed=0

# expect <name> <command...>: the command must succeed.
expect() {
    local name=$1 out
    shift
    cases=$((cases + 1))
    if out=$("$@" 2>&1); then
        echo "✓ $name"
    else
        failed=$((failed + 1))
        echo "✗ $name"
        tail -n 5 <<<"$out" | sed 's/^/    /'
    fi
}

# at <offset in hours>: that moment, RFC 3339 in UTC.
at() {
    python3 -c 'import sys; from datetime import datetime, timedelta, timezone
print((datetime.now(timezone.utc) + timedelta(hours=int(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%SZ"))' "$1"
}

# polish <moment>: its Polish wall clock without a zone, as the CMS saves a date.
polish() {
    python3 -c 'import sys; from datetime import datetime; from zoneinfo import ZoneInfo
print(datetime.fromisoformat(sys.argv[1]).astimezone(ZoneInfo("Europe/Warsaw")).strftime("%Y-%m-%dT%H:%M:%S"))' "$1"
}

# day_end <YYYY-MM-DD>: the Polish midnight that ends the day, RFC 3339 in UTC.
day_end() {
    python3 -c 'import sys; from datetime import datetime, timedelta, timezone; from zoneinfo import ZoneInfo
end = (datetime.fromisoformat(sys.argv[1]) + timedelta(days=1)).replace(tzinfo=ZoneInfo("Europe/Warsaw"))
print(end.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"))' "$1"
}

# article <content directory> <author> <typed date>: the fixture.
article() {
    printf -- '---\ntitle: %s\nslug: %s\nauthor: [%s]\nedition: 2026-2\ndate: %s\ndraft: false\n---\nTreść.\n' \
        "$NAME" "$NAME" "$2" "$3" > "$SITE/$1/artykuly/$NAME.md"
}

# production <output> [hugo flags]: the list of future dates, then the build.
production() {
    local out="$WORK/$1" list dates
    shift
    list=$(HUGO_ENVIRONMENT=production "$HUGO" list future --source "$SITE" "$@") || return 1
    dates=$(python3 -I "$SITE/scripts/next-future.py" <<<"$list") || return 1
    HUGO_ENVIRONMENT=production HUGO_PARAMS_FUTUREDATES="$dates" "$HUGO" --minify --source "$SITE" \
        --destination "$out" --baseURL "$PROD_URL" --cacheDir "$WORK/hugo_cache" "$@"
}

# test_site <output>
test_site() {
    HUGO_ENVIRONMENT=test "$HUGO" --minify --buildFuture --source "$SITE" --destination "$WORK/$1" \
        --baseURL "$TEST_URL" --cacheDir "$WORK/hugo_cache"
}

# absent <output>: no file names the fixture, in its content or its path.
absent() {
    [ -f "$WORK/$1/index.html" ] || { echo "no build in $1"; return 1; }
    ! { grep -rlF -- "$NAME" "$WORK/$1"; find "$WORK/$1" -path "*$NAME*"; } | grep .
}

# in_file <output> <file>: the file names the fixture.
in_file() { grep -qF -- "$NAME" "$WORK/$1/$2"; }

# next_is <output> <moment>
next_is() {
    python3 -c 'import json, sys
found = json.load(open(sys.argv[1]))["next"]
sys.exit(None if found == sys.argv[2] else f"next is {found}, expected {sys.argv[2]}")' \
        "$WORK/$1/next-due.json" "$2"
}

# due <output> <now>, not_due <output> <now>: the scheduled check's answer.
check() {
    [ -s "$WORK/$1/next-due.json" ] || { echo "no marker in $1"; return 2; }
    python3 -I "$SITE/scripts/next-due-check.py" --now "$2" < "$WORK/$1/next-due.json"
}
due() { check "$@"; }
not_due() { local rc; check "$@"; rc=$?; [ "$rc" -eq 1 ]; }

# deadlines <line>: every call for texts in the copy gets this deadline
# line ("" = none), so that the real calls do not decide the marker.
deadlines() {
    local file
    for file in "$SITE"/content/cfp/*.md; do
        awk -v line="$1" 'NR == 1 { print; if (line != "") print line; next } !/^deadline:/' \
            "$file" > "$file.new" && mv "$file.new" "$file"
    done
}

# only_frozen: the copy keeps only the articles and calls dated before
# FROZEN_BEFORE (later ones rightly differ); writes the number of those a
# build publishes to $WORK/frozen-count.
only_frozen() {
    python3 - "$SITE/content" "$FROZEN_BEFORE" > "$WORK/frozen-count" <<'EOF'
import re, sys
from pathlib import Path
published = 0
for section in ("artykuly", "cfp"):
    for path in Path(sys.argv[1], section).glob("*.md"):
        if path.name == "_index.md":
            continue
        head = path.read_text(encoding="utf-8").split("\n---", 1)[0]
        date = re.search(r"(?m)^date:\s*[\"']?(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)", head)
        if date is None:
            sys.exit(f"no date with a time in {path}")
        if date[1] >= sys.argv[2]:
            path.unlink()
        elif not re.search(r"(?m)^draft:\s*true", head):
            published += 1
print(published)
EOF
}

# without_time_zone: the copy reads and prints dates as the site did before
# the time zone: no timeZone, and feed-date.html hands back the date as it is.
without_time_zone() {
    grep -v '^timeZone *=' "$SITE/hugo.toml" > "$SITE/hugo.toml.new" &&
        mv "$SITE/hugo.toml.new" "$SITE/hugo.toml" &&
        printf '{{- return .Date -}}\n' > "$SITE/layouts/partials/feed-date.html"
}

# utc_feeds <output>: the reference is what it claims to be - every frozen item
# is in the home feed with +0000, every date in the index ends in Z, and the
# sitemap (not frozen) has no Polish offset.
utc_feeds() {
    python3 - "$WORK/$1" "$(cat "$WORK/frozen-count")" <<'EOF'
import json, re, sys
from pathlib import Path
out, count = Path(sys.argv[1]), int(sys.argv[2])
dates = re.findall("<pubDate>([^<]*)", (out / "index.xml").read_text())
index = [a["date"] for a in json.loads((out / "podcast-index.json").read_text())["articles"]]
assert count > 0 and len(dates) == count, f"{len(dates)} items, {count} frozen files"
assert all(d.endswith(" +0000") for d in dates), dates
assert index and all(d.endswith("Z") for d in index), index
sitemap = (out / "sitemap.xml").read_text()
assert "<lastmod>" in sitemap and not re.search(r"<lastmod>[^<]*\+0[12]:00", sitemap), "sitemap offsets"
EOF
}

# polish_sitemap <output>: the time zone did reach this build.
polish_sitemap() { grep -qE '<lastmod>[^<]*\+0[12]:00' "$WORK/$1/sitemap.xml"; }

# same_feeds <output> <output>: the same feeds, byte for byte.
same_feeds() {
    local list file
    list=$(cd "$WORK/$1" && find . -name index.xml | sort)
    [ -n "$list" ] && [ "$list" = "$(cd "$WORK/$2" && find . -name index.xml | sort)" ] ||
        { echo "not the same list of feeds"; return 1; }
    while IFS= read -r file; do
        cmp "$WORK/$1/$file" "$WORK/$2/$file" || return 1
    done <<<"$list"$'\n'./podcast-index.json
}

# same_addresses <output> <output>: the same sorted <loc> list.
same_addresses() {
    local first second
    first=$(grep -o '<loc>[^<]*' "$WORK/$1/sitemap.xml" | sort)
    second=$(grep -o '<loc>[^<]*' "$WORK/$2/sitemap.xml" | sort)
    [ -n "$first" ] && diff <(echo "$first") <(echo "$second")
}

# feed_dates <output> <pubDate> <index date>: the fixture's dates in the feeds.
feed_dates() {
    python3 - "$WORK/$1" "$NAME" "$2" "$3" <<'EOF'
import json, sys
import xml.etree.ElementTree as ET
from pathlib import Path
out, name = Path(sys.argv[1]), sys.argv[2]
found = [i.findtext("pubDate") for i in ET.parse(out / "index.xml").iter("item") if i.findtext("title") == name]
found += [a["date"] for a in json.loads((out / "podcast-index.json").read_text())["articles"] if a["file"] == name]
sys.exit(None if found == sys.argv[3:] else f"found {found}, expected {sys.argv[3:]}")
EOF
}

# call <typed date> <deadline>: a call for texts, the fixture.
call() {
    printf -- '---\ntitle: %s\ndeadline: %s\ndate: %s\ndraft: false\n---\nTreść.\n' \
        "$NAME" "$2" "$1" > "$SITE/content/cfp/$NAME.md"
}

# date_field <command>: reads the collection "Strony" of the CMS config.
#   hidden    no field an editor sees is a date that can hide a page
#   default   prints the default of the hidden field date ("" = none)
date_field() {
    python3 - "$SITE/assets/decap/config.yml" "$1" <<'EOF'
import re, sys
from pathlib import Path
config = Path(sys.argv[1]).read_text(encoding="utf-8")
pages = re.search(r'(?ms)^  - name: "pages"$.*?(?=^  - name: |\Z)', config)[0]
fields = {re.search(r'name: "([^"]*)"', line)[1]: line
          for line in re.findall(r"(?m)^ +- (\{label: .*)$", pages)}
if sys.argv[2] == "default":
    found = re.search(r'default: "([^"]*)"', fields["date"])
    print(found[1] if found else "")
    sys.exit()
assert 'widget: "datetime"' in fields.get("lastmod", ""), "no visible field lastmod"
for name in ("date", "publishDate", "expiryDate"):
    assert name not in fields or 'widget: "hidden"' in fields[name], f"editors see {name}"
EOF
}

# new_page <lastmod>: a text page as the CMS writes a new one - the date line
# only when the config gives the hidden field a default.
new_page() {
    local date
    date=$(date_field default) || return 1
    printf -- '---\ntitle: %s\nlastmod: %s\n%sdraft: false\nlayout: page\n---\nTreść.\n' \
        "$NAME" "$1" "${date:+date: $date$'\n'}" > "$SITE/content/pages/$NAME.md"
}

# policy_changed <lastmod>: the privacy policy of the copy gets this day.
policy_changed() {
    local file="$SITE/content/pages/polityka-prywatnosci.md"
    awk -v line="lastmod: $1" 'NR == 1 { print; print line; next } !/^lastmod:/' \
        "$file" > "$file.new" && mv "$file.new" "$file"
}

# policy_day: the day in the policy's front matter: lastmod, else date.
policy_day() {
    python3 - "$SITE/content/pages/polityka-prywatnosci.md" <<'EOF'
import re, sys
from pathlib import Path
head = Path(sys.argv[1]).read_text(encoding="utf-8").split("\n---", 1)[0]
days = [re.search(rf"(?m)^{key}:\s*[\"']?(\d{{4}}-\d\d-\d\d)", head) for key in ("lastmod", "date")]
print(next(day[1] for day in days if day))
EOF
}

# shows_day <output> <page> <YYYY-MM-DD>: the page is built, and says so.
shows_day() {
    [ -f "$WORK/$1/$2/index.html" ] || { echo "$2 is not built"; return 1; }
    [ -n "$3" ] && grep -qE "Ostatnia zmiana: <time datetime=\"?$3\"?>" "$WORK/$1/$2/index.html" ||
        { echo "$2 does not show $3"; return 1; }
}

OUTPUTS=(index.xml sitemap.xml podcast-index.json artykuly/index.html wydania/2026-2/index.html)

echo "The articles and calls from before the time zone, with and without it"
CLOCK=2027-01-02T17:00:00Z
FULL=$SITE
SITE="$WORK/frozen"
cp -R "$FULL" "$SITE"
expect "the copy keeps only them" only_frozen
expect "the build with the time zone succeeds" production zone --clock "$CLOCK"
expect "its sitemap has Polish offsets" polish_sitemap zone
expect "the constant of feed-date.html has not moved" \
    grep -qF "\"$FROZEN_BEFORE\"" "$SITE/layouts/partials/feed-date.html"
without_time_zone
expect "the build without the time zone succeeds" production no_zone --clock "$CLOCK"
expect "it has every item, dated in UTC" utc_feeds no_zone
expect "podcast-index.json and every index.xml are byte-identical" same_feeds no_zone zone
expect "the sitemap lists the same addresses" same_addresses no_zone zone
SITE=$FULL

echo "An article dated one minute before the clock, in Polish time"
article content redakcja 2027-01-02T17:59:00
expect "the production build succeeds" production minute --clock "$CLOCK"
for file in "${OUTPUTS[@]}"; do
    expect "the article is in $file" in_file minute "$file"
done
expect "its feed dates are its true moment" \
    feed_dates minute "Sat, 02 Jan 2027 17:59:00 +0100" 2027-01-02T17:59:00+01:00

echo "A future-dated article, no open call"
DATE=$(at 1)
article content redakcja "$(polish "$DATE")"
article content-test anna-mrozek "$(polish "$DATE")"
deadlines ""
expect "the production build succeeds" production before
expect "the article is in no file of it" absent before
for file in "${OUTPUTS[@]}"; do
    expect "... which has $file" test -s "$WORK/before/$file"
done
expect "the marker is the article's date" next_is before "$DATE"
expect "the check before the date: not due" not_due before "$(at 0)"
expect "the check after the date: due" due before "$(at 2)"

echo "The same site built after the date (hugo --clock)"
expect "the production build succeeds" production after --clock "$(at 2)"
for file in "${OUTPUTS[@]}"; do
    expect "the article is in $file" in_file after "$file"
done
expect "the check is not due again" not_due after "$(at 2)"

echo "The same copy in the environment test"
expect "the test build succeeds" test_site test
for file in "${OUTPUTS[@]}"; do
    expect "the article is in $file" in_file test "$file"
done

echo "An open call that closes before the article's date"
TODAY=$(polish "$(at 0)" | cut -c1-10)
CLOSES=$(day_end "$TODAY")
article content redakcja "$(polish "$(at 48)")"
deadlines "deadline: $TODAY"
expect "the production build succeeds" production call
expect "the marker is the call's closing" next_is call "$CLOSES"

echo "A future-dated call for texts, no other call open"
rm "$SITE/content/artykuly/$NAME.md"
deadlines ""
DATE=$(at 1)
DEADLINE=$(at 720 | cut -c1-10)
call "$(polish "$DATE")" "$DEADLINE"
expect "the production build succeeds" production call_before
expect "the call is in no file of it" absent call_before
expect "the marker is the call's date" next_is call_before "$DATE"
expect "the check after the date: due" due call_before "$(at 2)"
expect "the build after the date succeeds" production call_after --clock "$(at 2)"
for file in index.html index.xml sitemap.xml cfp/index.html "cfp/$NAME/index.html"; do
    expect "the call is in $file" in_file call_after "$file"
done
expect "it is the open call: the marker is its closing" next_is call_after "$(day_end "$DEADLINE")"

echo "Text pages: \"Ostatnia zmiana\" (lastmod) never hides one"
expect "the privacy policy shows the day of its front matter" \
    shows_day minute polityka-prywatnosci "$(policy_day)"
expect "editors see no date field that can hide a page" date_field hidden
expect "a new page, as the CMS writes it" new_page 2027-03-01
policy_changed 2027-03-01
expect "the production build succeeds" production pages --clock "$CLOCK"
expect "the new page with a future day is built" shows_day pages "pages/$NAME" 2027-03-01
expect "the policy with a future day is built" shows_day pages polityka-prywatnosci 2027-03-01

echo
if [ "$failed" -ne 0 ]; then
    echo "✗ $failed of $cases release-by-date cases did not hold"
    exit 1
fi
echo "✓ all $cases release-by-date cases held"
