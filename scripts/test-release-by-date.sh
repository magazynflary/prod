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

# drop_dated_after <moment>: the copy loses the real pages dated later, so that
# a release waiting in content/ does not decide the marker.
drop_dated_after() {
    python3 - "$SITE/content" "$1" <<'EOF'
import re, sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo
limit = datetime.fromisoformat(sys.argv[2])
for path in Path(sys.argv[1]).rglob("*.md"):
    head = path.read_text(encoding="utf-8").split("\n---", 1)[0]
    date = re.search(r"(?m)^date:\s*[\"']?(\d{4}-\d\d-\d\d(?:T\d\d:\d\d:\d\d)?)", head)
    if date and datetime.fromisoformat(date[1]).replace(tzinfo=ZoneInfo("Europe/Warsaw")) > limit:
        path.unlink()
EOF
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

# dated_have_draft: the stop message's route exists in every dated collection -
# each collection of the CMS config with a field date has the switch draft.
dated_have_draft() {
    python3 - "$SITE/assets/decap/config.yml" <<'EOF'
import re, sys
from pathlib import Path
config = Path(sys.argv[1]).read_text(encoding="utf-8").split("\ncollections:\n", 1)[1]
collections = re.split(r"(?m)^  - name: ", config)[1:]
assert len(collections) == len(re.findall(r"(?m)^    folder: ", config)), "a collection was not read"
dated = [c for c in collections if re.search(r"""\bname: ["']?date\b""", c)]
assert dated, "no dated collection"
missing = [c.split("\n", 1)[0] for c in dated if 'name: "draft", widget: "boolean"' not in c]
assert not missing, f"date without draft: {missing}"
EOF
}

# pages_have_dates: every text page has a date. Without one Hugo takes it from
# lastmod, and a future "Ostatnia zmiana" would hide the page.
pages_have_dates() {
    python3 - "$SITE" <<'EOF'
import re, sys
from pathlib import Path
for directory in ("content/pages", "content-test/pages"):
    files = [p for p in Path(sys.argv[1], directory).rglob("*.md") if p.name != "_index.md"]
    assert files, f"no pages in {directory}"
    for path in files:
        head = path.read_text(encoding="utf-8").split("\n---", 1)[0]
        assert re.search(r"(?m)^date:\s*[\"']?\d{4}-\d\d-\d\d", head), f"no date in {directory}/{path.name}"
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

# guarded <output> <live output> [hugo flags]: a production build as the action
# runs it, over the live site built in <live output>: the future pages are
# checked against its /live-pages.json first. Messages go to <output>.log.
guarded() {
    local out=$1 live=$2 list dates
    shift 2
    list=$(HUGO_ENVIRONMENT=production "$HUGO" list future --source "$SITE" "$@") || return 2
    dates=$(python3 -I "$SITE/scripts/next-future.py" --live "$WORK/$live/live-pages.json" \
        <<<"$list" 2>"$WORK/$out.log") || { cat "$WORK/$out.log"; return 1; }
    HUGO_ENVIRONMENT=production HUGO_PARAMS_FUTUREDATES="$dates" "$HUGO" --minify --source "$SITE" \
        --destination "$WORK/$out" --baseURL "$PROD_URL" --cacheDir "$WORK/hugo_cache" "$@" || return 3
}

# quiet <output>: the guard had nothing to say.
quiet() { [ -f "$WORK/$1.log" ] && ! grep . "$WORK/$1.log"; }

# stops <output> <live output> <clock> <file> <live date> <new date>: the guard
# stops the build before Hugo builds, and its error names the file and both dates.
stops() {
    local rc line
    guarded "$1" "$2" --clock "$3"; rc=$?
    [ "$rc" -eq 1 ] && [ ! -e "$WORK/$1" ] || { echo "not stopped by the guard: exit $rc"; return 1; }
    line=$(grep -F "::error::$4 " "$WORK/$1.log") && [[ $line == *"$5"*"$6"* ]] ||
        { echo "the error does not name $4, $5, $6"; return 1; }
}

# page <file under content/> <typed date> <draft> [slug] [front matter line]
page() {
    printf -- '---\ntitle: %s\nslug: %s\nauthor: [redakcja]\nedition: 2026-2\ndate: %s\ndraft: %s\n%s---\nTreść.\n' \
        "$NAME" "${4:-$NAME}" "$2" "$3" "${5:+$5$'\n'}" > "$SITE/content/$1"
}

# lists_every_page <output>: /live-pages.json has every content file the build
# at CLOCK publishes, with its date, and nothing else.
lists_every_page() {
    python3 - "$SITE/content" "$WORK/$1/live-pages.json" "$CLOCK" <<'EOF'
import json, re, sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo
content, now = Path(sys.argv[1]), datetime.fromisoformat(sys.argv[3])
expected = {}
for path in content.rglob("*.md"):
    head = path.read_text(encoding="utf-8").split("\n---", 1)[0]
    date = re.search(r"(?m)^date:\s*[\"']?(\d{4}-\d\d-\d\d(?:T\d\d:\d\d:\d\d)?)", head)
    date = date and datetime.fromisoformat(date[1]).replace(tzinfo=ZoneInfo("Europe/Warsaw"))
    if path.name == "_index.md" or re.search(r"(?m)^draft:\s*true", head) or (date and date > now):
        continue
    expected[f"content/{path.relative_to(content)}"] = date.isoformat() if date else "0001-01-01T00:00:00Z"
found = json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))
assert len(expected) > 50, len(expected)
assert found == expected, set(found.items()) ^ set(expected.items())
EOF
}

# issue <typed date> <draft>: an issue page, and the fixture article in it.
ISSUE=issue-page-fixture
issue() {
    NAME=$ISSUE page "wydania/$ISSUE.md" "$1" "$2" "$ISSUE" 'issue: "99"'
    page "$FILE" 2027-01-20T08:00:00 false
    sed "s/^edition: .*/edition: $ISSUE/" "$SITE/content/$FILE" > "$WORK/article.md" &&
        mv "$WORK/article.md" "$SITE/content/$FILE"
}

# shows_issue <output>: the issue page is built, and the home page, the list of
# issues and the article link to it.
shows_issue() {
    local file
    for file in index.html wydania/index.html "$OLD_ADDRESS"; do
        grep -qF "/wydania/$ISSUE/" "$WORK/$1/$file" || { echo "no link in $file"; return 1; }
    done
    [ -f "$WORK/$1/wydania/$ISSUE/index.html" ]
}

# no_issue <output>: no file names the issue page, /live-pages.json included.
no_issue() {
    [ -s "$WORK/$1/live-pages.json" ] || { echo "no build in $1"; return 1; }
    ! { grep -rlF -- "$ISSUE" "$WORK/$1"; find "$WORK/$1" -path "*$ISSUE*"; } | grep .
}

# keeps_article <output>: the article is at its address, in the feeds, in the
# list of articles and in /live-pages.json.
keeps_article() {
    local file
    for file in "$OLD_ADDRESS" index.xml podcast-index.json artykuly/index.html live-pages.json; do
        in_file "$1" "$file" || { echo "the article is not in $file"; return 1; }
    done
}

# no_dead_links <output>: every link and picture at the site's own address
# leads to a file of the build.
no_dead_links() {
    python3 - "$WORK/$1" "$PROD_URL" <<'EOF'
import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urljoin, urlsplit
out, base = Path(sys.argv[1]), sys.argv[2]
links = set()
class Links(HTMLParser):
    def handle_starttag(self, tag, attrs):
        links.update(urljoin(self.page, v) for k, v in attrs if k in ("href", "src") and v)
for path in out.rglob("*.html"):
    parser = Links()
    parser.page = urljoin(base, str(path.relative_to(out)))
    parser.feed(path.read_text(encoding="utf-8"))
paths = {unquote(u.path).strip("/") for u in map(urlsplit, links) if u.netloc == urlsplit(base).netloc}
assert len(paths) > 100, len(paths)
dead = [p for p in paths if not ((out / p).is_file() or (out / p / "index.html").is_file())]
sys.exit(f"dead links: {dead}" if dead else None)
EOF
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
expect "no real page waits for its date in the copy" drop_dated_after "$(at 0)"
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
expect "every text page has a date" pages_have_dates
expect "a new page, as the CMS writes it" new_page 2027-03-01
policy_changed 2027-03-01
expect "the production build succeeds" production pages --clock "$CLOCK"
expect "the new page with a future day is built" shows_day pages "pages/$NAME" 2027-03-01
expect "the policy with a future day is built" shows_day pages polityka-prywatnosci 2027-03-01

# A live page is never left out because of its date: the build stops, and the
# site stays on its last version. Each build below replaces the live site it
# names; a stopped one replaces nothing. "Row n": the same sequences as in
# tests/test_live_pages_guard.py.
echo "A date saved again, on a page that is live or is not"
rm "$SITE/content/cfp/$NAME.md" "$SITE/content/pages/$NAME.md"
expect "the stop message's route exists in every dated collection" dated_have_draft
expect "no real page waits for its date in the copy" drop_dated_after "$CLOCK"
FILE=artykuly/młodzi-–-$NAME.md
LATER=2027-01-21T12:00:00Z
expect "row 12: the first build, no live list: succeeds" guarded first none --clock "$CLOCK"
expect "row 12: ... with a warning" grep -q '^::warning::' "$WORK/first.log"
expect "/live-pages.json has every page of the build with its date" lists_every_page first

page "$FILE" 2027-02-01T08:00:00 false
expect "row 1: never live, a future date: builds" guarded r1a first --clock "$CLOCK"
expect "row 1: ... without the article" absent r1a
expect "row 1: ... the marker is its date" next_is r1a 2027-02-01T07:00:00Z
page "$FILE" 2027-03-01T08:00:00 false
expect "row 1: then a later date: builds" guarded r1b r1a --clock "$CLOCK"
expect "row 1: ... without a message" quiet r1b
expect "row 1: ... without the article" absent r1b
expect "row 1: ... the marker is the later date" next_is r1b 2027-03-01T07:00:00Z

page "$FILE" 2027-01-20T08:00:00 false
expect "row 2: then a date earlier than the marker: builds" guarded r2 r1b --clock "$CLOCK"
expect "row 2: ... the marker is the earlier date" next_is r2 2027-01-20T07:00:00Z

expect "row 3: the date passes and a build runs" guarded live r2 --clock "$LATER"
OLD_ADDRESS="2027/01/20/$NAME/index.html"
expect "row 3: ... the article is live" in_file live "$OLD_ADDRESS"
page "$FILE" 2027-03-01T08:00:00 false
expect "row 3: then a future date: stops" \
    stops r3 live "$LATER" "content/$FILE" "2027-01-20 08:00:00" "2027-03-01 08:00:00"
page "$FILE" 2027-04-01T08:00:00 false
expect "row 4: then another future date: stops again" \
    stops r4 live "$LATER" "content/$FILE" "2027-01-20 08:00:00" "2027-04-01 08:00:00"
page "$FILE" 2027-01-20T08:00:00 false
expect "row 5: back to its old date: builds" guarded r5 live --clock "$LATER"
expect "row 5: ... at the same address" in_file r5 "$OLD_ADDRESS"
page "$FILE" 2027-01-19T08:00:00 false
expect "row 6: back to another past day: builds" guarded r6 live --clock "$LATER"
expect "row 6: ... at a new address" in_file r6 "2027/01/19/$NAME/index.html"
expect "row 6: ... and not at the old one" test ! -e "$WORK/r6/$OLD_ADDRESS"

page "$FILE" 2027-03-01T08:00:00 false
expect "row 7: left alone, the date passes: the live marker asks for no build" \
    not_due live 2027-03-02T12:00:00Z
expect "row 7: ... any later build succeeds" guarded r7 live --clock 2027-03-02T12:00:00Z
expect "row 7: ... with the article at the new date's address" in_file r7 "2027/03/01/$NAME/index.html"

page "$FILE" 2027-01-20T08:00:00 true
expect "row 8: set to draft: builds" guarded r8a live --clock "$LATER"
expect "row 8: ... without the article" absent r8a
page "$FILE" 2027-03-01T08:00:00 false
expect "row 8: then a future date and no draft: builds" guarded r8b r8a --clock "$LATER"
expect "row 8: ... without the article" absent r8b
expect "row 8: ... the marker is its date" next_is r8b 2027-03-01T07:00:00Z

page "$FILE" 2027-03-01T08:00:00 true
expect "row 9: draft and a future date in one save: builds" guarded r9 live --clock "$LATER"
expect "row 9: ... without the article" absent r9

page "$FILE" 2027-03-01T08:00:00 false
page "artykuly/other-$NAME.md" 2027-01-21T08:00:00 false "other-$NAME"
expect "row 10: another text published meanwhile: stops, nothing is built" \
    stops r10a live "$LATER" "content/$FILE" "2027-01-20 08:00:00" "2027-03-01 08:00:00"
page "$FILE" 2027-01-20T08:00:00 false
expect "row 10: the date repaired: builds" guarded r10b live --clock "$LATER"
expect "row 10: ... with the article" in_file r10b "$OLD_ADDRESS"
expect "row 10: ... and the other text" in_file r10b "2027/01/21/other-$NAME/index.html"
rm "$SITE/content/artykuly/other-$NAME.md"

CALL_URL="url: /2027/01/20/call-$NAME/"
page "cfp/$NAME.md" 2027-01-20T08:00:00 false "$NAME" "$CALL_URL"
page "wydania/$NAME.md" 2027-01-20T08:00:00 false
expect "row 11: a call with a fixed address and an issue page: builds" guarded r11 live --clock "$LATER"
page "cfp/$NAME.md" 2027-03-01T08:00:00 false "$NAME" "$CALL_URL"
page "wydania/$NAME.md" 2027-04-01T08:00:00 false
expect "row 11: then a future date: stops and names the call" \
    stops r11a r11 "$LATER" "content/cfp/$NAME.md" "2027-01-20 08:00:00" "2027-03-01 08:00:00"
expect "row 11: ... and the issue page" \
    stops r11b r11 "$LATER" "content/wydania/$NAME.md" "2027-01-20 08:00:00" "2027-04-01 08:00:00"
rm "$SITE/content/cfp/$NAME.md" "$SITE/content/wydania/$NAME.md"

page "$FILE" 2027-03-01T08:00:00 false
expect "row 12: a live article, a future date, no live list: builds" guarded r12 none --clock "$LATER"
expect "row 12: ... with a warning" grep -q '^::warning::' "$WORK/r12.log"
expect "row 12: ... and without the article" absent r12

mv "$SITE/content/$FILE" "$SITE/content/artykuly/renamed-$NAME.md"
expect "row 13, known limitation: renamed, with a future date: builds" guarded r13 live --clock "$LATER"
expect "row 13: ... without a message" quiet r13
expect "row 13: ... and without the article" absent r13
rm "$SITE/content/artykuly/renamed-$NAME.md"

# An issue page that is a draft or waits for its date takes only itself off
# the site: its articles stay at their addresses and in the feeds, and no link
# leads to the missing page.
echo "An issue page set to draft, then to a future date"
issue 2027-01-20T08:00:00 false
expect "the issue page is live, with its article" guarded issue live --clock "$LATER"
expect "... linked from the home page, the list of issues and the article" shows_issue issue
expect "... without a dead link" no_dead_links issue
issue 2027-03-01T08:00:00 false
expect "a future date at once: stops and names the issue page" \
    stops issue_direct issue "$LATER" "content/wydania/$ISSUE.md" "2027-01-20 08:00:00" "2027-03-01 08:00:00"
issue 2027-01-20T08:00:00 true
expect "set to draft: builds" guarded issue_draft issue --clock "$LATER"
expect "... without the issue page, which leaves /live-pages.json" no_issue issue_draft
expect "... its article stays" keeps_article issue_draft
expect "... without a dead link" no_dead_links issue_draft
issue 2027-03-01T08:00:00 false
expect "then a future date and no draft: the guard passes" guarded issue_future issue_draft --clock "$LATER"
expect "... without a message" quiet issue_future
expect "... without the issue page" no_issue issue_future
expect "... its article stays" keeps_article issue_future
expect "... the marker is the issue's date" next_is issue_future 2027-03-01T07:00:00Z
expect "after the date: builds" guarded issue_after issue_future --clock 2027-03-02T12:00:00Z
expect "... the issue page is back, linked from the same places" shows_issue issue_after
expect "... its article stays" keeps_article issue_after

echo
if [ "$failed" -ne 0 ]; then
    echo "✗ $failed of $cases release-by-date cases did not hold"
    exit 1
fi
echo "✓ all $cases release-by-date cases held"
