# Installing jq, fastgron, and jmespath

Order of priority: **jq** is close to universal — install if somehow
missing. **fastgron** is the default gron-family tool this skill uses; the
bundled script handles checking and installing it, no manual steps needed.
**jmespath** runs through the bundled Python wrapper, not a separate CLI.
Plain `gron` and the `jp` CLI are both optional fallbacks, not things to
proactively install — see the bottom of this file.

```bash
command -v jq
bash <skill-dir>/scripts/ensure_fastgron.sh
bash <skill-dir>/scripts/ensure_jmespath.sh
```

## jq

Usually preinstalled. If missing:

```bash
sudo -A env DEBIAN_FRONTEND=noninteractive apt-get install -y jq
```

## fastgron

Handled by `scripts/ensure_fastgron.sh` (see `SKILL.md` step 1) — it checks
for an existing install, then downloads the right prebuilt binary for the
current OS/architecture into `~/.local/bin`. No `sudo`, no package manager,
so there's no reason to do this by hand; only fall back to a manual step if
the script exits 1 (unsupported OS/architecture — currently only Linux
x86_64 and macOS have prebuilt binaries — or no network access).

Manual equivalent, if ever needed:

```bash
curl -fsSL -o ~/.local/bin/fastgron \
  https://github.com/adamritter/fastgron/releases/latest/download/fastgron-ubuntu
chmod +x ~/.local/bin/fastgron
```

(Swap `fastgron-ubuntu` for `fastgron-ubuntu-without-simd` if it crashes on
an older CPU, or `fastgron-mac` on macOS — see the script for the exact
fallback logic.)

## jmespath

Runs through `scripts/jpq.py`, which needs the Python `jmespath` library
importable under whatever interpreter runs it. `scripts/ensure_jmespath.sh`
handles this — checks the system `python3` first (often already satisfied
as a transitive dependency of boto3/awscli), and if not, creates a small
dedicated venv at `~/.local/share/json-skill/venv` and installs it there,
printing whichever interpreter has it.

**Do not `pip3 install --user jmespath` directly.** Verified on a real
machine: Debian 12+/Ubuntu 23.04+ mark the system Python
externally-managed (`/usr/lib/python3.*/EXTERNALLY-MANAGED`, PEP 668) and
`pip` refuses outright with `error: externally-managed-environment` —
reproduced this exact failure live, it's not a hypothetical.

**Do not reach for `pipx` either**, despite it being the right instinct for
PEP-668-safe installs in general (it's literally how the `gron` clone
mentioned below got onto this machine's `PATH`). pipx installs
applications and exposes their console-script entry points — `jmespath`
has none (checked its package metadata: zero `console_scripts`), so
`pipx install jmespath` would create an isolated venv and expose nothing
runnable, solving a different problem than the one we have. The venv
`ensure_jmespath.sh` builds is the same underlying idea, just constructed
by hand since there's no entry point for pipx to hang a shim on.

If `sudo` is acceptable and you'd rather have it available system-wide,
`sudo -A apt-get install -y python3-jmespath` also works and sidesteps PEP
668 entirely (that's how it happened to already be present when this skill
was tested) — but isn't necessary; the venv path needs no elevation and is
what the bundled script defaults to.

**If a project venv is active when this runs** (common — you might be
mid-task inside a project's `.venv`), two things worth knowing, both
verified by testing rather than assumed:

- If that venv already has `jmespath` importable (pulled in by
  `boto3`/`awscli`, say), the script's first check succeeds against *that*
  venv's `python3` and returns its path without touching
  `~/.local/share/json-skill/venv` at all. Correct either way — just means
  which interpreter gets used depends on what's active at the time, not a
  fixed location.
- If it creates `~/.local/share/json-skill/venv` while a project venv is
  active, that new venv does **not** end up fragile-dependent on the
  project venv's lifetime. Confirmed directly: created a venv from inside
  an already-active nested venv, and the result's `pyvenv.cfg` recorded
  `home = /usr/bin` (the true base interpreter) rather than the parent
  venv's path — Python's `venv` module resolves through nesting to the
  real base install. Deleting the originating project venv afterward left
  the helper venv fully working.

## sudo policy

The only commands on this page that need root are the `jq` and (optional)
`python3-jmespath` apt installs. Use `sudo -A ...` (never bare `sudo` — the
Bash tool has no TTY) with `dangerouslyDisableSandbox: true` on the Bash
call, and tell the user a graphical password dialog is about to pop up
before running it. Everything else here — the fastgron script, the
jmespath venv — needs no elevation at all.

## Fallback ladder when fastgron isn't available

If `scripts/ensure_fastgron.sh` exits 1 (unsupported OS/architecture, no
network, or the sandbox blocks the download), run
`bash <skill-dir>/scripts/detect_gron.sh` to see what's on `PATH` instead,
and adjust `SKILL.md`'s steps 2-6 accordingly:

- **`full`** — the real tomnomnom/gron (Go) is present. Use it exactly like
  the fastgron examples in `SKILL.md` (`-u`, `-s`, `-j`, `-c` all work) —
  just slower on large files, since it parses the whole document into
  memory before flattening (fastgron doesn't have this problem, hence the
  default preference for it).
- **`limited`** — a flatten-only clone is present (this happens: one real
  machine had a PyPI `gron` package on `PATH`, via pipx, that only supports
  plain flattening — `gron --help` shows just `[-h] [--version] [file]`, no
  `-u`/`-s`/`-c`/anything else). Fine for shape discovery. For
  reconstruction, you don't have ungron — write the equivalent jq query
  directly instead (jq can always build the same output; it's just an extra
  step where ungron would have been a shortcut).
- **`none`** — no gron-family tool at all, and fastgron isn't installable
  here. Fall back to jq alone for shape discovery:
  ```
  jq 'paths(scalars)' file.json
  ```
  This lists every leaf path as a ready-to-use jq path array — arguably more
  directly usable than flattened text, since you can pipe a path straight
  into `getpath(...)` without translating syntax at all.

## Optional fallbacks (don't install proactively)

**Real `gron` (tomnomnom's, Go)** — only worth installing if fastgron
genuinely can't be (see the fallback ladder above):

```bash
sudo -A env DEBIAN_FRONTEND=noninteractive apt-get install -y gron
# or, with a Go toolchain, for a newer version than apt has:
go install github.com/tomnomnom/gron@latest
```

**`jp` (jmespath CLI)** — `scripts/jpq.py` already covers this need with no
separate install. Only bother if it's already present:

```bash
sudo -A env DEBIAN_FRONTEND=noninteractive apt-get install -y jp
```

Its install story is less portable than the Python route anyway (not in
Homebrew; only some Linux distros package it), which is why this skill
doesn't default to it.

## Caveat: two different tools are both called "gron"

Confirmed on a real machine, not hypothetical:

- **tomnomnom/gron** (Go, the original): supports `-u`/`--ungron`,
  `-v`/`--values`, `-s`/`--stream`, `-j`/`--json`, `-c`/`--colorize`,
  `-m`/`--monochrome`, `--no-sort`.
- **PyPI package `gron`** (Python, commonly installed via `pipx install
  gron`): flatten-only. Its `--help` shows just `[-h] [--version] [file]` —
  no ungron, no stream mode, nothing else. Running `gron -u` against this one
  fails with `unrecognized arguments: -u`.

Both are invoked as `gron` and can coexist on the same `PATH` (one typically
under `~/.local/bin` via pipx, the other under `/usr/bin` via apt) —
whichever directory comes first wins, so `command -v gron` alone doesn't
tell you which one you'll get. `scripts/detect_gron.sh` checks for you
(see `SKILL.md`'s "No fastgron available" section); this is exactly why the
skill defaults to fastgron instead of reasoning about which `gron` is
present.
