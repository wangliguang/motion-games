## Exercise the actual viewport, device adapter, round and HUD together.
extends SceneTree

const Replay = preload("res://addons/motion_game_core/runtime/replay.gd")
var failures: int = 0
var cuts: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _key(code: Key, down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event)

func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)

func _run() -> void:
	var main: Node = load("res://games/fruit/scenes/Main.tscn").instantiate()
	main.set_meta("simulation", true)
	root.add_child(main)
	var game: FruitSlicer = main.get_node("FruitSlicer")
	var pad: SwitchGamepadProvider = main.get_node("SwitchGamepadProvider")
	var hud: GameHud = main.get_node("GameHud")
	var center: Vector2 = root.get_visible_rect().size * 0.5
	# Keep synthetic scores out of the player's high score file.
	hud.save_scores = false
	pad.slash_detected.connect(func(_a: Vector2, _b: Vector2, _s: float) -> void: cuts += 1)
	hud._set_input_mode(GameHud.INPUT_GAMEPAD)
	if not hud._device_connected:
		_tap(KEY_ENTER)
		_tap(KEY_X)
		_check(game._state == FruitSlicer.RunState.TITLE, "pairing page must own start keys")
	hud._set_input_mode(GameHud.INPUT_MOUSE)
	_tap(KEY_R)
	_check(game._round.state == &"playing" and cuts == 0, "classic shortcut starts without a swing")
	_tap(KEY_SPACE)
	_check(cuts == 1 and game._score == 0, "empty sweep")
	game._fruits.append(game._make_fruit(center, Vector2.ZERO, 1, false, ""))
	_tap(KEY_SPACE)
	_check(game._score == 1 and hud._score == 1 and cuts == 2, "keyboard hit")
	var keyboard_score: int = game._score
	Input.action_press("aim_right")
	pad._physics_process(0.3)
	Input.action_release("aim_right")
	var aim: Vector2 = pad.get_cursor_position()
	_check(aim.x > center.x, "keyboard moves aim")
	game._fruits.append(game._make_fruit(aim, Vector2.ZERO, 1, false, ""))
	_tap(KEY_W)
	_check(game._score == 2, "quick cut uses aim")
	_key(KEY_SPACE, true)
	main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(game.is_paused() and hud._paused, "focus loss pauses")
	main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_tap(KEY_ESCAPE)
	_key(KEY_SPACE, false)
	_check(cuts == 2 and not game.is_paused(), "focus loss clears unfinished sweep")
	_tap(KEY_ESCAPE)
	_tap(KEY_B)
	_tap(KEY_X)
	game._physics_process(FruitSlicer.ZEN_DURATION)
	_check(game._round.state == &"finished" and hud._state == 2, "zen timeout")
	_tap(KEY_ENTER)
	_check(game._round.state == &"playing" and game._mode == FruitSlicer.Mode.ZEN and game._score == 0, "retry zen")
	game.abort_to_title()

	# No live device samples may enter the replay.
	pad.motion.unbind()
	pad._set_device(4242, "Joy-Con (R)")
	hud._set_input_mode(GameHud.INPUT_GAMEPAD)
	game.start_run(FruitSlicer.Mode.CLASSIC)
	_tap(KEY_SPACE)
	_check(cuts == 2, "pad mode ignores keyboard swings")
	game._fruits.append(game._make_fruit(center, Vector2.ZERO, 1, false, ""))
	var rows: Array = []
	for ms in range(0, 921, 20):
		rows.append([ms, 0.08, 0, 0])
	rows.append_array([[940, 0.08, 0.2, 0], [960, 0.08, 7, 0], [980, 0.08, 7, 0],
		[1000, 0.08, -7, 0], [1020, 0.08, -7, 0], [1100, 0.08, 0, 0], [1220, 0.08, 0, 0]])
	_check(Replay.play(rows, pad.motion.sample), "valid IMU replay")
	_check(pad.motion.calibrated and cuts == 3 and game._score == keyboard_score, "one hit despite backswing")
	_check(Replay.play([[1240, 0.08, 6, 0], [1260, 0.08, 6, 0]], pad.motion.sample) and cuts == 4, "rearm after rest")
	pad._on_joy_connection_changed(4242, false)
	_check(game.is_paused() and not pad.motion.calibrated, "disconnect pauses and resets calibration")
	_tap(KEY_M)
	_check(game.is_paused() and pad.enabled, "no automatic keyboard takeover")
	hud._set_input_mode(GameHud.INPUT_MOUSE)
	_tap(KEY_ENTER)
	_check(not game.is_paused() and not pad.enabled, "explicit simulation")
	for special_first in [true, false]:
		game.start_run()
		for special in [special_first, not special_first]:
			game._fruits.append(game._make_fruit(center, Vector2.ZERO, 1, false, "double" if special else ""))
		_tap(KEY_SPACE)
		_check(game._score == 8 and hud._score == 8, "double banana applies to whole combo")
	for bomb_first in [true, false]:
		game.start_run()
		game._lives = 1
		for bomb in [bomb_first, not bomb_first]:
			game._fruits.append(game._make_fruit(center, Vector2.ZERO, 1, bomb, ""))
		_tap(KEY_SPACE)
		_check(game._round.state == &"finished" and game._score == 1 and hud._score == 1, "mixed fatal hit order")
	_tap(KEY_ENTER)
	_check(game._score == 0 and game._lives == 3 and game._trail.is_empty(), "classic retry")
	main.free()
	await process_frame
	await create_timer(0.5).timeout
	if failures == 0:
		print("MOTION FLOW TESTS PASSED")
	quit(1 if failures else 0)
