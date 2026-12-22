#!/usr/bin/env bash
# Rephotograph 90 world views and 84 character views on two imported checkouts.
# Run this copy against an older game, e.g. scripts/compare-town.sh ../old-town
# Requires a display, Vulkan for the house, GL for town, flock and montage.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
mode=${2:-all}
if [[ $# -lt 1 || $# -gt 2 || ! -f "$1/game/project.godot" || ! $mode =~ ^(all|worlds|studio)$ ]]; then
    echo "Usage: $0 <baseline checkout> [worlds|studio]" >&2
    exit 2
fi
before=$(cd "$1" && pwd)
for project in "$before" "$root"; do
    if [[ ! -f "$project/game/.godot/global_script_class_cache.cfg" ]]; then
        echo "Import $project/game with Godot first" >&2
        exit 2
    fi
done
mkdir -p "$root/.scratch"
dest=$(mktemp -d "$root/.scratch/compare.XXXXXXXX")
echo "$dest"
cd "$dest"
mkdir pairs

capture() {
    local label=$1 game=$2 group=$3 count=$4 size=1280x720
    shift 4
    local out="$dest/$label/$group" log="$dest/$label/$group.log"
    mkdir -p "$out"
    case $group in
        character|holster) size=1024x576 ;;
        portraits) size=1280x960 ;;
    esac
    echo "$label $group"
    if ! flock /tmp/godot.lock "${GODOT:-godot}" --path "$game" \
        --resolution "$size" --audio-driver Dummy "$@" --quality=low --out="$out" \
        >"$log" 2>&1 || grep -Eq '^(SCRIPT )?ERROR:' "$log"; then
        tail -20 "$log" >&2
        exit 1
    fi
    local shots=("$out"/*.png)
    if [[ ${#shots[@]} -ne "$count" ]]; then
        echo "Expected $count images in $out. See $log" >&2
        exit 1
    fi
}

renderer=(--rendering-method gl_compatibility --rendering-driver opengl3)
gl=("${renderer[@]}" --fixed-fps 12)
times=--presets=1000_clear,0300_foggy
town=front_door,junction,side_street,porch_across,porch_close,ashgrove_east,junction_home
town+=,kerb_west,tree_road,mill_road_mid,mill_gate,mill_yard,dock_bay,fence_a,fence_b
mill=dock,doorway,receiving,entry_left,spinning_hall,weaving,weaving_wide,office,boiler,lobby,wing_corridor,ward
for label in before after; do
    game="$root/game"
    if [[ $label == before ]]; then game="$before/game"; fi
    # Use the current photographers with each project's own rig and clips.
    # All PNGs go to scratch, including when the old checkout is read-only.
    if [[ $mode != worlds ]]; then
        capture "$label" "$game" portraits 12 "${renderer[@]}" --fixed-fps 60 \
            --script "$root/game/tools/worker_portraits.gd" --
        for group in character holster; do
            count=54
            if [[ $group == holster ]]; then count=18; fi
            capture "$label" "$game" "$group" "$count" "${renderer[@]}" --fixed-fps 60 \
                --script "$root/game/tools/${group}_check.gd" -- --step-poses
        done
    fi
    if [[ $mode == studio ]]; then continue; fi
    capture "$label" "$game" house 4 --fixed-fps 30 -- --world=house --preset-shots \
        "$times" --views=hallway,living_room --frames=40
    capture "$label" "$game" town 30 "${gl[@]}" -- --world=town --preset-shots \
        "$times" --views="$town" --frames=7
    capture "$label" "$game" mill 12 "${gl[@]}" -- --world=town --mill-shots \
        --preset=0300_foggy --flashlight --views="$mill" --frames=7
    # Supply the same camera script to both checkouts, including the old one.
    for group in world_views road_views; do
        count=24
        if [[ $group == road_views ]]; then count=20; fi
        capture "$label" "$game" "$group" "$count" "${gl[@]}" \
            --script "$root/game/tools/$group.gd" -- --world=town --no-title --preset=1000_clear
    done
done

for old in before/*/*.png; do
    key=${old#before/}
    mkdir -p "pairs/${key%/*}"
    montage "$old" "after/$key" -tile 2x1 -geometry +1+0 -background '#191c1d' \
        -quality 92 "pairs/${key%.png}.jpg"
done
echo "Original at left, current at right in $dest/pairs"
