#!/usr/bin/env bash
# Export the macOS, Windows, Linux, Android and Web builds into build/, then check the macOS build:
# unzip it, run the exported app headless with --verify-world=1 (plays every
# world-1 level with the solver's solution through the real game scene).
#   tools/export.sh  -> build/macos/TandemSteps.zip, build/windows/TandemSteps-windows.zip,
#                       build/linux/TandemSteps-linux.tar.gz, build/android/TandemSteps.apk,
#                       build/web/index.html
# The Windows and Linux binaries can't run here; each embedded pack is checked by loading it
# into the local engine (--main-pack) and clearing world 1 the same way.
# Android is skipped unless the local signing key exists (never committed; see
# docs/release/android.md); tools/android_check.sh runs the APK in an emulator.
# Needs the Godot export templates for this engine version, in
#   ~/Library/Application Support/Godot/export_templates/<version>/   (macOS)
#   ~/.local/share/godot/export_templates/<version>/                   (Linux)
# Runs on macOS (local releases) and Linux (.github/workflows/release.yml). Each build is
# checked natively where this OS can run it, otherwise by loading its pack into the local engine.
# The web build is checked separately in a browser: serve build/web and open
#   http://localhost:8060/index.html?verify-world=1   (results in the JS console)
set -euo pipefail
source "$(dirname "$0")/_godot.sh"

version="$("$GODOT" --version | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?\.[a-z0-9]+).*/\1/')"
os="$(uname -s)"
if [[ "$os" == Darwin ]]; then
  templates="$HOME/Library/Application Support/Godot/export_templates/$version"
else
  templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version"
fi
if [[ ! -d "$templates" ]]; then
  echo "export.sh: no export templates for $version in $templates" >&2
  exit 1
fi

cd "$PROJECT_ROOT"
# build/ lives inside the project: without .gdignore Godot would import the
# exported PNGs and pack them into the next export.
mkdir -p build/macos build/web build/windows build/linux build/android
touch build/.gdignore
rm -rf build/macos/* build/web/* build/windows/* build/linux/* build/android/*
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

echo "== export macOS"
"$GODOT" --headless --path . --export-release "macOS" build/macos/TandemSteps.zip
echo "== export Windows"
"$GODOT" --headless --path . --export-release "Windows" build/windows/TandemSteps.exe
echo "== export Linux"
"$GODOT" --headless --path . --export-release "Linux" build/linux/TandemSteps.x86_64
android_env="${TANDEMSTEPS_ANDROID_ENV:-$HOME/.android/tandemsteps-release.env}"
# GODOT_ANDROID_KEYSTORE_RELEASE_{PATH,USER,PASSWORD}; Godot reads them itself. CI sets them
# directly from Actions secrets; locally they come from the env file.
if [[ -n "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" || -f "$android_env" ]]; then
  echo "== export Android"
  if [[ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]]; then
    set -a; source "$android_env"; set +a
  fi
  "$GODOT" --headless --path . --export-release "Android" build/android/TandemSteps.apk
  rm -f build/android/TandemSteps.apk.idsig
else
  echo "== skip Android: no signing key at $android_env"
fi
echo "== export Web"
"$GODOT" --headless --path . --export-release "Web" build/web/index.html

# Run an exported binary of this OS headless and clear world 1.
verify_native() {
  local name="$1" bin="$2" out
  echo "== verify $name build: clear world 1"
  out="$("$bin" --headless -- --verify-world=1 2>&1)" || { echo "$out"; echo "export.sh: $name build failed to clear world 1" >&2; exit 1; }
  echo "$out" | grep VERIFY
  echo "$out" | grep -q "VERIFY RESULT world 1: 8/8 PASS" || { echo "export.sh: $name: unexpected verify output" >&2; exit 1; }
}

# Load the pack of a foreign build into the local engine.
verify_pack() {
  local name="$1" file="$2" out
  echo "== verify $name pack: clear world 1 (pack only; the binary itself needs $name)"
  out="$("$GODOT" --headless --main-pack "$file" -- --verify-world=1 2>&1)" || { echo "$out"; echo "export.sh: $name pack failed to clear world 1" >&2; exit 1; }
  echo "$out" | grep -q "VERIFY RESULT world 1: 8/8 PASS" || { echo "$out"; echo "export.sh: $name pack: unexpected verify output" >&2; exit 1; }
  echo "VERIFY $name pack world 1: 8/8 PASS"
}
rm -rf build/macos/app
mkdir -p build/macos/app
unzip -q build/macos/TandemSteps.zip -d build/macos/app
app="$(find build/macos/app -maxdepth 2 -name '*.app' | head -1)"
if [[ "$os" == Darwin ]]; then
  verify_native macOS "$(find "$app/Contents/MacOS" -type f | head -1)"
else
  verify_pack macOS "$(find "$app/Contents/Resources" -maxdepth 1 -name '*.pck' | head -1)"
fi
verify_pack Windows build/windows/TandemSteps.exe
if [[ "$os" == Linux && "$(uname -m)" == x86_64 ]]; then
  verify_native Linux build/linux/TandemSteps.x86_64
else
  verify_pack Linux build/linux/TandemSteps.x86_64
fi
cp assets/fonts/OFL.txt build/windows/OFL-NotoSansSC.txt
(cd build/windows && rm -f TandemSteps-windows.zip && zip -q -9 TandemSteps-windows.zip TandemSteps.exe OFL-NotoSansSC.txt)
# tar keeps the executable bit; a folder inside so it doesn't spill into ~/Downloads.
mkdir -p build/linux/TandemSteps
mv build/linux/TandemSteps.x86_64 build/linux/TandemSteps/
chmod +x build/linux/TandemSteps/TandemSteps.x86_64
cp assets/fonts/OFL.txt build/linux/TandemSteps/OFL-NotoSansSC.txt
if [[ "$os" == Darwin ]]; then
  COPYFILE_DISABLE=1 tar --uid 0 --gid 0 --uname root --gname root -czf build/linux/TandemSteps-linux.tar.gz -C build/linux TandemSteps
else
  tar --owner=0 --group=0 --numeric-owner -czf build/linux/TandemSteps-linux.tar.gz -C build/linux TandemSteps
fi

if [[ -f build/android/TandemSteps.apk ]]; then
  echo "== verify Android APK: signature and game files"
  sdk="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}"
  if [[ "$os" == Darwin ]]; then
    export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home}"
  fi
  apksigner="$(ls -d "$sdk"/build-tools/*/ | sort -V | tail -1)apksigner"
  certs="$("$apksigner" verify --print-certs build/android/TandemSteps.apk)" || { echo "export.sh: APK signature does not verify" >&2; exit 1; }
  echo "$certs" | grep 'certificate SHA-256'
  # Updates only install over the same key; the release workflow pins its certificate.
  if [[ -n "${TANDEMSTEPS_ANDROID_CERT_SHA256:-}" ]] && ! grep -q "SHA-256 digest: $TANDEMSTEPS_ANDROID_CERT_SHA256" <<<"$certs"; then
    echo "export.sh: APK is not signed with the expected release key ($TANDEMSTEPS_ANDROID_CERT_SHA256)" >&2; exit 1
  fi
  listing="$(unzip -l build/android/TandemSteps.apk)"
  for f in assets/data/levels/world5.txt assets/data/i18n/zh.txt assets/assets/fonts/NotoSansSC-Medium-subset.otf.import lib/arm64-v8a/; do
    echo "$listing" | grep -q "$f" || { echo "export.sh: APK lacks $f" >&2; exit 1; }
  done
  echo "VERIFY Android APK: signed, game files present"
fi

ls -lh build/android/TandemSteps.apk 2>/dev/null || true
ls -lh build/macos/TandemSteps.zip build/windows/TandemSteps-windows.zip build/linux/TandemSteps-linux.tar.gz build/web/
