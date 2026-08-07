---
name: json-skill
description: >
  Query, explore, and extract data from JSON — files, API responses, or JSON
  piped from a command — by combining gron/fastgron (flatten to discover
  shape), grep/cut (narrow down), and jq or jmespath (extract/transform),
  instead of reading raw JSON directly into context. Use this whenever the
  user wants to inspect, search, find a field or value in, filter, extract, or
  transform JSON data, especially when: the JSON is large (tens of MB or more,
  or of unknown size), the structure is unfamiliar or deeply/irregularly
  nested, or the user mentions gron, fastgron, jq, jmespath, ungron, "flatten
  this json", "what's in this json", "find X in this json/API response", or
  "extract the Y field". Strongly prefer this workflow over Read()-ing,
  cat-ing, or `jq .`-dumping a JSON file straight into the conversation — that
  burns context on data a shell one-liner can filter down first, and guessing
  a jq/jmespath query blind on an unfamiliar shape wastes turns on syntax
  errors and wrong paths.
---

# JSON exploration & querying

The point of this skill isn't that jq syntax is hard to remember — it's
discipline about *where the data lives while you work*. A JSON file can be
arbitrarily large and arbitrarily deeply nested; reading it (via `Read()`,
`cat`, or `jq .`) pulls the whole thing into your own context window, which is
slow, expensive, and doesn't even help — a 50MB blob isn't more parseable by
eye than it is by the shell. The fix: let the shell do the looking, and only
bring the final, already-narrowed answer into context.

This skill runs on machines in very different states — some have nothing,
some have a full toolchain, one machine was found to have a `gron` that isn't
even the real `gron`. Don't assume; each workflow step below says what to do
for whatever's actually present.

## Workflow

### 1. Make fastgron available, once

Run the bundled script:

```
bash <skill-dir>/scripts/ensure_fastgron.sh
```

(`<skill-dir>` is this skill's own base directory, shown in the line above
this file's contents when the skill loads.) It checks for an existing
install first; if missing, it downloads the right prebuilt binary for the
current OS/architecture straight into `~/.local/bin` — **no `sudo`, so just
run it, don't ask the user to go download anything by hand.** It prints the
resolved path on success (use that path below, don't assume bare `fastgron`
resolves on `PATH`); on failure it prints nothing and exits 1.

**Once fastgron is available, use it for everything** — small files and
large ones alike. There's no reason to reach for plain `gron` instead once a
faster, strictly-more-capable drop-in is one already-run script away. Steps
2-6 below all show fastgron; if step 1 failed, skip to **"No fastgron
available"** near the end of this file for the fallback ladder (real `gron`
→ the flatten-only `gron` clone → plain jq) — everything still works, just
slower or with less convenience.

Gauge size while you're at it — `wc -c <file>` / `du -h <file>` (or
`curl -sI <url>` for a remote `Content-Length`) — because it still matters
for one thing: past a few GB, or anything too big to comfortably hold in
memory twice, skip flattening entirely and go straight to `jq --stream`
(step 6), since nothing that flattens — fastgron included — avoids loading
the full document into memory. That's a streaming-vs-not distinction, not a
"which gron" distinction.

### 2. Discover the shape — don't guess a query blind

Flatten, then grep for whatever you're hunting (a key name, a value, a
substring):

```
fastgron file.json | grep -i 'ipaddress'
```

Each matching line is a full assignment, e.g.
`json.data.hosts[3].ip = "10.0.0.5"` — the left side of `=` *is* the path to
that value in real JSON. Isolate just the paths with `cut` once you're
matching on structure rather than values:

```
fastgron file.json | grep 'hosts\[' | cut -d= -f1
```

This step is for orientation only. Never hand this output back to the user
as the answer — it's how you find the path, not how you extract the value
cleanly.

**Shallow JSON doesn't need this.** If the top-level structure is simple (a
flat object, or a uniform array of similar objects), `jq keys` or
`jq '.[0] | keys'` on the file directly is faster than flattening. Reach for
this step specifically when nesting is deep or irregular enough that you
can't just eyeball the shape from `keys`.

### 3. On a huge file, narrow before you flatten again

If you'll be running several queries against the same huge file, don't
re-flatten (or re-stream) the whole thing every time. Once step 2 tells you
which subtree matters, carve it out once with jq into a small intermediate
file, then explore *that* the normal way:

```
jq -c '.data.hosts' file.json > /tmp/hosts.json
fastgron /tmp/hosts.json | grep ...        # now cheap, it's a small file
```

This turns "N queries against a huge file" into "one extraction + N queries
against a small file."

### 4. Translate the discovered path into a real query

Take the left-hand side of the matching line and convert it to jq or
jmespath syntax:

| flattened path | jq | jmespath |
|---|---|---|
| `json.data.hosts[3].ip` | `.data.hosts[3].ip` | `data.hosts[3].ip` |
| `json.items[0].tags[1]` | `.items[0].tags[1]` | `items[0].tags[1]` |

Drop the leading `json` (a placeholder root name, not a real key) — the rest
carries over almost unchanged. Then run that query against the *original*
file, not the flattened output:

```
jq '.data.hosts[3].ip' file.json
```

This is the step that actually produces the result you hand back — flattening
only ever gets you here, it doesn't replace it.

### 5. Ungron is for quick reconstruction, not filtering

If grep already isolated exactly the lines you want and you just need them
back as real JSON with no reshaping:

```
fastgron file.json | grep '"active": true' | fastgron -u
```

The moment you need to filter on a *condition* rather than a literal string
match, reshape fields, or combine values across paths, use jq instead —
grep/ungron has no filtering language, just string matching.

### 6. Too big to flatten at all: jq `--stream`

`jq --stream` emits `[path, leaf-value]` pairs incrementally without ever
holding the whole parsed document in memory:

```
jq -c --stream 'select(.[0][-1]=="ip")' huge.json
```

General big-file jq hygiene, `--stream` or not: filter early with
`select()`, project only the fields you need (`{id, name}` instead of the
whole object), use `-c` for compact output, and never `--slurp` a file you
haven't confirmed is small enough to hold twice in memory (once raw, once
parsed).

### 7. jq vs jmespath

Default to **jq** — it's a full transformation language (`map`, `select`,
`reduce`, arithmetic, string functions, reshaping into new objects), and it's
what steps 2-6 above assume. Reach for **jmespath** only when portability
matters more than power: the same expression needs to run unchanged in
`aws ... --query`, `az ... --query`, or application code that already speaks
JMESPath.

For running jmespath itself, resolve the right interpreter once, then use
the bundled script:

```
PYBIN=$(bash <skill-dir>/scripts/ensure_jmespath.sh)
"$PYBIN" <skill-dir>/scripts/jpq.py 'data.hosts[*].ip' file.json
```

`ensure_jmespath.sh` checks whether `jmespath` already imports under the
system `python3`; if not, it creates a small dedicated venv and installs it
there. **Don't `pip3 install --user` or `pipx install` it yourself instead**
— both look reasonable and both are wrong here for non-obvious reasons (PEP
668, and pipx being for entry-point apps, not plain libraries) — see
[`references/install.md`](references/install.md) for why, already worked
out. Same for the separate `jp` CLI: **don't bother installing it**,
`scripts/jpq.py` already covers the need with a more portable install story;
fine to use if it's already present, just not worth going out of your way
for.

## No fastgron available

Rare (it needs no `sudo` and no package manager — see step 1), but if
`scripts/ensure_fastgron.sh` exits 1, run
`bash <skill-dir>/scripts/detect_gron.sh` and see
[`references/install.md`](references/install.md)'s fallback ladder for what
`full`/`limited`/`none` mean and how to adjust steps 2-6 for each.

## Efficiency tips

- **fastgron can filter inline**, skipping a separate grep process on huge
  output: `fastgron -F 'pattern' file.json` (add `-i` for case-insensitive,
  `-v` to invert). Useful once the piped-through volume itself gets large.
- **Pipe, don't stage**, when the source is remote:
  `curl -s "$URL" | fastgron | grep ...` avoids writing the download to disk.
- **Values-only mode** (`-v`, real gron / fastgron only — not the
  flatten-only clone) strips the `path = ` prefix when you already know the
  path and just want to eyeball the value quickly.

## Checking and installing the tools

```
command -v jq
bash <skill-dir>/scripts/ensure_fastgron.sh
bash <skill-dir>/scripts/ensure_jmespath.sh
```

`jq` is close to universal; if it's somehow missing, install it yourself
rather than asking the user to — see
[`references/install.md`](references/install.md) for the exact command and
which ones need `sudo -A` per this machine's askpass convention. Only fall
back to asking the user to run an install themselves
(`! sudo apt install <pkg>`) in a headless session with no graphical
display, where the askpass dialog can't appear — everything else in this
skill (fastgron, jmespath) installs without `sudo` at all.

## Reference

- [`references/install.md`](references/install.md) — exact install commands,
  verified live on a real machine, plus the `sudo` policy.
- [`references/cheatsheet.md`](references/cheatsheet.md) — full flag
  reference for gron/fastgron/jq/jmespath (including the flatten-only-clone
  vs real-gron flag gap, and a real output-ordering difference between gron
  and fastgron), `jq --stream` patterns, and a worked end-to-end example.
