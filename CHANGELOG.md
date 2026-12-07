# Changelog

All notable changes to Tandem Steps are listed here. Versions follow [Semantic Versioning](https://semver.org/); the format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

Each `## [x.y.z]` section becomes the notes of the GitHub Release for tag `vx.y.z` (see `.github/workflows/release.yml`).

## [Unreleased]

### Added
- iOS: Xcode project export and a simulator build that clears world 1 (`tools/ios_sim.sh`). No App Store or TestFlight build yet.
- MIT license; GitHub Actions run `tools/check.sh` on every push and pull request, and build every platform for tagged releases.

### Changed
- Opaque app icon, no Godot boot logo, and the touch button bar keeps clear of the iPhone home indicator.

## [1.0.0] - 2026-12-05

First public release, the same game as the build live at https://xwting.cn/tandem-steps/ since 2026-12-05.

### Added
- 40 levels in five worlds: walls, pressure plates and doors, mirrored pieces, swap tiles, pits.
- Undo without limit, restart, hints, par (the solver's fewest moves) with a gold dot for par clears, skip-ahead unlocking.
- Keyboard and touch controls (swipe to move; undo, restart, hint and pause buttons).
- Chinese and English interface, following the system language, switchable in Settings.
- Builds for Web, Windows, macOS, Linux and Android.
