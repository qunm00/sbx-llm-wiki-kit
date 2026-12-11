# sbx-llm-wiki-kit

A [Docker Sandbox](https://docs.docker.com/ai/sandboxes/) (`sbx`) kit that runs
the [`pi`](https://github.com/earendil-works/pi) agent against a model served by
Ollama on the sandbox host, for an LLM-maintained personal wiki.

The sandbox reaches one host: `localhost:11434`, the model server. It publishes
no port, holds no credential, and installs nothing at run time.

## Prerequisites

```bash
brew install docker/tap/sbx
sbx login
```

On the host, Ollama must be running and the model must be pulled:

```bash
ollama serve
ollama list          # expect the model, for example gemma4:12b
```

The kit cannot start a model for you.

## Set up the project folder

The project folder has a mounted half and a private half:

```bash
mkdir -p ~/llm-wiki/raw/journal ~/llm-wiki/workspace
cp -R seed/. ~/llm-wiki/workspace/
cd ~/llm-wiki/workspace && git init
```

```
~/llm-wiki/
  workspace/                 the mount, and where you run pi-wiki-sbx
    AGENTS.md                the wiki schema
    .pi/settings.json        default provider and model
    .pi/skills/llm-wiki/     ingest, query, lint
    wiki/                    the agent writes, you read
    clippings/               published articles, ingested in place
    inbox/                   staging for one private entry at a time
  raw/journal/               private archive, never mounted
```

Only `workspace/` is mounted. `raw/journal/` sits beside it and the sandbox
cannot see it. To file a private entry, copy it into `workspace/inbox/`; the
agent deletes the staged copy after it writes the wiki page.

## Pin the model

`.pi/settings.json` in the workspace holds:

```json
{
  "defaultProvider": "ollama",
  "defaultModel": "gemma4:12b"
}
```

Change `defaultModel` to the tag `ollama list` shows. The image sets
`defaultProjectTrust` so this file loads without a prompt.

`gemma4:12b` needs about 8 GB for the weights, so the Mac needs 16 GB of RAM,
and 24 GB is comfortable. It is two to three times slower per token than a 4b
tag. The ingest routine is the longest instruction in the kit, and a batch run
has no discussion to catch a model that drifts, which is why the pin is the
larger model. An interactive session that wants speed passes `--model`, or you
change this line.

The two ingest subagents pin the same tag in their own frontmatter, in the form
`ollama/gemma4:12b`. The sandbox holds one model, so a host that pulls a
different tag is three edits: this file and the two files under
`.pi/agents/`.

## Run

```bash
ln -sf "$PWD/pi-wiki-sbx" ~/.local/bin/pi-wiki-sbx   # once, from this repo
cd ~/llm-wiki/workspace
pi-wiki-sbx
```

- `pi-wiki-sbx --new` destroys and recreates the sandbox.
- `pi-wiki-sbx --name spike` uses another sandbox name; the default is `pi-wiki`.
- `PI_WIKI_MOUNTS=~/a,~/b:ro pi-wiki-sbx` mounts exactly those, and ignores the
  current directory.
- `PI_WIKI_SESSIONS` defaults to `~/.pi-wiki`; sessions live in `<dir>/sessions`.

Mounts are fixed at create time, so a changed mount list needs `--new`. Kit
environment is stored at create time too.

## Batch ingest a folder

`pi-wiki-ingest` files a whole folder while you are somewhere else: one `pi` run
per file, no question asked partway.

The source folder must be mounted read only, at the same absolute path inside
the sandbox. Mount it with the launcher and recreate the sandbox:

```bash
ln -sf "$PWD/pi-wiki-ingest" ~/.local/bin/pi-wiki-ingest   # once, from this repo
cd ~/llm-wiki/workspace
PI_WIKI_MOUNTS="$PWD,~/clippings:ro" pi-wiki-sbx --new
pi-wiki-ingest ~/clippings/quiet-hours
```

- Files are taken from the top level, in name order, with the extensions `md`,
  `txt`, and `html`. `-r` includes subfolders, `--ext` changes the list.
- `--dry-run` prints the file list and the commands, and runs nothing.
- `--name` picks another sandbox. The default is `pi-wiki`.
- A folder already filed is skipped: the agent looks for the source page and
  begins its reply with `SKIPPED` instead of writing a second one.
- A failed file does not stop the loop. The run exits 1 and names the failures.
- `--model` overrides the pin for one run.

The run log lands in `~/llm-wiki/logs/ingest`, one file per batch, with the exit
code, duration, and reply for every file. It sits beside the mount, so the
sandbox cannot read it.

One run at a time. Each run rewrites `wiki/index.md` and appends to
`wiki/log.md`, so two batches at once collide.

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
following the same two agent bodies, so the rules have one home either way. Neither can run a command, so neither can delete a
source, and the staged `inbox/` file is deleted only after both report success.

A missing log line means an ingest did not finish: the source page is there and
indexed, and the second agent stopped before the history was appended. Resume
the second agent, or run the lint pass.

The prompts live in `seed/.pi/agents/`, in the mount, so changing them costs no
image rebuild. A sandbox built before this change has no `Agent` tool; it writes
the pages inline as before, and needs a rebuild of
[`sbx-llm-wiki-template`](https://github.com/qunm00/sbx-llm-wiki-template) and
`pi-wiki-sbx --new` to pick up the subagents.

## Read the result

The files are plain markdown on the Mac. Open `~/llm-wiki` in Obsidian for
backlinks, graph view, and Web Clipper; or open `~/llm-wiki/workspace` in any
editor. `hibiki-noto` shows dated notes only, not the linked wiki pages.

## Update

The sandbox has no network, so `pi install` and `pi update` cannot run inside
it. Rebuild the image in [`sbx-llm-wiki-template`](https://github.com/qunm00/sbx-llm-wiki-template),
then recreate the sandbox:

```bash
pi-wiki-sbx --new
```

The rebuild is what brings the `Agent` tool: the `pi-subagents` extension is
installed in the image, because a closed sandbox cannot run `pi install`.

## Verify

```bash
sbx exec pi-wiki env | grep OLLAMA_HOST
# expect OLLAMA_HOST=http://host.docker.internal:11434

sbx exec pi-wiki curl -s -o /dev/null -w '%{http_code}\n' http://host.docker.internal:11434/api/tags
# expect 200

sbx exec pi-wiki curl -sS -m 5 https://api.openrouter.ai
# expect a connection or proxy failure

sbx exec pi-wiki ls ~/llm-wiki/raw/journal
# expect No such file or directory
```

If the model is unreachable, allow the port on the host and retry:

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

`seed/` holds what a mount needs: `AGENTS.md` (page types, frontmatter, link
style, the three routines), `.pi/settings.json`, `.pi/skills/llm-wiki/SKILL.md`,
and the `wiki/index.md` and `wiki/log.md` skeleton. Edit them in the mount; they
do not need an image rebuild.
