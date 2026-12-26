#!/usr/bin/env bash
# 在 Codex Cloud 从已推送的 main 构建。仅在回归和导出全通过后更新试玩分支。
set -euo pipefail
cd "$(dirname "$0")/.."
source_rev=$(git rev-parse HEAD)
[[ -z $(git status --porcelain --ignore-submodules=untracked) ]] || { echo "请先提交待构建内容"; exit 1; }
[[ $(git ls-remote origin refs/heads/main | cut -f1) == "$source_rev" ]] || { echo "请从最新的远端 main 发布"; exit 1; }
bash cloud/setup.sh
out=$(mktemp -d)
bash cloud/build.sh "$out"
bash cloud/upload.sh "$out/motion.pck" "$source_rev"
