#!/usr/bin/env bash
# CI only (Linux x86_64): install the pinned Godot editor, and with --templates the export
# templates this project uses. Downloads come from the official godotengine/godot GitHub
# release and are checked against the SHA-512 sums pinned below.
#   tools/ci/install_godot.sh [--templates]
# Prints nothing useful on success; writes GODOT=... to $GITHUB_ENV when running in Actions.
# Bump GODOT_VERSION and both sums together (sums from the release's SHA512-SUMS.txt).
set -euo pipefail

GODOT_VERSION="4.7.2"
EDITOR_SHA512="9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65"
TEMPLATES_SHA512="ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079"
# Only the templates the export presets need (the full archive is 1.3 GB).
TEMPLATE_FILES="version.txt icudt_godot.dat linux_release.x86_64 windows_release_x86_64.exe macos.zip android_release.apk web_nothreads_release.zip"

base="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"
install_dir="${GODOT_INSTALL_DIR:-$HOME/godot}"
templates_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${GODOT_VERSION}.stable"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fetch() {  # url file sha512
  curl -fsSL --retry 3 -o "$work/$2" "$1"
  echo "$3  $work/$2" | sha512sum -c --quiet -
}

if [[ ! -x "$install_dir/godot" ]]; then
  name="Godot_v${GODOT_VERSION}-stable_linux.x86_64"
  fetch "$base/$name.zip" editor.zip "$EDITOR_SHA512"
  mkdir -p "$install_dir"
  unzip -q "$work/editor.zip" -d "$work/editor"
  mv "$work/editor/$name" "$install_dir/godot"
  chmod +x "$install_dir/godot"
fi
"$install_dir/godot" --version

if [[ "${1:-}" == "--templates" && ! -f "$templates_dir/version.txt" ]]; then
  fetch "$base/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" templates.tpz "$TEMPLATES_SHA512"
  mkdir -p "$templates_dir"
  members=""
  for f in $TEMPLATE_FILES; do members="$members templates/$f"; done
  # shellcheck disable=SC2086
  unzip -q -j "$work/templates.tpz" $members -d "$templates_dir"
  ls -l "$templates_dir"
fi

if [[ -n "${GITHUB_ENV:-}" ]]; then
  echo "GODOT=$install_dir/godot" >> "$GITHUB_ENV"
fi
