#!/usr/bin/env python3
"""Evaluate a JMESPath expression against a JSON file or stdin.

Usage:
  jpq.py EXPRESSION [FILE]

Reads JSON from FILE, or from stdin if FILE is omitted. Prints the result
as indented JSON. This exists so the skill doesn't depend on the separate
`jp` CLI (inconsistent install story across distros/macOS) -- python3 plus
the `jmespath` package cover the same need and are almost always already
present.
"""
import sys
import json

try:
    import jmespath
except ImportError:
    print(
        "jmespath not importable under this interpreter -- run "
        "scripts/ensure_jmespath.sh and invoke this script with the "
        "interpreter path it prints (don't pip-install into system python3, "
        "PEP 668 blocks that on most modern distros)",
        file=sys.stderr,
    )
    sys.exit(1)


def main():
    if len(sys.argv) < 2:
        print(__doc__, file=sys.stderr)
        sys.exit(1)
    expr = sys.argv[1]
    src = open(sys.argv[2]) if len(sys.argv) >= 3 else sys.stdin
    doc = json.load(src)
    result = jmespath.search(expr, doc)
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
