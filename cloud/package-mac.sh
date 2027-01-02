#!/bin/bash
# 将现有正式版的运行程序封装进独立入口。不会启动编辑器或构建游戏。
set -euo pipefail
cd "$(dirname "$0")/.."
src=广仔游戏屋.app/Contents
dest="${1:?指定新的 .app 路径}"
[[ "$dest" = /*.app && ! -e "$dest" ]]
mkdir -p "$dest/Contents/"{MacOS,Resources}
tmp=$(mktemp -d)
lipo "$src/MacOS/广仔游戏屋" -thin "$(uname -m)" -output "$tmp/runtime"
codesign --force --sign - "$tmp/runtime"
mv "$tmp/runtime" "$dest/Contents/Resources/runtime"
rmdir "$tmp"
cp "$src/Resources/"{icon.icns,PrivacyInfo.xcprivacy} "$dest/Contents/Resources/"
cp "$src/Info.plist" "$dest/Contents/"
cp cloud/play.py "$dest/Contents/MacOS/launch"
chmod +x "$dest/Contents/MacOS/launch"
plutil -replace CFBundleExecutable -string launch "$dest/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string cn.wangliguang.motiongames.preview "$dest/Contents/Info.plist"
for key in CFBundleName CFBundleDisplayName; do
  plutil -replace "$key" -string '广仔游戏屋·云端试玩' "$dest/Contents/Info.plist"
done
codesign --sign - "$dest"
codesign --verify --deep --strict "$dest"
