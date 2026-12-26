#!/bin/bash
# Builds the sandboxed App Store version and starts it. Only for CI: on your own Mac, its first start
# would move your real data into the sandbox.
set -euo pipefail
[[ -n "${CI:-}" ]] || { echo "This is for CI. On your Mac, use Xcode with a second user account." >&2; exit 2; }
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=/dev/null
source packaging/app.env
# shellcheck source=/dev/null
[[ ! -f AppStore/store.env ]] || source AppStore/store.env
sw_vers -productVersion

build=(xcodebuild -project "AppStore/$APP_NAME.xcodeproj" -scheme "$APP_NAME" -derivedDataPath build
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=)
"${build[@]}" -quiet -configuration Release build
app="$PWD/build/Build/Products/Release/$APP_NAME.app"
codesign --verify --deep --strict "$app"
rights="$(codesign --display --entitlements - --xml "$app" 2>/dev/null)"
[[ "$rights" == *"<key>com.apple.security.app-sandbox</key><true/>"* ]] || { echo "not sandboxed" >&2; exit 1; }
echo "ok  built and sandboxed"

running() { # the app's arguments
  open -n "$app" --args "$@"
  sleep 10
  pgrep -f "$app/Contents/MacOS/" >/dev/null || { echo "$APP_NAME is not running" >&2; exit 1; }
  pkill -f "$app/Contents/MacOS/"
  sleep 2
}
running --demo
echo "ok  runs with --demo"

running
echo "ok  starts for the first time"

if [[ -d AppStore/Tests ]]; then
  if ! "${build[@]}" -destination platform=macOS test > build/tests.log 2>&1; then
    tail -30 build/tests.log
    problems="$(grep -E "✘|error:|Crash|SIG" build/tests.log | cut -c1-300 | sort -u | head -40 || true)"
    problems="${problems//'%'/%25}"
    # GitHub shows this on the run's page, so nobody has to open the log.
    echo "::error title=Tests inside the sandbox::${problems//$'\n'/%0A}"
    exit 1
  fi
  grep "Test run with" build/tests.log
  echo "ok  passes its tests inside the sandbox"
fi

if [[ -f AppStore/container-migration.plist ]]; then
  old="$HOME/Library/Application Support/$APP_NAME"
  mkdir -p "$old"
  echo "from the downloaded version" > "$old/note.txt"
  rm -rf "$HOME/Library/Containers/$BUNDLE_ID"
  running
  [[ ! -e "$old/note.txt" ]] || { echo "the first start did not move $old into the sandbox" >&2; exit 1; }
  grep -q "from the downloaded version" "$HOME/Library/Containers/$BUNDLE_ID/Data/Library/Application Support/$APP_NAME/note.txt"
  echo "ok  the downloaded version's note moved into the sandbox"
fi
