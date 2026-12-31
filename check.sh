#!/usr/bin/env bash
# Test the library and run the local examples without starting listeners.
set -euo pipefail
cd "$(dirname "$0")"
yerux fmt --check src examples tests tools bench/src bench/net/src
# the public API is what docs/API.txt says (regenerate with `bash tools/api.sh > docs/API.txt`)
diff -u docs/API.txt <(bash tools/api.sh)
yerux test src tests
# what the compressors write is what other decoders read (needs node)
bash tools/codecs_test.sh
for manifest in examples/*/yerux.toml; do
  (
    cd "${manifest%/yerux.toml}"
    if [[ -d tests ]]; then yerux test src tests; else yerux test src; fi
    yerux run src/main.yx
  )
done
(cd bench && yerux build src/main.yx -o "$(mktemp -d)/bench")
(cd bench/net && yerux build src/main.yx -o "$(mktemp -d)/netbench")
bash tools/check_docs.sh
