#!/usr/bin/env bash
# Checks pi-wiki-init on the host filesystem. Static only: the sandbox itself
# is exercised by hand, on the Mac, per the design's Verification section.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO/pi-wiki-init"
SEED="$REPO/seed"
PASS=0; FAIL=0

ok()   { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

TMP="$(mktemp -d "${TMPDIR:-/tmp}/pi-wiki-init.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
# Run the script and record its exit code in $rc, without leaking output.
rc_of() { if "$@" >/dev/null 2>&1; then rc=0; else rc=$?; fi; }

echo "a fresh run"
mkdir -p "$TMP/fresh"
rc_of bash "$SCRIPT" "$TMP/fresh"
check "the script exits 0"                  '[ "$rc" = 0 ]'
check "AGENTS.md is copied"                 '[ -f "$TMP/fresh/workspace/AGENTS.md" ]'
check "the settings are copied"             '[ -f "$TMP/fresh/workspace/.pi/settings.json" ]'
check "the skill is copied"                 '[ -f "$TMP/fresh/workspace/.pi/skills/llm-wiki/SKILL.md" ]'
check "the agents are copied"               '[ -f "$TMP/fresh/workspace/.pi/agents/wiki-pages.md" ]'
check "the index skeleton is copied"        '[ -f "$TMP/fresh/workspace/wiki/index.md" ]'
check "the private half exists"             '[ -d "$TMP/fresh/raw/journal" ]'
check "the private half is empty"           '[ -z "$(ls -A "$TMP/fresh/raw/journal")" ]'
check "the private half is not in the mount" '[ ! -e "$TMP/fresh/workspace/raw" ]'
check "the workspace is a repository"       '[ -d "$TMP/fresh/workspace/.git" ]'
check "the repository has no commit"        '[ "$(git -C "$TMP/fresh/workspace" rev-list --count --all 2>/dev/null)" = 0 ]'
check "the copy matches the seed"           '[ -z "$(diff -r "$SEED" "$TMP/fresh/workspace" 2>&1 | grep -v "^Only in .*: \.git$")" ]'

echo "a fresh run says nothing alarming"
mkdir -p "$TMP/quiet"
check "a fresh run prints no warning" '[ -z "$(bash "$SCRIPT" "$TMP/quiet" 2>&1 >/dev/null | grep -i "warning")" ]'

echo "a second run cannot damage the wiki"
printf 'rewritten by the test\n' > "$TMP/fresh/workspace/wiki/index.md"
rc_of bash "$SCRIPT" "$TMP/fresh"
check "a second run exits non-zero"   '[ "$rc" != 0 ]'
check "the index survives the refusal" 'grep -qx "rewritten by the test" "$TMP/fresh/workspace/wiki/index.md"'
rm -f "$TMP/fresh/workspace/clippings/.gitkeep"
rc_of bash "$SCRIPT" --force "$TMP/fresh"
check "--force exits 0"                '[ "$rc" = 0 ]'
check "--force keeps the index"        'grep -qx "rewritten by the test" "$TMP/fresh/workspace/wiki/index.md"'
check "--force fills a missing file"   '[ -f "$TMP/fresh/workspace/clippings/.gitkeep" ]'
check "--force keeps the private half" '[ -d "$TMP/fresh/raw/journal" ]'

echo "options"
mkdir -p "$TMP/dry" "$TMP/named" "$TMP/via-link"
rc_of bash "$SCRIPT" --dry-run "$TMP/dry"
check "--dry-run exits 0"                  '[ "$rc" = 0 ]'
check "--dry-run writes nothing"           '[ -z "$(ls -A "$TMP/dry")" ]'
rc_of bash "$SCRIPT" "$TMP/named"
check "a path argument is used"            '[ -f "$TMP/named/workspace/AGENTS.md" ]'
check "the current dir is untouched"       '[ -z "$(ls -A "$TMP/dry")" ]'
rc_of bash "$SCRIPT" --help
check "--help exits 0"                     '[ "$rc" = 0 ]'
check "--help names --force"               'bash "$SCRIPT" --help 2>&1 | grep -q -- "--force"'
check "--help names --dry-run"             'bash "$SCRIPT" --help 2>&1 | grep -q -- "--dry-run"'
rc_of bash "$SCRIPT" "$TMP/nope"
check "a missing directory exits non-zero" '[ "$rc" != 0 ]'
ln -s "$SCRIPT" "$TMP/linked"
rc_of bash "$TMP/linked" "$TMP/via-link"
check "a symlinked call exits 0"           '[ "$rc" = 0 ]'
check "a symlinked call finds the seed"    '[ -f "$TMP/via-link/workspace/.pi/settings.json" ]'

echo "the README follows the script"
check "the README drops ~/llm-wiki"     '! grep -q "~/llm-wiki" "$REPO/README.md"'
check "the README names the script"     'grep -q "pi-wiki-init" "$REPO/README.md"'
check "the README documents --force"    'grep -q -- "--force" "$REPO/README.md"'
check "the README says what is private" 'grep -q "raw/journal" "$REPO/README.md"'
check "the CHANGELOG records the script" 'grep -q "pi-wiki-init" "$REPO/CHANGELOG.md"'

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" = 0 ]
