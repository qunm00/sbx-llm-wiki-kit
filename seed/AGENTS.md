# Wiki schema

This folder is an LLM-maintained wiki. You write `wiki/`. I read it.

## Zones

- `clippings/`: published articles I clipped. Read only for you.
- `inbox/`: one entry I staged. Read only for you. Delete the staged
  file after the wiki page for it is written, never before.
- A read-only folder mounted from the host. Sources there are read in place.
  Never write to it, and never treat a missing file there as a problem.
- `wiki/`: yours to write. I only read.
- There is no `raw/` here. My private archive stays on the host and is not
  mounted. Do not look for it, and do not ask for it.

## Pages

- `wiki/source/<date>-<slug>.md`: one page per ingested source.
- `wiki/person/<slug>.md`, `wiki/theme/<slug>.md`, `wiki/idea/<slug>.md`:
  entity and concept pages. Create one when a source names it twice, or when
  two sources talk about it.
- `wiki/overview.md`: the evolving synthesis. Rewrite it as the picture
  changes.
- `wiki/index.md`: the catalog. One line per page: link, short summary,
  category. Update it in the same pass that writes the page.
- `wiki/log.md`: append only. One line per operation, in the form
  `## [YYYY-MM-DD] ingest | <title>` so `grep '^## \[' log.md | tail -5` reads
  the recent history.

## Frontmatter

Every page except `index.md` and `log.md` starts with:

```yaml
---
title: Sleep
type: theme
updated: 2026-12-04
sources: [source/2026-12-04-quiet-hours]
---
```

## Links

Use standard relative markdown links: `[sleep](../theme/sleep.md)`. Do not use
`[[wikilinks]]`. They only resolve in Obsidian.

## Routines

Ingest, query, and lint live in `.pi/skills/llm-wiki`. Read that skill before
any of the three.

The write pass runs in the `wiki-source` and `wiki-pages` subagents. Each reads
this file for the zones, the page types, the frontmatter, and the link style.

## Rules

- Write every page, every index line, and every reply in the register of the
  `simple-english` skill, which the image installs. Read it once per session
  before you write. The rules cover text you write, not pages already there.
- The default model is hosted, so page text leaves this machine. File only what
  may leave it, and switch to a local model under `/model` to keep a source on
  the Mac. Never try to fetch a URL: this sandbox has no general internet.
- Ask before you rewrite a page's conclusion. Adding to a page needs no ask.
- One pass touches one page group, not the whole wiki.
