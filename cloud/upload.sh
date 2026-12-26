#!/usr/bin/env bash
# 只发布已验证的 PCK 和版本信息，不向源码分支添加二进制文件。
set -euo pipefail
cd "$(dirname "$0")/.."
pack=${1:?需要 PCK 路径}
source_rev=${2:?需要源码提交}
[[ $(git rev-parse HEAD) == "$source_rev" ]] || { echo "检出版本与构建版本不一致"; exit 1; }
[[ $(head -c 4 "$pack") == GDPC ]]
blob=$(git hash-object -w "$pack")
digest=$(shasum -a 256 "$pack" | cut -d' ' -f1)
manifest=$(printf '{"commit":"%s","sha256":"%s"}\n' "$source_rev" "$digest" | git hash-object -w --stdin)
tree=$(printf '100644 blob %s\tmotion.pck\n100644 blob %s\tversion.json\n' "$blob" "$manifest" | git mktree)
old=$(git ls-remote origin refs/heads/playtest | cut -f1)
set --
if [[ -n "$old" ]]; then
  git fetch --no-tags --depth=1 origin refs/heads/playtest
  [[ $(git rev-parse FETCH_HEAD) == "$old" ]]
  if [[ $(git rev-parse "$old^{tree}") == "$tree" ]]; then
    echo "该版本已经发布"
    exit 0
  fi
  set -- -p "$old"
fi
[[ $(git ls-remote origin refs/heads/main | cut -f1) == "$source_rev" ]] || { echo "远端 main 已更新，停止发布"; exit 1; }
rev=$(git commit-tree "$tree" "$@" -m "试玩包 ${source_rev:0:8}")
git push origin "$rev:refs/heads/playtest"
[[ $(git ls-remote origin refs/heads/playtest | cut -f1) == "$rev" ]]
echo "源码 $source_rev · 试玩版本 $rev · SHA-256 $digest"
