#!/usr/bin/env bash
# Get the recordings sounds.py cuts from, into assets/cache/autumn (not committed).
# BigSoundBank.com, Joseph Sardin, CC0. Everything else here is made by the scripts.
set -euo pipefail
to="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/assets/cache/autumn"
mkdir -p "$to"
for id in 1594 1595 1596 1408; do
  [ -s "$to/$id.ogg" ] || curl -fsSL --retry 3 -o "$to/$id.ogg" "https://bigsoundbank.com/UPLOAD/ogg/$id.ogg"
done
