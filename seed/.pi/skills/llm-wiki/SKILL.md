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
   says `Batch ingest`, and then ask nothing: keep every point the source makes
   and mark the three that matter most. Step 2 is a discussion for a single
   run, and a batch run gives it up deliberately. You lose the selection, not
   the facts, and the lint pass is where the trimming happens.
3. Write `wiki/source/<date>-<slug>.md`: a summary in the user's own frame of
   reference, the points worth keeping, and links to the pages it touches.
4. Update every page the source touches: person, theme, idea, `overview.md`.
   One source often touches ten pages. Add, do not replace; ask before
   rewriting a conclusion.
5. Add one line to `wiki/index.md` under the right heading.
6. Append `## [YYYY-MM-DD] ingest | <title>` to `wiki/log.md`.
7. Only now, if the source came from `inbox/`, delete that staged file. If you
   delete it earlier and the run stops, the source is gone. A source under a
   read-only mount is never deleted, and a source in `clippings/` is never
   deleted either.
8. In a batch run, begin your reply with `SKIPPED` when you stop because
   `wiki/source/` already holds a page for this source. The script counts that
   reply, so the user sees a file was left alone on purpose.

Report: pages created, pages updated, and the one claim the source changed.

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
