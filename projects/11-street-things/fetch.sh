#!/usr/bin/env bash
# Get the recordings sounds.py cuts from, into assets/cache/people (not committed).
# BigSoundBank.com, Joseph Sardin, CC0. Everything else here is made by the scripts.
set -euo pipefail
to="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/assets/cache/people"
mkdir -p "$to"
for id in 0024 0031 0654 1250 1407 2181 2183 2185 2189 2889; do
  [ -s "$to/$id.ogg" ] || curl -fsSL --retry 3 -o "$to/$id.ogg" "https://bigsoundbank.com/UPLOAD/ogg/$id.ogg"
done
