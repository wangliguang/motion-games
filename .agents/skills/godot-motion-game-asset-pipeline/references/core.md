# 统一游戏大厅与公共框架

[广仔游戏屋](motion-games.md)共用一份框架子模块。独立项目只在已使用或用户要求接入 motion-game-core 时执行对应流程，保留原有入口、目录、平台和打包方式。直接维护框架时跳到下节第 5 项。

## 核对上游与实际依赖

[wangliguang/motion-game-core](https://github.com/wangliguang/motion-game-core) 当前公开。发布前重新核对可见性。广仔游戏屋用 Git 子模块锁定运行时，[开发规范另行核验](sync.md#使用前核对版本)。不要把凭据写入仓库、日志或 URL。

1. 每批代码、测试或工具改动前，检查游戏及子模块的分支、工作区、暂存区、未跟踪文件、未推送提交、.gitmodules 和实际 origin。记录游戏 HEAD 中的指针、子模块 HEAD、上游 main。不得丢弃用户修改。存在本地分叉、未提交内容或指针不符时，先在隔离副本核实。
2. 首次引入且路径空闲时使用 `git submodule add https://github.com/wangliguang/motion-game-core.git addons/motion_game_core`，核实并锁定目标提交。已有登记时核对来源后按需运行 `git submodule update --init -- addons/motion_game_core`。有 .snapshot 标记的目录只用于复现，保留原目录，在干净副本初始化子模块。
3. 下例适用于已提交指针的工程。核对 origin 和子模块根目录，确认工作区干净。下面的命令只获取上游并比较两个版本，不切换工作副本。路径有差异时相应调整。

```sh
set -eu
core=addons/motion_game_core
test -e "$core/.git"
pin=$(git rev-parse "HEAD:$core")
test "$(git -C "$core" rev-parse HEAD)" = "$pin"
test -z "$(git -C "$core" status --porcelain)"
git -C "$core" fetch origin refs/heads/main
target=$(git -C "$core" rev-parse --verify 'FETCH_HEAD^{commit}')
git -C "$core" merge-base --is-ancestor "$pin" "$target"
git -C "$core" diff --name-status "$pin" "$target" --
```

4. 上游与锁定版本有分叉时先解释差异，避免回退或覆盖。也可用已授权的仓库接口核对完整差异和树。网络或权限受限时，报告未核实部分，可用已核验的锁定版做独立工作及回归。升级依赖须先取得并验证目标源码。
5. 直接修改框架代码时，在框架独立副本核对 origin/main，保留当前开发分支和工作成果，能快进则快进，有分叉时合并并复测。不要在框架中嵌套子模块。只维护本规范时走[项目内更新流程](sync.md)。

## 何时升级

| 从游戏锁定版本到上游的完整差异 | 动作 |
|---|---|
| 相同，或只涉及开发规范、同步清单、说明文档 | 保持原指针、快照和游戏版本记录，不创建升级提交 |
| runtime/、公共接口或游戏用到的工具、构建依赖有变化 | 核实影响，按下节迁移到已验证的目标 SHA |
| 只改框架内部示例或游戏不使用的工具 | 说明判断依据，保留原指针 |
| 混合变更、重命名、删除、VERSION 变化或差异不完整 | 逐项核对调用关系、打包清单和版本说明。包含相关变化时按升级处理，证据不足时保留原指针并说明 |

按批次固定目标，提交前复查上游，按同一张表决定是否追加迁移和复测。只改游戏文档、素材、只读评审或指定历史版本复现，不触发升级。明确指定的版本和项目约束优先，不能把检查到的上游 SHA 填成实际依赖。

## 自动合并与兼容迁移

- 确需升级时，在已核验的干净子模块运行 `git -C "$core" checkout --detach "$target"` 并核对 HEAD。先比较旧指针与目标提交，读新版 README、VERSION、运行时代码和示例。对照游戏调用点更新信号、参数、动作映射、资源路径、场景引用、配置和测试。框架接口和行为以最新版为准，保留游戏业务意图和用户独有改动。不能通过降级、整文件覆盖、禁用测试或修改子模块内部旧接口来逃避迁移。
- 普通冲突自行处理，无需确认。先验证升级后的原有玩法，再完成本次需求。遇到无法保留双方重要数据、缺少必要权限或实在无法判断玩法取舍时，先完成可独立处理的部分，再集中说明阻塞点、已尝试方案和需要用户选择的最小问题。
- 首次接入提交 .gitmodules。指针变更时按宿主约定记录实际版本和验证方式，配套提交兼容迁移和项目要求的快照。广仔游戏屋还应更新游戏 AGENTS.md。检查 `git diff --cached --submodule`，确保只包含预期改动。回归大厅和所有受影响游戏。

### 广仔游戏屋快照核对

motion-games 的 CI 默认从 .github/motion-core.tar.gz 还原锁定的框架依赖。仅在指针变化时从已验证子模块生成临时文件。先检查现有快照没有用户改动，按项目当前 cloud/setup.sh 和 AGENTS.md 核对归档范围。

```bash
set -euo pipefail
core=addons/motion_game_core
test -e "$core/.git"
test -z "$(git -C "$core" status --porcelain)"
actual=$(git -C "$core" rev-parse HEAD)
test "$actual" = "${target:?请先核准目标提交}"
tmp=$(mktemp -d)
git -C "$core" archive --format=tar HEAD runtime tools VERSION README.md | gzip -n > "$tmp/motion-core.tar.gz"
gzip -dc "$tmp/motion-core.tar.gz" > "$tmp/core.tar"
test "$(git get-tar-commit-id < "$tmp/core.tar")" = "$target"
tar -tf "$tmp/core.tar"
```

核对清单后将压缩包放到 .github/motion-core.tar.gz，与指针一起暂存。用以下命令再次核对暂存内容，防止工作区与提交不一致。

```bash
git show :.github/motion-core.tar.gz | gzip -dc > "$tmp/staged.tar"
test "$(git rev-parse ":$core")" = "$target"
test "$(git get-tar-commit-id < "$tmp/staged.tar")" = "$target"
cmp "$tmp/core.tar" "$tmp/staged.tar"
```

cloud/setup.sh 读取 HEAD，提交前用实际子模块运行测试，提交后从干净检出分别验证子模块和空目录快照路径，再执行项目构建。任一路径版本不符时先修复，不发布。

## 复用与验证

- 新游戏优先使用 runtime/controller_hub.gd 和可选的 runtime/controller_panel.gd，接入方式见 [手柄流程](controller.md)。不再给每只手重复接菜单按键。多人显式分配互斥设备。已有低层 Motion 接入可继续使用，检查 keyboard 在调试与发布构建的默认差异，按原需求显式设置。
- 复用 runtime/motion_input.gd 的启用与校准、runtime/swing.gd 和 runtime/gestures.gd 的通用识别。优先通过 mapping、detector、pair 配置调整，组合动作及边界见 [动作识别](motion-recognition.md)。连接、设备状态、重连、按键、震动与通用设置归框架。计分窗口、反馈强度曲线、进度、皮肤和内容归游戏。
- runtime/round.gd 只维护回合和分数。游戏决定碰撞、胜负、具体数值和结算条件。runtime/replay.gd 负责样本回放。玩法、主题美术和独有动作留在游戏仓库。
- 先执行 python3 addons/motion_game_core/tools/demo.py --test，再在实际游戏工程跑导入、输入到结算和重开测试，检查子模块干净。模拟结果与真实 Joy-Con、各目标平台的实测分别报告。涉及完整转圈时增加[双腕回放](motion-debugging.md#双腕回放样例)。

## 框架扩展与交付

通用能力先检查新版已有实现，再在框架独立副本扩展，补文档及回归测试，提交后执行 python3 tools/demo.py --test --submodule。按授权发布并核实目标提交可拉取后再更新游戏依赖，禁止引用仅存在于本地的提交。汇报新旧框架 SHA、自动解决的冲突、兼容改动、测试结果及游戏提交。未测项如实标记。
