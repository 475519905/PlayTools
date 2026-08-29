#!/usr/bin/env zsh
set -euo pipefail

ROOT="${0:A:h}/.."
XCFRAMEWORK="$ROOT/Carthage/Build/PlayTools.xcframework"
FRAMEWORK_BINARY="$XCFRAMEWORK/ios-arm64/PlayTools.framework/PlayTools"
PLUGIN_BINARY="$XCFRAMEWORK/ios-arm64/PlayTools.framework/PlugIns/AKInterface.bundle/Contents/MacOS/AKInterface"

test -x "$FRAMEWORK_BINARY"
test -x "$PLUGIN_BINARY"
grep -a -q 'WishHUDCoordinator' "$FRAMEWORK_BINARY"
grep -a -q 'com.miHoYo.Yuanshen' "$FRAMEWORK_BINARY"
grep -a -q 'public-operation-hk4e.mihoyo.com' "$FRAMEWORK_BINARY"
grep -a -q 'userHomeDirectoryPath' "$PLUGIN_BINARY"
plutil -lint "$XCFRAMEWORK/ios-arm64/PlayTools.framework/Info.plist" >/dev/null
plutil -lint \
  "$XCFRAMEWORK/ios-arm64/PlayTools.framework/PlugIns/AKInterface.bundle/Contents/Info.plist" \
  >/dev/null
