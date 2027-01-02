#!/bin/zsh
set -eu
cd "${0:A:h}"
export SDL_JOYSTICK_HIDAPI_COMBINE_JOY_CONS=0
export SDL_JOYSTICK_HIDAPI_VERTICAL_JOY_CONS=1
if [[ -x 广仔游戏屋.app/Contents/MacOS/广仔游戏屋 ]]; then
  exec ./广仔游戏屋.app/Contents/MacOS/广仔游戏屋 "$@"
fi
exec "${GODOT:-$HOME/Applications/Godot-arch/$(uname -m)/Godot.app/Contents/MacOS/Godot}" --path . "$@"
