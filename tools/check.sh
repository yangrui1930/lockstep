#!/usr/bin/env bash
# The gate to pass before calling a task done:
#   1. import resources (catches parse errors, refreshes the class cache)
#   2. boot the game (main scene + autoloads) headless for 60 frames
#   3. run every scene under scenes/ for 30 frames (tests/smoke_scenes.gd)
#   4. run the unit tests
#   5. verify every level: solvable, par up to date, new mechanics necessary
#   6. replay every level's solution through the real game scene
#   7. feel checks in the real game scene (tests/feel_checks.gd)
#   8. menu flow and save round trip through the real screens (tests/menu_flow.gd)
# Any error output fails the check.
set -euo pipefail
source "$(dirname "$0")/_godot.sh"

echo "== import"
godot_import
echo "ok"

echo "== boot: main scene, 60 frames, headless"
out="$("$GODOT" --headless --path "$PROJECT_ROOT" --quit-after 60 2>&1)" || true
if grep -qE "$ERROR_PATTERN" <<<"$out"; then
  echo "$out"
  echo "check.sh: errors while running the main scene (see above)" >&2
  exit 1
fi
echo "ok"

echo "== smoke: every scene, 30 frames, headless"
status=0
out="$("$GODOT" --headless --path "$PROJECT_ROOT" -s res://tests/smoke_scenes.gd 2>&1)" || status=$?
echo "$out" | grep -vE '^Godot Engine v'
if [[ $status -ne 0 ]] || grep -qE "$ERROR_PATTERN" <<<"$out"; then
  echo "check.sh: scene smoke test failed (see above)" >&2
  exit 1
fi

echo "== tests"
SKIP_IMPORT=1 "$(dirname "$0")/test.sh"

# Runs a headless Godot script; fails on a non-zero exit or error output.
run_gate() {
  local name="$1"
  shift
  local status=0
  local out
  out="$("$GODOT" --headless "$@" 2>&1)" || status=$?
  echo "$out" | grep -vE '^Godot Engine v'
  if [[ $status -ne 0 ]] || grep -qE "$ERROR_PATTERN" <<<"$out"; then
    echo "check.sh: $name failed (see above)" >&2
    exit 1
  fi
}

echo "== levels: solvable, par, mechanic necessity"
run_gate "level verification" --path "$PROJECT_ROOT" -s res://tests/verify_levels.gd

echo "== replay: every solution through the game scene"
run_gate "replay" --fixed-fps 60 --path "$PROJECT_ROOT" -s res://tests/replay_levels.gd

echo "== feel: tween, bounce, nudge, instant undo, particles, shake, a sound per action"
run_gate "feel checks" --fixed-fps 60 --path "$PROJECT_ROOT" -s res://tests/feel_checks.gd

echo "== menus: title, level select, game, save file, settings, credits"
run_gate "menu flow" --fixed-fps 60 --path "$PROJECT_ROOT" -s res://tests/menu_flow.gd
