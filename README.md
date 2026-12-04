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
ollama list          # expect the model, for example gemma3:4b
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
  "defaultModel": "gemma3:4b"
}
```

Change `defaultModel` to the tag `ollama list` shows. The image sets
`defaultProjectTrust` so this file loads without a prompt.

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
