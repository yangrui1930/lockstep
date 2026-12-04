#!/usr/bin/env bash
# Dump the API reference of the installed Godot version as XML, so agents can check
# that a class, method or property exists in *this* version instead of guessing:
#   tools/api-docs.sh
#   grep -rn 'name="move_and_slide"' tmp/godot-api
#   less tmp/godot-api/doc/classes/CharacterBody2D.xml
set -euo pipefail
source "$(dirname "$0")/_godot.sh"
ensure_tmp

dest="$PROJECT_ROOT/tmp/godot-api"
mkdir -p "$dest"
"$GODOT" --headless --doctool "$dest" >/dev/null 2>&1
count="$(find "$dest" -name '*.xml' | wc -l | tr -d ' ')"
echo "Godot ${godot_version} API reference: ${dest} (${count} classes)"
