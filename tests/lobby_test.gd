extends SceneTree

const Lobby = preload("res://hub/lobby.gd")
var lobby: Lobby
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func tap(code: Key, chord := false) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = down
		key.meta_pressed = chord and OS.has_feature("macos")
		key.ctrl_pressed = chord and not OS.has_feature("macos")
		key.shift_pressed = chord
		root.push_input(key)

func button(code: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.device = 51
	e.pressed = true
	root.push_input(e)

func hover(x: float, y: float) -> void:
	var e := InputEventMouseMotion.new()
	e.position = Vector2(x,y)
	e.relative = Vector2(2,0)
	root.push_input(e,true)

func click(x: float,y: float) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = Vector2(x,y)
		root.push_input(e,true)

func shot(file: String) -> void:
	if not OS.get_cmdline_user_args().has("capture"): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/mg-"+file+".png")

func run() -> void:
	lobby = load("res://hub/lobby.tscn").instantiate()
	root.add_child(lobby)
	await process_frame
	if OS.get_cmdline_user_args().has("--playtest"):
		check(lobby.simulation and not lobby.guide.visible, "试玩启动应直接启用模拟")
		tap(KEY_RIGHT)
		check(lobby.selected == 1, "试玩启动后方向键生效")
		hover(210,300)
		check(lobby.selected == 0 and not lobby.active, "悬停只切换选中游戏")
		tap(KEY_K,true)
		tap(KEY_BACKSPACE)
		check(not lobby.simulation, "试玩也能退出模拟")
	await shot("lobby")
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	click(900,300)
	tap(KEY_K)
	check(lobby.selected == 0 and lobby.active == null and not lobby.guide.visible,"大厅键鼠默认锁定")
	tap(KEY_K,true)
	check(lobby.guide.visible and not lobby.simulation,"仅打开说明")
	tap(KEY_K,true)
	check(not lobby.guide.visible and not lobby.simulation, "再次按快捷键关闭说明，保持手柄模式")
	tap(KEY_K,true)
	await shot("help")
	tap(KEY_RIGHT)
	button(JOY_BUTTON_A)
	check(lobby.active == null and lobby.selected == 0,"说明不穿透")
	tap(KEY_ESCAPE)
	check(not lobby.guide.visible and not lobby.simulation,"取消保持锁定")
	hover(920,300)
	check(lobby.selected == 0,"纯手柄模式忽略鼠标移动")
	tap(KEY_K,true)
	tap(KEY_ENTER)
	check(lobby.simulation and not lobby.guide.visible and lobby.active == null, "回车启用模拟，留在大厅")
	tap(KEY_RIGHT)
	check(lobby.selected == 1, "右键选中 JoyFruit")
	tap(KEY_LEFT)
	check(lobby.selected == 0, "左键选中海风跳绳")
	tap(KEY_ENTER)
	check(lobby.active != null and lobby.active.has_node("Game") and not lobby.controls.connecting(), "回车进入海风跳绳模拟")
	tap(KEY_TAB)
	await process_frame
	tap(KEY_K,true)
	tap(KEY_BACKSPACE)
	tap(KEY_K,true)
	click(355,616)
	check(lobby.simulation and not lobby.guide.visible and lobby.active == null, "点击隐藏说明中的启用按钮")
	if lobby.guide.visible: tap(KEY_ESCAPE)
	if lobby.simulation:
		tap(KEY_K,true)
		tap(KEY_BACKSPACE)
	button(JOY_BUTTON_DPAD_RIGHT)
	button(JOY_BUTTON_A)
	check(lobby.selected == 1 and lobby.active != null,"手柄选游戏")
	await shot("connect")
	var hud: GameHud = lobby.active.get_node("GameHud")
	var pad: SwitchGamepadProvider = lobby.active.get_node("SwitchGamepadProvider")
	pad.add_test_device(51,"Joy-Con (L)")
	tap(KEY_M)
	tap(KEY_C)
	click(300,650)
	check(hud._state == 0 and not pad.motion.keyboard,"手柄模式不能启动键鼠")
	button(JOY_BUTTON_DPAD_RIGHT)
	check(hud._state == 1,"左手柄开始")
	button(JOY_BUTTON_BACK)
	button(JOY_BUTTON_DPAD_LEFT)
	check(hud._state == 0,"左手柄返回首页")
	button(JOY_BUTTON_DPAD_LEFT)
	await process_frame
	check(lobby.active == null,"首页返回大厅")
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_A)
	check(lobby.active.get_node("Game").connecting(),"双手柄连接页")
	tap(KEY_K,true)
	tap(KEY_ENTER)
	await process_frame
	var game := lobby.active.get_node("Game")
	check(lobby.simulation and not game.connecting() and game.file.is_empty(),"连接页可启用模拟")
	await shot("rope")
	tap(KEY_ENTER)
	tap(KEY_F)
	check(game.today == 0, "单手不计数")
	tap(KEY_J)
	check(game.today == 1,"双手同步")
	tap(KEY_SPACE)
	check(game.today == 1,"冷却期禁止重复")
	while Time.get_ticks_msec() - game.last_jump < game.MIN_CYCLE_MS + 20:
		await process_frame
	click(640,400)
	check(game.today == 2,"单击模拟跳跃 today=%d interval=%d focused=%s" % [game.today, Time.get_ticks_msec()-game.last_jump, game.focused])
	tap(KEY_K,true)
	check(game.panel == "pause" and lobby.guide.visible,"说明暂停游戏")
	tap(KEY_ENTER)
	tap(KEY_Q)
	check(game.panel == "summary","结束本组")
	tap(KEY_ENTER)
	check(game.session.state == &"playing" and game.session.score == 0,"重试")
	tap(KEY_TAB)
	await process_frame
	check(lobby.active == null and lobby.simulation,"回到大厅保留模拟")
	tap(KEY_RIGHT)
	await shot("second")
	tap(KEY_ENTER)
	hud = lobby.active.get_node("GameHud")
	check(hud.simulation and not hud.save_scores,"模拟分数隔离")
	await shot("fruit")
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	check(hud._state == 1 and hud._last_mode == FruitSlicer.Mode.CLASSIC,"JoyFruit 方向键选模式后回车")
	tap(KEY_ESCAPE)
	tap(KEY_Q)
	tap(KEY_C)
	check(hud._state == 1 and hud._last_mode == FruitSlicer.Mode.CLASSIC,"键盘开始冒险")
	tap(KEY_K,true)
	await shot("fruit-help")
	tap(KEY_SPACE)
	click(950,790)
	check(hud._paused and lobby.guide.visible,"说明遮挡时暂停")
	click(570,920)
	check(not lobby.guide.visible and lobby.simulation and hud._paused,"高分辨率下点击关闭说明不穿透")
	tap(KEY_Q)
	tap(KEY_TAB)
	await process_frame
	click(920,300)
	check(lobby.active != null and lobby.active.has_node("GameHud"),"鼠标进入 JoyFruit")
	click(650,780)
	check(lobby.controls._state == 1 and lobby.controls._last_mode == FruitSlicer.Mode.ZEN, "鼠标进入畅切")
	tap(KEY_TAB)
	await process_frame
	click(260,300)
	check(lobby.active.has_node("Game"),"鼠标选游戏")
	tap(KEY_SPACE)
	check(lobby.active.get_node("Game").today == 1,"空格模拟双手")
	tap(KEY_K,true)
	tap(KEY_BACKSPACE)
	tap(KEY_ENTER)
	check(not lobby.simulation and lobby.active == null,"退出模拟并恢复默认")
	lobby.free()
	await create_timer(0.4).timeout
	print("LOBBY CHECKS %d FAILED %d" % [checks, failures])
	quit(1 if failures else 0)
