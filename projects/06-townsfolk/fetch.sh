#!/usr/bin/env bash
# Get the avatars and motion clips the townspeople are built from.
#
#   projects/06-townsfolk/fetch.sh
#
# Microsoft Rocketbox (MIT, copyright 2020 Microsoft): rigged people made by
# artists from photographs, and motion for the same skeleton. The library is
# many gigabytes, so only the files named in cast.json are downloaded, into
# assets/cache/rocketbox (not committed).
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cache="${ROCKETBOX:-$here/../../assets/cache/rocketbox}"
if [ ! -d "$cache/.git" ]; then
  git clone --depth 1 --filter=blob:none --no-checkout \
    https://github.com/microsoft/Microsoft-Rocketbox "$cache"
fi
python3 - "$here/cast.json" <<'PY' | git -C "$cache" sparse-checkout set --no-cone --stdin
import json, sys
cast = json.load(open(sys.argv[1]))
print("/LICENSE.md")
for p in cast["people"].values():
    print(f"/Assets/Avatars/{p['avatar']}/")
for clips in cast["clips"].values():
    for name in clips.values():
        print(f"/Assets/Animations/*/{name}.max.fbx")
PY
git -C "$cache" checkout
