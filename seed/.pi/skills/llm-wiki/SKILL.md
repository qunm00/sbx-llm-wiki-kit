---
name: llm-wiki
description: Ingest a source into the wiki, answer a question from the wiki, or lint it. Use when the user asks to file, summarise, cite, connect, or health-check wiki pages, or drops a file in clippings/ or inbox/.
---

# LLM wiki

Read `AGENTS.md` in the mount root first. It holds the zones, the page types,
the frontmatter, and the link style. This skill holds the three routines.

## Ingest

One source per run, so a run that stops leaves the wiki consistent and the next
run picks up the files that remain.

1. Read the source from `clippings/`, `inbox/`, or a read-only folder mounted
   from the host. Say what it is in two lines. Read a mounted source in place
   and never write to that folder.

2. Discuss the key points with the user. Ask what to emphasise. Do not skip
   this: the wiki is only as good as the emphasis. In a batch run the prompt
   says `Batch ingest`, and then ask nothing.

3. Spawn the `wiki-source` subagent with the `Agent` tool, foreground, and wait
   for it. Give it four things: the source path, the emphasis list, today's date
   from `date +%F`, and one word on whether the source is read-only or staged.
   The date is yours to pass because the subagent has no clock. It writes the
   source page and its index line, then reports the page path and the points
   that matter.

4. Spawn the `wiki-pages` subagent the same way, foreground, and wait for it.
   Give it the source page path from step 3 and the same emphasis list. It
   updates every page the source touches, adds their index lines, and appends
   the log line.

5. Delete the staged `inbox/` file only after both subagents report success.
   Never delete a source under a read-only mount, and never delete one in
   `clippings/`.

6. In a batch run, spawn no subagents. Read `.pi/agents/wiki-source.md` and
   `.pi/agents/wiki-pages.md` and do their work yourself, in that order, with
   your own tools. A batch run is already one disposable process per file, so a
   subagent would add a hop and buy nothing, but the two bodies still hold the
   write rules, and reading them is cheaper than repeating them here. When the
   `Agent` tool is not available, use that same inline path for an interactive
   run, and say so in your report.

7. In a batch run, begin your reply with `SKIPPED` when `wiki/source/` already
   holds a page for this source. The script counts that reply, so the user sees
   a file was left alone on purpose.

Report: pages created, pages updated, and the one claim the source changed.
In a subagent run these come from the two reports; do not re-read the pages to
check them, because re-reading is the cost this split exists to remove. In a
batch run they are your own work.

## Query

1. Read `wiki/index.md`. Pick the few pages that bear on the question.
2. Read those pages. Answer with links to them. Say when the wiki does not
   know something, rather than guessing.
3. Offer to file the answer as a page. If the user says yes, write the page,
   add its index line, and append `## [YYYY-MM-DD] query | <question>` to
   `wiki/log.md`.

## Lint

One page group per pass, never the whole wiki at once.

Look for: two pages that contradict, a claim a newer source superseded, a page
with no inbound link, a concept mentioned in three pages with no page of its
own, a link that points nowhere.

Report first. Edit only after the user agrees. A gap the wiki cannot fill
becomes a request: the user clips the source on the host, puts it in
`clippings/`, and an ingest run follows. You never search.
