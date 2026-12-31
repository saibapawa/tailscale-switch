#!/bin/sh
# Builds the app. `./build.sh install` also copies it to /Applications and opens it.
# `./build.sh test` runs the unit tests.
# To sign with your own Apple developer team: TEAM_ID=ABCDE12345 ./build.sh install
cd "$(dirname "$0")" || exit 1
command -v xcodegen >/dev/null || { echo "Install XcodeGen first: brew install xcodegen"; exit 1; }
xcodegen -q || exit 1
OUT="$HOME/Library/Caches/tailscale-switch-build"
APP="Tailscale Switch.app"

# Stops if the app or its widget could be opened by a debugger.
check_protections() {
  for part in "$1" "$1"/Contents/PlugIns/*.appex; do
    codesign --verify --strict "$part" || return 1
    codesign -dv "$part" 2>&1 | grep -q 'flags=.*runtime' || { echo "No hardened runtime: $part"; return 1; }
    if codesign -d --entitlements - --xml "$part" 2>/dev/null | grep -q get-task-allow; then
      echo "Debugging is allowed: $part"; return 1
    fi
  done
}
mkdir -p "$OUT"
set -- "${1:-build}" -project TailscaleSwitch.xcodeproj -scheme TailscaleSwitch -derivedDataPath "$OUT"
MODE=$1; shift
[ -n "$TEAM_ID" ] && set -- "$@" DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_IDENTITY="Apple Development"
case $MODE in
  test) xcodebuild test "$@" -destination 'platform=macOS' > "$OUT/log.txt" 2>&1 ;;
  build|install) xcodebuild build "$@" -configuration Release > "$OUT/log.txt" 2>&1 ;;
  *) echo "usage: ./build.sh [install|test]"; exit 2 ;;
esac
code=$?
grep -E "error:|Executed|\*\* (BUILD|TEST)" "$OUT/log.txt" | grep -v 'export ' | sort -u | head -30
[ $code -eq 0 ] || { echo "Full log: $OUT/log.txt"; exit $code; }
BUILT="$OUT/Build/Products/Release/$APP"
[ "$MODE" = test ] || check_protections "$BUILT" || exit 1
if [ "$MODE" = install ]; then
  osascript -e 'if application id "local.tailscaleswitch" is running then tell application id "local.tailscaleswitch" to quit' 2>/dev/null
  sleep 1
  rm -rf "/Applications/$APP"
  ditto "$BUILT" "/Applications/$APP" && open "/Applications/$APP"
elif [ "$MODE" = build ]; then
  echo "Built $BUILT"
fi
