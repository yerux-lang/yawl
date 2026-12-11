#!/usr/bin/env bash
# Every ```yerux block of docs/*.md is a whole program: build each against this package and run its tests.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
for doc in "$root"/docs/*.md; do
  name="$(basename "$doc" .md)"
  awk -v dir="$work" -v name="$name" '
    /^```yerux$/ { n++; out = dir "/" name "_" n ".yx"; next }
    /^```/ { out = "" ; next }
    out != "" { print > out }' "$doc"
done
mkdir -p "$work/app/src"
printf '[package]\nname = "snippet"\nversion = "0.1.0"\n\n[dependencies]\nyawl = { path = "%s" }\n' "$root" > "$work/app/yerux.toml"
count=0
for block in "$work"/*.yx; do
  cp "$block" "$work/app/src/main.yx"
  if ! (cd "$work/app" && yerux lock >/dev/null && yerux test src) > "$work/out" 2>&1; then
    echo "docs: $(basename "$block" .yx) fails"; cat "$work/out"; exit 1
  fi
  count=$((count + 1))
done
echo "docs: $count programs pass"
