#!/usr/bin/env bash
# 只从私有 playtest 取两个已验证的文件，在隔离仓库创建独立历史。
set -euo pipefail
cd "$(dirname "$0")/.."
source_rev=${1:?需要源码提交}
[[ "$source_rev" =~ ^[0-9a-f]{40}$ ]]
public=https://github.com/wangliguang/wangliguang.github.io.git
ref=refs/heads/motion-games-updates
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git fetch -q --no-tags --depth=1 origin refs/heads/playtest
release=$(git rev-parse FETCH_HEAD)
git show "$release:motion.pck" > "$tmp/motion.pck"
git show "$release:version.json" > "$tmp/version.json"
python3 cloud/check-public.py "$tmp" "$source_rev"
[[ $(git ls-remote origin refs/heads/main | cut -f1) == "$source_rev" ]]
[[ $(git ls-remote origin refs/heads/playtest | cut -f1) == "$release" ]]
cd "$tmp"
git init -q
# 自动发布使用仅授权公开目标仓库的令牌。手动同步沿用维护者的 Git 凭据。
if [[ -n "${PUBLIC_UPDATE_TOKEN:-}" ]]; then
  export GH_TOKEN="$PUBLIC_UPDATE_TOKEN"
  git config credential.helper ''
  git config --add credential.helper '!gh auth git-credential'
fi
git config user.name 'motion-games'
git config user.email 'motion-games@users.noreply.github.com'
old=$(git ls-remote "$public" "$ref" | cut -f1)
parents=()
if [[ -n "$old" ]]; then
  git fetch -q --no-tags --depth=1 "$public" "$ref"
  [[ $(git rev-parse FETCH_HEAD) == "$old" ]]
  [[ $(git ls-tree --name-only "$old") == $'motion.pck\nversion.json' ]]
  parents=(-p "$old")
fi
git add -f -- motion.pck version.json
tree=$(git write-tree)
if [[ -n "$old" && $(git rev-parse "$old^{tree}") == "$tree" ]]; then
  echo "已发布 $old"
  exit 0
fi
new=$(git commit-tree "$tree" "${parents[@]}" -m "体感乐园 ${source_rev:0:8}")
git push "$public" "$new:$ref"
[[ $(git ls-remote "$public" "$ref" | cut -f1) == "$new" ]]
echo "公开更新 $new"
