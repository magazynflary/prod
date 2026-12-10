#!/usr/bin/env bash
# make test-guards: builds that must FAIL.
#
# Each case copies the working tree into tmp/guards.*/<case>/ (git-ignored),
# breaks one thing the way a mistake would, builds (or runs the check CI
# runs before the build), and expects it to stop with that guard's own
# message.
# A case passes only on a failure with the expected message: a build that
# fails for another reason (Hugo missing, a template error) counts as a
# failed case, not a pass. The script exits 1 if any case does not fail as
# expected - i.e. a guard stopped working.
#
# The guards (DECAP_CMS.md, "Osłony"):
#   S1 scripts/check-production-mounts.py - no content-test/ or assets-test/
#      among the effective production mounts (hugo config mounts), checked
#      right before every production build; fails closed (exit 2);
#   S3 layouts/partials/decap-config.html g1 - only the environments
#      production, test, preview, preview-test, development;
#   S4 decap-config.html g3 (production = baseURL host magazynflary.pl) and
#      g2 (the production CMS identity only on magazynflary.pl or a local
#      hugo server);
#   S5 decap-config.html g4 - in test all five [params.decap] overrides,
#      content_dir/media_folder normalised inside content-test/assets-test;
#   S6 decap-config.html - preview and preview-test publish no config.yml,
#      and scripts/check-decap-config.py refuses one if it appears.
#   S7 decap-config.html g5 - a static/config.yml (the old place of the CMS
#      config) stops the build in every environment.
#
# Needs hugo (HUGO=... to use another binary) and python3 with PyYAML.

set -uo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
HUGO=${HUGO:-hugo}
PROD_URL=https://magazynflary.pl/
TEST_URL=https://magazynflary.github.io/test/

mkdir -p "$ROOT/tmp"
WORK=$(mktemp -d "$ROOT/tmp/guards.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

cases=0
failed=0

# copy <case>: a fresh copy of the working tree (no .git, no build output); prints its path.
copy() {
    local dir="$WORK/$1"
    mkdir -p "$dir"
    tar -C "$ROOT" --exclude=./.git --exclude=./tmp --exclude=./public --exclude=./resources \
        --exclude=./node_modules --exclude=./backstop_data --exclude=./.hugo_build.lock \
        -cf - . | tar -C "$dir" -xf -
    echo "$dir"
}

# build <dir> <environment> <baseURL>: build the copy into <dir>/public.
build() {
    HUGO_ENVIRONMENT="$2" "$HUGO" --source "$1" --destination "$1/public" --baseURL "$3" \
        --cacheDir "$WORK/hugo_cache"
}

# without <file> <regex>: drop the lines matching <regex> from <file>.
without() {
    grep -Ev -- "$2" "$1" > "$1.new" && mv "$1.new" "$1"
}

# set_decap <dir> <key> <value>: change one [params.decap] value in config/test/hugo.toml.
set_decap() {
    sed -i -E "s|^$2 = .*|$2 = \"$3\"|" "$1/config/test/hugo.toml"
    grep -q "^$2 = \"$3\"\$" "$1/config/test/hugo.toml" || { echo "setup: $2 not set in config/test/hugo.toml" >&2; return 1; }
}

# expect_fail <name> <message> <command...>: the command must exit non-zero
# and its output must contain <message>.
expect_fail() {
    local name=$1 message=$2 out rc
    shift 2
    cases=$((cases + 1))
    out=$("$@" 2>&1)
    rc=$?
    if [ "$rc" -ne 0 ] && grep -qF -- "$message" <<<"$out"; then
        echo "✓ $name"
    else
        failed=$((failed + 1))
        echo "✗ $name: expected a failure with \"$message\", got exit $rc"
        tail -n 5 <<<"$out" | sed 's/^/    /'
    fi
}

# expect_no_config <name> <dir> <environment> <baseURL>: the build succeeds
# and publishes no config.yml.
expect_no_config() {
    local name=$1 dir=$2 out
    cases=$((cases + 1))
    if ! out=$(build "$dir" "$3" "$4" 2>&1); then
        failed=$((failed + 1))
        echo "✗ $name: the build failed"
        tail -n 5 <<<"$out" | sed 's/^/    /'
    elif [ -e "$dir/public/config.yml" ]; then
        failed=$((failed + 1))
        echo "✗ $name: public/config.yml was published"
    else
        echo "✓ $name"
    fi
}

# expect_ok <name> <message> <command...>: the command must exit 0 and its
# output must contain <message>.
expect_ok() {
    local name=$1 message=$2 out rc
    shift 2
    cases=$((cases + 1))
    out=$("$@" 2>&1)
    rc=$?
    if [ "$rc" -eq 0 ] && grep -qF -- "$message" <<<"$out"; then
        echo "✓ $name"
    else
        failed=$((failed + 1))
        echo "✗ $name: expected success with \"$message\", got exit $rc"
        tail -n 5 <<<"$out" | sed 's/^/    /'
    fi
}

# mounts <dir> <environment>: the S1 mount check on a copy, as CI runs it
# right before the build.
mounts() {
    HUGO="$HUGO" python3 "$1/scripts/check-production-mounts.py" --environment "$2" --source "$1"
}

# add_mounts <dir> <toml>: append module mounts to the copy's hugo.toml.
add_mounts() {
    printf '\n%s\n' "$2" >> "$1/hugo.toml"
}

S1_MOUNTS="S1: production mounts"

echo "S1: no test content in production (scripts/check-production-mounts.py)"
d=$(copy s1-ok)
expect_ok "S1 the unchanged site in production" "✓ S1" mounts "$d" production
expect_ok "S1 environment test: skipped" "skipped" mounts "$d" test
expect_ok "S1 ... and the test build still succeeds" "" build "$d" test "$TEST_URL"

d=$(copy s1-test-config-in-production)
mkdir -p "$d/config/production"
cp "$d/config/preview-test/hugo.toml" "$d/config/production/hugo.toml"
expect_fail "S1 the test mounts in config/production/" "$S1_MOUNTS content-test -> content" \
    mounts "$d" production

# The reviewer's case: one test article next to content/, neither rendered
# nor in the global lists - its card still showed on /artykuly/.
d=$(copy s1-one-article)
add_mounts "$d" '[[module.mounts]]
source = "content"
target = "content"

[[module.mounts]]
source = "content-test/artykuly"
target = "content/artykuly"
files = ["wlodkowic-mial-racje.md"]'
sed -i '0,/^---$/s//---\nbuild: {render: never, list: local}/' "$d/content-test/artykuly/wlodkowic-mial-racje.md"
grep -qxF "build: {render: never, list: local}" "$d/content-test/artykuly/wlodkowic-mial-racje.md" \
    || echo "setup: build options not set" >&2
expect_fail "S1 one test article (build: {render: never, list: local}) mounted next to content/" \
    "$S1_MOUNTS content-test/artykuly -> content/artykuly" mounts "$d" production

d=$(copy s1-content-dir)
sed -i '1i contentDir = "content-test"' "$d/hugo.toml"
expect_fail "S1 contentDir = \"content-test\" in hugo.toml" "$S1_MOUNTS content-test -> content" \
    mounts "$d" production

d=$(copy s1-assets-test)
add_mounts "$d" '[[module.mounts]]
source = "assets"
target = "assets"

[[module.mounts]]
source = "assets-test"
target = "assets"'
expect_fail "S1 assets-test/ mounted to assets (content unchanged)" "$S1_MOUNTS assets-test -> assets" \
    mounts "$d" production

d=$(copy s1-no-output)
expect_fail "S1 no mounts readable (HUGO=true): not checked, exit 2" "S1 NOT checked" \
    sh -c 'HUGO=true python3 "$1/scripts/check-production-mounts.py" --environment production --source "$1"; rc=$?; [ "$rc" -eq 2 ] || echo "exit $rc, not 2"; exit "$rc"' _ "$d"

d=$(copy s1-contentdir-env)
expect_fail "S1 HUGO_CONTENTDIR=content-test in the environment" "$S1_MOUNTS content-test -> content" \
    env HUGO_CONTENTDIR=content-test HUGO="$HUGO" python3 "$d/scripts/check-production-mounts.py" \
        --environment production --source "$d"

# The parser, with a stub for "hugo config mounts" that prints <file>.
# expect_exit <name> <exit code> <message> <file>
STUB="$WORK/hugo-stub"
printf '#!/bin/sh\ncat "$STUB_OUTPUT"\n' > "$STUB"
chmod +x "$STUB"
expect_exit() {
    local name=$1 code=$2 message=$3 out rc
    cases=$((cases + 1))
    out=$(STUB_OUTPUT="$4" HUGO="$STUB" python3 "$ROOT/scripts/check-production-mounts.py" --environment production 2>&1)
    rc=$?
    if [ "$rc" -eq "$code" ] && grep -qF -- "$message" <<<"$out"; then
        echo "✓ $name"
    else
        failed=$((failed + 1))
        echo "✗ $name: expected exit $code with \"$message\", got exit $rc"
        tail -n 5 <<<"$out" | sed 's/^/    /'
    fi
}
mounts_json() { # mounts_json <mount objects>: one module as Hugo prints it
    printf '{\n   "path": "project",\n   "dir": "/site",\n   "mounts": [%s]\n}\n' "$1"
}
{ echo 'WARN  a warning before the JSON'; mounts_json '{"source": "content", "target": "content"}'; } > "$WORK/stub-clean"
expect_exit "S1 a WARN line before clean JSON: exit 0" 0 "✓ S1" "$WORK/stub-clean"
{ echo 'WARN  a warning before the JSON'; mounts_json '{"source": "content", "target": "content"}'
  echo 'text between modules'; mounts_json '{"source": "Content-Test", "target": "content"}'; } > "$WORK/stub-test"
expect_exit "S1 a WARN line, then JSON mounting content-test: exit 1" 1 "$S1_MOUNTS Content-Test -> content" \
    "$WORK/stub-test"
mounts_json '{"source": "content", "target": "content"}, {"target": "assets"}' > "$WORK/stub-no-source"
expect_exit "S1 a mount without a source: not checked, exit 2" 2 "S1 NOT checked" "$WORK/stub-no-source"

echo "S3: known environments only"
d=$(copy s3)
expect_fail "S3 environment staging" 'unknown Hugo environment "staging"' \
    build "$d" staging "$PROD_URL"
expect_fail "S3 environment Production (letter case)" 'unknown Hugo environment "Production"' \
    build "$d" Production "$PROD_URL"

echo "S4: the production identity only on magazynflary.pl"
d=$(copy s4)
expect_fail "S4 production build on the test site's address (g3)" "a production build must use baseURL" \
    build "$d" production "$TEST_URL"
expect_fail "S4 production build on www.magazynflary.pl (g3)" "a production build must use baseURL" \
    build "$d" production "https://www.magazynflary.pl/"
expect_fail "S4 development build (not hugo server) elsewhere (g2)" "the production CMS identity" \
    build "$d" development "$TEST_URL"
d=$(copy s4-test-repo)
set_decap "$d" repo "Magazynflary/PROD"
expect_fail "S4 test with repo Magazynflary/PROD (g2)" "the production CMS identity" \
    build "$d" test "$TEST_URL"
d=$(copy s4-test-site)
set_decap "$d" site_id "8B3C8614-D54A-4114-AEBA-972F2F7A5383"
expect_fail "S4 test with the production DecapBridge site (g2)" "the production CMS identity" \
    build "$d" test "$TEST_URL"

echo "S5: the test CMS writes only content-test/ and assets-test/"
for key in repo site_id site_url media_folder content_dir; do
    d=$(copy "s5-no-$key")
    without "$d/config/test/hugo.toml" "^$key = "
    expect_fail "S5 test without params.decap.$key" "environment test needs params.decap.$key" \
        build "$d" test "$TEST_URL"
done
d=$(copy s5-content-dir-up)
set_decap "$d" content_dir "content-test/../content"
expect_fail "S5 test with content_dir content-test/../content" 'must be content-test or inside it' \
    build "$d" test "$TEST_URL"
d=$(copy s5-content-dir-prefix)
set_decap "$d" content_dir "content-tests"
expect_fail "S5 test with content_dir content-tests" 'must be content-test or inside it' \
    build "$d" test "$TEST_URL"
d=$(copy s5-media-folder)
set_decap "$d" media_folder "/assets/images/uploads"
expect_fail "S5 test with media_folder /assets/images/uploads" 'must be assets-test or inside it' \
    build "$d" test "$TEST_URL"

echo "S6: no config.yml in server previews"
for env in preview preview-test; do
    d=$(copy "s6-$env-params")
    mkdir -p "$d/config/$env"
    sed -n '/^\[params.decap\]/,$p' "$d/config/test/hugo.toml" >> "$d/config/$env/hugo.toml"
    expect_no_config "S6 $env with [params.decap] copied in publishes no config.yml" \
        "$d" "$env" "https://example.invalid/galaz/prod/x/"
    # Whatever way a config.yml got into a preview's output, the CI check
    # (check-decap-config.py) refuses it.
    cp "$d/assets/decap/config.yml" "$d/public/config.yml"
    expect_fail "S6 $env output with a config.yml: refused by check-decap-config.py" \
        "must publish no config.yml" \
        python3 "$d/scripts/check-decap-config.py" "$d/public" --environment "$env"
done

echo "S7: static/config.yml does not come back"
# A branch from before the move to assets/decap/config.yml (it edits
# static/config.yml) merged: Hugo would publish the generated config over it
# and drop its edits without a word, so the build stops (g5).
for env in production test; do
    d=$(copy "s7-$env")
    cp "$d/assets/decap/config.yml" "$d/static/config.yml"
    url=$PROD_URL
    [ "$env" = test ] && url=$TEST_URL
    expect_fail "S7 $env build with a static/config.yml (g5)" "static/config.yml exists again" \
        build "$d" "$env" "$url"
done

echo
if [ "$failed" -ne 0 ]; then
    echo "✗ $failed of $cases guard cases did not hold - a guard stopped working"
    exit 1
fi
echo "✓ all $cases guard cases held"
