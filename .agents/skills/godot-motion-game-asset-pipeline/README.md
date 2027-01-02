# Godot 体感游戏开发规范

支持技能调用时使用 `$godot-motion-game-asset-pipeline`。其他 Agent 直接阅读 [SKILL.md](SKILL.md)。独立项目沿用本身的输入、目标平台和交付流程。[体感乐园](references/motion-games.md)单独约定统一大厅、键鼠模拟、双 Mac 验收和试玩发布。

> 使用 $godot-motion-game-asset-pipeline，做一款单人 Joy-Con 网球游戏。先研究同类游戏的挥拍和击球反馈，再实现一局用单手柄完成的原创玩法。

> 检查当前项目中回摆重复得分的问题，补充回放测试，完成后提交。

- [动作何时有效](references/motion-recognition.md) · [双腕固定样本](templates/rope-cases.json) · [回放与诊断面板](references/motion-debugging.md)
- [运动安全](references/controller.md#运动安全) · [试玩观察](references/game-feel.md#试玩观察) · [量化验收](templates/motion-test.md#量化验收)
- [公共框架接入](references/core.md) · [核对规范版本](references/sync.md#使用前核对版本)
- [开发流程和提交约定](SKILL.md)
- [代码、输入与平台验证](references/engineering.md)
- [游戏设计简报](templates/game-design.md) · [动作测试](templates/motion-test.md) · [动作美术](templates/art-direction.md) · [验收报告](templates/acceptance-report.md)
- [玩法研究与验收记录](templates/game-checks.md)
- [素材制作与验收](references/assets.md)
- [第三方素材来源](references/asset-sources.md)
- [美术与声音规范](templates/art-direction-template.md)
- [素材清单示例](templates/asset-manifest.example.json)

本规范不附带游戏引擎、硬件驱动、第三方技能或付费账号。真机测试需要可访问对应设备。

更新本规范时按[项目内更新流程](references/sync.md)核对[行为回归](evals/README.md)。仅规范变更保留游戏已验证的框架指针和快照。

## 自动检查

普通克隆后，在 motion-games 根目录用 Python 3.9 或更高版本离线检查。

```sh
python3 .agents/skills/godot-motion-game-asset-pipeline/scripts/check.py --static-only
```

已还原框架且有 Godot 4.8 时，去掉 `--static-only` 可额外运行双腕识别和配对回放。可通过 GODOT 指定引擎路径，详见[检查选项与证据范围](evals/README.md)。这些检查不修改游戏或安装目录。
