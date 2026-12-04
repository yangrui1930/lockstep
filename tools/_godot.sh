# Shared setup for tools/*.sh. Source it; don't run it.
# Finds the Godot binary ($GODOT, then `godot` on PATH, then the macOS app),
# warns if it is not the expected version, and defines helpers.

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXPECTED_GODOT_MINOR="4.7"

if [[ -z "${GODOT:-}" ]]; then
  if command -v godot >/dev/null 2>&1; then
    GODOT="$(command -v godot)"
  elif [[ -x /Applications/Godot.app/Contents/MacOS/Godot ]]; then
    GODOT=/Applications/Godot.app/Contents/MacOS/Godot
  else
    echo "Godot not found. Install Godot ${EXPECTED_GODOT_MINOR}.x or set GODOT=/path/to/godot." >&2
    exit 127
  fi
fi

godot_version="$("$GODOT" --version 2>/dev/null | tail -n 1)"
if [[ "$godot_version" != "${EXPECTED_GODOT_MINOR}."* ]]; then
  echo "warning: expected Godot ${EXPECTED_GODOT_MINOR}.x, found '${godot_version}' at ${GODOT}" >&2
fi

# Lines in Godot output that mean something is broken.
ERROR_PATTERN='SCRIPT ERROR|Parse Error|Failed to load script|ERROR:'

# Local output folder, hidden from Godot's importer and from git.
ensure_tmp() {
  mkdir -p "$PROJECT_ROOT/tmp"
  touch "$PROJECT_ROOT/tmp/.gdignore"
}

# Re-import resources and refresh the global script class cache (class_name).
# Prints Godot's output and returns 1 if it contains errors.
godot_import() {
  local out
  out="$("$GODOT" --headless --path "$PROJECT_ROOT" --import 2>&1)" || true
  if grep -qE "$ERROR_PATTERN" <<<"$out"; then
    echo "$out" >&2
    echo "godot_import: errors during import (see above)" >&2
    return 1
  fi
}
