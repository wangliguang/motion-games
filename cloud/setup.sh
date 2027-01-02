#!/usr/bin/env bash
# 在 Linux x86_64 的开发环境和 CI 中使用相同的 Godot。
set -euo pipefail
cd "$(dirname "$0")/.."
core=addons/motion_game_core
pin=$(git rev-parse "HEAD:$core")
if [[ -e "$core/.git" ]]; then
  [[ $(git -C "$core" rev-parse HEAD) == "$pin" ]] || { echo "子模块版本不匹配" >&2; exit 1; }
else
  # 私有子模块没有跨仓库授权时，使用同一提交的只读源码快照。
  snapshot=.github/motion-core.tar.gz
  actual=$(gzip -dc "$snapshot" | git get-tar-commit-id || true)
  [[ "$actual" == "$pin" ]] || { echo "请同步框架快照至 $pin" >&2; exit 1; }
  if [[ ! -e "$core/.snapshot" ]]; then
    mkdir -p "$core"
    [[ -z $(ls -A "$core") ]] || { echo "保留已有框架目录，请检查 $core" >&2; exit 1; }
    tar -xzf "$snapshot" -C "$core"
    echo "$pin" > "$core/.snapshot"
  fi
  [[ $(cat "$core/.snapshot") == "$pin" ]] || { echo "请先移走旧快照，再重新初始化" >&2; exit 1; }
fi
if [[ -z "${GODOT:-}" || "${GODOT:-}" == "$HOME/.local/bin/godot-4.8" ]]; then
  [[ $(uname -sm) == "Linux x86_64" ]] || { echo "请设置 GODOT 可执行路径" >&2; exit 1; }
  export GODOT="$HOME/.local/bin/godot-4.8"
  if [[ ! -x "$GODOT" ]]; then
    tmp=$(mktemp -d)
    trap 'rm -f "$tmp/engine.zip" "$tmp/Godot_v4.8-stable_linux.x86_64"; rmdir "$tmp"' EXIT
    curl -fsSL --retry 3 https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip -o "$tmp/engine.zip"
    echo "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893  $tmp/engine.zip" | sha256sum -c -
    unzip -q "$tmp/engine.zip" -d "$tmp"
    install -Dm755 "$tmp/Godot_v4.8-stable_linux.x86_64" "$GODOT"
  fi
fi
[[ $("$GODOT" --version) == 4.8.stable.official.6b1d9928d* ]] || { echo "需要 Godot 4.8 stable" >&2; exit 1; }
python3 cloud/prepare_imports.py
"$GODOT" --headless --import
