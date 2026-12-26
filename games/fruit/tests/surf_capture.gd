extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _shot(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://games/fruit/预览图/" + title + ".png")
	if img.save_png(path) != OK:
		push_error(path)
	print(title)

func _run() -> void:
	var main: Node = load("res://games/fruit/scenes/Main.tscn").instantiate()
	main.set_meta("simulation", true)
	root.add_child(main)
	var game: FruitSlicer = main.get_node("FruitSlicer")
	var hud: GameHud = main.get_node("GameHud")
	var pad: SwitchGamepadProvider = main.get_node("SwitchGamepadProvider")
	hud.save_scores = false
	hud._records.fill(0)
	game.set_physics_process(false)
	await create_timer(0.45).timeout
	await _shot("预览-标题页")
	hud._open_overlay(GameHud.OVERLAY_SETTINGS)
	await _shot("预览-游戏设置")
	hud._open_overlay(GameHud.OVERLAY_GUIDE)
	await _shot("预览-玩法介绍")
	hud._close_overlay()
	hud._set_input_mode(GameHud.INPUT_GAMEPAD)
	await _shot("预览-手柄引导")
	pad.add_test_device(0, "Joy-Con (L)")
	await _shot("预览-手柄已连接")
	hud._open_overlay(GameHud.OVERLAY_TROUBLESHOOT)
	await _shot("预览-手柄排障")
	hud._set_input_mode(GameHud.INPUT_MOUSE)
	game.start_run(FruitSlicer.Mode.SURF)
	for tick in 2702:
		game._physics_process(1.0 / 60.0)
		if not game.wave.resolved and game.wave.offset >= -0.01 and game._state == FruitSlicer.RunState.PLAYING:
			if game.wave.index == 0:
				await _shot("预览-追浪挑战")
			game._on_slash_detected(Vector2.ZERO, Vector2.RIGHT, 1.0)
		if tick == 66:
			await _shot("实机预览-游戏中")
			game.pause()
			await _shot("预览-暂停菜单")
			game.resume()
	await _shot("预览-游戏结束")
	quit()
