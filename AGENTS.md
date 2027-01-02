# 体感乐园

## 项目 Skill

开发、评审或维护本项目时，先读[项目里的体感游戏 Skill](.agents/skills/godot-motion-game-asset-pipeline/SKILL.md)，再按任务读取它引用的指南。所有 Agent 共用当前检出的文件。即使工具没有技能菜单，也可以直接读取 Markdown。若个人目录或框架子模块有同名版本，以项目根目录下的版本为准。

仅维护 Skill 时，按[项目内更新流程](.agents/skills/godot-motion-game-asset-pipeline/references/sync.md)检查文件和用例即可。无需登录 ChatGPT、更新个人副本、初始化框架或运行游戏发布流程。只改 Skill 和入口文档的推送由[试玩工作流](.github/workflows/playtest.yml)按路径跳过。混合推送照常构建。下文的引擎、构建和试玩步骤适用于游戏开发与交付。

## 游戏工程

所有体感游戏共用本仓库、根目录的 project.godot、一个 macOS 包和一份公共框架。新增游戏放在 games/<id>/ 下，在 hub/lobby.gd 的 GAMES 注册入口、封面、设计尺寸、手柄数和控制节点，在 GAMES 中指定 guide 键，补充 hub/guide.gd 对应页面的模拟说明与 tests/lobby_test.gd 的切换测试。新场景通过根节点 simulation 元数据读取本次输入模式，控制节点发出 return_requested 并实现 set_guide_open。返回时释放输入、震动、音频和场景状态。

启动时默认全屏。除非用户特别说明，默认只允许手柄。无设备时展示蓝牙连接步骤。普通界面、教程、暂停、断线提示都不展示键鼠或隐藏入口。Mac 按 Command + Shift + K，其他平台按 Ctrl + Shift + K 呼出当前场景的独立说明。列表只展示列表操作，进入游戏后只展示该游戏操作和适用的通用快捷键。按 A、回车或点击启用按钮开启当次模拟。开发者也可双击「键鼠试玩.command」显式传入 -- --playtest，直接进入同一模拟模式。窗口标题中的「试玩」用于区分同时运行的不同实例。模拟中再次调出说明按退格键退出。模拟动作沿用正式规则，禁止污染真实存档。

键鼠模拟遵循[体感游戏技能中的键鼠模拟规则](.agents/skills/godot-motion-game-asset-pipeline/references/controller.md#隐藏键鼠模拟)。所有游戏共用 `hub/switch_keys.gd`，键盘 A/B/X/Y/L/R 和加减键按 Switch 同名键处理，方向键对应摇杆，单按 Shift 对应按下摇杆。手柄与模拟共用菜单逻辑，菜单按键不得同时触发体感动作。更新键位时同步修改独立说明、README 和回归测试。

## 场景和操作

- 左右拨动摇杆选游戏，选中卡片发生变化时播放一次切换音效。A 或 ＋ / − 进入，游戏首页 B 回大厅。竖握单左手柄时用方向右、左、上、下对应 A、B、X、Y。
- 海风跳绳使用左右两只独立 Joy-Con。连接后静置约一秒，右手 A 确认，再按 A 开始。双腕动作相隔不超过 200 毫秒，配对后用 80 毫秒过滤回摆。动画随双腕方向变化推进，回放时检查转绳、起跳与落地次数。空格或单击每次模拟一圈，连续点按按实际节奏计数，屏蔽长按重复。X 记录，Y 设置，L 连接指引，R 重校，＋ / − 暂停，暂停时 B 结束本组。旧竞技场景仅留作开发存档，不进入发布包。
- JoyFruit 使用一只手柄。A 追浪、L 或 R 冒险、X 畅切。Y 玩法，按下摇杆查看连接帮助，＋ / − 设置，摇杆上下选择，A 切换。局内 ＋ / − 暂停，Y 回中。暂停或结算时 A 继续或重试，B 回首页。
- 七号云朵邮局使用一只手柄，无需陀螺仪。左右跑或换抱枕，上下飞，A 互动，X 重听，＋ / − 暂停，暂停后 B 保存回邮局。首页 X 家长回信，通关后 Y 重玩，＋ / − 设置。游戏与控制偏好分别保存至 cloud_post.cfg 和 cloud_post_controls.cfg。图形回归用 `"$GODOT" --script tests/cloud_post_test.gd --quit-after 600 -- capture`，截图保存在 /tmp/post-*.png。
- 双人怪兽大作战使用独立左右手柄，一人一只，静置后右手柄 A 确认。首页 A 开始，Y 手册，按摇杆连接帮助，R 重校，＋ / − 设置。局内轻挥攻击，L / R 或从平放竖起举盾。300 毫秒内两侧挥击合击，三次合击召唤神龙。伙伴倒下挥三次救援。模拟 F / J 挥、G / H 扫、V 下挥、D / K 蓄力、空格合击。＋ / − 暂停，暂停或结算时 A 继续、重试或下一关，B 回首页。
- 第一次正常启动从同一 Godot 存档父目录导入海风跳绳的 daily.cfg、JoyFruit 的 joyfruit_best.cfg 和 joyfruit_settings.cfg。已有目标文件优先。旧项目历史保留在 legacy/rope 和 legacy/fruit 两个本地 Git 标签中。games 下的旧报告、预览和复盘用于查阅迁移前的版本。

## 运行与验证

### Codex Cloud

日常开发、调试和回归使用 Codex Cloud 的 motion-games 环境，项目目录为 /workspace/motion-games。仓库 wangliguang/motion-games 的 main 保存源码，playtest 仅保存 Mac 试玩包和版本校验信息。进入环境后执行 `export GODOT="$HOME/.local/bin/godot-4.8"` 并核对 `"$GODOT" --version`。首次检出或资源有变动时执行 `bash cloud/setup.sh`。安装阶段需要访问 Godot 官方 GitHub Releases 下载经过校验的 4.8 引擎。已安装时直接复用。

开发游戏前优先初始化框架子模块并核对上游。仅复现或构建锁定版本时，若无法读取子模块，setup.sh 会在空目录展开 .github/motion-core.tar.gz 并校验提交号。展开的快照不用于修改框架。更新框架时，从已核验的子模块执行 `git -C addons/motion_game_core archive --format=tar HEAD runtime tools VERSION README.md | gzip -n > .github/motion-core.tar.gz`，连同子模块指针一起提交。

云端完整测试用 `bash cloud/build.sh "$(mktemp -d /workspace/scratch/motion.XXXXXX)"`。调试使用 `"$GODOT" --path . -- --playtest`，无图形界面时使用 `bash tests/run.sh`。交付时将已验证的变更合入 main。GitHub Actions 自动运行测试、导出并试启动，通过后更新 playtest。核对工作流结果和 playtest 分支 version.json 的 commit 是否与本次发布的源码提交一致。后续仅更新规范时，两分支的源码版本可以不同。失败时保留上次可玩版本，可从 Actions 手动重跑 main。不要从开发机直接上传试玩包。禁止把个人凭据写入仓库。

游戏发布提交后，按[技能中的手动更新流程](.agents/skills/godot-motion-game-asset-pipeline/references/version-management.md#体感乐园发布与手动重启)核对发布版本。由用户决定重启时机。保留启动检查，运行期间不轮询更新，发布后不自动重启。仅 Mac 云端试玩在按下 Command + R 时通过 `hub/preview_update.gd` 调用入口的 `--check`，校验后与启动时的实际运行版本比较，只有新版才重启。版本相同则提示已是最新版并保留对局。此组合键独立于键鼠模拟开关，优先于游戏 R 操作，长按和检查期间再次按下不得重复触发。按需验证时核对 running.json 的 pid、版本和实际运行包。current.json 只代表下载状态。未连接 Mac 时明确说明实机结果未核实。

Mac 仅需双击「体感乐园·云端试玩」，新版启动器匿名读取 wangliguang/motion-games 的 playtest 分支。应用按本机 CPU 架构封装，复用已有的 Godot 正式版运行程序。变更运行程序或启动器时需重新制作 Mac 入口。提交时使用 GitHub 隐私邮箱。使用正式包的手柄默认操作和隐藏键鼠模拟。

### 原有 macOS 开发流程

Godot 4.8.stable 6b1d9928d，GL Compatibility。公共框架 motion-game-core 0.2.0-preview，d5c43b567007a7a52bb07080f8df3b57c19d93aa。改代码前检查工作区及子模块状态并拉取 origin 的 main，按体感游戏技能规范做兼容迁移。首次运行游戏前需还原锁定的框架。

```sh
git submodule update --init -- addons/motion_game_core
export GODOT="$HOME/Applications/Godot-arch/$(uname -m)/Godot.app/Contents/MacOS/Godot"
python3 addons/motion_game_core/tools/demo.py --test
"$GODOT" --headless --import
./tests/run.sh
"$GODOT" --script tests/lobby_test.gd --quit-after 600 -- capture
"$GODOT" --path .
./导出游戏.command
./开始游戏.command
```

两个启动脚本优先运行导出包。JoyFruit 首页模拟时 A 固定进入追浪，方向键选模式后按回车进入高亮项，也可直接单击。图形回归把截图放入 /tmp/mg-*.png。手柄校准和动作识别须用真实设备分别在 Intel 与 Apple Silicon 上复核。素材来源与分发限制见各游戏的 CREDITS.md、manifests 和 JoyFruit 的 LICENSES.md。
