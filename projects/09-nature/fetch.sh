#!/usr/bin/env bash
# Get what the animals are made from, into assets/cache/animals (not committed).
#
#   projects/09-nature/fetch.sh
#
# Models: people's own work on Sketchfab, shared under CC-BY 4.0, from the copy
# in the Objaverse set. Who made which is in game/assets/animals/CREDITS.md.
# Sounds: BigSoundBank (Joseph Sardin, CC0) and the sound library of
# Yellowstone National Park (National Park Service, public domain).
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
to="${ANIMALS:-$here/../../assets/cache/animals}"
mkdir -p "$to/sounds"

get() {   # file, address
  [ -s "$1" ] && return
  curl -fsSL --retry 3 -o "$1.part" "$2"
  mv "$1.part" "$1"
  echo "  $(basename "$1")"
}

models=https://huggingface.co/datasets/allenai/objaverse/resolve/main/glbs
while read -r name path; do
  get "$to/$name.glb" "$models/$path.glb"
done <<'LIST'
deer        000-010/7d988ce63dae499297bc2c46007240f0
dog         000-042/56de4df672654ed599777d2980bf0f53
cat         000-047/7239efeec7104dc3af46a8842a66aec0
rabbit      000-081/073eef14ae3c4d06808498c3ba895e67
squirrel    000-109/adc573b9e44448448f63eacd0dbdbd7f
screech_owl 000-056/1b34de1b8208495abb37b4b629c1f8a3
barn_owl    000-081/19c989a6681145bc999c332699eb852e
crow        000-111/45a169ef98804f06a9b7a4af1a04d6f9
sparrow     000-003/fc347fa4d3b84a3c99df887a36c4e2fe
pigeon      000-005/fbd238669a074875bd1709cf60de25e9
LIST

for id in 0436 0476 0916 1400 1403 1890 1891 1892 2352 2954 3461 3462 3463 3464; do
  get "$to/sounds/bsb_$id.ogg" "https://bigsoundbank.com/UPLOAD/ogg/$id.ogg"
done

park=https://www.nps.gov/nps-audiovideo/legacy/mp3/imr/avElement
while read -r name file; do
  get "$to/sounds/nps_$name.mp3" "$park/$file"
done <<'LIST'
goose       yell-YELLCAGE20160914T04ms.mp3
coyote1     yell-Coyotes.mp3
coyote2     yell-YELLCoyotes150315.mp3
raven       yell-RavenBlackSandBasin.mp3
redsquirrel yell-YELLSGYredsquirrel2004320.mp3
redfox      yell-YELLMJ23200837redfox.mp3
LIST
