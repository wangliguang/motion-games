# 广仔游戏屋开发

## 项目 Skill

开发和评审前先读项目内的 [AI 游戏制作助手](.agents/skills/godot-motion-game-asset-pipeline/SKILL.md)，优先于个人或子模块副本。仅改规范时按[更新流程](.agents/skills/godot-motion-game-asset-pipeline/references/sync.md)检查，无需构建游戏。只更新规范和入口文档时，[工作流](.github/workflows/playtest.yml)跳过试玩发布。

## 游戏约定

- 共用根目录 Godot 项目、公共框架和 macOS 包。新增游戏放在 `games/<id>/`，在 `hub/lobby.gd` 的 `GAMES` 注册场景、封面、尺寸、手柄数、控制节点和说明页。根节点读取 `simulation`，控制节点实现 `set_guide_open` 并发出 `return_requested`。返回时释放输入、震动、音频和场景。
- 默认全屏、仅手柄，无设备提示蓝牙连接。普通界面不显示键鼠入口。独立说明只列当前场景操作。模拟沿用正式规则，标题标「试玩」，不写正式存档。首次正常启动只迁移缺失的旧存档。
- 统一使用 `hub/switch_keys.gd`。菜单输入不得同时触发体感动作。改键同步更新 `hub/guide.gd`、[玩家说明](README.md) 和回归测试。新增游戏在 `tests/lobby_test.gd` 验证切换。

## 构建

改代码前检查工作区和子模块，快进同步 `origin/main`，核对框架上游，按[框架指南](.agents/skills/godot-motion-game-asset-pipeline/references/core.md)处理兼容性。使用 Godot 4.8 stable（6b1d9928d），GL Compatibility。

```sh
git submodule update --init -- addons/motion_game_core
export GODOT="$HOME/.local/bin/godot-4.8"
bash cloud/setup.sh
bash cloud/build.sh "$(mktemp -d /workspace/scratch/motion.XXXXXX)"
```

- Cloud 首次打开或资源变化时运行 setup。无法读取框架时可跳过子模块初始化，setup 在空目录校验并展开只读快照。升级框架时从已核验的子模块执行下列命令，快照与指针一起提交。
  ```sh
  git -C addons/motion_game_core archive --format=tar HEAD runtime tools VERSION README.md | gzip -n > .github/motion-core.tar.gz
  ```
- 普通脚本、贴图和 WAV 在 `cloud/resource_uids.txt` 登记，重命名保留 UID。自定义导入参数改为提交完整 `.import`，移出清单并设置 `.gitignore` 例外。
- Mac 将 `GODOT` 指向同版引擎，首次导入前运行 `python3 cloud/prepare_imports.py`，或直接运行 `./导出游戏.command`。
- 回归用 `bash tests/run.sh`，试玩用 `"$GODOT" --path . -- --playtest`。图形检查用 `"$GODOT" --script tests/lobby_test.gd --quit-after 600 -- capture`，邮局换用 `tests/cloud_post_test.gd`。Intel 与 Apple Silicon Mac 均需真机验证手柄，未测须说明。

## 发布

使用 GitHub 隐私邮箱，禁止提交凭据。已验证的源码合入 `main` 后核对 [Actions](https://github.com/wangliguang/motion-games/actions/workflows/playtest.yml) 和 [playtest 清单](https://github.com/wangliguang/motion-games/blob/playtest/version.json) 的源码提交。失败保留上版，不从开发机上传试玩包。更换运行程序或启动器需重做 Mac 入口。

保留启动检查。运行中仅 Mac 云端试玩响应 ⌘ + R，经 `hub/preview_update.gd` 调用启动器 `--check`。优先于游戏输入，长按或检查中不重复触发。只在用户检查且新版校验通过后重启，同版或失败保留对局。禁止轮询和发布后自动重启。实机核对 `running.json` 的 PID、版本及运行包，`current.json` 仅代表下载状态。
