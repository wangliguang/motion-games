#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
python3 tests/test_restart_mac.py
GODOT="${GODOT:-$HOME/Applications/Godot-arch/$(uname -m)/Godot.app/Contents/MacOS/Godot}"
GODOT="$GODOT" python3 tests/test_preview_update.py
logs=$(mktemp -d)
echo "$logs"
failed=0
for f in games/rope/tests/{daily_test,flow,cup_test,rush}.gd games/fruit/tests/test_*.gd tests/monster_test.gd tests/cloud_post_test.gd tests/lobby_test.gd playtest; do
  log="$logs/$(basename "$f").log"
  echo "$f"
  args=(--script "$f")
  if [[ "$f" == playtest ]]; then
    args=(--script tests/lobby_test.gd -- --playtest)
  fi
  if ! "$GODOT" --headless --quit-after 1200 "${args[@]}" >"$log" 2>&1 || grep -Eq 'ERROR:|WARNING:' "$log" || ! grep -Eq 'TESTS PASSED|CHECKS [0-9]+ FAILED 0' "$log"; then
    head -28 "$log"
    failed=1
  else
    tail -4 "$log"
  fi
done
exit "$failed"
