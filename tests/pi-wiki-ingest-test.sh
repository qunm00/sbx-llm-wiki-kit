#!/usr/bin/env bash
# Exercises pi-wiki-ingest against a stub sbx, because the real sbx CLI is only
# on the Mac. Each test names what it pins.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0

ok()   { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

# The stub records each exec call and fails when the prompt names the pattern.
make_stub() {
  mkdir -p "$TMP/bin"
  cat > "$TMP/bin/sbx" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  ls)   printf 'NAME   STATUS\n'; [ "${STUB_NO_SANDBOX:-0}" = 1 ] || printf '%s   running\n' "$STUB_SANDBOX_NAME"; exit 0;;
  exec) case "$*" in *"Batch ingest."*) printf '%s\n' "$*" >> "$STUB_CALLS";; esac
        case "$*" in *"test -d"*) [ "${STUB_NO_DIR:-0}" = 1 ] && { printf 'stub: no such directory\n' >&2; exit 1; };; esac
        case "$*" in *"$STUB_FAIL_PATTERN"*) printf 'stub: model error\n' >&2; exit 1;; esac
        [ "${STUB_PRINT_SKIPPED:-0}" = 1 ] && printf 'SKIPPED already filed\n'
        [ "${STUB_MENTIONS_SKIPPED:-0}" = 1 ] && printf 'note: nothing was SKIPPED here\n'
        printf 'stub report ok\n'; exit 0;;
esac
exit 0
STUB
  chmod +x "$TMP/bin/sbx"
}

# run_ingest <args...>: sets OUT, ERR, STATUS
run_ingest() {
  OUT=$("$REPO/pi-wiki-ingest" "$@" 2>"$TMP/err"); STATUS=$?
  ERR="$(cat "$TMP/err")"
}

make_stub
export PATH="$TMP/bin:$PATH" STUB_CALLS="$TMP/calls"
export STUB_SANDBOX_NAME=pi-wiki STUB_FAIL_PATTERN='@@nofail@@'

echo "flags and fail-early checks"
run_ingest --help
check "--help exits 0"                 '[ "$STATUS" = 0 ]'
check "--help prints usage"            'case "$OUT" in *"pi-wiki-ingest [options] <folder>"*) true;; *) false;; esac'
run_ingest
check "no folder exits 2"              '[ "$STATUS" = 2 ]'
check "no folder names the usage line" 'case "$ERR" in *"usage:"*) true;; *) false;; esac'
mkdir -p "$TMP/src"
export STUB_NO_SANDBOX=1
run_ingest "$TMP/src"
check "missing sandbox exits 2"        '[ "$STATUS" = 2 ]'
check "missing sandbox names the launcher" 'case "$ERR" in *"pi-wiki-sbx"*) true;; *) false;; esac'
export STUB_NO_SANDBOX=0
(cd "$TMP" && "$REPO/pi-wiki-ingest" src 2>"$TMP/err"); STATUS=$?
ERR="$(cat "$TMP/err")"
check "relative folder exits 2"        '[ "$STATUS" = 2 ]'
check "relative folder says absolute"  'case "$ERR" in *"absolute"*) true;; *) false;; esac'
OLD_PATH="$PATH"; PATH="/usr/bin:/bin"
run_ingest "$TMP/src"
PATH="$OLD_PATH"
check "no sbx on PATH exits 2"         '[ "$STATUS" = 2 ]'
check "no sbx says how to install"     'case "$ERR" in *"brew install"*) true;; *) false;; esac'

echo "file list and dry run"
SRC="$TMP/my clippings"
mkdir -p "$SRC/sub"
: > "$SRC/b.md"; : > "$SRC/a quiet mind.txt"; : > "$SRC/c.html"; : > "$SRC/d.pdf"
: > "$SRC/.hidden.md"; : > "$SRC/sub/e.md"
rm -f "$STUB_CALLS"
run_ingest --dry-run "$SRC"
check "dry run exits 0"                 '[ "$STATUS" = 0 ]'
check "dry run lists 3 files"           'case "$OUT" in *"3 files"*) true;; *) false;; esac'
check "dry run sorts by name"           'case "$OUT" in *"a quiet mind.txt"*"b.md"*"c.html"*) true;; *) false;; esac'
check "dry run skips the pdf"           'case "$OUT" in *"d.pdf"*) false;; *) true;; esac'
check "dry run skips dotfiles"          'case "$OUT" in *".hidden.md"*) false;; *) true;; esac'
check "dry run stays top level"         'case "$OUT" in *"sub/e.md"*) false;; *) true;; esac'
check "dry run calls no sbx exec"       '[ ! -s "$STUB_CALLS" ]'
check "dry run writes no log"           '[ ! -d "$TMP/logs" ]'
check "the listing counts the files it ignored" 'case "$OUT" in *"2 ignored"*) true;; *) false;; esac'
export STUB_NO_DIR=1
run_ingest "$SRC"
export STUB_NO_DIR=0
check "a folder the sandbox cannot see exits 2" '[ "$STATUS" = 2 ]'
check "an unseen folder says so and says why" 'case "$ERR" in *"not visible inside the sandbox"*) true;; *) false;; esac'
rm -f "$STUB_CALLS"
run_ingest --dry-run -r "$SRC"
check "-r reaches the subfolder"        'case "$OUT" in *"sub/e.md"*) true;; *) false;; esac'
check "-r lists 4 files"                'case "$OUT" in *"4 files"*) true;; *) false;; esac'
run_ingest --dry-run --ext pdf "$SRC"
check "--ext pdf lists only the pdf"    'case "$OUT" in *"1 file"*"d.pdf"*) true;; *) false;; esac'
run_ingest --dry-run --log "$TMP/logs" "$SRC"
check "--log accepted in dry run"       '[ "$STATUS" = 0 ]'

echo "the loop"
run_ingest --log "$TMP/logs" "$SRC"
LOG_FILE="$(find "$TMP/logs" -name '*.log' | head -1)"
check "run exits 0 when all files pass" '[ "$STATUS" = 0 ]'
check "one exec per md/txt/html file"   '[ "$(wc -l < "$STUB_CALLS" | tr -d " ")" = 3 ]'
check "the prompt names the file"       'grep -q "a quiet mind.txt" "$STUB_CALLS"'
check "the prompt carries the batch rule" 'grep -q "mark the three that matter most" "$STUB_CALLS"'
check "the prompt carries the skip rule" 'grep -q "begin your reply with SKIPPED" "$STUB_CALLS"'
check "the prompt forbids writing the source" 'grep -q "never write to the source folder" "$STUB_CALLS"'
check "a log file is written"           '[ -n "$LOG_FILE" ]'
check "the log is named by date and folder" 'case "$(basename "$LOG_FILE")" in ????-??-??-????-"my clippings.log") true;; *) false;; esac'
check "the log names the folder"        'grep -q "my clippings" "$LOG_FILE"'
check "the log holds the report"        'grep -q "stub report ok" "$LOG_FILE"'
check "summary counts three filed"      'case "$OUT" in *"filed 3, skipped 0, failed 0"*) true;; *) false;; esac'

echo "failure handling"
rm -f "$STUB_CALLS"; rm -rf "$TMP/logs"
export STUB_FAIL_PATTERN='b.md'
run_ingest --log "$TMP/logs" "$SRC"
check "a failed file exits 1"           '[ "$STATUS" = 1 ]'
check "the loop continues past a failure" '[ "$(wc -l < "$STUB_CALLS" | tr -d " ")" = 3 ]'
check "summary counts the failure"      'case "$OUT" in *"filed 2, skipped 0, failed 1"*) true;; *) false;; esac'
check "summary names the failed file"   'case "$OUT" in *"failed"*"b.md"*) true;; *) false;; esac'
check "the log holds the error text"    'grep -q "stub: model error" "$(find "$TMP/logs" -name "*.log" | head -1)"'
export STUB_FAIL_PATTERN='@@nofail@@'

echo "the skip marker"
rm -f "$STUB_CALLS"; rm -rf "$TMP/logs"
export STUB_PRINT_SKIPPED=1
run_ingest --log "$TMP/logs" "$SRC"
check "a skipped run exits 0"           '[ "$STATUS" = 0 ]'
check "summary counts three skips"      'case "$OUT" in *"filed 0, skipped 3, failed 0"*) true;; *) false;; esac'
export STUB_PRINT_SKIPPED=0

echo "the skip marker is anchored"
rm -f "$STUB_CALLS"; rm -rf "$TMP/logs"
export STUB_MENTIONS_SKIPPED=1
run_ingest --log "$TMP/logs" "$SRC"
check "a mention of SKIPPED is not a skip" 'case "$OUT" in *"filed 3, skipped 0, failed 0"*) true;; *) false;; esac'
export STUB_MENTIONS_SKIPPED=0

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" = 0 ]
