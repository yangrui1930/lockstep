#!/usr/bin/env bash
# Run the game in a window. Args are passed to the game (see scripts/autoload/dev_tools.gd):
#   tools/run.sh
#   tools/run.sh --scene=res://scenes/sandbox/movement/movement.tscn
set -euo pipefail
source "$(dirname "$0")/_godot.sh"

exec "$GODOT" --path "$PROJECT_ROOT" -- ${@+"$@"}
