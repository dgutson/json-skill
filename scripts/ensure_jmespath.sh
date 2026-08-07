#!/usr/bin/env bash
# Ensure a Python interpreter with `jmespath` importable is available.
# Prints the interpreter path to use to stdout on success, exits 0.
# On failure prints a reason to stderr, exits 1.
#
# Deliberately does NOT `pip install` into the system Python: most modern
# distros (Debian 12+/Ubuntu 23.04+, PEP 668) mark it externally-managed and
# refuse. It also deliberately does NOT use pipx: pipx installs applications
# and exposes their console-script entry points on PATH -- jmespath is a
# plain library with no entry point, so pipx would install it into an
# isolated venv and expose nothing runnable, solving nothing. Instead this
# creates its own small venv (the same idea pipx uses internally, just
# applied by hand) so `pip install` always has somewhere safe to write.
set -u

if python3 -c "import jmespath" 2>/dev/null; then
  command -v python3
  exit 0
fi

venv_dir="$HOME/.local/share/json-skill/venv"
if [ ! -x "$venv_dir/bin/python3" ]; then
  python3 -m venv "$venv_dir" || { echo "venv creation failed" >&2; exit 1; }
fi

if ! "$venv_dir/bin/python3" -c "import jmespath" 2>/dev/null; then
  "$venv_dir/bin/pip" install --quiet jmespath || { echo "pip install into venv failed" >&2; exit 1; }
fi

if "$venv_dir/bin/python3" -c "import jmespath" 2>/dev/null; then
  echo "$venv_dir/bin/python3"
  exit 0
else
  echo "jmespath still not importable after venv install" >&2
  exit 1
fi
