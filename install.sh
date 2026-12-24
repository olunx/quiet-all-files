#!/bin/bash
# 下载 GitHub 上编译好的最新 Quiet.app，装到 ~/Applications。不需要 Rust 和 Xcode。
#   ./install.sh           有新版本才安装
#   ./install.sh --force   重新安装
# 失败时保留已装的旧版，不碰官方的 /Applications/Quiet.app。
set -euo pipefail
BUILDS=${QUIET_BUILDS:-olunx/quiet-all-files}
APPS=${QUIET_APPS:-$HOME/Applications}
APP="$APPS/Quiet.app"
ID=local.quiet-all-files
say() { printf '\n▸ %s\n' "$*"; }
die() { printf '\n✗ %s\n' "$*" >&2; exit 1; }

new= force=
while [ $# -gt 0 ]; do
  case "$1" in
    --app) [ $# -gt 1 ] || die "--app 后面要写路径"; new=$2; shift ;; # update.sh 在本机编译好的
    --force) force=1 ;;
    *) die "不认识的参数：$1" ;;
  esac
  shift
done
[ "$(uname -s)" = Darwin ] || die "只能在 Mac 上安装"
owner() { plutil -extract CFBundleIdentifier raw -o - "$1/Contents/Info.plist" 2>/dev/null || true; }
if [ -e "$APP" ] && [ "$(owner "$APP")" != "$ID" ]; then
  die "$APP 不是这个版本（可能是官方版）。把它移到 /Applications 后再运行一次"
fi
# 这个版本以前叫「Quiet All Files」，装好新的后移除
OLD="$APPS/Quiet All Files.app"
[ "$(owner "$OLD")" = "$ID" ] || OLD=

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [ -z "$new" ]; then
  [ "$(uname -m)" = arm64 ] || die "云端只编译 Apple 芯片版"
  base="https://github.com/$BUILDS/releases/latest/download"
  curl -fsSL "$base/build-id.txt" -o "$tmp/id" || die "取不到云端版本：$BUILDS 还没有编译成功的版本，或网络不通"
  want=$(cat "$tmp/id")
  have=$(cat "$APP/Contents/Resources/build-id" 2>/dev/null || true)
  say "云端：${want}；已安装：${have:-无}"
  if [ "$want" = "$have" ] && [ -z "$force" ]; then echo "已是最新，无需更新。"; exit 0; fi
  say "下载"
  curl -fL --progress-bar "$base/Quiet-arm64.zip" -o "$tmp/app.zip" || die "下载失败"
  ditto -x -k "$tmp/app.zip" "$tmp/app"
  new="$tmp/app/Quiet.app"
  codesign --verify --deep --strict "$new" || die "下载的文件不完整，请重试"
fi

say "安装"
# 云同步的登录状态与官方版分开；写入本机路径后要重新签名
plist="$new/Contents/Info.plist"
plutil -remove LSEnvironment "$plist" >/dev/null 2>&1 || true
plutil -insert LSEnvironment -xml "<dict><key>QUIET_CLOUD_HOME</key><string>$HOME/Library/Application Support/quiet-all-files/cloud</string></dict>" "$plist"
codesign --force --sign - --identifier "$ID" "$new"
codesign --verify --deep --strict "$new"

running() { pgrep -f "^$APP/Contents/MacOS/quiet_md" >/dev/null || { [ -n "$OLD" ] && pgrep -f "^$OLD/Contents/MacOS/quiet_md" >/dev/null; }; }
osascript -e "if application id \"$ID\" is running then tell application id \"$ID\" to quit" >/dev/null 2>&1 || true
for _ in 1 2 3 4 5 6 7 8 9 10; do running || break; sleep 1; done
if running; then die "Quiet 还开着，退出后再运行一次"; fi
mkdir -p "$APPS"
if [ -d "$APP" ]; then mv "$APP" "$tmp/old"; fi
if ! mv "$new" "$APP"; then
  rm -rf "$APP"
  if [ -d "$tmp/old" ]; then mv "$tmp/old" "$APP"; fi
  die "安装失败，已恢复旧版"
fi
if [ -n "$OLD" ]; then rm -rf "$OLD"; fi
say "完成：$APP"
open "$APP"
