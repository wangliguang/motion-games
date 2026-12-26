## Single-player adapter. The core owns calibration and input sampling.
## JoyFruit owns device priority, stick fallback and screen-space aiming.
class_name SwitchGamepadProvider
extends MotionInputProvider

## Emitted when the bound blade cursor moves in viewport coordinates.
signal cursor_moved(pos: Vector2, player_index: int)

## Emitted when the connected-controller set changes. Always 0 or 1 device:
## an Array of {id:int, name:String, player:int} in slot order.
signal devices_changed(devices: Array)

## Legacy single-pad signal, kept for compatibility. Emitted on every change
## with the bound pad (or device -1 when none remain).
signal device_changed(device_id: int, device_name: String)

signal controller_lost

const Motion = preload("res://addons/motion_game_core/runtime/motion_input.gd")
const MAX_PLAYERS: int = 1

@export var require_switch_device: bool = false
@export var joypad_deadzone: float = 0.22
@export var blade_speed: float = 1180.0
@export var min_slash_distance: float = 9.0
@export var speed_reference: float = 620.0
@export var swing_length: float = 560.0
## 只有显式模拟时才允许键鼠控制准星。
@export var enabled: bool = true
## Freezes the virtual blade while the game is paused.
var paused: bool = false
var surf := false
var _stick_ready := false
var motion: Motion = Motion.new()
var keyboard_aiming: bool = false

## The one and only bound device. -1 until a controller is paired.
var _bound_id: int = -1
var _bound_name: String = ""
## "L" / "R" for a Joy-Con, "" for a Pro Controller or generic pad.
var _bound_side: String = ""
## Devices the OS reports but that we deliberately ignore (test/introspection).
var _ignored: Dictionary = {}

var _cursor_pos: Vector2 = Vector2.ZERO
var _calibration_started_ms: int = 0

func _ready() -> void:
	var aim_keys: Dictionary = {"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN}
	for direction in aim_keys:
		var action: StringName = StringName("aim_" + direction)
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key: InputEventKey = InputEventKey.new()
			key.physical_keycode = aim_keys[direction]
			InputMap.action_add_event(action, key)
	motion.keyboard = get_parent().get_meta("simulation", false)
	motion.auto_bind = false
	motion.action.connect(_on_action)
	motion.status_changed.connect(_on_status_changed)
	add_child(motion)
	_cursor_pos = get_viewport().get_visible_rect().size * 0.5
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_refresh_joypad()

func _on_status_changed(message: String) -> void:
	# 框架每五秒发出一次超时提醒，不能因此把等待计时重置。
	if not message.begins_with("校准尚未完成"):
		_calibration_started_ms = Time.get_ticks_msec()

func calibration_delayed() -> bool:
	return has_motion_control() and not motion.calibrated and Time.get_ticks_msec() - _calibration_started_ms > 5000

func reset_blade() -> void:
	motion.cancel()
	_stick_ready = false
	keyboard_aiming = false
	_cursor_pos = get_viewport().get_visible_rect().size * 0.5

func _physics_process(delta: float) -> void:
	if paused:
		return
	if enabled:
		if _bound_id >= 0:
			_move_blade(_read_stick(_bound_id), delta, not has_motion_control())
	else:
		var axis: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if axis != Vector2.ZERO:
			keyboard_aiming = true
			_move_blade(axis, delta, false)

func _on_action(event: Dictionary) -> void:
	if paused or event.action != &"swing":
		return
	var active_source: StringName = &"joy" if enabled else &"keyboard"
	if event.source != active_source:
		return
	keyboard_aiming = not enabled
	var axis: Vector3 = event.direction
	# Project the rotation axis onto a sweep around the aim point, never a position.
	var direction: Vector2 = Vector2(axis.x, axis.y) if keyboard_aiming else Vector2(axis.y, -axis.x)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT * signf(axis.z)
	_emit_swing(direction.normalized(), event.strength)

func on_cut_landed(count: int, _points: int, _center: Vector2, streak: int) -> void:
	if enabled and not paused and _bound_id in Input.get_connected_joypads():
		var force: float = minf(0.75, 0.20 + count * 0.10 + streak * 0.03)
		Input.start_joy_vibration(_bound_id, force, force * 0.5, 0.055 if count == 1 else 0.09)

func on_bomb_hit() -> void:
	if enabled and not paused and _bound_id in Input.get_connected_joypads():
		Input.start_joy_vibration(_bound_id, 0.5, 0.85, 0.16)

## True only for the single bound controller. All other joypads are refused.
func is_bound_device(device: int) -> bool:
	return _bound_id >= 0 and device == _bound_id

## Id of the bound Joy-Con, or -1 when disconnected.
func get_bound_device_id() -> int:
	return _bound_id

func get_bound_device_name() -> String:
	return _bound_name

## "L" / "R" for a Joy-Con, "" otherwise.
func get_bound_side() -> String:
	return _bound_side

func is_joycon() -> bool:
	return _bound_side == "L" or _bound_side == "R"

## True when the bound controller exposes accelerometer/gyroscope motion sensors.
func has_motion_control() -> bool:
	return motion.device >= 0

## Forget the binding (e.g. to pair a different Joy-Con) and re-scan.
func clear_binding() -> void:
	motion.unbind()
	_bound_id = -1
	_refresh_joypad()

## Test/debug entry: simulate a physical controller swing (no button involved).
## If a device id is supplied and is NOT the bound device, the swing is refused.
func simulate_swing(direction: Vector2, strength: float = 1.0, device: int = -1) -> void:
	if direction == Vector2.ZERO:
		return
	if device >= 0 and not is_bound_device(device):
		return
	_emit_swing(direction.normalized(), clampf(strength, 0.3, 1.0))

## Backwards-compatible test helper alias for simulate_swing().
func simulate_button_slash(button_index: int, direction: Vector2 = Vector2.RIGHT, device: int = -1) -> void:
	if not _is_slash_button(button_index):
		return
	simulate_swing(direction, 0.92, device)

## Test/debug entry: move a virtual blade directly, bypassing hardware axes.
func simulate_axis_move(axis: Vector2, delta: float, device: int = -1) -> void:
	if delta <= 0.0:
		return
	if device >= 0 and not is_bound_device(device):
		return
	_move_blade(axis.limit_length(1.0), delta, not has_motion_control())

## Name of the bound controller, empty when none is connected.
func get_device_name() -> String:
	return _bound_name

func get_cursor_position() -> Vector2:
	return _cursor_pos

func get_player_count() -> int:
	return int(_bound_id >= 0)

func get_player_names() -> Array[String]:
	var names: Array[String] = []
	if _bound_id >= 0:
		names.append(_bound_name)
	return names

func get_devices() -> Array:
	if _bound_id < 0:
		return []
	return [{"id": _bound_id, "name": _bound_name, "player": 0}]

func get_player_cursor(player_index: int) -> Vector2:
	return _cursor_pos if player_index == 0 and _bound_id >= 0 else Vector2(-1, -1)

## Device ids the OS reported but that we ignore (never bound).
func get_ignored_devices() -> Array[int]:
	var out: Array[int] = []
	for device in _ignored.keys():
		out.append(device as int)
	return out

## Emit a wide screen-space blade sweep centred on the current blade position.
func _emit_swing(dir: Vector2, strength: float) -> void:
	var viewport: Viewport = get_viewport()
	var size: Vector2 = Vector2(1920.0, 1080.0)
	if viewport != null:
		size = viewport.get_visible_rect().size
	var length: float = swing_length * (0.75 + 0.45 * strength)
	var half: Vector2 = dir * length * 0.5
	var margin: Vector2 = half.abs() + Vector2.ONE * 24.0
	var center: Vector2 = _cursor_pos
	if center.x < 0.0 or center.y < 0.0 or center.x > size.x or center.y > size.y:
		center = size * 0.5
	center.x = clampf(center.x, minf(margin.x, size.x * 0.5), maxf(size.x - margin.x, size.x * 0.5))
	center.y = clampf(center.y, minf(margin.y, size.y * 0.5), maxf(size.y - margin.y, size.y * 0.5))
	var from: Vector2 = center - half
	var to: Vector2 = center + half
	slash_detected.emit(from, to, strength)

func _move_blade(axis: Vector2, delta: float, emit_slash: bool) -> void:
	if surf and emit_slash:
		if axis.length() < 0.25:
			_stick_ready = true
		elif _stick_ready and axis.length() > 0.65:
			_stick_ready = false
			_emit_swing(axis.normalized(), 0.9)
		return
	if axis == Vector2.ZERO or delta <= 0.0:
		return
	var previous: Vector2 = _cursor_pos
	var size: Vector2 = get_viewport().get_visible_rect().size
	_cursor_pos = (previous + axis * blade_speed * delta).clamp(Vector2.ZERO, size)
	var distance: float = _cursor_pos.distance_to(previous)
	if emit_slash and distance >= min_slash_distance:
		var strength: float = clampf(distance / delta / speed_reference, 0.3, 1.0)
		slash_detected.emit(previous, _cursor_pos, strength)
	cursor_moved.emit(_cursor_pos, 0)

func _read_stick(device: int) -> Vector2:
	var right: Vector2 = Vector2(
		_axis_value(device, JOY_AXIS_RIGHT_X), _axis_value(device, JOY_AXIS_RIGHT_Y)
	)
	if right != Vector2.ZERO:
		return right.limit_length(1.0)
	var left: Vector2 = Vector2(
		_axis_value(device, JOY_AXIS_LEFT_X), _axis_value(device, JOY_AXIS_LEFT_Y)
	)
	return left.limit_length(1.0)

func _axis_value(device: int, axis: int) -> float:
	if device < 0:
		return 0.0
	var raw: float = Input.get_joy_axis(device, axis)
	if absf(raw) <= joypad_deadzone:
		return 0.0
	return (raw - signf(raw) * joypad_deadzone) / (1.0 - joypad_deadzone)

## Kept so test helpers can mirror legacy button indices; hardware buttons no
## longer slice.
func _is_slash_button(index: int) -> bool:
	return index == JOY_BUTTON_A \
		or index == JOY_BUTTON_B \
		or index == JOY_BUTTON_X \
		or index == JOY_BUTTON_Y \
		or index == JOY_BUTTON_RIGHT_SHOULDER

func _is_switch_controller(name: String) -> bool:
	var lowered: String = name.to_lower()
	return lowered.contains("switch") \
		or lowered.contains("joy-con") \
		or lowered.contains("joycon") \
		or lowered.contains("nintendo")

## "L" / "R" for a Joy-Con name, "" otherwise.
func _joycon_side(name: String) -> String:
	var lowered: String = name.to_lower()
	if not (lowered.contains("joy-con") or lowered.contains("joycon")):
		return ""
	if lowered.contains("(l)") or lowered.contains("left") or lowered.contains(" l)"):
		return "L"
	if lowered.contains("(r)") or lowered.contains("right") or lowered.contains(" r)"):
		return "R"
	# A Joy-Con with no side marker: accept it, side stays "L" (one pad either way).
	return "L"

## Candidate priority: Joy-Con (either side) > Switch Pro > generic pad.
func _device_rank(name: String) -> int:
	if _joycon_side(name) != "":
		return 2
	if _is_switch_controller(name):
		return 1
	return 0

## A second pad cannot take over a live binding.
func _refresh_joypad() -> void:
	var pads: PackedInt32Array = Input.get_connected_joypads()
	var best: int = -1
	var best_rank: int = -1
	_ignored.clear()
	for device in pads:
		var pad_name: String = Input.get_joy_name(device)
		_ignored[device] = pad_name
		var rank: int = _device_rank(pad_name)
		if rank > best_rank and (not require_switch_device or rank > 0):
			best = device
			best_rank = rank
	if _bound_id >= 0 and _bound_id in pads:
		_ignored.erase(_bound_id)
		return
	motion.unbind()
	if best >= 0:
		motion.bind_device(best)
	_set_device(best, Input.get_joy_name(best) if best >= 0 else "")

func _set_device(device: int, pad_name: String) -> void:
	_bound_id = device
	_bound_name = pad_name
	_bound_side = _joycon_side(pad_name)
	_ignored.erase(device)
	reset_blade()
	devices_changed.emit(get_devices())
	device_changed.emit(device, pad_name)

func add_test_device(device: int, pad_name: String) -> void:
	if device >= 0 and _bound_id < 0:
		_set_device(device, pad_name)

## Test/debug hook: pretend the OS detected ANOTHER controller while playing.
## It must stay in _ignored and never appear in get_devices() or emit slashes.
func simulate_foreign_device(device: int, name: String) -> void:
	if device < 0 or device == _bound_id:
		return
	_ignored[device] = name
	devices_changed.emit(get_devices())

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and is_bound_device(device):
		controller_lost.emit()
	_refresh_joypad()
