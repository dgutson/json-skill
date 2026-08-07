#!/usr/bin/env bash
# Reports which gron flavor is on PATH, for use only when fastgron isn't
# available (see ensure_fastgron.sh). Prints one of:
#   full     -- tomnomnom/gron (Go): -u/-s/-j/-c all work
#   limited  -- the PyPI `gron` package: flatten only, no other flags
#   none     -- no gron-family tool on PATH at all
set -u

if ! command -v gron >/dev/null 2>&1; then
  echo "none"
  exit 1
fi

if gron --help 2>&1 | grep -q -- '--ungron'; then
  echo "full"
else
  echo "limited"
fi
