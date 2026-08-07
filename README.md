# json-skill

A [Claude Code](https://claude.com/claude-code) skill for exploring and
querying JSON — files, API responses, or JSON piped from a command — without
reading the raw JSON into the model's context.

Combines `gron`/`fastgron` (flatten to discover shape), `grep`/`cut` (narrow
down), and `jq` or `jmespath` (extract/transform) into a single workflow, and
handles environment variance itself: it installs `fastgron` on its own when
missing (no `sudo` needed), falls back gracefully when it can't, and runs
`jmespath` through a bundled script rather than depending on a separate CLI
with an inconsistent install story.

See [`SKILL.md`](SKILL.md) for the full workflow and rationale.

## Install

Clone or symlink this repo into your personal skills directory:

```bash
git clone https://github.com/dgutson/json-skill.git ~/.claude/skills/json-skill
```

or, if you keep the source elsewhere, symlink it in:

```bash
ln -s /path/to/json-skill ~/.claude/skills/json-skill
```

Claude Code picks up skills under `~/.claude/skills/` automatically.

## Structure

```
SKILL.md                     workflow + decision logic (loads when the skill triggers)
references/install.md        exact install commands, verified live, plus the fallback ladder
references/cheatsheet.md     flag reference and a worked example
scripts/ensure_fastgron.sh   installs fastgron if missing (no sudo)
scripts/ensure_jmespath.sh   resolves/installs a python3 with jmespath importable (no sudo, PEP 668-safe)
scripts/detect_gron.sh       reports which gron flavor (if any) is on PATH
scripts/jpq.py               jmespath query runner, no separate `jp` CLI needed
```

## License

MIT — see [`LICENSE`](LICENSE).
