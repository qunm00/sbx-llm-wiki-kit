# Changelog

## 0.2.0 - 2026-12-06

Add `pi-wiki-ingest`, which files every source in a folder with one `pi` run per
file and keeps a run log on the host. The seed gains the batch rule in the ingest
routine, a read-only source zone, and the `gemma3:12b` model pin.

## 0.1.0 - 2026-12-04

Initial kit: one allowed domain (`localhost:11434`), no credentials, no
published ports, and a seed folder for an LLM-maintained wiki.
