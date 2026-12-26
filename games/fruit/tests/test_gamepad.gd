## Isolated verification for input-mode selection, pairing guidance and Switch gamepad play.
## Run: Godot --headless --path . --script res://games/fruit/tests/test_gamepad.gd
extends SceneTree

var _started: bool = false
var _failed: bool = false

func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	_run_tests()
	return false

func _run_tests() -> void:
	var main: Node = load("res://games/fruit/scenes/Main.tscn").instantiate()
	root.add_child(main)
	var mouse: VirtualInputProvider = main.get_node("VirtualInputProvider") as VirtualInputProvider
	var pad: SwitchGamepadProvider = main.get_node("SwitchGamepadProvider") as SwitchGamepadProvider
	var slicer: FruitSlicer = main.get_node("FruitSlicer") as FruitSlicer
	var hud: GameHud = main.get_node("GameHud") as GameHud
	hud.save_scores = false
	_check(pad is MotionInputProvider, "gamepad provider implements input contract")
	_check(hud != null and slicer != null and mouse != null, "gamepad scene wiring intact")

	_check(hud.get_input_mode() == GameHud.INPUT_GAMEPAD, "controller only at startup")
	_check(not mouse.enabled and pad.enabled and not pad.motion.keyboard, "desktop providers locked")
	_check(hud._pairing_card_rect(Vector2(1920.0, 1080.0)).size.x > 0.0, "pairing layout")
	var event := InputEventJoypadButton.new()
	event.pressed = true
	event.device = 10
	event.button_index = JOY_BUTTON_A
	hud._unhandled_input(event)
	_check(slicer._state == FruitSlicer.RunState.TITLE, "ignore unbound A")
	pad.add_test_device(10, "Nintendo Switch Pro Controller")
	for button in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		event.button_index = button
		hud._unhandled_input(event)
		_check(not mouse.enabled and pad.enabled, "D-pad cannot enable mouse")
	for code in [KEY_A,KEY_B,KEY_X,KEY_Y,KEY_L,KEY_R,KEY_EQUAL,KEY_MINUS,KEY_ENTER,KEY_SPACE,KEY_SHIFT]:
		var key := InputEventKey.new()
		key.pressed = true
		key.keycode = code
		root.push_input(key)
	_check(not mouse.enabled and hud._state == 0 and hud._overlay == 0, "blocked desktop shortcuts")
	_check(hud._device_connected and hud._device_name == "Nintendo Switch Pro Controller", "status")
	event.button_index = JOY_BUTTON_Y
	hud._unhandled_input(event)
	_check(hud._overlay == GameHud.OVERLAY_GUIDE, "controller guide")
	event.button_index = JOY_BUTTON_B
	hud._unhandled_input(event)
	event.button_index = JOY_BUTTON_START
	hud._unhandled_input(event)
	_check(hud._overlay == GameHud.OVERLAY_SETTINGS, "controller settings")
	event.button_index = JOY_BUTTON_B
	hud._unhandled_input(event)
	_check(hud._overlay == 0 and hud._button_name(JOY_BUTTON_A) == "A", "close settings")

	# Slash generation stays device-agnostic and testable without hardware.
	var segments: Array[Vector2] = []
	pad.slash_detected.connect(_collect_segment.bind(segments))
	var start: Vector2 = pad.get_cursor_position()
	pad.simulate_axis_move(Vector2.RIGHT, 0.1)
	_check(segments.size() == 2, "stick movement emits one slash")
	_check(segments[1].x > segments[0].x, "stick slash direction is right")
	_check(pad.get_cursor_position().x > start.x, "stick moves the virtual blade")
	segments.clear()
	var any_button: InputEventJoypadButton = InputEventJoypadButton.new()
	any_button.pressed = true
	any_button.device = 10
	any_button.button_index = JOY_BUTTON_A
	root.push_input(any_button)
	_check(slicer._mode == FruitSlicer.Mode.SURF and slicer._state == FruitSlicer.RunState.PLAYING, "A launches surf without a slash")
	slicer.abort_to_title()
	_check(segments.is_empty(), "face buttons never slice; slicing is motion-based")
	pad.simulate_swing(Vector2.DOWN, 0.92)
	_check(segments.size() == 2, "controller swing emits one slash")
	_check(segments[1].y > segments[0].y, "swing slash direction is down")
	_check(is_equal_approx(segments[1].distance_to(segments[0]), pad.swing_length * (0.75 + 0.45 * 0.92)), "swing slash length matches configured blade")

	_check(pad._is_switch_controller("Nintendo Switch Pro Controller"), "pro controller detected")
	_check(pad._is_switch_controller("Joy-Con (L)"), "joy-con detected")
	_check(not pad._is_switch_controller("Generic Gamepad"), "generic pad not switch-labeled")

	# Single player only: one controller is accepted, a second is rejected.
	pad.add_test_device(10, "Nintendo Switch Pro Controller")
	pad.add_test_device(11, "Joy-Con (L)")
	_check(pad.get_player_count() == 1, "only one controller accepted (single-player build)")
	_check(pad.get_player_names().size() == 1, "exactly one player name")
	_check(pad.get_player_cursor(0) != Vector2(-1, -1), "player 1 has a valid cursor")
	_check(pad.get_player_cursor(9) == Vector2(-1, -1), "out-of-range player has no cursor")
	pad.devices_changed.emit(pad.get_devices())
	_check(hud._devices.size() == 1, "HUD tracks a single connected player")
	_check(hud._device_connected and hud._device_name == "Nintendo Switch Pro Controller", "status reflects the pad")

	# HUD menu: R starts classic, X starts zen, A restarts last mode.
	event.button_index = JOY_BUTTON_RIGHT_SHOULDER
	hud._unhandled_input(event)
	_check(slicer._state == FruitSlicer.RunState.PLAYING, "pad R starts a run")
	_check(slicer.get_status()["mode"] == int(FruitSlicer.Mode.CLASSIC), "pad R selects classic")

	slicer._fruits.append(_make_fruit(pad.get_cursor_position()))
	pad.simulate_button_slash(JOY_BUTTON_A, Vector2.RIGHT)
	_check(slicer._score == 1, "gamepad slash reaches slicer through scene signal")

	slicer.abort_to_title()
	event.button_index = JOY_BUTTON_X
	hud._unhandled_input(event)
	_check(slicer.get_status()["mode"] == int(FruitSlicer.Mode.ZEN), "pad X selects zen")

	slicer._end_run()
	event.button_index = JOY_BUTTON_A
	hud._unhandled_input(event)
	_check(slicer.get_status()["mode"] == int(FruitSlicer.Mode.ZEN), "pad A replays last mode")

	# Pause flow: START pauses, gameplay freezes, A resumes, B returns to title.
	event.button_index = JOY_BUTTON_START
	hud._unhandled_input(event)
	_check(hud._paused and slicer.is_paused(), "START pauses the run")
	_check(hud._pause_button_rects(Vector2(1920.0, 1080.0)).size() == 2, "pause overlay has resume + menu buttons")
	var frozen_time: float = slicer.get_status()["run_time"]
	slicer._physics_process(0.5)
	_check(is_equal_approx(slicer.get_status()["run_time"], frozen_time), "run time frozen while paused")
	# Provider still emits, but the slicer must ignore gameplay while paused.
	segments.clear()
	var score_before_pause: int = slicer._score
	slicer._fruits.append(_make_fruit(pad.get_cursor_position()))
	pad.simulate_button_slash(JOY_BUTTON_A, Vector2.RIGHT)
	_check(slicer._score == score_before_pause, "slicer ignores slashes while paused")
	event.button_index = JOY_BUTTON_A
	hud._unhandled_input(event)
	_check(not hud._paused and not slicer.is_paused(), "A resumes the run")
	event.button_index = JOY_BUTTON_START
	hud._unhandled_input(event)
	event.button_index = JOY_BUTTON_B
	hud._unhandled_input(event)
	_check(not hud._paused and hud._state == 0 and slicer._state == FruitSlicer.RunState.TITLE, "B returns to main menu")
	# Keyboard cannot pause real controller play.
	slicer.start_run()
	var esc: InputEventKey = InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	root.push_input(esc)
	_check(not hud._paused, "ESC blocked in controller mode")
	root.push_input(esc)
	_check(not hud._paused, "ESC remains blocked")

	# ---- Single Joy-Con hard gate: other pads can never hijack input ----
	var foreign: InputEventJoypadButton = InputEventJoypadButton.new()
	foreign.pressed = true
	foreign.device = 11
	foreign.button_index = JOY_BUTTON_A
	var mine: InputEventJoypadButton = InputEventJoypadButton.new()
	mine.pressed = true
	mine.device = 10
	mine.button_index = JOY_BUTTON_A
	_check(pad.is_bound_device(10) and not pad.is_bound_device(11), "only device 10 is bound")
	_check(pad.get_bound_device_id() == 10 and pad.get_devices().size() == 1, "one bound device, one status row")
	pad.simulate_foreign_device(11, "Joy-Con (R)")
	pad.devices_changed.emit(pad.get_devices())
	_check(pad.get_ignored_devices().has(11), "second controller is recorded as ignored")
	_check(hud._devices.size() == 1 and hud._device_connected, "HUD still shows exactly one Bluetooth status")
	_check(pad.get_player_count() == 1, "foreign pad does not create a second player")

	slicer.abort_to_title()
	hud._unhandled_input(foreign)
	_check(slicer._state == FruitSlicer.RunState.TITLE, "foreign pad A cannot start the game")
	segments.clear()
	root.push_input(foreign)
	_check(segments.is_empty(), "foreign pad button emits no slash")
	pad.simulate_button_slash(JOY_BUTTON_A, Vector2.RIGHT, 11)
	pad.simulate_axis_move(Vector2.RIGHT, 0.1, 11)
	_check(segments.is_empty(), "foreign pad simulate_* helpers are refused")
	segments.clear()
	hud._unhandled_input(mine)
	_check(slicer._state == FruitSlicer.RunState.PLAYING, "bound pad still starts the game")
	pad.simulate_button_slash(JOY_BUTTON_A, Vector2.RIGHT, 10)
	_check(segments.size() == 2, "bound pad still emits slashes")

	# Pause menu must also refuse foreign devices.
	hud._pause()
	foreign.button_index = JOY_BUTTON_B
	hud._unhandled_input(foreign)
	_check(hud._paused and hud._state == 1, "foreign pad cannot exit the pause menu")
	mine.button_index = JOY_BUTTON_A
	hud._unhandled_input(mine)
	_check(not hud._paused, "bound pad resumes from pause")

	# Left OR right Joy-Con is accepted; both can never be bound at once.
	var jc: SwitchGamepadProvider = SwitchGamepadProvider.new()
	root.add_child(jc)
	jc.add_test_device(3, "Joy-Con (R)")
	_check(jc.get_bound_side() == "R" and jc.is_joycon(), "right Joy-Con is a valid single pad")
	jc.add_test_device(4, "Joy-Con (L)")
	_check(jc.get_player_count() == 1 and jc.get_bound_device_id() == 3, "left Joy-Con cannot take the slot")
	_check(jc._device_rank("Joy-Con (L)") > jc._device_rank("Nintendo Switch Pro Controller"), "Joy-Con has pairing priority")
	jc.clear_binding()
	jc.add_test_device(7, "Joy-Con (L)")
	_check(jc.get_bound_side() == "L", "after re-pairing a left Joy-Con works too")
	jc.free()

	# Connect page layout follows the three-card Design System spec.
	var cards: Rect2 = hud._pairing_card_rect(Vector2(1920.0, 1080.0))
	for i in 3:
		var card: Rect2 = hud._step_card_rect(i)
		_check(cards.encloses(card), "step card %d sits in the three-card row" % i)
	_check(hud._start_button_rect().size.x > 0.0 and hud._help_link_rect().size.x > 0.0, "CTA and help link have valid hit areas")
	_check(hud._home_button_rects().size() == 4 and hud._overlay_rect().size.x > 0.0, "home and overlay layouts are valid")

	hud._open_overlay(GameHud.OVERLAY_GUIDE)
	for i in 3:
		var row := hud._guide_row(i)
		_check(hud._overlay_rect().encloses(row), "mode fits in guide")
		_check(not row.intersects(hud._overlay_ok_rect()), "guide buttons stay clear")
		if i > 0:
			_check(not row.intersects(hud._guide_row(i - 1)), "guide modes stay separate")
	hud._close_overlay()
	for viewport: Vector2 in [Vector2(1920, 1200), Vector2(2520, 1080), Vector2(1920, 1080)]:
		hud._open_overlay(GameHud.OVERLAY_GUIDE)
		for region: Rect2 in [hud._overlay_ok_rect(), hud._overlay_close_rect()]:
			var center := hud._origin_for(viewport) + region.get_center() * hud._scale_for(viewport)
			_check(region.has_point(hud._design_point(center, viewport)), "scaled guide hit target")
		hud._close_overlay()

	main.free()
	# Let the audio mixer retire pending playback before the engine exits.
	await process_frame
	await create_timer(0.5).timeout
	if _failed:
		quit(1)
		return
	print("GAMEPAD TESTS PASSED")
	quit(0)

func _make_fruit(pos: Vector2) -> Dictionary:
	return {
		"pos": pos, "vel": Vector2.ZERO, "kind": 1, "bomb": false, "special": "",
		"angle": 0.0, "spin": 0.0, "radius": 82.0,
	}

func _collect_segment(from: Vector2, to: Vector2, _strength: float, out: Array[Vector2]) -> void:
	out.append(from)
	out.append(to)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("GAMEPAD TEST FAILED: " + message)
