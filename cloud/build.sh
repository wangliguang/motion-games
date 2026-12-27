#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export GODOT="${GODOT:-$HOME/.local/bin/godot-4.8}"
python3 addons/motion_game_core/tools/demo.py --test
bash tests/run.sh
out="${1:?请指定项目外的构建输出目录}"
mkdir -p "$out"
out=$(cd "$out" && pwd)
"$GODOT" --headless --export-pack "macOS Universal" "$out/motion.pck" 2>&1 | tee "$out/export.log"
if grep -q 'ERROR:' "$out/export.log"; then exit 1; fi
python3 cloud/check-public.py "$out/motion.pck"
"$GODOT" --headless --main-pack "$out/motion.pck" --quit-after 5 2>&1 | tee "$out/start.log"
if grep -q 'ERROR:' "$out/start.log"; then exit 1; fi
