extends RefCounted
## 本关无需陀螺仪。沿用大厅的 Switch 逻辑键和框架的设备侧别识别。
const Hub = preload("res://addons/motion_game_core/runtime/controller_hub.gd")
const Keys = preload("res://hub/switch_keys.gd")
const LEFT_KEYS := {
	JOY_BUTTON_DPAD_RIGHT: JOY_BUTTON_A, JOY_BUTTON_DPAD_LEFT: JOY_BUTTON_B,
	JOY_BUTTON_DPAD_UP: JOY_BUTTON_X, JOY_BUTTON_DPAD_DOWN: JOY_BUTTON_Y,
}
const ARROWS := {
	JOY_BUTTON_DPAD_RIGHT: Vector2.RIGHT, JOY_BUTTON_DPAD_LEFT: Vector2.LEFT,
	JOY_BUTTON_DPAD_UP: Vector2.UP, JOY_BUTTON_DPAD_DOWN: Vector2.DOWN,
}
var device := -1
var left_only := false
var sticks: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var held := {}
var latch := Vector2.ZERO

func bind(id: int, title: String) -> void:
	clear()
	device = id
	left_only = Hub.side(title) == 0

func clear() -> void:
	sticks.fill(Vector2.ZERO)
	held.clear()
	latch = Vector2.ZERO

func button(event: InputEvent) -> int:
	if event is InputEventKey:
		return Keys.button(event.keycode)
	var code: int = event.button_index
	return LEFT_KEYS.get(code, code) if left_only else code

func motion(event: InputEventJoypadMotion) -> void:
	match event.axis:
		JOY_AXIS_LEFT_X: sticks[0].x = event.axis_value
		JOY_AXIS_LEFT_Y: sticks[0].y = event.axis_value
		JOY_AXIS_RIGHT_X: sticks[1].x = event.axis_value
		JOY_AXIS_RIGHT_Y: sticks[1].y = event.axis_value

func direction() -> Vector2:
	var v := Vector2.ZERO
	for button_id: int in held:
		v += ARROWS[button_id]
	for stick in sticks:
		if absf(stick.x) > absf(v.x): v.x = stick.x
		if absf(stick.y) > absf(v.y): v.y = stick.y
	return v

func speed(axis: float, sensitive: bool) -> float:
	var dead := 0.12 if sensitive else 0.19
	var force := clampf((absf(axis) - dead) / (0.96 - dead), 0.0, 1.0)
	return signf(axis) * force * (0.65 + 0.35 * force)

# 分开进入与回中阈值，不因轻微回弹连跳。反向无需先收到零值。
func step() -> Vector2:
	var v := direction()
	var result := Vector2.ZERO
	for i in 2:
		if absf(v[i]) < 0.32:
			latch[i] = 0
		elif absf(v[i]) >= 0.62 and signf(v[i]) != latch[i]:
			latch[i] = signf(v[i])
			result[i] = latch[i]
	return result
