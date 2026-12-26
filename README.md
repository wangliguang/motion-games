# 体感乐园

Mac 双击「体感乐园·云端试玩」。应用从私有 playtest 分支检查更新，下载后验证 SHA-256。没有更新时直接使用已验证的缓存，联网失败时会提示缓存版本。首次下载需要有私有仓库读取权限的 GitHub 账号。入口自带对应架构的游戏运行程序，使用本机 Git 和 Python 3，无需 Godot 编辑器、导出模板或游戏源码。

在系统蓝牙设置中连接 Joy-Con，左右拨动摇杆切换游戏，按 A 或 ＋ / − 进入。游戏首页按 B 返回大厅。

| 游戏 | 手柄 | 玩法 |
| --- | --- | --- |
| 海风跳绳 | 左右各一只 | 同步转腕，调整每日目标，查看七天记录 |
| JoyFruit | 一只 | 追浪挑战、海岛冒险、自由畅切 |

### 键鼠试玩

双击「体感乐园·云端试玩」后，游戏默认只接受手柄操作。要用键盘，请在游戏窗口内按 **Command（⌘）+ Shift + K**，看到「键鼠模拟说明」后按 **回车**。窗口标题变为「体感乐园 · 试玩」后，按 **← / →** 选择游戏，再按 **回车** 进入。按 **Tab** 返回大厅。

模拟成绩和设置不会写入正式存档。重新启动后需再次启用模拟。

日常开发、模拟和回归测试在 Codex Cloud 的 `motion-games` 环境完成，见[工程说明](AGENTS.md)。更新 `main` 后，[GitHub Actions](https://github.com/wangliguang/motion-games/actions/workflows/playtest.yml) 自动测试并发布。可在[版本记录](https://github.com/wangliguang/motion-games/blob/playtest/version.json)核对已发布的源码提交。

旧项目存档会在首次正常启动时自动复制，已存在的新进度不会被覆盖。
