#!/usr/bin/env bash
# 只发布已验证的 PCK 和版本信息，不向源码分支添加二进制文件。
set -euo pipefail
cd "$(dirname "$0")/.."
pack=${1:?需要 PCK 路径}
source_rev=${2:?需要源码提交}
[[ $(head -c 4 "$pack") == GDPC ]]
[[ $(git ls-remote origin refs/heads/main | cut -f1) == "$source_rev" ]] || { echo "远端 main 已更新，停止发布"; exit 1; }
blob=$(git hash-object -w "$pack")
digest=$(shasum -a 256 "$pack" | cut -d' ' -f1)
manifest=$(printf '{"commit":"%s","sha256":"%s"}\n' "$source_rev" "$digest" | git hash-object -w --stdin)
tree=$(printf '100644 blob %s\tmotion.pck\n100644 blob %s\tversion.json\n' "$blob" "$manifest" | git mktree)
old=$(git ls-remote origin refs/heads/playtest | cut -f1)
set --
if [[ -n "$old" ]]; then
  git fetch --no-tags origin refs/heads/playtest
  [[ $(git rev-parse FETCH_HEAD) == "$old" ]]
  set -- -p "$old"
fi
rev=$(git commit-tree "$tree" "$@" -m "试玩包 ${source_rev:0:8}")
git push origin "$rev:refs/heads/playtest"
