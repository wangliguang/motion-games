# 项目内使用与更新

广仔游戏屋的规范保存在 `motion-games` 仓库的 `.agents/skills/godot-motion-game-asset-pipeline/`。入口、指南、模板、用例和脚本随代码一起检出。维护这一份即可，无需绑定 ChatGPT 账号、安装个人 Skill 或修改框架仓库。

## 使用前核对版本

1. 从游戏仓库根目录读取 `AGENTS.md` 和本目录的 [SKILL.md](../SKILL.md)。不支持自动发现的 Agent 也可以按文件路径直接阅读。编辑器配置只用于展示。
2. 当前检出的文件决定本次使用的规则。若子模块或个人目录中也有同名版本，优先使用项目内的入口和引用文件。旧版工程复现时沿用对应提交里的规范。无需联网获取另一份 Skill。
3. 要记录版本时，在项目根目录执行下面的命令。第一条显示当前分支最近一次修改 Skill 的提交，第二条检查未提交的修改。浅克隆可能缺少历史，此时记录当前 HEAD 和可核实的范围。运行时框架的版本另按[框架指南](core.md)核对。

```sh
skill=.agents/skills/godot-motion-game-asset-pipeline
git log -1 --format=%H -- "$skill"
git status --short -- "$skill"
```

## 更新项目中的规范

- **获取团队更新**。普通克隆已含全部文件。需要更新整个项目时，先检查本地改动、当前分支及跟踪分支，再运行 `git pull --ff-only`。这会同时更新该分支的其他内容。若只要求更新 Skill，先比较指定提交中上述目录的差异，只合入目标文件。保留未提交工作，不强制覆盖或重置。只读任务跳过这些写入操作。
- **修改规则**。直接编辑项目中的指南、模板或脚本，按需更新 [行为用例](../evals/cases.json)。若入口路径变化，检查根目录的 AGENTS.md、README.md、CLAUDE.md、GEMINI.md 和 .github/copilot-instructions.md。各工具的入口只指向同一份正文。
- **验证改动**。在项目根目录运行 `python3 .agents/skills/godot-motion-game-asset-pipeline/scripts/check.py --static-only`。这一步无需网络、引擎或子模块。修改动作样例或回放脚本时，再按[回归说明](../evals/README.md)验证完整回放。核对 Git 差异和文件清单，区分静态检查、实际回放和模型实测。
- **交付**。遵守用户的提交要求。只纳入预期的规范和入口，保留游戏代码、框架指针、快照和用户配置。提交后可在全新普通克隆中复查入口并重跑静态检查。只有获准公开推送并确认自动发布影响后才按[发布前检查](version-management.md#发布前检查)操作。推送前以远端 main 为基准检查整批差异，不能只看最后一个提交。

## 仅同步规范时的试玩检查

- 在仓库根目录运行 `git diff --name-only origin/main HEAD`。对照 `.github/workflows/playtest.yml` 的 `push.paths-ignore`。只涉及 `.agents/skills/**`、根目录 AGENTS.md、CLAUDE.md、GEMINI.md、README.md 和 `.github/copilot-instructions.md` 时，推送 main 会跳过自动试玩发布。
- 混有游戏、素材、框架、构建配置或其他未被忽略的文件时，仍会触发试玩。若只授权同步规范，先把规范改动独立出来，保留其他工作。不得用跳过标记绕开游戏发布检查。
- 推送后核对远端 main 已包含规范提交，确认本次没有触发试玩工作流，playtest 和 version.json 仍对应上次发布。无需为追齐 main 手动重发。经授权的手动发布仍可用。
