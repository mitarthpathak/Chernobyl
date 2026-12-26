#!/usr/bin/env bash
# Run the game's self-tests one after another and say which passed.
#
#   scripts/game-selftests.sh                 # the quick set (about 25 minutes)
#   scripts/game-selftests.sh mill feel       # only these
#   scripts/game-selftests.sh --all           # also camera and jump (30+ minutes each)
#   scripts/game-selftests.sh --list          # what there is
#
# A test passes when Godot exits cleanly, it printed at least one TEST line,
# none of them says FAIL or "passed: false", and its last line counts no
# engine or script errors (see "Town checks" in game/README.md). The full
# output of each test is kept in .scratch/selftests/<name>.log.
#
# Only one Godot runs at a time: the tests take several gigabytes each, and
# other Godot runs that take /tmp/godot.lock wait for these and the reverse.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
godot="${GODOT:-godot}"
limit="${SELFTEST_TIMEOUT:-1800}"          # seconds per test
logs="$root/.scratch/selftests"

# name, then the arguments after `--`
tests=(
  "house|--selftest"
  "worker|--worker-selftest"
  "town|--world=town --town-selftest"
  "district|--world=town --district-selftest"
  "homes|--world=town --homes-selftest"
  "mill|--world=town --mill-selftest"
  "wing|--world=town --wing-selftest"
  "door|--world=town --door-selftest"
  "switch|--world=town --switch-selftest"
  "prop|--world=town --prop-selftest"
  "physics|--world=town --physics-selftest"
  "feel|--world=town --feel-selftest"
  "life|--world=town --life-selftest"
  "cars|--world=town --no-title --cars-selftest"
  "climate|--world=town --climate-selftest"
  "wildlife|--world=town --wildlife-selftest"
  "autumn|--world=town --autumn-selftest"
  "gfx|--world=town --gfx-selftest"
  "look|--world=town --look-selftest"
  "stability|--world=town --stability-selftest"
)
slow=(
  "camera|--world=town --camera-selftest"
  "jump|--world=town --jump-selftest"
)

usage() { sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; }

wanted=()
for arg in "$@"; do
  case "$arg" in
    --all) tests+=("${slow[@]}") ;;
    --list)
      for t in "${tests[@]}"; do printf '%-10s godot --headless --path game -- %s\n' "${t%%|*}" "${t#*|}"; done
      for t in "${slow[@]}"; do printf '%-10s godot --headless --path game -- %s   (slow, with --all)\n' "${t%%|*}" "${t#*|}"; done
      exit 0 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "game-selftests: unknown option $arg" >&2; usage >&2; exit 2 ;;
    *) wanted+=("$arg") ;;
  esac
done

if [ ${#wanted[@]} -gt 0 ]; then
  chosen=()
  for name in "${wanted[@]}"; do
    found=""
    for t in "${tests[@]}" "${slow[@]}"; do
      [ "${t%%|*}" = "$name" ] && found="$t"
    done
    if [ -z "$found" ]; then
      echo "game-selftests: no test called '$name' (see --list)" >&2
      exit 2
    fi
    chosen+=("$found")
  done
  tests=("${chosen[@]}")
fi

if ! command -v "$godot" >/dev/null 2>&1; then
  echo "game-selftests: Godot not found (put it on PATH or set GODOT)" >&2
  exit 2
fi
if ! command -v timeout >/dev/null 2>&1 || ! command -v flock >/dev/null 2>&1; then
  echo "game-selftests: needs timeout and flock (coreutils, util-linux)" >&2
  exit 2
fi

mkdir -p "$logs"
failed=()
printf '%-10s %-6s %6s  %s\n' TEST RESULT TIME "CHECKS"
for t in "${tests[@]}"; do
  name="${t%%|*}"
  read -r -a args <<<"${t#*|}"
  log="$logs/$name.log"
  start=$(date +%s)
  flock /tmp/godot.lock timeout "$limit" "$godot" --headless --path "$root/game" -- "${args[@]}" >"$log" 2>&1
  status=$?
  took=$(( $(date +%s) - start ))

  checks=$(grep -c '^TEST .*PASS$' "$log")
  why=""
  if [ "$status" -eq 124 ]; then why="timed out after ${limit}s"
  elif [ "$status" -ne 0 ]; then why="Godot exited with $status"
  elif ! grep -q '^TEST ' "$log"; then why="printed no TEST lines"
  elif grep -qE '^TEST .*(FAIL|passed: false)' "$log"; then why="$(grep -m1 -E '^TEST .*(FAIL|passed: false)' "$log" | cut -c1-110)"
  elif ! grep -q '^TEST no engine or script errors from start to quit (0): PASS' "$log"; then why="no clean error count at the end"
  fi

  if [ -z "$why" ]; then
    printf '%-10s %-6s %5ss  %s passed\n' "$name" PASS "$took" "$checks"
  else
    printf '%-10s %-6s %5ss  %s\n' "$name" FAIL "$took" "$why"
    failed+=("$name")
  fi
done

echo
if [ ${#failed[@]} -gt 0 ]; then
  echo "${#failed[@]} of ${#tests[@]} failed: ${failed[*]}. Logs: $logs/"
  exit 1
fi
echo "all ${#tests[@]} passed. Logs: $logs/"
