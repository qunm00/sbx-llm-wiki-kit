# Changelog

## 0.7.0 - 2026-12-13

The agent has `web_search` and `web_fetch`, from `pi-deepseek-search` 1.2.2 in
the image. Both call `api.deepseek.com` with `DEEPSEEK_API_KEY`, so the spec
keeps two allowed hosts and the kit needs no new secret. DeepSeek fetches the
page on its side, so a fetch works with no general internet. The memory says
that a search sends the query, and a fetch sends the URL, to DeepSeek. Rebuild
the template and run `pi-wiki-sbx --new`, because a closed sandbox cannot
install the extension.

## 0.6.0 - 2026-12-13

Every page, index line, log line, and reply now follows the Plain register of
the `simple-english` skill. `seed/AGENTS.md` states the rule once, both ingest
writers preload the skill through `skills: simple-english`, and the README names
the image rebuild that installs it: a sandbox built before this prints
`(Skill "simple-english" not found ...)` into each writer's prompt until the
template is rebuilt and `pi-wiki-sbx --new` runs.

## 0.5.0 - 2026-12-12

Add `pi-wiki-init`, which scaffolds the two half project folder in the
directory it is run from, or in the one it is given, so the wiki no longer
lands in `~/llm-wiki`. The seed copy never overwrites a file that is already
there, so a `--force` repair cannot blank `wiki/index.md`, `wiki/log.md`, or a
written page. `--dry-run` prints the steps and changes nothing. The README
setup section now runs the script instead of three hand-typed commands.

## 0.4.0 - 2026-12-12

The default model is hosted: `seed/.pi/settings.json` pins `deepseek` and
`deepseek-flash`, and `spec.yaml` allowlists `api.deepseek.com:443` beside
`localhost:11434`. The host Ollama stays as the offline fallback, so `/model`
still lists its tags for material that must not leave the Mac. The two ingest
subagents drop their `model:` line and inherit the session model, so switching
the session switches the writes as well as the discussion. The privacy line in
the schema and the kit memory now says page text leaves the machine by default.
`pi-wiki-ingest` is removed, with its test and its README section: every ingest
is a conversation, so the batch rule and the `SKIPPED` marker leave the ingest
routine too. Kit environment is stored at create time, so run `pi-wiki-sbx --new`.

## 0.3.0 - 2026-12-11

An interactive ingest writes the wiki through two subagents, `wiki-source` then
`wiki-pages`, so the page bodies stay out of the main conversation. The main
agent keeps the source reading and the emphasis discussion, and asks whether to
delegate at all: the answer is kept for the session, and a no writes the same
pages inline from the same two bodies. Neither subagent can
run a command, so neither can delete a source, and the staged `inbox/` file is
deleted only after both report success. Needs the rebuilt template image for the
`Agent` tool. The model pin moves to `gemma4:12b`, and `spec.yaml` states
`OLLAMA_CONTEXT_LENGTH` rather than leaving it to the `pi-ollama` default.

## 0.2.0 - 2026-12-06

Add `pi-wiki-ingest`, which files every source in a folder with one `pi` run per
file and keeps a run log on the host. The seed gains the batch rule in the ingest
routine, a read-only source zone, and the `gemma3:12b` model pin.

## 0.1.0 - 2026-12-04

Initial kit: one allowed domain (`localhost:11434`), no credentials, no
published ports, and a seed folder for an LLM-maintained wiki.
