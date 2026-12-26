# JoyFruit 音频来源

游戏离线读取 32 个 WAV 和 1 个 OGG。逐条台词、文件标识、采样率与时长见 [音频清单](manifests/assets.json)，来源与待核实事项见 [许可记录](manifests/licenses.json)。

| 内容 | 来源与处理 |
| --- | --- |
| 14 条普通话播报 | 使用获准创建的一条 Sound 原创女声，裁切、提速、调整增益并限制峰值。 |
| 4 个切开变体 | Sound 生成果肉破裂与汁液声，叠加本项目合成的切开声。 |
| 菜单提示 | Sound 生成短促的弹出声，运行时改变音高区分打开与返回。 |
| 13 个合成音效 | 挥刀、六档连击与六种事件提示。制作工具 [build_audio_arcade.py](tools/build_audio_arcade.py) 使用 NumPy，输出到新临时目录，切开声仅为混音底层。 |
| 背景音乐 | Sound 原创海岛器乐 surf.ogg，截取 16 秒循环。此前 Dizzy Crow 的 [Frozen Desert](https://opengameart.org/content/frozen-desert-112)，项目原授权记录为 CC0 1.0，现已停用并排除导出。 |

当前版本用于本地试玩。对外发行前需核实生成音频适用的账户条款与原有图像的来源、授权。
