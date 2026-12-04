#!/usr/bin/env bash
# The gate to pass before calling a task done:
#   1. import resources (catches parse errors, refreshes the class cache)
#   2. boot the game (main scene + autoloads) headless for 60 frames
#   3. run every scene under scenes/ for 30 frames (tests/smoke_scenes.gd)
#   4. run the unit tests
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
