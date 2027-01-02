#!/bin/zsh
set -eu
cd "${0:A:h}"
G="${GODOT:-$HOME/Applications/Godot-arch/$(uname -m)/Godot.app/Contents/MacOS/Godot}"
python3 cloud/prepare_imports.py
"$G" --headless --import
"$G" --headless --export-release "macOS Universal" "$PWD/广仔游戏屋.app"
codesign --verify --deep --strict 广仔游戏屋.app
lipo -archs 广仔游戏屋.app/Contents/MacOS/广仔游戏屋
