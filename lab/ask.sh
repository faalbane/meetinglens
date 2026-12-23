#!/bin/bash
# Records inside the sandbox after press.swift has pressed Allow in macOS's own questions.
set -uo pipefail
source AppStore/store.env
sw_vers
mkdir -p result
brew install --quiet blackhole-2ch switchaudio-osx 2>&1 | tail -2
sudo killall coreaudiod; sleep 4
SwitchAudioSource -t output -s "BlackHole 2ch"; SwitchAudioSource -t input -s "BlackHole 2ch"
swiftc lab/press.swift -o /tmp/press
xcodebuild -quiet -project AppStore/MeetingLens.xcodeproj -scheme MeetingLens -configuration Debug -derivedDataPath build \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build 2>&1 | grep -v warning | tail -5
app="$PWD/build/Build/Products/Debug/MeetingLens.app"
/tmp/press > result/questions.log 2>&1 & presser=$!
( for i in $(seq 1 14); do screencapture -x "result/screen-$i.png"; sleep 2; done ) & camera=$!
open -n -W --stdout "$PWD/result/sandboxed.jsonl" --stderr "$PWD/result/sandboxed.err" "$app" --args --capture-check 32 & check=$!
sleep 8
for _ in 1 2 3 4 5; do say "We agreed to start the pilot on Monday, and Anna will send the contract tomorrow."; sleep 1; done
wait $check
kill $presser $camera 2>/dev/null
cat result/questions.log result/sandboxed.jsonl; tail -5 result/sandboxed.err
