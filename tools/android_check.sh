#!/usr/bin/env bash
# Install build/android/TandemSteps.apk on a running emulator (or the only
# attached device), launch it, and check it reaches the title screen without
# script errors. Writes a screenshot to tmp/android/title.png.
#   emulator -avd tandemsteps -no-window -no-audio &   (start one first)
#   tools/android_check.sh
set -euo pipefail
cd "$(dirname "$0")/.."
sdk="${ANDROID_HOME:-/opt/homebrew/share/android-commandlinetools}"
adb="$sdk/platform-tools/adb"
pkg="io.github.tandemsteps.game"
apk="build/android/TandemSteps.apk"
[[ -f "$apk" ]] || { echo "android_check.sh: no $apk; run tools/export.sh first" >&2; exit 1; }
mkdir -p tmp/android
touch tmp/.gdignore

"$adb" wait-for-device
"$adb" shell 'while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 2; done'
"$adb" install -r "$apk" >/dev/null
"$adb" shell am force-stop "$pkg"
"$adb" logcat -c
activity="$("$adb" shell cmd package resolve-activity --brief "$pkg" | tail -1 | tr -d '\r')"
"$adb" shell am start -W -n "$activity" >/dev/null
"$adb" shell 'sleep 10'
"$adb" exec-out screencap -p > tmp/android/title.png
focus="$("$adb" shell dumpsys window | grep mCurrentFocus | head -1)"
errors="$("$adb" logcat -d | grep -E 'SCRIPT ERROR|USER ERROR|FATAL EXCEPTION' || true)"
echo "screenshot: $(pwd)/tmp/android/title.png"
if [[ "$focus" != *"$pkg"* ]]; then
  echo "android_check.sh: the game is not in front ($focus)" >&2
  exit 1
fi
if [[ -n "$errors" ]]; then
  echo "$errors"
  echo "android_check.sh: errors in logcat" >&2
  exit 1
fi
echo "ANDROID CHECK: running, no script errors"
