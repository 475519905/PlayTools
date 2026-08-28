#!/usr/bin/env zsh
set -euo pipefail

ROOT="${0:A:h}/.."
cd "$ROOT"

command -v carthage >/dev/null
command -v swiftlint >/dev/null

swift test
swiftlint lint --quiet
carthage build \
  --no-skip-current \
  --use-xcframeworks \
  --platform iOS,macOS \
  --configuration Release

test -d Carthage/Build/PlayTools.xcframework
xattr -cr Carthage/Build/PlayTools.xcframework
