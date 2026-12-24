#!/bin/bash
# 在云端 Mac 上：用 install.sh 装好应用，逐行点开 test/sample 里的文件并截图。
# PDF / Office 还会翻页、缩放。
#   test/preview.sh 截图目录 [应用路径]   给了路径就装它，不给就装已发布的
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "$1"
shots=$(cd "$1" && pwd)
bin="$HOME/Applications/Quiet.app/Contents/MacOS/quiet_md"
# 旧名字的应用要被换掉
old="$HOME/Applications/Quiet All Files.app"
mkdir -p "$old/Contents"
plutil -create xml1 "$old/Contents/Info.plist"
plutil -insert CFBundleIdentifier -string local.quiet-all-files "$old/Contents/Info.plist"
./install.sh ${2:+--app "$2"}
[ ! -e "$old" ] || { echo "旧应用还在"; exit 1; }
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
# 顶栏按钮从右往左数，窗口宽 1000
bar=97 # 打开第二个文件后多出一排标签，下移
hit() { "$lib-click" "$1" "$bar"; sleep 1.5; }
for i in 1 2 3 4 5; do
  "$lib-click" 90 $((30 + 62 + i * 31))
  sleep 7
  screencapture -x "$shots/$i-a.png"
  hit 703; hit 703
  screencapture -x "$shots/$i-b下两页.png"
  hit 847; hit 847
  screencapture -x "$shots/$i-c放大.png"
  hit 881
  osascript -e 'tell application "System Events" to keystroke "-" using command down' || true
  sleep 1.5
  screencapture -x "$shots/$i-d键盘缩小.png"
  bar=143
done
tail -20 "$shots/app.log"
kill -0 $pid || { echo "应用中途退出"; tail -50 "$shots/app.log"; exit 1; }
kill $pid
