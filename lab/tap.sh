#!/bin/bash
# Does recording work inside the sandbox?
set -uxo pipefail
source AppStore/store.env
sw_vers; csrutil status || true
system_profiler SPAudioDataType | head -40
brew install --quiet blackhole-2ch switchaudio-osx 2>&1 | tail -3
sudo killall coreaudiod; sleep 4
SwitchAudioSource -a
SwitchAudioSource -t output -s "BlackHole 2ch"; SwitchAudioSource -t input -s "BlackHole 2ch"
xcodebuild -quiet -project AppStore/MeetingLens.xcodeproj -scheme MeetingLens -configuration Debug -derivedDataPath build \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build 2>&1 | tail -20
sandboxed="$PWD/build/Build/Products/Debug/MeetingLens.app"
mkdir -p free && cp -R "$sandboxed" free/
cat > free/rights.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>com.apple.security.device.audio-input</key><true/></dict></plist>
PLIST
codesign --force --deep --sign - --entitlements free/rights.plist free/MeetingLens.app
allow() { # yes or no
  for service in kTCCServiceMicrophone kTCCServiceAudioCapture; do
    for db in "$HOME/Library/Application Support/com.apple.TCC/TCC.db" "/Library/Application Support/com.apple.TCC/TCC.db"; do
      sudo sqlite3 "$db" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, flags) VALUES ('$service', '$BUNDLE_ID', 0, $1, 2, 1, 0);" || true
    done
  done
  sudo pkill -x tccd || true
  sleep 2
}
try() { # name, app
  open -n -W --stdout "$PWD/$1.jsonl" --stderr "$PWD/$1.err" "$2" --args --capture-check 20 &
  sleep 6
  for _ in 1 2; do say "We agreed to start the pilot on Monday, and Anna will send the contract tomorrow."; sleep 1; done
  wait $!
  echo "== $1"; cat "$PWD/$1.jsonl"; tail -20 "$PWD/$1.err"
}
# macOS ties a permission to the first copy that uses it, so every copy gets a fresh one.
allow 2
try sandboxed "$sandboxed"
allow 0
try refused "$sandboxed"
allow 2
try free "$PWD/free/MeetingLens.app"
log show --last 6m --predicate 'process == "kernel" AND eventMessage CONTAINS "MeetingLens" AND eventMessage CONTAINS "deny"' --style compact 2>/dev/null | sed -E 's/^.*deny/deny/' | sort | uniq -c | sort -rn | head -40
