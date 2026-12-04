#!/usr/bin/env bash
# Summarize the local play log (written by the game on desktop) into
# tmp/playtest-report.md: time, undos, restarts, hints and dead ends per level,
# compared with the difficulty score.
#   tools/playlog.sh [--log=/abs/playlog.jsonl] [--out=/abs/report.md]
set -euo pipefail
source "$(dirname "$0")/_godot.sh"
ensure_tmp
"$GODOT" --headless --path "$PROJECT_ROOT" -s res://scripts/dev/playlog_report.gd -- ${@+"$@"} 2>&1 | grep -vE '^Godot Engine v'
