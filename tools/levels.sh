#!/usr/bin/env bash
# Recompute every level's optimal move count with the solver and write it back
# as the level's `par` line (data/levels/*.txt), then regenerate the difficulty
# report (docs/levels/difficulty-report.md + difficulty.svg). Run after editing levels.
set -euo pipefail
source "$(dirname "$0")/_godot.sh"

godot_import
"$GODOT" --headless --path "$PROJECT_ROOT" -s res://scripts/dev/update_levels.gd 2>&1 | grep -vE '^Godot Engine v'
"$GODOT" --headless --path "$PROJECT_ROOT" -s res://scripts/dev/level_report.gd 2>&1 | grep -vE '^Godot Engine v'
