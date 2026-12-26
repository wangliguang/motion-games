# 体感乐园

所有体感游戏共用本仓库、根目录的 project.godot、一个 macOS 包和一份公共框架。新增游戏放在 games/<id>/ 下，在 hub/lobby.gd 的 GAMES 注册入口、封面、设计尺寸、手柄数和控制节点，补充 hub/guide.gd 的模拟说明与 tests/lobby_test.gd 的切换测试。新场景通过根节点 simulation 元数据读取本次输入模式，控制节点发出 return_requested 并实现 set_guide_open。返回时释放输入、震动、音频和场景状态。

除非用户特别说明，默认只允许手柄。无设备时展示蓝牙连接步骤。普通界面、教程、暂停、断线提示都不展示键鼠或隐藏入口。Ctrl + Shift + K 呼出独立说明，回车或点击启用按钮开启当次模拟。开发者也可双击「键鼠试玩.command」显式传入 -- --playtest，直接进入同一模拟模式。窗口标题中的「试玩」用于区分同时运行的不同实例。模拟中再次调出说明按退格键退出。模拟动作沿用正式规则，禁止污染真实存档。

## 场景和操作

- 左右拨动摇杆选游戏，A 或 ＋ / − 进入，游戏首页 B 回大厅。竖握单左手柄时用方向右、左、上、下对应 A、B、X、Y。
- 海风跳绳使用左右两只独立 Joy-Con。连接后静置约一秒，右手 A 确认，再按 A 开始。双腕动作相隔不超过 200 毫秒，计数间隔至少 300 毫秒。X 记录，Y 设置，L 连接指引，R 重校，＋ / − 暂停，暂停时 B 结束本组。旧竞技场景仅留作开发存档，不进入发布包。
- JoyFruit 使用一只手柄。A 追浪、L 或 R 冒险、X 畅切。Y 玩法，按下摇杆查看连接帮助，＋ / − 设置，摇杆上下选择，A 切换。局内 ＋ / − 暂停，Y 回中。暂停或结算时 A 继续或重试，B 回首页。
- 第一次正常启动从同一 Godot 存档父目录导入海风跳绳的 daily.cfg、JoyFruit 的 joyfruit_best.cfg 和 joyfruit_settings.cfg。已有目标文件优先。旧项目历史保留在 legacy/rope 和 legacy/fruit 两个本地 Git 标签中。games 下的旧报告、预览和复盘用于查阅迁移前的版本。

## 运行与验证

Godot 4.8.stable 6b1d9928d，GL Compatibility。公共框架 motion-game-core 0.2.0-preview，2e42ceab13f0ee74d90d10d4ae8397a77dde65aa。改代码前检查工作区及子模块状态并拉取 origin 的 main，按体感游戏技能规范做兼容迁移。首次检出需私有框架读取权限。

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

两个启动脚本优先运行导出包。JoyFruit 首页在模拟时用方向键选模式、回车确认，或直接单击。图形回归把截图放入 /tmp/mg-*.png。手柄校准和动作识别须用真实设备分别在 Intel 与 Apple Silicon 上复核。素材来源与分发限制见各游戏的 CREDITS.md、manifests 和 JoyFruit 的 LICENSES.md。
