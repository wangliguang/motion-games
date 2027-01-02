#!/bin/zsh
set -eu
cd "${0:A:h}"
G="${GODOT:-$HOME/Applications/Godot-arch/$(uname -m)/Godot.app/Contents/MacOS/Godot}"
python3 cloud/prepare_imports.py
"$G" --headless --import
"$G" --headless --export-release "macOS Universal" "$PWD/体感乐园.app"
codesign --verify --deep --strict 体感乐园.app
lipo -archs 体感乐园.app/Contents/MacOS/体感乐园
