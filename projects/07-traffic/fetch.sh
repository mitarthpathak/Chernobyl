#!/usr/bin/env bash
# Get the recordings sounds.py cuts from, into assets/cache/cars (not committed).
# BigSoundBank.com, Joseph Sardin, CC0. Everything else here is made by the scripts.
set -euo pipefail
to="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/assets/cache/cars"
mkdir -p "$to"
for id in 0255 0313 0618 0850 0872 0966 1145 1293 1490 1524 1700 1771 2369 2721 3099 3100 3104 3108 3111 3506 3594; do
  [ -s "$to/$id.ogg" ] || curl -fsSL --retry 3 -o "$to/$id.ogg" "https://bigsoundbank.com/UPLOAD/ogg/$id.ogg"
done
