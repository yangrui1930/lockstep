#!/usr/bin/env bash
# Run unit tests headless. Extra args go to the runner:
#   tools/test.sh                    all tests
#   tools/test.sh --filter=cooldown  only test files whose name contains "cooldown"
set -euo pipefail
source "$(dirname "$0")/_godot.sh"

[[ "${SKIP_IMPORT:-}" == 1 ]] || godot_import

status=0
out="$("$GODOT" --headless --path "$PROJECT_ROOT" -s res://tests/run_tests.gd -- ${@+"$@"} 2>&1)" || status=$?
echo "$out"
if grep -qE "$ERROR_PATTERN" <<<"$out"; then
  echo "test.sh: script errors during tests (see above); a test may have stopped early" >&2
  exit 1
fi
exit "$status"
