#!/usr/bin/env bash
# Screenshot every level in a window (one Godot run) into tmp/screenshots/levels/.
#   tools/shoot_levels.sh          all levels
#   tools/shoot_levels.sh 3-       only levels whose id starts with "3-"
# Prints one PNG path per level. Opens a window on the user's screen.
set -euo pipefail
source "$(dirname "$0")/_godot.sh"
ensure_tmp

dir="$PROJECT_ROOT/tmp/screenshots/levels"
mkdir -p "$dir"
"$GODOT" --path "$PROJECT_ROOT" -- --shoot-levels="$dir" --only="${1:-}" 2>&1 | grep -E '\.png$|ERROR' || true
