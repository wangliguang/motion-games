# 工程与体感输入

沿用当前工程入口、输入方式与目标平台。使用 motion-game-core 时再读[公共框架接入规则](core.md)，按需复用既有映射。

## 代码和场景

- 沿用仓库格式。新 GDScript 使用制表符缩进，类名用 PascalCase，文件、函数、变量、信号用 snake_case，常量用 UPPER_SNAKE_CASE。优先为参数、返回值、信号和可导出配置标注类型。命名写清单位，例如 cooldown_ms 和 angular_speed_rad_s。
- 让一个可运行场景负责一个清楚的职责。父节点组装依赖并调用子节点，子节点用有类型的信号报告事件。配置用 Resource，运行态按玩家隔离。仅真正跨场景的服务使用 Autoload。小原型无需预建空层。
- 示例分工为输入适配器、动作识别器、回合规则、表现层。规则与得分只写一次，场景特效只消费判定事件。准备、校准、游戏、暂停、结算之间的转移集中处理，重开清理计时器和旧订阅。物理判定放在固定步长，连续运动按时间积分，离散事件只消费一次。

## 输入与规则

按 [手柄流程](controller.md) 和 [动作识别](motion-recognition.md) 接入。已采用框架时首选 Hub 的 action。仅在广仔游戏屋或明确要求纯手柄时把键鼠操作移到隐藏模拟入口后。检查默认 ui_accept、ui_cancel、焦点、轮询、快捷键和鼠标点击，防止绕过限制。

1. 列出设备并监听热插拔，按玩家记录左右手、当前设备与握持方式，不能假设设备号固定或一对手柄总是同一设备。先验证按钮、轴，再验证传感器。按项目版本查 Input 文档；有支持时检查 has_joy_motion_sensors，调用 set_joy_motion_sensors_enabled 后读取 get_joy_gyroscope 等手柄接口，确认实际数据变化。不要把手机陀螺仪接口当成手柄。缺接口的版本隔离可选调用，避免脚本解析失败。能力不足才评估兼容的现有扩展或 SDL3 桥接，并验证架构、授权和打包。
2. 提供握持示意、静止校准、回中和校准失败提示。统一左右手坐标和单位，用单调时间戳计算间隔。陀螺仪表示角速度，不能直接当绝对空间坐标。根据样本估计静止噪声，记录滤波、起止阈值、滞回、最小持续时间、冷却及灵敏度。一次挥动只触发一次，回摆不应重复计分。按实测调整，避免强迫玩家用力或大幅挥动。
3. 识别器和可选的测试适配器都发出同样的动作数据，例如 player_id、action、phase、direction、strength、time_ms。在适配器内按来源做防抖和合法性检查，规则层只消费规范化事件。另附动作编号、回合、手别和确认时刻用于追踪。命中、失误、连击、得分都由规则层判定。按[回放与诊断](motion-debugging.md)分别验证识别器和按时序运行的场景。输入相关改动提供仅开发时可见的诊断面板或等价事件日志。
4. 断线或失焦时清空按住态、缓存和未完成动作，停止震动并暂停。重新连接后重新绑定、校准，等玩家确认再继续。禁用失效设备，避免双路重复触发。用轮廓、声音或可选震动给出即时反馈，保留非音频提示和减弱晃动选项。

## 验证顺序

- 输入、识别和计分改动先固定[动作定义与验收指标](../templates/motion-test.md)。缺陷修复用同一个样本在旧版复现、在新版验证，再运行相邻边界和负向用例。记录失败样本和首次偏差。

- 先查 Godot 版本和 --help，按项目命令导入与跑测试。支持时执行 godot --headless --path . --import，检查日志和退出状态。用项目测试运行器或确定退出条件的测试场景覆盖启动、命中与挥空、暂停、结算、重开。无头模式不证明画面、音效或蓝牙可用。
- 按目标平台验证同一候选版本。macOS 导出后用 lipo -archs 检查主程序和各原生依赖，在目标架构原生运行。通用包、交叉构建和 Rosetta 不能证明原生实测通过。各平台分别完成手柄全流程、真实 Joy-Con 数据与校准、有效动作和误触、断连重连、显示与音频、目标帧率和延迟检查。记录设备、系统、渲染器、测量方法和结果。仅[广仔游戏屋](motion-games.md)遵循双 Mac 优先的顺序。
- 用同一组输入回放对比改动前后的判定和得分。测量从样本到判定、从判定到显示的耗时，无法测量的环节写未测。性能问题先定位瓶颈再修改。原生依赖、渲染器或核心输入变更后重测相关平台。

## 按需复用

先查项目和环境中已安装的技能。可参考 [vl4dt/godot-skills](https://github.com/vl4dt/godot-skills) 的 godot-brainstorming 做架构选型、godot-gdscript-patterns 做节点和信号设计、godot-debugging 做故障排查、godot-headless-workflow 做命令行验证。缺少时按本指南与对应版本官方文档执行。不要假设已安装，也不自动执行外部安装脚本。

- [GDScript 代码风格](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html)
- [场景组织](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html)
- [Input 接口](https://docs.godotengine.org/en/stable/classes/class_input.html)
- [macOS 导出](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html)

链接指向稳定版，项目版本不同时切换对应版本核实。
