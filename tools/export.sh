#!/usr/bin/env bash
# Export the macOS and Web builds into build/, then check the macOS build:
# unzip it, run the exported app headless with --verify-world=1 (plays every
# world-1 level with the solver's solution through the real game scene).
#   tools/export.sh            -> build/macos/TandemSteps.zip, build/web/index.html
# Needs the Godot export templates for this engine version, in
#   ~/Library/Application Support/Godot/export_templates/<version>/
# The web build is checked separately in a browser: serve build/web and open
#   http://localhost:8060/index.html?verify-world=1   (results in the JS console)
set -euo pipefail
source "$(dirname "$0")/_godot.sh"

version="$("$GODOT" --version | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?\.[a-z0-9]+).*/\1/')"
templates="$HOME/Library/Application Support/Godot/export_templates/$version"
if [[ ! -d "$templates" ]]; then
  echo "export.sh: no export templates for $version in $templates" >&2
  exit 1
fi

cd "$PROJECT_ROOT"
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
mkdir -p build/macos build/web
rm -rf build/macos/* build/web/*

echo "== export macOS"
"$GODOT" --headless --path . --export-release "macOS" build/macos/TandemSteps.zip
echo "== export Web"
"$GODOT" --headless --path . --export-release "Web" build/web/index.html

echo "== verify macOS build: clear world 1"
rm -rf build/macos/app
mkdir -p build/macos/app
unzip -q build/macos/TandemSteps.zip -d build/macos/app
app="$(find build/macos/app -maxdepth 2 -name '*.app' | head -1)"
bin="$(find "$app/Contents/MacOS" -type f | head -1)"
out="$("$bin" --headless -- --verify-world=1 2>&1)" || { echo "$out"; echo "export.sh: macOS build failed to clear world 1" >&2; exit 1; }
echo "$out" | grep VERIFY
echo "$out" | grep -q "VERIFY RESULT world 1: 8/8 PASS" || { echo "export.sh: unexpected verify output" >&2; exit 1; }
ls -lh build/macos/TandemSteps.zip build/web/
