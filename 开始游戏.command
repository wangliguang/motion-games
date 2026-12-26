#!/bin/zsh
set -eu
cd "${0:A:h}"
export SDL_JOYSTICK_HIDAPI_COMBINE_JOY_CONS=0
export SDL_JOYSTICK_HIDAPI_VERTICAL_JOY_CONS=1
if [[ -x 体感乐园.app/Contents/MacOS/体感乐园 ]]; then
  exec ./体感乐园.app/Contents/MacOS/体感乐园 "$@"
fi
exec "${GODOT:-$HOME/Applications/Godot-arch/$(uname -m)/Godot.app/Contents/MacOS/Godot}" --path . "$@"
