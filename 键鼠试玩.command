#!/bin/zsh
set -eu
cd "${0:A:h}"
exec ./开始游戏.command "$@" -- --playtest
