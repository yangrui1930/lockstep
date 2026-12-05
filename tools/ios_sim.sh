#!/usr/bin/env bash
# Build the iOS export for the iOS Simulator (Apple Silicon) and optionally install it.
#   tools/ios_sim.sh            -> build/ios/ (Xcode project) and
#                                  build/ios/dd/Build/Products/Release-iphonesimulator/TandemSteps.app
#   tools/ios_sim.sh --install  also installs it on the booted simulator, runs it once with
#                               --verify-world=1 (clears world 1 through the real game scene,
#                               result read from the simulator log), then opens it normally
# Godot's template has no arm64 simulator library, so the device library is
# relabelled for the simulator (tools/ios/arm64_to_sim.py) and two Metal error-domain
# constants missing from the simulator SDK are stubbed (tools/ios/mtl_stubs.m).
# Both changes exist only in this simulator build; see docs/release/ios.md.
# Needs Xcode and the Godot iOS export template.
set -euo pipefail
source "$(dirname "$0")/_godot.sh"
cd "$PROJECT_ROOT"

mkdir -p build/ios
touch build/.gdignore
rm -rf build/ios/*
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
echo "== export iOS (Xcode project)"
"$GODOT" --headless --path . --export-release "iOS" build/ios/TandemSteps.xcodeproj

echo "== add an arm64 simulator slice"
fw=build/ios/TandemSteps.xcframework
work=build/ios/sim-work
mkdir -p "$work"
python3 -I tools/ios/arm64_to_sim.py "$fw/ios-arm64/libgodot.a" "$work/libgodot-arm64-sim.a"
sim_lib="$fw/ios-arm64_x86_64-simulator/libgodot.a"
if ! lipo -archs "$sim_lib" | grep -qw arm64; then
  lipo -create "$sim_lib" "$work/libgodot-arm64-sim.a" -output "$work/libgodot-sim.a"
  cp "$work/libgodot-sim.a" "$sim_lib"
fi
xcrun -sdk iphonesimulator clang -target arm64-apple-ios15.0-simulator -fobjc-arc \
  -c tools/ios/mtl_stubs.m -o "$work/mtl_stubs.o"

echo "== xcodebuild (iphonesimulator, arm64)"
log=build/ios/xcodebuild.log
if ! xcodebuild -project build/ios/TandemSteps.xcodeproj -scheme TandemSteps -configuration Release \
    -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath build/ios/dd \
    ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO \
    "OTHER_LDFLAGS=\$(inherited) $PROJECT_ROOT/$work/mtl_stubs.o" build >"$log" 2>&1; then
  grep -E "error:|Undefined symbols" -A3 "$log" | grep -v "ld: warning" | tail -20
  echo "ios_sim.sh: xcodebuild failed (full log: $log)" >&2
  exit 1
fi
app=build/ios/dd/Build/Products/Release-iphonesimulator/TandemSteps.app
echo "built $app"

if [[ "${1:-}" == "--install" ]]; then
  bundle=io.github.tandemsteps.game
  xcrun simctl install booted "$app"
  echo "== verify in the simulator: clear world 1"
  since="$(date '+%Y-%m-%d %H:%M:%S')"
  # --console-pty keeps simctl attached until the app quits (verify mode quits when done).
  xcrun simctl launch --console-pty --terminate-running-process booted "$bundle" -- --verify-world=1 >/dev/null 2>&1 &
  pid=$!
  for _ in $(seq 1 180); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
  kill "$pid" 2>/dev/null || true
  out="$(xcrun simctl spawn booted log show --start "$since" --style compact --info \
    --predicate "subsystem == \"$bundle\"" 2>/dev/null | grep -E 'VERIFY|SCRIPT ERROR' || true)"
  echo "$out" | sed -E 's/^.*\] //'
  echo "$out" | grep -q 'VERIFY RESULT world 1: .* PASS' || { echo "ios_sim.sh: simulator build did not clear world 1" >&2; exit 1; }
  xcrun simctl launch booted "$bundle"
fi
