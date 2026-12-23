#!/bin/bash
# 在云端 Mac 上：用 install.sh 装好应用，逐行点开 test/sample 里的文件并截图。
#   test/preview.sh 截图目录
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
shots=$(cd "$1" && pwd)
bin="$HOME/Applications/Quiet All Files.app/Contents/MacOS/quiet_md"
./install.sh
sleep 5
pkill -f "$bin" || true
sleep 2
lib=$(mktemp -d)
cp test/sample/* "$lib/"
QUIET_MD_HOME="$lib" QUIET_CLOUD_HOME="$lib-cloud" "$bin" -AppleLanguages '(zh-Hans)' >"$shots/app.log" 2>&1 &
pid=$!
sleep 12
cat > "$lib-click.swift" <<'S'
import CoreGraphics
import Foundation
let a = CommandLine.arguments
let p = CGPoint(x: Double(a[1])!, y: Double(a[2])!)
for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
  CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap)
  usleep(150_000)
}
S
swiftc -o "$lib-click" "$lib-click.swift"
osascript -e "tell application \"System Events\" to tell (first process whose unix id is $pid)" -e 'set frontmost to true' -e 'set position of window 1 to {0, 30}' -e 'set size of window 1 to {1000, 700}' -e 'end tell' || echo "没能移动窗口"
sleep 2
screencapture -x "$shots/0.png"
for i in 1 2 3 4 5; do
  "$lib-click" 90 $((30 + 62 + i * 31))
  sleep 7
  screencapture -x "$shots/$i.png"
done
kill -0 $pid || { echo "应用中途退出"; tail -50 "$shots/app.log"; exit 1; }
kill $pid
