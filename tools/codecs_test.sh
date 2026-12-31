#!/usr/bin/env bash
# What `Layer.Brotli` and `Layer.Zstd` write, read back by the decoders of Node (and `zstd`, when there is one).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
command -v node >/dev/null || { echo "node not found: codec test skipped"; exit 0; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp "$root/src/codecs.yx" "$root/tools/codecs_main.yx" "$work/"
(cd "$work" && yerux build codecs_main.yx -o pack)
node "$root/tools/codecs_check.js" "$work"
