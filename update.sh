#!/bin/bash
# Quiet（显示所有文件）：拉取 Quiet 最新正式版 → 打补丁 → 编译 → 安装到 ~/Applications/Quiet.app。
#   ./update.sh            有新版本才编译；已是最新则直接退出
#   ./update.sh --check    只看有没有新版本、补丁能否打上，不编译不安装
#   ./update.sh --force    版本没变也重新编译安装（改过补丁后用）
#   ./update.sh v0.2.17    指定版本
#   ./update.sh --id       只输出「版本 补丁指纹」（云端编译用）
#   ./update.sh --package 目录   编译并打成 zip 放进目录，不安装（云端编译用）
# 任何一步失败都不会动已装好的旧版，也不会碰官方的 /Applications/Quiet.app。
set -euo pipefail
cd "$(dirname "$0")"
HERE=$PWD
REPO=https://github.com/s1dashu/quiet-md
WORK=${QUIET_WORK:-$HOME/Library/Caches/quiet-all-files}
APPS=${QUIET_APPS:-$HOME/Applications}
APP="$APPS/Quiet.app"
ID=local.quiet-all-files
say() { printf '\n▸ %s\n' "$*"; }
die() { printf '\n✗ %s\n' "$*" >&2; exit 1; }

check= force= tag= id= out=
while [ $# -gt 0 ]; do
  a=$1; shift
  case "$a" in
    --id) id=1 ;;
    --package) [ $# -gt 0 ] || die "--package 后面要写目录"; mkdir -p "$1"; out=$(cd "$1" && pwd); shift ;;
    --check) check=1 ;;
    --force) force=1 ;;
    v[0-9]*) tag=$a ;;
    *) die "不认识的参数：$a" ;;
  esac
done

command -v git >/dev/null || die "缺少 git，先运行：xcode-select --install"

if [ -z "$tag" ]; then
  # GitHub 标为 Latest 的正式发布（不含预发布和草稿）；取不到再按标签取最大的正式版本号
  url=$(curl -fsSL -o /dev/null -w '%{url_effective}' "$REPO/releases/latest" 2>/dev/null || true)
  tag=${url##*/}
  if ! printf '%s' "$tag" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
    tag=$(git ls-remote --tags --refs "$REPO" | sed 's#.*/##' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -t. -k1.2,1n -k2,2n -k3,3n | tail -1)
  fi
fi
[ -n "$tag" ] || die "取不到最新版本号，检查网络后重试"

sum=$(cat "$HERE"/patches/*.patch | shasum -a 256 | cut -c1-16)
want="$tag $sum"
if [ -n "$id" ]; then echo "$want"; exit 0; fi
have=$(cat "$APP/Contents/Resources/build-id" 2>/dev/null || true)
say "最新正式版：${tag}；已安装：${have:-无}"
if [ "$want" = "$have" ] && [ -z "$force$check$out" ]; then echo "已是最新，无需更新。"; exit 0; fi

say "获取源码"
mkdir -p "$WORK"
[ -d "$WORK/src/.git" ] || git clone --quiet "$REPO" "$WORK/src"
cd "$WORK/src"
git am --abort >/dev/null 2>&1 || true
git fetch --quiet --tags --force origin
git checkout --quiet --force --detach "refs/tags/$tag"

say "打补丁"
if ! git -c user.name=quiet-all-files -c user.email=quiet@localhost -c commit.gpgsign=false am --quiet -3 "$HERE"/patches/*.patch >"$WORK/patch.log" 2>&1; then
  files=$(git diff --name-only --diff-filter=U || true)
  git am --abort >/dev/null 2>&1 || true
  printf '%s\n' "$files" >&2
  die "$tag 改动了补丁涉及的代码，需要更新补丁（冲突文件见上，日志：$WORK/patch.log）。已装的旧版不受影响。"
fi
echo "补丁可用。"
if [ -n "$check" ]; then exit 0; fi

[ "$(uname -s)" = Darwin ] || die "编译需要在 Mac 上进行"
xcode-select -p >/dev/null 2>&1 || die "缺少命令行工具，先运行：xcode-select --install"
export PATH="$HOME/.cargo/bin:$PATH"
command -v cargo >/dev/null || die "缺少 Rust，先安装：https://rustup.rs"
# 没装完整 Xcode 的 Metal 编译器时，着色器改为启动时编译
features=
xcrun metal --version >/dev/null 2>&1 || features="--features gpui_platform/runtime_shaders"

say "编译（首次较久，之后会快一些）"
export MACOSX_DEPLOYMENT_TARGET=13.0 QUIET_ALL_FILES_BUILD=1
# 上游的 fat LTO 在 7GB 内存的云端 Mac 上要一个多小时；thin 快得多，程序略大一点
export CARGO_PROFILE_DIST_LTO="${QUIET_LTO:-thin}" CARGO_PROFILE_DIST_CODEGEN_UNITS=16
# shellcheck disable=SC2086
cargo build --profile dist --locked -p quiet_md $features
bin="target/dist/quiet_md"
[ -x "$bin" ] || die "没有生成程序：$WORK/src/$bin"

say "打包"
new="$WORK/new/Quiet.app"
rm -rf "$WORK/new"
mkdir -p "$new/Contents/MacOS" "$new/Contents/Resources"
cp "$bin" "$new/Contents/MacOS/quiet_md"
ln -s quiet_md "$new/Contents/MacOS/quiet"
cp LICENSE THIRD_PARTY.md "$new/Contents/Resources/"
cp src/editor/any_file/LICENSES.txt "$new/Contents/Resources/OFFICE_PREVIEW_LICENSES.txt"
printf '%s' "$want" > "$new/Contents/Resources/build-id"
icons="$WORK/new/AppIcon.iconset"
mkdir -p "$icons"
for s in 16 32 128 256 512; do
  sips -z $s $s assets/branding/app-icon.png --out "$icons/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z $d $d assets/branding/app-icon.png --out "$icons/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$new/Contents/Resources/AppIcon.icns"
version=${tag#v}
cat > "$new/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Quiet</string>
<key>CFBundleDisplayName</key><string>Quiet</string>
<key>CFBundleIdentifier</key><string>$ID</string>
<key>CFBundleExecutable</key><string>quiet_md</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSDocumentsFolderUsageDescription</key><string>Quiet 将笔记保存在文稿中的 Quiet Notes 文件夹。</string>
<key>CFBundleDocumentTypes</key><array><dict>
<key>CFBundleTypeName</key><string>Markdown</string>
<key>CFBundleTypeRole</key><string>Editor</string>
<key>LSHandlerRank</key><string>Alternate</string>
<key>LSItemContentTypes</key><array><string>net.daringfireball.markdown</string></array>
<key>CFBundleTypeExtensions</key><array><string>md</string><string>markdown</string><string>mdown</string></array>
</dict></array>
</dict></plist>
PLIST
plutil -lint "$new/Contents/Info.plist" >/dev/null
if [ -n "$out" ]; then
  codesign --force --sign - --identifier "$ID" "$new"
  codesign --verify --deep --strict "$new"
  ditto -c -k --keepParent "$new" "$out/Quiet-arm64.zip"
  printf '%s' "$want" > "$out/build-id.txt"
  say "已打包：$out"
  exit 0
fi

QUIET_APPS="$APPS" exec "$HERE/install.sh" --app "$new"
