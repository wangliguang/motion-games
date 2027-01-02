# 广仔游戏屋

Mac 在蓝牙设置中逐只连接 Joy-Con，系好腕带，留足挥动空间。双击「广仔游戏屋·云端试玩」，已安装的旧入口也可继续使用。首次启动需联网、本机 Git 和 Python 3。

摇杆左右选游戏，**A** 进入，游戏首页 **B** 回大厅，局内 **＋ / −** 暂停。竖握单左手柄时，右、左、上、下分别对应 A、B、X、Y。双手柄游戏先平放约一秒，按右手柄 A 确认。

| 游戏 | 手柄 | 操作 |
| --- | --- | --- |
| 海风跳绳 | 左右各一只 | 左右调目标，A 开始，双腕同步转一圈跳一次。X 看记录，Y 调音乐和音效。 |
| JoyFruit | 一只 | A 追浪，L 或 R 冒险，X 畅切。Y 看玩法，局内 Y 回中。 |
| 双人怪兽大作战 | 每人一只 | 轻挥攻击，L / R 举盾。同时挥动触发合击，队友倒下时挥三次救援。Y 看手册。 |
| 七号云朵邮局 | 一只 | 摇杆移动，A 互动，X 重听。首页 X 看家长回信，通关后 Y 重玩。 |

**键鼠试玩**　按 ⌘ + Shift + K（其他平台用 Ctrl + Shift + K）查看当前页面的按键。回车启用，再打开说明按退格键退出。试玩不写入正式存档。

**更新**　启动时自动检查，离线可用已验证的缓存。Mac 云端试玩按 ⌘ + R 手动检查。新版校验通过后会结束当前对局并重启。

## 素材与许可

仅供家庭试玩。原始来源记录见提交 `27cb2e8` 的 `games/*/manifests/`。对外发行前须核实生成素材的账户条款、商用与署名要求，以及 JoyFruit 旧汁液贴图的来源和授权。

- 本项目自制跳绳画面和音效、界面、图标、手柄示意及部分合成音效，未另授公共许可。字体取自系统。
- ImageGen 生成水果、怪兽和邮局的场景与角色。OpenAI Sound 生成配乐、语音及部分音效。怪兽和邮局复用 JoyFruit 音效。
- 已停用的曲目保留署名 Dizzy Crow — [Frozen Desert](https://opengameart.org/content/frozen-desert-112)（CC0 1.0）。
- [Godot Engine（MIT）](https://godotengine.org/license/) · [第三方许可](https://godotengine.org/license/thirdparty/)

[开发与发布](AGENTS.md) · [用 AI 游戏制作助手修改本项目](.agents/skills/godot-motion-game-asset-pipeline/SKILL.md) · [从零做一款游戏](https://github.com/wangliguang/motion-game-core/blob/main/START.md)
