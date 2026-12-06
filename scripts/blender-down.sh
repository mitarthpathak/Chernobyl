#!/usr/bin/env bash
# Stop the Blender started by blender-up.sh. Unsaved scene changes are lost,
# so save the .blend first (see CLAUDE.md).
#
#   scripts/blender-down.sh           # stop Blender, leave the virtual display
#   scripts/blender-down.sh --all     # also stop Xvfb
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/env.sh
. "$here/env.sh"

log() { printf '[blender-down] %s\n' "$*" >&2; }

# Stop one process: ask politely, then insist.
stop() {
  local pid="$1" name="$2"
  kill -0 "$pid" 2>/dev/null || return 0
  log "stopping $name (pid $pid)"
  kill "$pid" 2>/dev/null || true
  for _ in $(seq 1 50); do
    kill -0 "$pid" 2>/dev/null || return 0
    sleep 0.1
  done
  kill -9 "$pid" 2>/dev/null || true
}

# Every process running this Blender build: the one blender-up.sh started and
# any started by hand. Only these are stopped. The pid file is not trusted on
# its own: after the machine is restored from idle its processes are gone but
# the file is not, and its pid may since belong to something else entirely.
for pid in $(blender_pids); do
  stop "$pid" "Blender"
done
rm -f "$BLENDER_STATE_DIR/blender.pid"

if [ "${1:-}" = "--all" ]; then
  for pid in $(pgrep -f "^Xvfb ${BLENDER_DISPLAY} " || true); do
    stop "$pid" "Xvfb"
  done
fi
