#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'if [[ -f "$tmp/log" ]]; then cat "$tmp/log"; fi; if [[ -n "${pid:-}" ]]; then kill "$pid" 2>/dev/null || true; fi; rm -rf "$tmp"' EXIT
demo="$tmp/Test.app/Contents"
mkdir -p "$demo/MacOS"
id="local.macax.test$$"
echo "<plist version='1.0'><dict><key>CFBundleIdentifier</key><string>$id</string><key>CFBundleExecutable</key><string>Test</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>" > "$demo/Info.plist"
swiftc tests/Events.swift -o "$demo/MacOS/Test"
"$demo/MacOS/Test" > "$tmp/log" &
pid=$!
sleep 2
frame=$(./macax frame "$id")
reject() { if ./macax "$@"; then exit 1; fi; }
./macax scroll "$id" "$frame" 100 100 12 -120
./macax drag "$id" "$frame" 80 90 280 180
./macax key "$id" cmd+shift+z
reject drag "$id" "$frame" 80 90 500 100
reject click "$id" 0,0,400,292 10 10
reject scroll "$id" "$frame" 100 100 0 9999
reject key "$id" cmd+bogus
sleep 1
grep -q shortcut "$tmp/log"
grep -q 'scroll 12 -120' "$tmp/log"
grep -q leftMouseDragged "$tmp/log"
grep -q 'leftMouseUp 280 ' "$tmp/log"
