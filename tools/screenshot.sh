#!/usr/bin/env bash
# Run the game in a window, save one screenshot, quit. Prints the PNG's absolute path.
#   tools/screenshot.sh                       -> tmp/screenshots/<time>.png
#   tools/screenshot.sh out.png --scene=res://scenes/sandbox/movement/movement.tscn
# Args after the optional .png path are passed to the game (see scripts/autoload/dev_tools.gd),
# e.g. --screenshot-delay=60 to wait longer before capturing.
set -euo pipefail
source "$(dirname "$0")/_godot.sh"
ensure_tmp

out="$PROJECT_ROOT/tmp/screenshots/$(date +%Y%m%d-%H%M%S).png"
if [[ $# -gt 0 && "$1" == *.png ]]; then
  out="$1"
  shift
fi
mkdir -p "$(dirname "$out")"
out="$(cd "$(dirname "$out")" && pwd)/$(basename "$out")"
rm -f "$out"

log="$("$GODOT" --path "$PROJECT_ROOT" -- --screenshot="$out" ${@+"$@"} 2>&1)" || true
if [[ ! -s "$out" ]]; then
  echo "$log" >&2
  echo "screenshot.sh: no screenshot written (Godot output above)" >&2
  exit 1
fi
echo "$out"
