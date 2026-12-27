extends SceneTree

const Replay = preload("res://addons/motion_game_core/runtime/replay.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _tap(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		root.push_input(key)

func _click(position: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = position
		click.pressed = down
		root.push_input(click, true)

func _run() -> void:
	var main: Node = load("res://games/fruit/scenes/Main.tscn").instantiate()
	main.set_meta("simulation", true)
	root.add_child(main)
	var game: FruitSlicer = main.get_node("FruitSlicer")
	var hud: GameHud = main.get_node("GameHud")
	var pad: SwitchGamepadProvider = main.get_node("SwitchGamepadProvider")
	var sound: SoundBank = main.get_node("SoundBank")
	sound.voice_enabled = true
	hud.save_scores = false
	hud._records.fill(0)
	_tap(KEY_SPACE)
	_check(game._mode == FruitSlicer.Mode.SURF and game._trail.is_empty(), "fresh start")
	game._physics_process(0.41)
	_tap(KEY_A)
	_check(game.wave.result == "太早了" and game._score == 0, "early swing")
	game._physics_process(0.62)
	_tap(KEY_D)
	_check(game._score == 0, "one attempt per wave")
	game._physics_process(1.65)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(600, 540)
	root.push_input(motion, true)
	motion.position = Vector2(760, 540)
	root.push_input(motion, true)
	_check(game._score == 0, "mouse movement cannot spend a surf attempt")
	_click(Vector2(760, 540))
	_check(game._score == 16 and game.current_streak() == 1, "mouse normal hit")
	game._physics_process(2.45)
	_check(game.wave.result == "错过了" and game.current_streak() == 0, "miss breaks chain")
	_tap(KEY_ESCAPE)
	var frozen := game._run_time
	game._physics_process(2.5)
	_check(game._run_time == frozen and game.is_paused(), "pause freezes wave")
	_tap(KEY_B)
	_tap(KEY_ENTER)
	var stages := [0, 0, 0]
	for tick in 2702:
		game._physics_process(1.0 / 60.0)
		if not game.wave.resolved and absf(game.wave.offset) < 0.01:
			stages[game.wave.stage] += 1
			_tap(KEY_SPACE)
			_tap(KEY_SPACE)
	_check(stages == [8, 10, 12], "three progressive stages")
	_check(game._round.state == &"finished" and game._score == 580, "full keyboard score")
	_check(game.fruit_total == 90 and game._round.best_combo == 30 and game.wave.perfect_hits == 30, "summary totals")
	_check(hud._is_new_best and sound._pending_voice == "voice_newbest", "new best announced")
	_tap(KEY_ENTER)
	_check(game._score == 0 and game.wave.index == -1 and game.fruit_total == 0, "clean retry")
	game._physics_process(1.03)
	_tap(KEY_SPACE)
	var reference := game._score
	game.abort_to_title()
	pad.motion.unbind()
	pad._set_device(4242, "Joy-Con (R)")
	hud._set_input_mode(GameHud.INPUT_GAMEPAD)
	var button := InputEventJoypadButton.new()
	button.pressed = true
	button.device = 4242
	button.button_index = JOY_BUTTON_A
	root.push_input(button)
	game._physics_process(1.03)
	var rows: Array = []
	for ms in range(0, 921, 20):
		rows.append([ms, 0.08, 0, 0])
	rows.append_array([[960, 0.08, 7, 0], [980, 0.08, 7, 0], [1000, 0.08, -7, 0], [1020, 0.08, -7, 0]])
	_check(Replay.play(rows, pad.motion.sample), "IMU replay loaded")
	_check(game._score == reference and reference == 18, "swing equals space")
	game.start_run(FruitSlicer.Mode.SURF)
	game._physics_process(1.03)
	pad.simulate_axis_move(Vector2.ZERO, 0.016)
	pad.simulate_axis_move(Vector2.RIGHT, 0.016)
	_check(game._score == reference, "stick flick scores")
	game._physics_process(1.875)
	pad.simulate_axis_move(Vector2.RIGHT, 0.016)
	_check(game._score == reference, "held stick cannot cut a second wave")
	pad.simulate_axis_move(Vector2.ZERO, 0.016)
	pad.simulate_axis_move(Vector2.LEFT, 0.016)
	_check(game._score == reference + 32, "releasing rearms stick")
	game.abort_to_title()
	hud._set_input_mode(GameHud.INPUT_MOUSE)
	_tap(KEY_R)
	var point := Vector2(960, 540)
	game._fruits.append(game._make_fruit(point, Vector2.ZERO, 1, false, ""))
	var left := point - Vector2(160, 0)
	var right := point + Vector2(160, 0)
	motion.position = left
	root.push_input(motion, true)
	_check(game._trail.is_empty(), "first sample only sets the blade position")
	motion.position = right
	root.push_input(motion, true)
	_check(game._score == 1, "mouse movement slices without pressing")
	game.start_run(FruitSlicer.Mode.ZEN)
	game._fruits.append(game._make_fruit(point, Vector2.ZERO, 1, false, ""))
	_click(right)
	motion.position = left
	root.push_input(motion, true)
	_check(game._score == 1, "free slicing continues after releasing the mouse")
	main.free()
	await process_frame
	await create_timer(0.5).timeout
	if failures == 0:
		print("SURF TESTS PASSED")
	quit(1 if failures else 0)
