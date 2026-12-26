## 预览仅模拟一只设备，关闭自动采样，避免依赖实际蓝牙状态。
extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _shot(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var args := OS.get_cmdline_user_args()
	var folder := args[0] if not args.is_empty() else "res://games/fruit/预览图/"
	if image.save_png(ProjectSettings.globalize_path(folder + title + ".png")) != OK:
		push_error(title)
	print(title, " ", image.get_size())

func _run() -> void:
	var main: Node = load("res://games/fruit/scenes/Main.tscn").instantiate()
	root.add_child(main)
	var hud: GameHud = main.get_node("GameHud")
	var pad: SwitchGamepadProvider = main.get_node("SwitchGamepadProvider")
	hud.save_scores = false
	pad.set_physics_process(false)
	pad.motion.set_physics_process(false)
	pad.motion.unbind()
	pad._set_device(-1, "")
	hud._open_overlay(GameHud.OVERLAY_GUIDE)
	await _shot("预览-玩法介绍")
	hud._close_overlay()
	await _shot("预览-手柄引导")
	pad.add_test_device(4242, "Joy-Con (L)")
	pad.simulate_foreign_device(4243, "Joy-Con (R)")
	await _shot("预览-手柄已连接")
	hud._open_overlay(GameHud.OVERLAY_TROUBLESHOOT)
	await _shot("预览-手柄排障")
	hud._close_overlay()
	quit()
