#!/usr/bin/env bash
# Checks the seed and spec.yaml against the hosted-model design. Static only:
# the sandbox itself is exercised by hand, on the Mac, per the design's
# Verification section.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SEED="$REPO/seed"
AGENTS_DIR="$SEED/.pi/agents"
SKILL="$SEED/.pi/skills/llm-wiki/SKILL.md"
PASS=0; FAIL=0

ok()   { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
# The YAML block between the first two --- lines, and nothing else.
frontmatter() { awk 'BEGIN{n=0} /^---$/{n++; next} n==1{print}' "$1"; }

echo "agent files"
for name in wiki-source wiki-pages; do
  f="$AGENTS_DIR/$name.md"
  check "$name exists"                         '[ -f "$f" ]'
  check "$name names itself $name"             'frontmatter "$f" | grep -qx "name: $name"'
  check "$name has a description"              'frontmatter "$f" | grep -q "^description: .\+"'
  check "$name inherits the session model"     '! frontmatter "$f" | grep -q "^model:"'
  check "$name preloads simple-english"        'frontmatter "$f" | grep -qx "skills: simple-english"'
  check "$name points at the skill"            'grep -q "simple-english" "$f"'
  # The rules have one home, the skill. An agent body that restates them drifts.
  check "$name does not restate the rules"     '! grep -qiE "em dash|no bold|semicolon" "$f"'
  check "$name sets max_turns"                 'frontmatter "$f" | grep -q "^max_turns: [0-9]\+$"'
  check "$name cannot run bash"                '[ -f "$f" ] && ! frontmatter "$f" | grep -q "^tools:.*bash"'
  check "$name cannot run bash (denylist too)" '[ -f "$f" ] && ! frontmatter "$f" | grep -q "^disallowed_tools:.*bash"'
  check "$name reads AGENTS.md"                'grep -q "AGENTS.md" "$f"'
done

echo "the ingesters write different things"
check "wiki-source writes the source page" 'grep -q "wiki/source/" "$AGENTS_DIR/wiki-source.md"'
check "wiki-source adds the index line"    'grep -qi "index.md" "$AGENTS_DIR/wiki-source.md"'
check "wiki-source writes no log line"     '[ -f "$AGENTS_DIR/wiki-source.md" ] && ! grep -q "log.md" "$AGENTS_DIR/wiki-source.md"'
check "wiki-pages writes the log line"     'grep -q "log.md" "$AGENTS_DIR/wiki-pages.md"'
# Neither agent has a shell or a clock, so neither can learn the date by itself.
check "wiki-source takes its date from the prompt" 'grep -qi "date.*prompt" "$AGENTS_DIR/wiki-source.md"'
check "the skill passes the date on"    'grep -qi "date" "$SKILL"'
check "wiki-pages never rewrites a conclusion" 'grep -qi "do not rewrite" "$AGENTS_DIR/wiki-pages.md"'

echo "the default model"
check "the workspace pins deepseek-flash" 'grep -q "\"defaultModel\": \"deepseek-flash\"" "$SEED/.pi/settings.json"'
check "the provider is deepseek"          'grep -q "\"defaultProvider\": \"deepseek\"" "$SEED/.pi/settings.json"'

echo "the ingest routine"
check "the skill exists"                 '[ -f "$SKILL" ]'
check "the skill names wiki-source"      'grep -q "wiki-source" "$SKILL"'
check "the skill names wiki-pages"       'grep -q "wiki-pages" "$SKILL"'
check "the skill keeps the discussion"   'grep -qi "ask what to emphasise" "$SKILL"'
check "the skill drops the batch prompt"   '! grep -q "Batch ingest" "$SKILL"'
check "the skill drops the skip marker"    '! grep -q "SKIPPED" "$SKILL"'
check "the skill drops batch wording"      '! grep -qi "batch" "$SKILL"'
check "the skill asks every time"          'grep -q "Ask what to emphasise" "$SKILL"'
# The inline path survives the batch removal: the user can still say no.
check "the inline path reads the agent bodies" 'grep -q "\.pi/agents/wiki-source\.md" "$SKILL" && grep -q "\.pi/agents/wiki-pages\.md" "$SKILL"'
check "the skill has a no-tool fallback" 'grep -qi "Agent" "$SKILL" && grep -qi "not available" "$SKILL"'
check "the skill deletes after both"     'grep -qi "both" "$SKILL"'
# The user chooses whether to delegate. "No" must land on the inline path, not
# on a refusal.
check "the skill asks before delegating" 'grep -q "Ask the user whether" "$SKILL"'
check "the skill names the yes branch"   'grep -qE "\*\*Yes\*\*:?" "$SKILL"'
check "the skill names the no branch"    'grep -qE "\*\*No\*\*:?" "$SKILL"'
check "the answer is kept for the session" 'grep -qi "do not ask again" "$SKILL"'

echo "the schema"
check "AGENTS.md names both agents" 'grep -q "wiki-source" "$SEED/AGENTS.md" && grep -q "wiki-pages" "$SEED/AGENTS.md"'
check "AGENTS.md says the default model is hosted" 'grep -qi "hosted" "$SEED/AGENTS.md"'
check "AGENTS.md does not call the inbox private" '! grep -q "private entry" "$SEED/AGENTS.md"'
check "AGENTS.md states the plain English rule" 'grep -q "simple-english" "$SEED/AGENTS.md"'
check "AGENTS.md scopes it to new text"         'grep -qi "pages already there" "$SEED/AGENTS.md"'

echo "spec.yaml"
check "the local model host is allowed"  'grep -q "localhost:11434" "$REPO/spec.yaml"'
check "the hosted model host is allowed" 'grep -q "api.deepseek.com:443" "$REPO/spec.yaml"'
check "exactly two domains"              '[ "$(grep -c "^    - \"" "$REPO/spec.yaml")" = 2 ]'
check "the context window is stated"     'grep -q "OLLAMA_CONTEXT_LENGTH: \"32768\"" "$REPO/spec.yaml"'
check "the memory names the hosted model" 'grep -q "DeepSeek" "$REPO/spec.yaml"'
check "the memory keeps the privacy caveat" 'grep -qi "leaves the" "$REPO/spec.yaml"'

echo "the batch path is gone"
check "the batch script is absent"         '[ ! -e "$REPO/pi-wiki-ingest" ]'
check "the batch test is absent"           '[ ! -e "$REPO/tests/pi-wiki-ingest-test.sh" ]'
check "the README drops the batch section" '! grep -qi "batch" "$REPO/README.md"'
check "the README names the hosted pin"    'grep -q "deepseek-flash" "$REPO/README.md"'
check "the README keeps the local fallback" 'grep -qi "ollama" "$REPO/README.md"'
check "the README gives the secret command" 'grep -q "DEEPSEEK_API_KEY" "$REPO/README.md"'
check "the CHANGELOG records the hosted default" 'grep -qi "deepseek" "$REPO/CHANGELOG.md"'
check "the README names the skill"       'grep -q "simple-english" "$REPO/README.md"'
check "the README names the rebuild"     'grep -qi "rebuild" "$REPO/README.md"'
check "the CHANGELOG records the skill"  'grep -qi "simple-english" "$REPO/CHANGELOG.md"'

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" = 0 ]
