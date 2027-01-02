extends SceneTree
## 由 check.py 在临时工程中运行。只测框架发出的单手与组合事件。
const Hub = preload("res://runtime/controller_hub.gd")
const Gestures = preload("res://runtime/gestures.gd")
const START_MS := 1020
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func sample_rate(cfg: Dictionary, row: Dictionary, side: int, j: int) -> Vector3:
	var kind := String(row["signal"])
	if j >= int(row["samples"]) or kind == "rest":
		return Vector3.ZERO
	if (kind == "left" and side == 1) or (kind == "right" and side == 0):
		return Vector3.ZERO
	var period := int(cfg["period_samples"])
	var k := 0 if kind == "constant" else j
	if kind == "reverse":
		k = mini(j, period - j)
	var angle := TAU * k / period
	return float(cfg["amplitude_rad_s"]) * Vector3((1 - 2 * side) * cos(angle), sin(angle), 0)


func collect(event: Dictionary, times: Array, kind: StringName) -> void:
	if event.action == kind:
		times.append(event.time_ms - START_MS)
	elif event.action in [&"swing", &"rotation", &"sync"]:
		times.append(-1)  # 错误类型也必须让测试失败


func check_times(label: String, times: Array, count: int, cfg: Dictionary) -> bool:
	var step := int(cfg.sample_ms)
	for i in mini(count, times.size()):
		var end := (i + 1) * int(cfg.period_samples) * step
		if times[i] < end - 2 * step or times[i] > end:
			print(label, " 第 ", i + 1, " 圈应在 ", end - 2 * step, "–", end, " ms，得到 ", times[i])
			return false
	if times.size() != count:
		print(label, " 预期 ", count, " 次，得到 ", times.size(), " 次，首个多余事件或缺失位置 ", mini(count, times.size()) + 1)
		return false
	return true


func check_motion(cfg: Dictionary, row: Dictionary) -> bool:
	var hub := Hub.new()
	hub.settings.path = ""
	hub.auto_bind = false
	hub.mode = Hub.Mode.SYNC
	hub.continuous_rotation = true
	hub.pair.window_ms = int(cfg.pair_window_ms)
	root.add_child(hub)
	var hands := [[], []]
	var paired := []
	for side in 2:
		var hand = hub.hands[side]
		hand.set_physics_process(false)
		hand.device = 820 + side
		hand.recenter()
		hand.action.connect(collect.bind(hands[side], &"rotation"))
	for ms in range(0, START_MS, 20):
		for hand in hub.hands:
			hand.sample(Vector3.ZERO, ms)
	var confirm := InputEventJoypadButton.new()
	confirm.device = 821
	confirm.button_index = JOY_BUTTON_A
	confirm.pressed = true
	hub._input(confirm)
	if not hub.calibrated() or not hub.active:
		hub.free()
		print(row.id, " 未能完成校准和确认")
		return false
	hub.action.connect(collect.bind(paired, &"sync"))
	var step := int(cfg.sample_ms)
	var tail := ceili(float(cfg.rest_after_ms) / step)
	for j in (int(row.samples) + tail):
		for side in 2:
			hub.hands[side].sample(sample_rate(cfg, row, side, j), START_MS + j * step)
	hub.free()
	var n := int(row.expected)
	var left := check_times("左手", hands[0], 1 if row.signal == "left" else n, cfg)
	var right := check_times("右手", hands[1], 1 if row.signal == "right" else n, cfg)
	var both := check_times("配对", paired, n, cfg)
	if left and right and both:
		for i in n:
			if paired[i] != maxi(hands[0][i], hands[1][i]):
				print("配对时刻与单手确认不符，圈号 ", i + 1)
				return false
	print(row.id, " 同步次数 ", paired.size(), "，首个事件 ms ", paired.front() if paired else "—")
	return left and right and both


func check_pair(cfg: Dictionary, row: Dictionary) -> bool:
	var pair := Gestures.Pair.new()
	pair.window_ms = int(cfg.pair_window_ms)
	var left := int(row.left_ms)
	var right := int(row.right_ms)
	var first := 0 if left <= right else 1
	if pair.feed(first, mini(left, right)):
		return false
	var hit := pair.feed(1 - first, maxi(left, right))
	if int(hit) != int(row.expected):
		return false
	# 去掉冷却后再送一侧，确认旧配对不会被复用。
	pair.cooldown_ms = 0
	return not hit or not pair.feed(first, maxi(left, right) + 1)


func run() -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rope-cases.json"))
	for row in cfg.cases:
		if not check_motion(cfg, row):
			failed += 1
			print("动作失败 ", row.id)
	for row in cfg.pair_cases:
		if not check_pair(cfg, row):
			failed += 1
			print("配对失败 ", row.id)
	print("动作 ", cfg.cases.size(), " 组，配对 ", cfg.pair_cases.size(), " 组，失败 ", failed)
	quit(0 if failed == 0 else 1)
