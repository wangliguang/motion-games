# 广仔游戏屋项目约定

仅适用于 `wangliguang/motion-games` 和明确要求接入广仔游戏屋的任务。先读当前工程的 AGENTS.md、项目配置和相关测试。按[使用前核对版本](sync.md#使用前核对版本)确认正在读取游戏仓库内的规范。框架子模块只提供运行时和配套工具。

## 大厅和游戏

- 共用一个 Git 仓库、根目录 project.godot、一个全屏启动的游戏列表和一份发布包。各游戏放在 games/<id>/，分开组织场景、素材、规则、存档键和测试。整合旧项目时按[迁移检查](version-management.md#将旧项目迁入统一仓库)保留历史和存档。清理旧项目须另有明确授权。
- 在 hub/lobby.gd 的 GAMES 注册入口、封面、设计尺寸、手柄数、控制节点和 guide。根节点传递 simulation，控制节点发出 return_requested 并实现 set_guide_open。只加载选中游戏，返回时释放输入、震动、音频和场景状态。
- 默认纯手柄，无设备显示连接指引。按[隐藏键鼠模拟](controller.md#隐藏键鼠模拟)共用 hub/switch_keys.gd。Mac 用 Command + Shift + K，其他平台用 Ctrl + Shift + K。独立说明按当前场景展示，常规界面不透露入口。新增游戏或调整键位时同步 hub/guide.gd、README 和 tests/lobby_test.gd，覆盖切换、返回、退出和存档隔离。

## 验证和交付

使用[公共框架接入与快照核对](core.md)，遵循项目锁定的引擎和脚本。日常云端测试先做能完成的导入、回放与场景回归。正式平台验收先在 Intel Mac 和 Apple Silicon Mac 分别原生验证同一候选版本，两端通过后再适配 Windows。没有设备时列出待测项。

默认按独立改动本地提交。只有交付已获授权时才按[发布与手动重启](version-management.md#广仔游戏屋发布与手动重启)核对 main、Actions 和 playtest。游戏改动推送 main 会触发公开发布，要求暂不发布时保留本地成果。仅同步规范按[试玩检查](sync.md#仅同步规范时的试玩检查)处理。Mac 试玩保留启动检查，运行期间只响应用户的 Command + R，不轮询、不在发布后自动重启。
