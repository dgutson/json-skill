# Flag reference & worked example

## gron — two different tools share this name

**tomnomnom/gron** (Go, the original):

| Flag | Meaning |
|---|---|
| `-u, --ungron` | reverse: assignments back into JSON |
| `-v, --values` | print just the values |
| `-s, --stream` | treat each input line as a separate JSON value |
| `-j, --json` | represent gron data as a JSON stream |
| `-c, --colorize` / `-m, --monochrome` | control color output |
| `-k, --insecure` | disable TLS cert validation (for URL input) |
| `--no-sort` | skip sorting output (faster) |

**PyPI `gron`** (Python, commonly via `pipx install gron`) — flatten only:

```
usage: gron [-h] [--version] [file]
```

No `-u`, no `-s`, no `-c`, nothing else. If `gron --help` shows only this,
you have the Python one — use `fastgron` for anything beyond plain
flattening. See [`install.md`](install.md) for how the two coexist on `PATH`.

## fastgron

```
Usage: fastgron [OPTIONS] [FILE | URL] [.path]

  -s, --stream             enable stream mode
  -F, --fixed-string PAT   filter output by fixed string (repeatable)
  -v, --invert-match       select non-matching lines for -F
  -i, --ignore-case        case-insensitive -F
  --sort                   sort output by key
  -u, --ungron             convert gron output back to JSON
  -p, --path               filter by path expression, e.g. .#.3.population
  --no-indent              don't indent output
  --root                   set root name (default: json)
  --semicolon              add trailing semicolon per line
  --no-spaces              no spaces around =
  -c, --color / --no-color colorize output
```

**Two real output differences from `gron`, confirmed by testing both on the
same file** (not just syntax — worth knowing before assuming the two are
byte-for-byte interchangeable):

- **Key order**: `gron` always sorts object keys alphabetically. `fastgron`
  preserves the original document order by default — pass `--sort` to match
  `gron`'s ordering. For grep-based discovery (step 2 of the workflow) this
  never matters, since grep doesn't care about line order. It matters if you
  `diff` two runs, or if you're grepping for a multi-line block expecting a
  specific key sequence.
- **Trailing semicolon**: `gron` ends each line with `;`; `fastgron` doesn't,
  unless you pass `--semicolon`.

`-F`/`-i`/`-v` do the grep step *inside* fastgron — worth using instead of a
separate `| grep` once the flattened output itself is large, since it skips
spawning and piping through a second process.

## jq `--stream`

Emits `[path, leaf]` pairs (and a closing `[path]`-only marker per
container) instead of building the whole parsed value. Combine with
`select()` on the path to pull out just the leaves you want, still without
ever holding the full document in memory.

## jmespath

**Bundled wrapper (default — no separate install)**:

```
PYBIN=$(bash <skill-dir>/scripts/ensure_jmespath.sh)
"$PYBIN" <skill-dir>/scripts/jpq.py 'data.hosts[3].ip' file.json
```

**`jp` CLI** — optional, only if already installed (see `install.md` for why
this skill doesn't default to it):

```
jp foo.bar[1]                    # reads JSON from stdin
jp -f file.json 'data.hosts[3].ip'
jp --unquoted [0].actor.url      # strip quotes from string results, for piping
```

## Worked example

Given `sample.json`:

```json
{"data":{"hosts":[{"ip":"10.0.0.1","tags":["a","b"]},{"ip":"10.0.0.2","tags":["c"]}]},"status":"ok"}
```

`fastgron sample.json` (verified output; plain `gron` matches here too aside
from the trailing `;` and would match key order as well, since this
particular document's keys happen to already be in alphabetical order — see
the key-order caveat above, that won't hold in general):

```
json = {}
json.data = {}
json.data.hosts = []
json.data.hosts[0] = {}
json.data.hosts[0].ip = "10.0.0.1"
json.data.hosts[0].tags = []
json.data.hosts[0].tags[0] = "a"
json.data.hosts[0].tags[1] = "b"
json.data.hosts[1] = {}
json.data.hosts[1].ip = "10.0.0.2"
json.data.hosts[1].tags = []
json.data.hosts[1].tags[0] = "c"
json.status = "ok"
```

Say you're hunting for IP addresses and don't yet know they live under
`data.hosts[N].ip`:

```
$ fastgron sample.json | grep -i ip
json.data.hosts[0].ip = "10.0.0.1"
json.data.hosts[1].ip = "10.0.0.2"
```

Translate `json.data.hosts[0].ip` → jq `.data.hosts[0].ip`, but since there
are two, generalize with a wildcard instead of hardcoding index `0`:

```
$ jq '[.data.hosts[].ip]' sample.json
[
  "10.0.0.1",
  "10.0.0.2"
]
```

Equivalent jmespath, via the bundled wrapper:

```
$ PYBIN=$(bash <skill-dir>/scripts/ensure_jmespath.sh)
$ "$PYBIN" <skill-dir>/scripts/jpq.py 'data.hosts[*].ip' sample.json
[
  "10.0.0.1",
  "10.0.0.2"
]
```

Same extraction via `jq --stream` (no full-document parse — useful if
`sample.json` were instead huge):

```
$ jq -c --stream 'select(.[0][-1]=="ip")' sample.json
[["data","hosts",0,"ip"],"10.0.0.1"]
[["data","hosts",1,"ip"],"10.0.0.2"]
```

(`.[0]` is the path array, `.[0][-1]` its last element — the leaf key name —
and `.[1]` would be the value, omitted here by `select` returning the whole
`[path, value]` pair.)
