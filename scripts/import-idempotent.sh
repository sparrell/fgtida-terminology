#!/usr/bin/env bash
# ISC-39: re-running the import on the same contributions changes nothing in data/.
# Needs TERMS_SOURCE (the contributions directory) and committed data.
set -euo pipefail
src="${TERMS_SOURCE:-../contributions}"
mix terms.import --from "$src" --force >/dev/null
git diff --exit-code -- data/
git status --porcelain -- data/ | { ! grep -q .; }
echo "import-idempotent: no change"
