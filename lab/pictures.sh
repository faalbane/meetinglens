#!/bin/bash
# Pictures of every window at twice the size, taken by the app itself (Shots.swift). GitHub's Macs have a plain display,
# so display.m adds a virtual one with Retina pixels.
set -euxo pipefail
source packaging/app.env
clang -fobjc-arc -framework Foundation -framework CoreGraphics lab/display.m -o /tmp/display
/tmp/display > /tmp/display.log 2>&1 &
store=(); [[ ! -d AppStore ]] || store=(-Xswiftc -DAPPSTORE) # leave this out for the website's pictures
swift build ${store[@]+"${store[@]}"} 2>&1 | tail -3
cat /tmp/display.log
mkdir -p pictures
flags=(--demo); [[ "$APP_NAME" != MeetingLens ]] || flags+=(--pro) # without "Free for 3 more meetings"
".build/debug/$APP_NAME" "${flags[@]}" --shots "$PWD/pictures"
ls -la pictures
