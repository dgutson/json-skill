#!/usr/bin/env bash
# Ensure fastgron is available, installing it if missing and possible.
# On success: prints the resolved fastgron path to stdout, exits 0.
# On failure (unsupported OS/arch, no network, download not runnable):
#   prints nothing to stdout, prints a reason to stderr, exits 1.
#   Caller should fall back to detect_gron.sh / plain jq.
set -u

if command -v fastgron >/dev/null 2>&1; then
  command -v fastgron
  exit 0
fi

os="$(uname -s)"
arch="$(uname -m)"
asset=""
case "$os" in
  Linux)
    case "$arch" in
      x86_64) asset="fastgron-ubuntu" ;;
      *) ;; # no prebuilt asset for arm64/other Linux archs as of this writing
    esac
    ;;
  Darwin)
    asset="fastgron-mac"
    ;;
  *)
    ;; # no Windows handling here; fastgron.exe exists but this script targets POSIX shells
esac

if [ -z "$asset" ]; then
  echo "no prebuilt fastgron binary for $os/$arch -- falling back" >&2
  exit 1
fi

mkdir -p "$HOME/.local/bin"
dest="$HOME/.local/bin/fastgron"
base_url="https://github.com/adamritter/fastgron/releases/latest/download"

if ! curl -fsSL -o "$dest" "$base_url/$asset"; then
  echo "download failed -- falling back" >&2
  exit 1
fi
chmod +x "$dest"

if ! "$dest" --version >/dev/null 2>&1; then
  # Most likely cause: the SIMD build crashing on an older CPU. Retry with
  # the no-SIMD build before giving up.
  if [ "$asset" = "fastgron-ubuntu" ]; then
    curl -fsSL -o "$dest" "$base_url/fastgron-ubuntu-without-simd" && chmod +x "$dest"
  fi
fi

if "$dest" --version >/dev/null 2>&1; then
  echo "$dest"
  exit 0
else
  echo "fastgron downloaded but failed to run -- falling back" >&2
  exit 1
fi
