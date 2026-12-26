## JoyFruit unified HUD, drawn through ArcadeTheme's Design System primitives.
## Screens: home, Joy-Con connect (three step cards), in-game HUD, game over, pause.
## Single-controller rule: only the bound Joy-Con's menu/pause input is accepted.
class_name GameHud
extends Node2D

@export var slicer_path: NodePath
@export var mouse_provider_path: NodePath
@export var gamepad_provider_path: NodePath
@export var sound_bank_path: NodePath

const SETTING_KEYS: Array[Key] = [KEY_B, KEY_V, KEY_J]
const SETTINGS_PATH: String = "user://joyfruit_settings.cfg"
const SAVE_PATH: String = "user://joyfruit_best.cfg"
const DESIGN: Vector2 = Vector2(1920.0, 1080.0)
const INPUT_MOUSE: int = 0
const INPUT_GAMEPAD: int = 1
const OVERLAY_NONE: int = 0
const OVERLAY_SETTINGS: int = 1
const OVERLAY_GUIDE: int = 2
const OVERLAY_TROUBLESHOOT: int = 3

const INK := Color("092553")
const CREAM := Color("fff9df")
const YELLOW := Color("ffdb32")
const CORAL := Color("ff6141")
const PAIR := preload("res://games/fruit/assets/textures/joycon_pair.svg")
const POSTER := preload("res://games/fruit/assets/textures/poster.png")
const MODES := ["海岛冒险", "自由畅切", "追浪挑战"]
const HOME_MODES := [FruitSlicer.Mode.SURF, FruitSlicer.Mode.CLASSIC, FruitSlicer.Mode.ZEN]
var _home_choice := 0
const RECORDS := ["classic", "zen", "surf"]
var _clock := 0.0
var _pointer := Vector2.ZERO
var _records := [0, 0, 0]
var _score: int = 0
var _best: int = 0
var _best_at_start: int = 0
var _is_new_best: bool = false
var _state: int = 0
var _paused: bool = false
var _lives: int = 3
var _last_mode: int = 0
var _score_pulse: float = 0.0
var _banner_text: String = ""
var _banner_timer: float = 0.0
var _font: Font = ThemeDB.fallback_font
var _zh: bool = false
var _slicer: FruitSlicer = null
signal return_requested
var simulation := false
var _setting_row := 0
var _stick_down := false
var _input_mode: int = INPUT_GAMEPAD
var _mouse_provider: VirtualInputProvider = null
var _gamepad_provider: SwitchGamepadProvider = null
var _sound_bank: SoundBank = null
var _device_name: String = ""
var _device_connected: bool = false
var _devices: Array = []  ## Always 0 or 1 device: {id, name, player}
var _bound_side: String = ""
var _pad_test_text: String = ""
var _pad_test_timer: float = 0.0
var _overlay: int = OVERLAY_NONE
var _hint_text: String = ""
var _hint_timer: float = 0.0
var _draw_scale: float = 1.0
var _draw_origin: Vector2 = Vector2.ZERO

func _ready() -> void:
	_font = _load_font()
	_zh = _font != ThemeDB.fallback_font
	simulation = get_parent().get_meta("simulation", false)
	if simulation:
		_input_mode = INPUT_MOUSE
		save_scores = false
	else:
		_load_best()
	_mouse_provider = get_node_or_null(mouse_provider_path) as VirtualInputProvider
	_gamepad_provider = get_node_or_null(gamepad_provider_path) as SwitchGamepadProvider
	_sound_bank = get_node_or_null(sound_bank_path) as SoundBank
	if _gamepad_provider != null:
		_gamepad_provider.controller_lost.connect(_on_controller_lost)
		_device_name = _gamepad_provider.get_device_name()
		_device_connected = not _device_name.is_empty()
		_devices = _gamepad_provider.get_devices()
		_bound_side = _gamepad_provider.get_bound_side()
		if not _gamepad_provider.devices_changed.is_connected(_on_devices_changed):
			_gamepad_provider.devices_changed.connect(_on_devices_changed)
	_apply_input_mode()
	_slicer = get_node_or_null(slicer_path) as FruitSlicer
	if _slicer == null:
		push_warning("GameHud: no FruitSlicer at path; HUD passive.")
		return
	_slicer.score_changed.connect(_on_score_changed)
	if not simulation: _load_preferences()
	_slicer.lives_changed.connect(_on_lives_changed)
	_slicer.run_started.connect(_on_run_started)
	_slicer.run_paused.connect(_on_pause_changed.bind(true))
	_slicer.run_resumed.connect(_on_pause_changed.bind(false))
	_slicer.run_ended.connect(_on_run_ended)
	_slicer.run_aborted.connect(_on_run_aborted)
	_slicer.special_activated.connect(_on_special_activated)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _slicer != null:
		_pause()

func _on_controller_lost() -> void:
	if _input_mode == INPUT_GAMEPAD:
		_close_overlay()
		_pause()

func _process(delta: float) -> void:
	if not _paused and not _slicer.reduced_motion:
		_clock += delta
	_pointer = _design_point(get_viewport().get_mouse_position(), get_viewport_rect().size) if simulation else Vector2(-1,-1)
	_score_pulse = maxf(0.0, _score_pulse - delta * 5.5)
	_banner_timer = maxf(0.0, _banner_timer - delta)
	_pad_test_timer = maxf(0.0, _pad_test_timer - delta)
	_hint_timer = maxf(0.0, _hint_timer - delta)
	queue_redraw()

# ---------------------------------------------------------------- input ----

func _unhandled_input(event: InputEvent) -> void:
	if _slicer == null:
		return
	if (event is InputEventKey or event is InputEventMouse) and _input_mode != INPUT_MOUSE:
		return
	if event is InputEventJoypadMotion:
		if not _gamepad_provider.is_bound_device(event.device) or _overlay != OVERLAY_SETTINGS: return
		if event.axis in [JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y]:
			if absf(event.axis_value) < 0.35: _stick_down = false
			elif absf(event.axis_value) > 0.7 and not _stick_down:
				_setting_row = posmod(_setting_row + (1 if event.axis_value > 0 else -1), SETTING_KEYS.size())
				_stick_down = true
		return
	if event is InputEventJoypadButton:
		if _input_mode != INPUT_GAMEPAD or not event.pressed or not _pad_event_allowed(event): return
		if _bound_side == "L":
			event = event.duplicate()
			event.button_index = {JOY_BUTTON_DPAD_RIGHT: JOY_BUTTON_A, JOY_BUTTON_DPAD_LEFT: JOY_BUTTON_B,
				JOY_BUTTON_DPAD_UP: JOY_BUTTON_X, JOY_BUTTON_DPAD_DOWN: JOY_BUTTON_Y}.get(event.button_index,event.button_index)
	if _paused:
		_handle_pause_input(event)
		return
	if event is InputEventJoypadButton:
		var pad: InputEventJoypadButton = event as InputEventJoypadButton
		if _overlay != OVERLAY_NONE:
			match pad.button_index:
				JOY_BUTTON_B, JOY_BUTTON_Y: _close_overlay()
				JOY_BUTTON_DPAD_UP: _setting_row = posmod(_setting_row - 1, SETTING_KEYS.size())
				JOY_BUTTON_DPAD_DOWN: _setting_row = posmod(_setting_row + 1, SETTING_KEYS.size())
				JOY_BUTTON_A:
					if _overlay == OVERLAY_SETTINGS: _toggle_setting(SETTING_KEYS[_setting_row])
					else: _close_overlay()
			get_viewport().set_input_as_handled()
			return
		# Immediate key feedback: the connect card shows the detected button.
		_pad_test_text = ("已响应：" if _zh else "RESPONDED: ") + _button_name(pad.button_index)
		_pad_test_timer = 1.6
		if _state == 0:
			if pad.button_index == JOY_BUTTON_B:
				return_requested.emit()
			elif pad.button_index in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
				_open_overlay(OVERLAY_TROUBLESHOOT)
			elif pad.button_index == JOY_BUTTON_Y:
				_open_overlay(OVERLAY_GUIDE)
			elif pad.button_index in [JOY_BUTTON_START, JOY_BUTTON_BACK]:
				_open_overlay(OVERLAY_SETTINGS)
			elif not _device_connected:
				_flash_hint(_text("尚未检测到手柄，请先在电脑上完成蓝牙连接", "CONNECT THE JOY-CON OVER BLUETOOTH FIRST"))
			elif pad.button_index == JOY_BUTTON_A:
				_slicer.start_run(FruitSlicer.Mode.SURF)
			elif pad.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
				_slicer.start_run(FruitSlicer.Mode.CLASSIC)
			elif pad.button_index == JOY_BUTTON_X:
				_slicer.start_run(FruitSlicer.Mode.ZEN)
			get_viewport().set_input_as_handled()
		elif _state == 1:
			if pad.button_index in [JOY_BUTTON_START, JOY_BUTTON_BACK]:
				_pause()
			elif pad.button_index == JOY_BUTTON_Y:
				_gamepad_provider.reset_blade()
			get_viewport().set_input_as_handled()
		elif _state == 2:
			if pad.button_index == JOY_BUTTON_B:
				_slicer.abort_to_title()
			elif pad.button_index == JOY_BUTTON_A:
				_slicer.start_run(_last_mode)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and _state == 0 and _overlay == OVERLAY_NONE:
		var point := _design_point(event.position, get_viewport_rect().size)
		var rects := _home_button_rects()
		for i in HOME_MODES.size():
			if rects[i].has_point(point):
				_home_choice = i
				break
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
			return
		var viewport: Vector2 = get_viewport_rect().size
		var mp: Vector2 = _design_point(mb.position, viewport)
		if _overlay != OVERLAY_NONE:
			if _overlay_close_rect().has_point(mp) or _overlay_ok_rect().has_point(mp):
				_close_overlay()
			elif _overlay == OVERLAY_SETTINGS:
				for i in SETTING_KEYS.size():
					if _overlay_row_rect(i).has_point(mp):
						_toggle_setting(SETTING_KEYS[i])
			get_viewport().set_input_as_handled()
			return
		if _state == 0:
			_home_click(mp)
			get_viewport().set_input_as_handled()
		elif _state == 1 and _pause_hint_rect(DESIGN).has_point(mp):
			_pause()
			get_viewport().set_input_as_handled()
		elif _state == 2:
			var choices := _pause_button_rects(DESIGN)
			if choices[0].has_point(mp):
				_slicer.start_run(_last_mode)
			elif choices[1].has_point(mp):
				_slicer.abort_to_title()
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode in SETTING_KEYS and _overlay in [OVERLAY_NONE, OVERLAY_SETTINGS]:
		_toggle_setting(key.keycode)
		get_viewport().set_input_as_handled()
		return
	if _overlay != OVERLAY_NONE:
		if key.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_H, KEY_O]:
			_close_overlay()
		get_viewport().set_input_as_handled()
		return
	if _state == 0:
		if key.keycode == KEY_ESCAPE:
			return_requested.emit()
		elif key.keycode == KEY_H:
			_open_overlay(OVERLAY_GUIDE)
		elif key.keycode == KEY_O:
			_open_overlay(OVERLAY_SETTINGS)
		elif key.keycode == KEY_C:
			_slicer.start_run(FruitSlicer.Mode.CLASSIC)
		elif key.keycode == KEY_Z:
			_slicer.start_run(FruitSlicer.Mode.ZEN)
		elif key.keycode in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
			var delta := -1 if key.keycode in [KEY_UP, KEY_LEFT] else 1
			_home_choice = posmod(_home_choice + delta, HOME_MODES.size())
			get_viewport().set_input_as_handled()
		elif key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_slicer.start_run(HOME_MODES[_home_choice])
	elif _state == 1:
		if key.keycode in [KEY_ESCAPE, KEY_P]:
			_pause()
		elif key.keycode == KEY_R:
			_gamepad_provider.reset_blade()
	elif _state == 2 and key.keycode in [KEY_Q, KEY_ESCAPE]:
		_slicer.abort_to_title()
	elif _state == 2 and (key.keycode == KEY_SPACE or key.keycode == KEY_R or key.keycode == KEY_ENTER):
		_slicer.start_run(_last_mode)

## Hard single-controller gate for menu/pause input. Real hardware events carry
## their device id. Reject unbound and synthetic wildcard devices.
func _pad_event_allowed(event: InputEventJoypadButton) -> bool:
	if _gamepad_provider == null:
		return false
	if event.device < 0:
		return false
	var bound: int = _gamepad_provider.get_bound_device_id()
	return bound >= 0 and event.device == bound

func _flash_hint(text: String) -> void:
	_hint_text = text
	_hint_timer = 2.4

func _home_click(mp: Vector2) -> void:
	var buttons := _home_button_rects()
	for i in HOME_MODES.size():
		if buttons[i].has_point(mp):
			_home_choice = i
			_slicer.start_run(HOME_MODES[i])
			return
	if buttons[3].has_point(mp):
		_open_overlay(OVERLAY_TROUBLESHOOT)
	elif _tools(0).has_point(mp):
		_open_overlay(OVERLAY_GUIDE)
	elif _tools(1).has_point(mp):
		_open_overlay(OVERLAY_SETTINGS)

func _open_overlay(kind: int) -> void:
	_sound_bank.menu_pop()
	_setting_row = 0
	_stick_down = false
	_overlay = kind

func _close_overlay() -> void:
	if _overlay != OVERLAY_NONE:
		_sound_bank.menu_pop(true)
	_overlay = OVERLAY_NONE

## Pause menu owns all input: A/start/space/Esc = resume, B/X/Q = main menu.
## Joypad events from any device other than the bound Joy-Con are ignored.
func _handle_pause_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var pad: InputEventJoypadButton = event as InputEventJoypadButton
		if pad.button_index in [JOY_BUTTON_A, JOY_BUTTON_START, JOY_BUTTON_BACK]:
			_resume()
		elif pad.button_index == JOY_BUTTON_B or pad.button_index == JOY_BUTTON_X:
			_to_title()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
			return
		var mp: Vector2 = _design_point(mb.position, get_viewport_rect().size)
		var buttons: Array = _pause_button_rects(DESIGN)
		if (buttons[0] as Rect2).has_point(mp):
			_resume()
		elif (buttons[1] as Rect2).has_point(mp):
			_to_title()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if not key.pressed or key.echo:
			return
		if key.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE, KEY_P]:
			_resume()
		elif key.keycode == KEY_Q or key.keycode == KEY_R:
			_to_title()
		get_viewport().set_input_as_handled()

func _set_providers_paused(value: bool) -> void:
	if _mouse_provider != null:
		_mouse_provider.paused = value
		if not value:
			_mouse_provider.reset_tracking()
	if _gamepad_provider != null:
		_gamepad_provider.motion.cancel()
		_gamepad_provider.paused = value

func _on_pause_changed(value: bool) -> void:
	_paused = value
	_set_providers_paused(value)

func set_guide_open(value: bool) -> void:
	if value: _pause()
	_set_providers_paused(value or _paused)

func _pause() -> void:
	_slicer.pause()

func _resume() -> void:
	if _input_mode == INPUT_GAMEPAD and not _device_connected:
		return
	_slicer.resume()

func _to_title() -> void:
	if _paused:
		_slicer.abort_to_title()

func _on_run_aborted() -> void:
	_on_pause_changed(false)
	_gamepad_provider.surf = false
	_mouse_provider.surf = false
	_state = 0

func get_input_mode() -> int:
	return _input_mode

func _set_input_mode(mode: int) -> void:
	if mode == INPUT_MOUSE and not simulation: return
	if mode == _input_mode:
		return
	_sound_bank.menu_pop(mode == INPUT_MOUSE)
	_input_mode = mode
	_close_overlay()
	_apply_input_mode()

func _apply_input_mode() -> void:
	if _mouse_provider != null:
		_mouse_provider.enabled = (_input_mode == INPUT_MOUSE)
		if not _mouse_provider.enabled:
			_mouse_provider.reset_tracking()
	if _gamepad_provider != null:
		_gamepad_provider.enabled = (_input_mode == INPUT_GAMEPAD)
		_gamepad_provider.motion.keyboard = _mouse_provider.enabled
		_gamepad_provider.reset_blade()

func _on_device_changed(device_id: int, device_name: String) -> void:
	_device_connected = device_id >= 0
	_device_name = device_name

func _on_devices_changed(devices: Array) -> void:
	# Exactly one status row: never render a player slot for another controller.
	_devices = devices
	_device_connected = devices.size() > 0
	_device_name = str(devices[0]["name"]) if devices.size() > 0 else ""
	_bound_side = _gamepad_provider.get_bound_side() if _gamepad_provider != null else ""

func _button_name(index: int) -> String:
	match index:
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_START: return "START"
		JOY_BUTTON_LEFT_SHOULDER: return "L"
		JOY_BUTTON_RIGHT_SHOULDER: return "R"
		JOY_BUTTON_DPAD_UP: return "↑"
		JOY_BUTTON_DPAD_DOWN: return "↓"
		JOY_BUTTON_DPAD_LEFT: return "←"
		JOY_BUTTON_DPAD_RIGHT: return "→"
		_: return "BUTTON %d" % index

# --------------------------------------------------------------- layout ----
# Single 8pt grid in the 1920x1080 design space:
#   safe margin X = 96, top bar = 96, content bottom = 1000,
#   column gap = 48, card radius = 26, button height = 72..116.
# Drawing and hit testing share these exact rects.

const MARGIN_X: float = 96.0
const GRID: float = 8.0

func _scale_for(viewport: Vector2) -> float:
	return minf(viewport.x / DESIGN.x, viewport.y / DESIGN.y)

func _origin_for(viewport: Vector2) -> Vector2:
	return (viewport - DESIGN * _scale_for(viewport)) * 0.5

func _design_point(pos: Vector2, viewport: Vector2) -> Vector2:
	return (pos - _origin_for(viewport)) / _scale_for(viewport)

func _input_selector_rects(_viewport: Vector2) -> Array:
	return [_back_button_rect(), _home_button_rects()[3]]

func _pad_choice(i: int) -> Rect2:
	return Rect2(190 + i * 1180, 796, 360, 112)

func _pairing_card_rect(_viewport: Vector2) -> Rect2:
	return Rect2(MARGIN_X, 216.0, DESIGN.x - MARGIN_X * 2.0, 528.0)

func _step_card_rect(index: int) -> Rect2:
	var w: float = 544.0
	var gap: float = 48.0
	return Rect2(MARGIN_X + float(index) * (w + gap), 216.0, w, 528.0)

func _start_button_rect() -> Rect2:
	return Rect2(620.0, 796.0, 680.0, 112.0)

func _help_link_rect() -> Rect2:
	return Rect2(752.0, 936.0, 416.0, 56.0)

func _back_button_rect() -> Rect2:
	return Rect2(MARGIN_X, 36.0, 64.0, 64.0)

func _home_badge_rect() -> Rect2:
	return Rect2(DESIGN.x - MARGIN_X - 230.0, 36.0, 230.0, 64.0)

func _home_button_rects() -> Array[Rect2]:
	return [Rect2(158, 566, 674, 136), Rect2(158, 735, 323, 99),
		Rect2(509, 735, 323, 99), Rect2(158, 880, 282, 78)]

func _tools(index: int) -> Rect2:
	return Rect2(464 + index * 196, 880, 172, 78)

func _pause_button_rects(_viewport: Vector2) -> Array[Rect2]:
	return [Rect2(561, 734, 396, 104), Rect2(993, 734, 366, 104)]

func _pause_hint_rect(_viewport: Vector2) -> Rect2:
	return Rect2(1674, 46, 192, 76)

func _guide_row(index: int) -> Rect2:
	return Rect2(283, 240 + index * 196, 1354, 172)

func _overlay_close_rect() -> Rect2:
	if _overlay == OVERLAY_GUIDE:
		return Rect2(1570, 121, 76, 76)
	return Rect2(1432.0, 162.0, 64.0, 64.0)

func _overlay_rect() -> Rect2:
	if _overlay == OVERLAY_GUIDE:
		return Rect2(218, 64, 1484, 940)
	return Rect2(380.0, 130.0, 1160.0, 820.0)

func _overlay_ok_rect() -> Rect2:
	if _overlay == OVERLAY_GUIDE:
		return Rect2(1283, 843, 350, 92)
	return Rect2(800.0, 792.0, 320.0, 76.0)

func _overlay_row_rect(index: int) -> Rect2:
	return Rect2(436.0, 326.0 + float(index) * 132.0, 1048.0, 106.0)

# ------------------------------------------------------------- helpers ----

func _text(zh: String, en: String) -> String:
	return zh if _zh else en

func _label(text: String, x: float, y: float, size: float, fill: Color, outline: Color = ArcadeTheme.OUTLINE, width: float = 4.0) -> void:
	ArcadeTheme.label(self, _font, text, x, y, size, fill, outline, width)

func _label_c(text: String, y: float, size: float, fill: Color, outline: Color = ArcadeTheme.OUTLINE, width: float = 4.0) -> void:
	ArcadeTheme.label_centered_x(self, _font, text, DESIGN.x * 0.5, y, size, fill, outline, width)

## Single-line text perfectly centered in a button / pill / badge / chip.
func _label_mid(text: String, rect: Rect2, size: float, fill: Color, outline: Color = ArcadeTheme.OUTLINE, width: float = 4.0, inset_x: float = ArcadeTheme.BUTTON_PAD_X) -> void:
	ArcadeTheme.label_in(self, _font, text, rect, size, fill, outline, width, inset_x)

func _label_stack(lines: Array[String], rect: Rect2, sizes: Array[float], fills: Array[Color], outlines: Array[Color], widths: Array[float], gap: float = 6.0) -> void:
	ArcadeTheme.label_stack_in(self, _font, lines, rect, sizes, fills, outlines, widths, gap)

func _restore_transform() -> void:
	draw_set_transform(_draw_origin, 0.0, Vector2(_draw_scale, _draw_scale))

func _motion_hint() -> String:
	if not _device_connected:
		return "请连接手柄，连接后静置约一秒"
	if not _gamepad_provider.has_motion_control():
		return _text("未检测到体感，请快速拨动摇杆切割", "NO MOTION SENSOR · FLICK THE STICK TO SLICE")
	if _gamepad_provider.calibration_delayed():
		return _text("校准未完成，请按 Y 后静置手柄 1 秒", "PRESS Y AND HOLD STILL FOR 1 SECOND")
	if not _gamepad_provider.motion.calibrated:
		return _text("请静置手柄 1 秒进行校准", "HOLD STILL FOR 1 SECOND TO CALIBRATE")
	return _text("校准完成 · 追浪直接挥动，其他模式用摇杆瞄准", "CALIBRATED · AIM WITH STICK AND SWING")

func _draw_connect() -> void:
	_caption("Joy-Con  体感模式", 960, 88, 64, CREAM, 9)
	_caption("扣好腕带，竖握一只手柄，按键朝向自己，静置约 1 秒", 960, 168, 31, Color.WHITE, 5)
	_caption("B   回大厅", 208, 88, 31, CREAM, 5)
	for i in 3:
		_draw_step_card(i, _clock)
	_button(_start_button_rect(), "A    追浪挑战" if _device_connected else "等待连接 Joy-Con…", YELLOW if _device_connected else CREAM, 44)
	if _device_connected:
		_button(_pad_choice(0), "L / R   海岛冒险", CREAM, 34)
		_button(_pad_choice(1), "X   自由畅切", CREAM, 34)
	_button(_help_link_rect(), "Y   玩法指南", CREAM, 28)
	_caption(_hint_text if _hint_timer > 0 else _motion_hint(), 960, 1040, 30, Color.WHITE, 5)

func _draw_step_card(index: int, t: float) -> void:
	var card: Rect2 = _step_card_rect(index)
	ArcadeTheme.card(self, card, 26.0)
	ArcadeTheme.number_badge(self, card.position + Vector2(62.0, 62.0), 34.0, index + 1, _font)
	var titles: Array[String] = _text_array([
		"准备手柄", "进入配对模式", "在电脑上连接",
	], ["GET A JOY-CON", "PAIRING MODE", "CONNECT ON MAC"])
	var title_rect: Rect2 = Rect2(card.position.x + 112.0, card.position.y + 40.0, card.size.x - 136.0, 56.0)
	var title_size: float = ArcadeTheme.fit_text(_font, titles[index], title_rect.size.x, 38.0)
	_label(titles[index], title_rect.position.x, title_rect.position.y + (title_rect.size.y - title_size) * 0.5, title_size, ArcadeTheme.TEXT, ArcadeTheme.OUTLINE, 4.0)
	# Illustration area: fixed band shared by all three cards.
	var art: Rect2 = Rect2(card.position.x + 24.0, card.position.y + 116.0, card.size.x - 48.0, 244.0)
	match index:
		0: _draw_card1_joycons(art, t)
		1: _draw_card2_sync(art, t)
		2: _draw_card3_bluetooth(art)
	var captions: Array[String] = _text_array([
		"取下一个 Joy-Con 手柄\n（左右均可，挥动即切）",
		"长按侧边的 SYNC 按钮\n约 3–5 秒，直到指示灯闪烁",
		"打开电脑蓝牙，连接\n「Joy-Con」",
	], [
		"Take ONE Joy-Con\n(left or right, either works)",
		"Hold the side SYNC button\nfor 3–5s until the LEDs flash",
		"Open Mac Bluetooth and\nconnect \"Joy-Con\"",
	])
	var lines: PackedStringArray = captions[index].split("\n")
	var cap_lines: Array[String] = []
	var cap_sizes: Array[float] = []
	var cap_fills: Array[Color] = []
	var cap_outlines: Array[Color] = []
	var cap_widths: Array[float] = []
	for line in lines:
		cap_lines.append(line)
		cap_sizes.append(27.0)
		cap_fills.append(ArcadeTheme.TEXT_SUB)
		cap_outlines.append(ArcadeTheme.OUTLINE)
		cap_widths.append(3.0)
	_label_stack(
		cap_lines,
		Rect2(card.position.x + ArcadeTheme.BUTTON_PAD_X, card.position.y + 376.0, card.size.x - ArcadeTheme.BUTTON_PAD_X * 2.0, 120.0),
		cap_sizes, cap_fills, cap_outlines, cap_widths, 7.0
	)

## 图集中两只手柄各占一半，统一按高度等比缩放，保留透明边距。
func _joycon_icon(center: Vector2, height: float, right: bool) -> void:
	var size := PAIR.get_size()
	var cell := Vector2(size.x * 0.5, size.y)
	var target := cell * (height / cell.y)
	var source := Rect2(Vector2(cell.x if right else 0.0, 0.0), cell)
	draw_texture_rect_region(PAIR, Rect2(center - target * 0.5, target), source)

func _draw_card1_joycons(art: Rect2, t: float) -> void:
	var center := art.get_center()
	var bob := sin(t * 1.4) * 4.0
	_joycon_icon(center + Vector2(-58, bob), 236, false)
	_joycon_icon(center + Vector2(58, -bob), 236, true)

func _draw_card2_sync(art: Rect2, t: float) -> void:
	var center := art.position + art.size * Vector2(0.58, 0.53)
	var tilt := -0.22
	draw_set_transform(_draw_origin + center * _draw_scale, tilt, Vector2(_draw_scale, _draw_scale))
	_joycon_icon(Vector2.ZERO, 234, true)
	# 右手柄的侧轨位于左边。
	var sync := Vector2(-35, -8)
	var pulse: float = 0.5 + 0.5 * sin(t * 3.4)
	draw_circle(sync, 10.0 + 4.0 * pulse, Color(1.0, 0.85, 0.25, 0.35 + 0.3 * pulse))
	draw_circle(sync, 7.0, ArcadeTheme.GOLD)
	_restore_transform()
	# SYNC callout parked in the top-left of the art band with a clean elbow leader.
	var label_rect: Rect2 = Rect2(art.position.x + 8.0, art.position.y + 8.0, 156.0, 54.0)
	var sync_world: Vector2 = center + sync.rotated(tilt)
	var elbow: Vector2 = Vector2(label_rect.end.x + 24.0, label_rect.end.y - 4.0)
	draw_line(Vector2(label_rect.end.x - 12.0, label_rect.end.y - 4.0), elbow, ArcadeTheme.GOLD, 3.0, true)
	draw_line(elbow, sync_world, ArcadeTheme.GOLD, 3.0, true)
	ArcadeTheme.pill(self, label_rect, Color(0.10, 0.10, 0.24, 0.95), ArcadeTheme.GOLD, 2.0)
	_label_mid("SYNC", label_rect, 28.0, ArcadeTheme.GOLD, Color(0.20, 0.10, 0.02), 3.0, 6.0)

## Card 3: one Bluetooth status row only (single Joy-Con, never a player list).
func _draw_card3_bluetooth(art: Rect2) -> void:
	var panel: Rect2 = Rect2(art.position.x + 12.0, art.position.y + 10.0, art.size.x - 24.0, 204.0)
	ArcadeTheme.gradient_round(self, panel, 18.0, Color(0.93, 0.95, 0.99), Color(0.82, 0.85, 0.94), Color(0.62, 0.66, 0.80), 2.0)
	# Header row: Bluetooth glyph + label on the left, toggle on the right.
	var icon_c: Vector2 = Vector2(panel.position.x + 44.0, panel.position.y + 46.0)
	draw_circle(icon_c, 22.0, Color(0.16, 0.55, 0.95))
	draw_line(icon_c + Vector2(0.0, -14.0), icon_c + Vector2(10.0, -2.0), Color.WHITE, 3.5, true)
	draw_line(icon_c + Vector2(10.0, -2.0), icon_c + Vector2(-10.0, 14.0), Color.WHITE, 3.5, true)
	draw_line(icon_c + Vector2(-10.0, -2.0), icon_c + Vector2(10.0, 14.0), Color.WHITE, 3.5, true)
	draw_line(icon_c + Vector2(0.0, -14.0), icon_c + Vector2(0.0, 14.0), Color.WHITE, 2.5, true)
	var dark: Color = Color(0.10, 0.12, 0.22)
	ArcadeTheme.label(self, _font, _text("蓝牙", "BLUETOOTH"), panel.position.x + 82.0, panel.position.y + 35.0, 26.0, dark, dark, 1.0)
	ArcadeTheme.toggle(self, Rect2(panel.end.x - 98.0, panel.position.y + 28.0, 72.0, 40.0), true)
	draw_line(Vector2(panel.position.x + 20.0, panel.position.y + 96.0), Vector2(panel.end.x - 20.0, panel.position.y + 96.0), Color(0.70, 0.73, 0.83), 2.0, true)
	# One device row: icon, name (auto-fit) and right-aligned status.
	_joycon_icon(panel.position + Vector2(42, 148), 72, _bound_side == "R")
	var status: String = _text("已连接", "CONNECTED") if _device_connected else _text("未连接", "NOT CONNECTED")
	var status_col: Color = Color(0.06, 0.62, 0.30) if _device_connected else Color(0.55, 0.57, 0.66)
	var sw: float = _font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24.0).x
	var name_x: float = panel.position.x + 76.0
	var name_max: float = panel.end.x - 28.0 - sw - 16.0 - name_x
	var name: String = _device_name if _device_connected and not _device_name.is_empty() else "Joy-Con"
	var name_size: float = ArcadeTheme.fit_text(_font, name, name_max, 26.0)
	var side: String = ""
	if _device_connected:
		side = " (L)" if _bound_side == "L" else (" (R)" if _bound_side == "R" else "")
	var name_y: float = panel.position.y + (124.0 if side != "" else 136.0)
	ArcadeTheme.label(self, _font, name, name_x, name_y, name_size, dark, dark, 1.0)
	ArcadeTheme.label(self, _font, status, panel.end.x - 28.0 - sw, panel.position.y + 137.0, 24.0, status_col, status_col, 1.0)
	if side != "":
		ArcadeTheme.label(self, _font, side, name_x, panel.position.y + 156.0, 20.0, Color(0.35, 0.38, 0.50), Color(0.35, 0.38, 0.50), 1.0)

## 所有说明文字都先测量再绘制，避免字体回退时挤到旁边的列。
func _line(value: String, rect: Rect2, size: int, tint: Color = INK) -> void:
	var px := int(ArcadeTheme.fit_text(_font, value, rect.size.x, size))
	var baseline := rect.get_center().y + (_font.get_ascent(px) - _font.get_descent(px)) / 2
	draw_string(_font, Vector2(rect.position.x, baseline), value, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x, px, tint)

func _draw_guide() -> void:
	_panel(_overlay_rect())
	_caption("玩法指南", 960, 158, 65)
	_caption("×", _overlay_close_rect().get_center().x, _overlay_close_rect().get_center().y, 52)
	var rules := ["45 秒 · 每浪一刀，金圈双倍", "三颗心 · 避开炸弹，漏果不扣心", "60 秒 · 没有炸弹，尽情连切"]
	var fruit := [0, 15, 1]
	var colors := [Color("ffedab"), Color("ffe1ca"), Color("cff3ea")]
	var order := [FruitSlicer.Mode.SURF, FruitSlicer.Mode.CLASSIC, FruitSlicer.Mode.ZEN]
	for i in 3:
		var row := _guide_row(i)
		var y := row.position.y
		_box(row, colors[i], 34)
		var icon := Rect2(row.position.x + 30, y + 34, 105, 105)
		draw_texture_rect_region(FruitSlicer.ATLAS, icon, FruitSlicer.REGIONS[fruit[i]])
		_line(MODES[order[i]], Rect2(466, y + 23, 485, 61), 47)
		_line(rules[i], Rect2(466, y + 89, 485, 54), 30)
		draw_line(Vector2(970, y + 30), Vector2(970, y + 142), Color(INK, 0.18), 3)
		var control := "水果入圈时轻挥，无需瞄准" if i == 0 else "摇杆瞄准，挥动切割"
		_line(control, Rect2(1020, y + 56, 575, 60), 35)
	_line("＋ / −  暂停      Y  回中      B  返回", Rect2(319, 848, 850, 86), 33)
	_button(_overlay_ok_rect(), "知道了", YELLOW, 38)

func _text_array(zh: Array[String], en: Array[String]) -> Array[String]:
	return zh if _zh else en

func _box(r: Rect2, fill: Color, radius: float, edge: float = 0.0) -> void:
	ArcadeTheme.gradient_round(self, r, radius, fill, fill, INK, edge * 0.5)

func _caption(value: String, x: float, y: float, size: int, color: Color = INK, outline: int = 0) -> void:
	var width := _font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(x - width * 0.5, y + (_font.get_ascent(size) - _font.get_descent(size)) * 0.5)
	if outline > 0:
		draw_string_outline(_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
	draw_string(_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _button(r: Rect2, title: String, fill: Color, size: int, shortcut: String = "") -> void:
	var hover := r.has_point(_pointer) and (_overlay == OVERLAY_NONE or r == _overlay_ok_rect())
	var rise := -5.0 if hover and not _slicer.reduced_motion else 0.0
	var radius := r.size.y * 0.45
	_box(Rect2(r.position + Vector2(0, 9), r.size), INK, radius)
	r.position.y += rise
	_box(r, fill.lightened(0.24) if hover else fill, radius, 6)
	var c := r.get_center()
	if shortcut != "":
		var w := 124 if shortcut.length() > 1 else 54
		var key := Rect2(r.end.x - w - 28, c.y - 27, w, 54)
		_box(key, INK, 22)
		_caption(shortcut, key.get_center().x, c.y, 28, Color.WHITE)
		c.x -= (w + 12) * 0.5
	_caption(title, c.x, c.y - 1, size)

func _spark(p: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(p + Vector2.from_angle(i * PI / 4) * radius * (1.0 if i % 2 == 0 else 0.25))
	draw_colored_polygon(points, Color.WHITE)

func _draw_home() -> void:
	var margin := _draw_origin / _draw_scale
	draw_rect(Rect2(-margin, DESIGN + margin * 2.0), INK)
	draw_texture_rect(POSTER, Rect2(Vector2.ZERO, DESIGN), false)
	if not _slicer.reduced_motion:
		for i in 12:
			var phase := _clock * 2.4 + i * 7.3
			_spark(Vector2(918 + (i * 343) % 976, 115 + (i * 211) % 906 - 14 * sin(phase)), 1 + 22 * pow(maxf(0, cos(phase)), 4))
	var buttons := _home_button_rects()
	var choice := _home_choice if _input_mode == INPUT_MOUSE else 0
	_button(buttons[0], "追浪挑战", YELLOW if choice == 0 else CREAM, 66, "→" if _bound_side == "L" else "A")
	var c := Vector2(247, 634)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-17, -29), c + Vector2(28, 0), c + Vector2(-17, 29)]), INK)
	_button(buttons[1], "海岛冒险", YELLOW if choice == 1 else CREAM, 43, "L" if _bound_side == "L" else "R")
	_button(buttons[2], "自由畅切", YELLOW if choice == 2 else CREAM, 43, "↑" if _bound_side == "L" else "X")
	_button(buttons[3], "按摇杆 · 连接帮助", Color("82eff5"), 27)
	_button(_tools(0), "玩法", CREAM, 28, "↓" if _bound_side == "L" else "Y")
	_button(_tools(1), "设置", CREAM, 28, "−" if _bound_side == "L" else "＋")
	var hint := "← 回大厅    ·    摇杆选择设置项" if _bound_side == "L" else "B 回大厅    ·    ＋ / − 设置"
	_caption(_hint_text if _hint_timer > 0 else hint, 493, 1020, 30, CREAM, 6)

func _draw_play_hud() -> void:
	var game := _slicer
	var surf := game._mode == FruitSlicer.Mode.SURF
	var classic := game._mode == FruitSlicer.Mode.CLASSIC
	_box(Rect2(52, 40, 365, 105), INK, 48)
	_caption("得分", 129, 91, 32, CREAM)
	_caption(str(_score), 282, 89, int(64 + 10 * _score_pulse), YELLOW)
	var streak := game.current_streak()
	if streak > 1:
		_caption("%d 连击" % streak, 220, 194, 48, YELLOW, 9)
		if not surf:
			draw_line(Vector2(111, 234), Vector2(111 + 218 * game.streak_left / FruitSlicer.STREAK_WINDOW, 234), YELLOW, 9)
	_button(_pause_hint_rect(DESIGN), "Ⅱ  暂停", CREAM, 32)
	if classic:
		_box(Rect2(796, 45, 328, 85), INK, 42)
		for i in 3:
			_caption("♥", 873 + 87 * i, 87, 55, CORAL if i < _lives else Color("44658a"))
	else:
		var duration := SurfWave.DURATION if surf else FruitSlicer.ZEN_DURATION
		var left := maxf(0.0, duration - game._run_time)
		_box(Rect2(698, 43, 524, 92), INK, 46)
		_caption("第 %d / 3 段" % (game.wave.stage + 1) if surf else "自由畅切", 832, 87, 34, CREAM)
		_caption("00:%02d" % ceili(left) if left < 60 else "01:00", 1080, 87, 53, YELLOW if left > 5 else CORAL)
		_box(Rect2(726, 150, 468, 17), INK, 9)
		_box(Rect2(730, 154, 460 * left / duration, 9), YELLOW, 5)
	var pad := _input_mode == INPUT_GAMEPAD
	var prompt := ""
	if surf:
		var wave := game.wave
		var action := "挥动手柄"
		if pad and not _gamepad_provider.has_motion_control():
			action = "快拨摇杆"
		prompt = "看准圆圈，" + action
		if wave.result_left > 0.0:
			prompt = wave.result
		elif not wave.resolved and wave.index >= 0 and absf(wave.offset) <= SurfWave.WINDOW:
			prompt = "现在切！" if wave.index > 1 else action + "！"
		_caption("%02d / 30 浪" % maxi(1, wave.index + 1), 1460, 84, 35, CREAM, 6)
	else:
		if pad or _gamepad_provider.keyboard_aiming:
			var pos := _design_point(_gamepad_provider.get_cursor_position(), get_viewport_rect().size)
			draw_circle(pos, 38, INK, false, 10, true)
			draw_circle(pos, 38, Color.WHITE, false, 5, true)
			draw_circle(pos, 7, YELLOW)
		if game._run_time < 5:
			prompt = _motion_hint() if pad else "瞄准水果，挥动切割"
		var powers := PackedStringArray()
		for pair in [["冰冻", game._freeze_left], ["双倍", game._double_left], ["狂热", game._frenzy_left]]:
			if pair[1] > 0:
				powers.append("%s %d 秒" % [pair[0], ceili(pair[1])])
		if powers.size() > 0:
			prompt = "   ·   ".join(powers)
		if game._crack_timer > 0:
			prompt = "碰到炸弹！  −1"
	if _banner_timer > 0:
		prompt = _banner_text
	if pad and _gamepad_provider.has_motion_control() and not _gamepad_provider.motion.calibrated:
		prompt = _motion_hint()
	if game._mode == FruitSlicer.Mode.SURF and not game.wave.resolved and game.wave.index >= 0:
		var wave := game.wave
		if absf(wave.offset) <= SurfWave.WINDOW:
			var span := (wave.count - 1) * SurfWave.SPACING * 0.5 + 173
			for side in [-1, 1]:
				var anchor := wave.center + Vector2(side * span, 0)
				var toward := Vector2(-side * 35, 0)
				var arrow := PackedVector2Array([anchor - Vector2(0, 29), anchor + toward, anchor + Vector2(0, 29)])
				draw_polyline(arrow, INK, 21, true)
				draw_polyline(arrow, YELLOW, 11, true)
	if not prompt.is_empty():
		var w := _font.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 39).x + 116
		_box(Rect2(960 - w / 2, 928, w, 93), INK, 45)
		_caption(prompt, 960, 973, 39, YELLOW if prompt.ends_with("！") or prompt == "精准 ×2" else Color.WHITE)

func _shade() -> void:
	var margin := _draw_origin / _draw_scale
	draw_rect(Rect2(-margin, DESIGN + margin * 2), Color("041e4daa"))

func _panel(r: Rect2) -> void:
	_shade()
	_box(Rect2(r.position + Vector2(0, 14), r.size), INK, 64)
	_box(r, CREAM, 64, 9)

func _draw_summary() -> void:
	_panel(Rect2(435, 165, 1050, 750))
	var title := "暂停中" if _paused else ("新纪录！" if _is_new_best else "挑战结束")
	_box(Rect2(673, 113, 574, 133), YELLOW, 65, 8)
	_caption(title, 960, 178, 68)
	_caption(MODES[_last_mode], 960, 312, 39)
	_caption("%d 分" % _score, 960, 423, 108, CORAL, 10)
	var surf := _last_mode == FruitSlicer.Mode.SURF
	var items := [["切开水果", _slicer.fruit_total], ["最高连击", _slicer._round.best_combo],
		["精准挥刀" if surf else "用时（秒）", _slicer.wave.perfect_hits if surf else floori(_slicer._run_time)]]
	for i in items.size():
		var x := 658 + 302 * i
		_caption(str(items[i][1]), x, 554, 52)
		_caption(items[i][0], x, 614, 29)
	var hint := "个人最佳   %d 分" % (_best_at_start if _paused else _best)
	if _paused and _input_mode == INPUT_GAMEPAD:
		hint = _motion_hint() if _device_connected else "手柄已断开，请重新连接"
	_caption(hint, 960, 684, 31)
	var buttons := _pause_button_rects(DESIGN)
	var left := _bound_side == "L"
	_button(buttons[0], "继续" if _paused else "再来一局", YELLOW, 42, "→" if left else "A")
	_button(buttons[1], "回首页", Color("8cebef"), 42, "←" if left else "B")

func _draw_overlay() -> void:
	if _overlay == OVERLAY_GUIDE:
		_draw_guide()
		return
	_panel(_overlay_rect())
	var title: String = ["", "游戏设置", "玩法指南", "连接帮助"][_overlay]
	_caption(title, 960, 225, 64)
	_caption("×", 1464, 194, 52)
	if _overlay == OVERLAY_SETTINGS:
		for i in SETTING_KEYS.size():
			var row := _overlay_row_rect(i)
			_box(row, Color("ffedb7") if i == _setting_row or row.has_point(_pointer) else Color("f6e7c6"), 32)
			_caption(["背景音乐", "中文播报", "减弱动效"][i], 690, row.get_center().y, 39)
			var enabled := _setting_enabled(SETTING_KEYS[i])
			_caption("开" if enabled else "关", 1300, row.get_center().y, 36)
			ArcadeTheme.toggle(self, Rect2(1360, row.get_center().y - 22, 88, 44), enabled)
		_caption("摇杆上下选择    → 切换    ← 返回" if _bound_side == "L" else "摇杆上下选择    A 切换    B 返回", 960, 735, 31)
	else:
		_caption("按住手柄侧面 SYNC 键，直到指示灯滚动闪烁。", 960, 350, 35)
		_caption("在系统蓝牙中选择 Joy-Con，回到游戏静置一秒。", 960, 435, 35)
		_caption("按 Y 回中。没有体感数据时，快速拨动摇杆切割。", 960, 520, 35)
		_caption("按 B 返回游戏首页。", 960, 605, 35)
		_caption(_pad_test_text if _pad_test_timer > 0 else _motion_hint(), 960, 702, 32)
	_button(_overlay_ok_rect(), "知道了", YELLOW, 37)


func _on_score_changed(new_score: int) -> void:
	if new_score > _score and not _slicer.reduced_motion:
		_score_pulse = 1.0
	_score = new_score
	if _score > _best:
		_best = _score

func _on_lives_changed(lives: int) -> void:
	_lives = lives

func _on_special_activated(kind: String, _duration: float) -> void:
	_banner_text = {
		"freeze": _text("冰冻时刻!", "FREEZE!"),
		"double": _text("双倍分数!", "DOUBLE SCORE!"),
		"frenzy": _text("水果狂热!", "FRENZY!"),
	}.get(kind, "")
	_banner_timer = 1.6

func _on_run_started() -> void:
	_on_pause_changed(false)
	if _gamepad_provider != null:
		_gamepad_provider.reset_blade()
	_state = 1
	_mouse_provider.surf = _slicer._mode == FruitSlicer.Mode.SURF
	_gamepad_provider.surf = _mouse_provider.surf
	_best = _records[_slicer._mode]
	_best_at_start = _best
	_is_new_best = false
	_score_pulse = 0.0
	_banner_timer = 0.0
	_close_overlay()
	if _slicer != null:
		_last_mode = _slicer.get_status()["mode"] as int

func _on_run_ended(_final_score: int) -> void:
	if _gamepad_provider != null:
		_gamepad_provider.motion.cancel()
	_state = 2
	_is_new_best = _score > _best_at_start and _score > 0
	if _is_new_best and save_scores:
		_save_best()
	_sound_bank.announce_result(_is_new_best)

func _load_font() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["PingFang SC", "Heiti SC", "Microsoft YaHei", "Noto Sans CJK SC", "Arial Unicode MS"])
	font.font_weight = 900
	return font

func _setting_enabled(key: Key) -> bool:
	match key:
		KEY_B: return _sound_bank.is_music_on()
		KEY_V: return _sound_bank.voice_enabled
		_: return _slicer.reduced_motion

func _toggle_setting(key: Key) -> void:
	var enabled: bool = not _setting_enabled(key)
	var name_text: String
	match key:
		KEY_B:
			_sound_bank.toggle_music()
			name_text = _text("背景音乐", "MUSIC")
		KEY_V:
			_sound_bank.voice_enabled = enabled
			name_text = _text("中文播报", "VOICE")
		KEY_J:
			_slicer.reduced_motion = enabled
			name_text = _text("减弱动效", "REDUCE MOTION")
	_sound_bank.menu_pop(not enabled)
	var msg: String = name_text + _text(" 开" if enabled else " 关", " ON" if enabled else " OFF")
	_banner_text = msg
	_banner_timer = 1.0
	_flash_hint(msg)
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("feedback", "music", _sound_bank.is_music_on())
	cfg.set_value("feedback", "voice", _sound_bank.voice_enabled)
	cfg.set_value("feedback", "reduced_motion", _slicer.reduced_motion)
	if not simulation and cfg.save(SETTINGS_PATH) != OK:
		push_warning("Could not save feedback settings")

func _load_preferences() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		if _sound_bank.is_music_on() != cfg.get_value("feedback", "music", true):
			_sound_bank.toggle_music()
		_sound_bank.voice_enabled = cfg.get_value("feedback", "voice", true)
		_slicer.reduced_motion = cfg.get_value("feedback", "reduced_motion", false)

var save_scores := true

func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		for i in RECORDS.size():
			_records[i] = cfg.get_value("record", RECORDS[i], 0)

func _save_best() -> void:
	_records[_last_mode] = _best
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH) and cfg.load(SAVE_PATH) != OK:
		push_warning("无法读取个人纪录")
		return
	cfg.set_value("record", RECORDS[_last_mode], _best)
	if cfg.save(SAVE_PATH) != OK:
		push_warning("无法保存个人纪录")

func _draw() -> void:
	var viewport: Vector2 = get_viewport_rect().size
	_draw_scale = _scale_for(viewport)
	_draw_origin = _origin_for(viewport)
	draw_set_transform(_draw_origin, 0.0, Vector2(_draw_scale, _draw_scale))
	if _state == 0:
		if _input_mode == INPUT_GAMEPAD and not _device_connected:
			_draw_connect()
		else:
			_draw_home()
	elif _state == 2 or _paused:
		_draw_summary()
	else:
		_draw_play_hud()
	if _overlay != OVERLAY_NONE:
		_draw_overlay()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
