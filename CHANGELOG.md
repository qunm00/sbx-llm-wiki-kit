# Changelog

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
