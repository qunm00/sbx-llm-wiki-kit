# sbx-llm-wiki-kit

A [Docker Sandbox](https://docs.docker.com/ai/sandboxes/) (`sbx`) kit that runs
the [`pi`](https://github.com/earendil-works/pi) agent against a hosted model,
for an LLM-maintained wiki. The default model is DeepSeek, hosted. The Ollama
tags on the sandbox host are the offline fallback, for material that must stay
on the Mac.

The sandbox reaches two hosts: the DeepSeek API and the host model server. It
publishes no port and installs nothing at run time.

## Prerequisites

```bash
brew install docker/tap/sbx
sbx login
```

### Set the DeepSeek secret

The default model needs a key. `sbx` stores it on the host, bound to the API
host, and the sandbox never holds the real value:

```bash
sbx secret set-custom -g \
  --host api.deepseek.com \
  --env DEEPSEEK_API_KEY
```

### Fallback model on the host

For a local run, Ollama must be running on the host and the tag must be pulled:

```bash
ollama serve
ollama list          # expect the tag, for example gemma4:12b
```

The kit cannot start a model for you.

## Scaffold the wiki

The wiki lives in a folder of your choice. Put `pi-wiki-init` on your `PATH`
first, as [Run](#run) shows, then let it build the two halves of the folder:

```bash
mkdir -p ~/my-wiki && cd ~/my-wiki
pi-wiki-init
```

```
my-wiki/
  workspace/                 the mount, and where you run pi-wiki-sbx
    AGENTS.md                the wiki schema
    .pi/settings.json        default provider and model
    .pi/skills/llm-wiki/     ingest, query, lint
    wiki/                    the agent writes, you read
    clippings/               published articles, ingested in place
    inbox/                   staging for one entry at a time
  raw/journal/               private archive, never mounted
```

The folder is the current directory unless you name one:
`pi-wiki-init ~/my-wiki`. `--dry-run` prints the steps and changes nothing. A
second run refuses, because the folder is already a wiki; `--force` fills in
seed files that are missing and never overwrites one that is there, so
`wiki/index.md`, `wiki/log.md`, and the pages the agent wrote all survive. Init
does not move an existing wiki, and it makes no commit.

Only `workspace/` is mounted. `raw/journal/` sits beside it and the sandbox
cannot see it. To file an entry, copy it into `workspace/inbox/`; the agent
deletes the staged copy after it writes the wiki page.

The default model is hosted, so page text leaves the Mac for that API. File
only material that may leave it. For anything private, switch to a local tag
first, as described in [Switch to a local model](#switch-to-a-local-model).

## Pin the model

`.pi/settings.json` in the workspace holds:

```json
{
  "defaultProvider": "deepseek",
  "defaultModel": "deepseek-flash"
}
```

`deepseek-flash` is the faster of the two DeepSeek tags pi knows, and it has a
large window, so a long source and the wiki pages it touches fit in one
conversation. `deepseek-v4-pro` is available under `/model` when a source
deserves the slower model. Changing the pin is this one file; the image sets
`defaultProjectTrust` so the file loads without a prompt.

The two ingest subagents do not pin a model. They inherit whatever the session
is running, so the pin above, a `/model` switch, and a `--model` flag all reach
the writes as well as the discussion.

## Switch to a local model

The host Ollama tags appear in `/model` beside the hosted ones. `Ctrl+S` saves
the choice as the new default, and a one-shot run can name it directly:

```bash
sbx exec pi-wiki pi -p --model ollama/gemma4:12b "summarise inbox/entry.md"
```

`gemma4:12b` needs about 8 GB for the weights, so the Mac needs 16 GB of RAM,
and 24 GB is comfortable. It is two to three times slower per token than a 4b
tag. The ingest routine is the longest instruction in the kit, so a local run
wants the larger tag: a small tag can drift on it.

The host serves one model at a time. Switching to a tag that is not loaded
costs one load before the first reply.

## Run

```bash
ln -sf "$PWD/pi-wiki-sbx" ~/.local/bin/pi-wiki-sbx     # once, from this repo
ln -sf "$PWD/pi-wiki-init" ~/.local/bin/pi-wiki-init
cd ~/my-wiki/workspace
pi-wiki-sbx
```

- `pi-wiki-sbx --new` destroys and recreates the sandbox.
- `pi-wiki-sbx --name spike` uses another sandbox name; the default is `pi-wiki`.
- `PI_WIKI_MOUNTS=~/a,~/b:ro pi-wiki-sbx` mounts exactly those, and ignores the
  current directory.
- `PI_WIKI_SESSIONS` defaults to `~/.pi-wiki`; sessions live in `<dir>/sessions`.

Mounts are fixed at create time, so a changed mount list needs `--new`. Kit
environment is stored at create time too, so a change to the model hosts or to
the model variables needs `--new` as well.

## Ingest writes through two subagents

An interactive ingest keeps the discussion in the main session, then asks
whether to write the pages through the two subagents or inline in the session.
The answer is kept for the rest of the session. Delegating writes the wiki
through two agents, one after the other:

| Agent | Writes | Runs |
|---|---|---|
| `wiki-source` | `wiki/source/<date>-<slug>.md` and its index line | foreground, first |
| `wiki-pages` | the pages the source touches, their index lines, the log line | foreground, second |

The main agent reads the source and holds the emphasis discussion; the two
agents do the writing when you say yes. Saying no writes the same pages inline,
following the same two agent bodies, so the rules have one home either way.
Neither agent can run a command, so neither can delete a source, and the staged
`inbox/` file is deleted only after both report success.

A missing log line means an ingest did not finish: the source page is there and
indexed, and the second agent stopped before the history was appended. Resume
the second agent, or run the lint pass.

The prompts live in `seed/.pi/agents/`, in the mount, so changing them costs no
image rebuild. A sandbox built before the subagents landed has no `Agent` tool;
it writes the pages inline as before, and needs a rebuild of
[`sbx-llm-wiki-template`](https://github.com/qunm00/sbx-llm-wiki-template) and
`pi-wiki-sbx --new` to pick them up.

## Plain English

Every page, every index line, every log line, and every reply follows the Plain
register of the `simple-english` skill. The rules come from ASD-STE100, the
controlled language that aerospace uses for maintenance manuals: short
sentences, active voice, one word for one thing, and no bold, semicolon, or em
dash in the prose. A descriptive sentence runs 25 words at most, and a step runs
20.

The image holds the skill at `~/.pi/agent/skills/simple-english`, copied from
upstream tag `v2.1.2` at build time, under its MIT `LICENSE`. The mount holds no
copy, so there is one home for the rules. Both writers preload it through the
`skills:` line in `seed/.pi/agents/`, and the session reads it because
`AGENTS.md` names it once per session.

A sandbox built before this landed has no such directory, and each writer prints
`(Skill "simple-english" not found ...)` where the rules should be. A rebuild of
[`sbx-llm-wiki-template`](https://github.com/qunm00/sbx-llm-wiki-template) plus
`pi-wiki-sbx --new` is the fix. No mount edit replaces it.

The rules cover text written from now on, not pages the wiki already holds. An
old page changes only when an ingest adds to it.

## Web search and fetch

The image carries `pi-deepseek-search` 1.2.2, so the agent has `web_search` and
`web_fetch`. `web_search` takes a query and returns titles, URLs, and summaries.
`web_fetch` takes a URL and returns the page as Markdown.

Both call `api.deepseek.com` with `DEEPSEEK_API_KEY`, so the kit adds no host to
the network policy and no secret to the store. DeepSeek fetches the page on its
side, which is why a fetch works in a sandbox that allows no general internet.
Each successful call costs 0.75 USD per 1,000 requests, and the tool footer
shows an estimate. A failed request and an empty result are free.

A search sends the query, and a fetch sends the URL, to DeepSeek. That is the
same provider that already receives page text under the default hosted model, so
the policy does not change. With a local Ollama model, these tools are the only
traffic that still leaves the Mac, so use them only when the question needs the
live web.

A sandbox built before this has neither tool. Rebuild the template and run
`pi-wiki-sbx --new`, as in Update.

## Read the result

The files are plain markdown on the Mac. Open the project folder (`~/my-wiki`)
in Obsidian for backlinks, graph view, and Web Clipper; or open its `workspace/`
in any editor. `hibiki-noto` shows dated notes only, not the linked wiki pages.

## Update

The sandbox has no general internet, so `pi install` and `pi update` cannot run
inside it. Rebuild the image in
[`sbx-llm-wiki-template`](https://github.com/qunm00/sbx-llm-wiki-template),
then recreate the sandbox:

```bash
pi-wiki-sbx --new
```

The rebuild is what brings a new extension: `pi-subagents` and
`pi-deepseek-search` are installed in the image, because a closed sandbox cannot
run `pi install`. The same rebuild brings the `simple-english` skill, which the
image copies into `~/.pi/agent/skills`.

## Verify

```bash
sbx exec pi-wiki env | grep -E 'DEEPSEEK|OLLAMA_HOST'
# expect DEEPSEEK_API_KEY and OLLAMA_HOST=http://host.docker.internal:11434

sbx exec pi-wiki pi -p "reply with the word ok"
# expect a reply, with no /model step first

sbx exec pi-wiki curl -s -o /dev/null -w '%{http_code}\n' https://api.deepseek.com
# expect an answer through the proxy, not a blocked connection

sbx exec pi-wiki curl -sS -m 5 https://example.com
# expect a connection or proxy failure

sbx exec pi-wiki curl -s -o /dev/null -w '%{http_code}\n' http://host.docker.internal:11434/api/tags
# expect 200

sbx exec pi-wiki ls <project>/raw/journal
# expect No such file or directory: the absolute path of the folder you
# scaffolded, and only its workspace/ is mounted

sbx exec pi-wiki ls ~/.pi/agent/skills
# expect simple-english

sbx exec pi-wiki grep -o 'pi-deepseek-search@[0-9.]*' ~/.pi/agent/settings.json
# expect pi-deepseek-search@1.2.2
```

If the local model is unreachable, allow the port on the host and retry:

```bash
sbx policy allow network localhost:11434
```

If pi answers with a model other than the one `.pi/settings.json` names, project
trust was declined. Pi loads project settings and project skills only for a
trusted project, and the image sets `defaultProjectTrust` to make that
automatic. Check it took:

```bash
sbx exec pi-wiki cat ~/.pi/agent/settings.json
```

## Seed

`seed/` is what `pi-wiki-init` copies into `workspace/`. It holds: `AGENTS.md`
(page types, frontmatter, link style, the register, the three routines),
`.pi/settings.json`, `.pi/skills/llm-wiki/SKILL.md`, `.pi/agents/`, and the
`wiki/index.md` and `wiki/log.md` skeleton. Edit them in the mount; they do not
need an image rebuild. The `simple-english` skill is not here, because it
belongs to the image, and the mount only names it.
