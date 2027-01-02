extends SceneTree

const MonsterGame = preload("res://games/monster/game.gd")
const Lobby = preload("res://hub/lobby.gd")
var lobby: Lobby
var failures := 0
var checks := 0
var restart_requests := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func key_event(code: Key, down: bool, shift := false, command := false, echo := false) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = down
	key.meta_pressed = command and OS.has_feature("macos")
	key.ctrl_pressed = command and not OS.has_feature("macos")
	key.shift_pressed = shift
	key.echo = echo
	root.push_input(key)

func tap(code: Key, chord := false) -> void:
	for down in [true, false]:
		key_event(code, down, chord, chord)

func send_r(meta: bool, ctrl := false, shift := false, alt := false, echo := false) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_R
		key.physical_keycode = KEY_R
		key.meta_pressed = meta
		key.ctrl_pressed = ctrl
		key.shift_pressed = shift
		key.alt_pressed = alt
		key.echo = echo and down
		key.pressed = down
		root.push_input(key)

func check_restart(label: String) -> void:
	var before := restart_requests
	send_r(true)
	check(restart_requests == before + 1, label + " 的 Command + R 只触发一次")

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

func check_selection_sound() -> void:
	var sound := lobby.selection_sound
	sound.stop()
	tap(KEY_RIGHT)
	check(lobby.selected == 1 and sound.playing, "向右选择时播放音效")
	var pitch := sound.pitch_scale
	var playback := sound.get_stream_playback()
	key_event(KEY_RIGHT,true,false,false,true)
	hover(487,300)
	check(lobby.selected == 1 and sound.get_stream_playback() == playback, "长按或悬停在原卡片上不重播")
	tap(KEY_LEFT)
	check(lobby.selected == 0 and sound.playing and sound.pitch_scale < pitch, "向左选择时播放较低提示音")
	sound.stop()
	hover(487,300)
	check(lobby.selected == 1 and sound.playing, "悬停选中另一张卡片播放一次")
	sound.stop()
	button(JOY_BUTTON_DPAD_LEFT)
	check(lobby.selected == 0 and sound.playing, "十字键选择带音效")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.9
	sound.stop()
	root.push_input(stick)
	check(lobby.selected == 1 and sound.playing, "摇杆选择带音效")
	sound.stop()
	root.push_input(stick)
	check(lobby.selected == 1 and not sound.playing, "持续拨动摇杆不会重复响")
	stick.axis_value = 0
	root.push_input(stick)
	tap(KEY_LEFT)

func check_rope_taps() -> void:
	var game := lobby.controls
	key_event(KEY_SPACE,true)
	for i in 5:
		key_event(KEY_SPACE,true,false,false,true)
	key_event(KEY_SPACE,false)
	check(game.today == 1 and game.turns_left == 1.0, "长按空格只跳一次")
	game._physics_process(0.12)
	var phase: float = game.rope_phase()
	for i in 4: tap(KEY_SPACE)
	check(game.today == 5 and game.session.score == 5, "快速点按空格逐次计数")
	check(phase > 0 and is_equal_approx(phase,game.rope_phase()), "新按键不打断当前绳圈")
	var landings := 0
	for i in 60:
		game._physics_process(1.0/60.0)
		if game.landing == 1.0: landings += 1
	check(landings == 5 and game.turns_left == 0 and game.today == 5, "五次输入对应五次落地，停手不补跳")
	click(640,400)
	click(640,400)
	check(game.today == 7, "双击模拟两次跳跃")
	tap(KEY_PLUS)
	tap(KEY_SPACE)
	tap(KEY_A)
	game._physics_process(0.5)
	check(game.turns_left == 0 and game.landing == 0 and game.today == 7, "暂停清空未完成动作，恢复后不补跳")

func check_rope_keys() -> void:
	tap(KEY_A)
	var game := lobby.controls
	check(game.simulation and not game.connecting(), "大厅 A 进入跳绳")
	check_restart("海风首页")
	tap(KEY_RIGHT)
	check(game.goal == 150, "右键增加目标")
	tap(KEY_LEFT)
	check(game.goal == 100, "左键减少目标")
	tap(KEY_X)
	check(game.panel == "history", "X 打开记录")
	check_restart("历史记录")
	tap(KEY_B)
	tap(KEY_Y)
	tap(KEY_DOWN)
	tap(KEY_A)
	check(game.panel == "settings" and game.muted, "Y 设置，上下选择，A 切换静音")
	await process_frame
	await process_frame
	var music: AudioStreamPlayer = game.music
	check(music.playing and not music.stream_paused, "音效关闭时仍可播放音乐")
	tap(KEY_DOWN)
	await shot("rope-music")
	tap(KEY_A)
	await process_frame
	await process_frame
	check(music.stream_paused and not game.music_enabled and game.file.is_empty(), "试玩可独立关闭配乐且不写正式存档")
	tap(KEY_A)
	tap(KEY_UP)
	tap(KEY_UP)
	tap(KEY_B)
	tap(KEY_L)
	tap(KEY_SPACE)
	check(game.pairing_help and game.connecting() and game.today == 0, "L 连接指引阻挡动作")
	await shot("rope-help")
	tap(KEY_B)
	tap(KEY_A)
	check(not game.connecting() and game.session.state == &"playing", "关闭指引后 A 开始")
	check_restart("跳绳进行中")
	tap(KEY_F)
	var stamp: int = game.stamps[0]
	check_restart("单手转腕后")
	check(stamp >= 0 and game.stamps[0] == stamp, "Command + R 不触发跳绳动作重置")
	tap(KEY_R)
	tap(KEY_J)
	check(game.today == 0 and game.stamps[0] == -1, "R 清除未配对的转腕")
	tap(KEY_F)
	tap(KEY_R)
	tap(KEY_SPACE)
	check(game.today == 1, "R 不绕过跳跃冷却")
	tap(KEY_EQUAL)
	check(game.panel == "pause", "= 暂停")
	check_restart("跳绳暂停")
	key_event(KEY_EQUAL, true, false, false, true)
	check(game.panel == "pause", "按住暂停键不重复切换")
	tap(KEY_MINUS)
	check(game.session.state == &"playing", "减号继续")
	tap(KEY_KP_ADD)
	tap(KEY_A)
	check(game.session.state == &"playing", "小键盘加号暂停，A 继续")
	tap(KEY_PLUS)
	tap(KEY_B)
	check(game.panel == "summary", "暂停 B 结束本组")
	check_restart("跳绳结算")
	tap(KEY_A)
	check(game.session.score == 0 and game.session.state == &"playing", "结算 A 再跳一组")
	tap(KEY_KP_SUBTRACT)
	tap(KEY_B)
	tap(KEY_B)
	check(game.panel == "" and game.session.state == &"finished", "结算 B 回到海边")
	check_restart("回到海边")
	tap(KEY_B)
	await process_frame
	check(lobby.active == null and lobby.simulation, "跳绳首页 B 回大厅")
	check(not is_instance_valid(music), "回大厅释放跳绳配乐")

func check_fruit_keys() -> void:
	tap(KEY_RIGHT)
	tap(KEY_MINUS)
	var hud: GameHud = lobby.controls
	var blade: SwitchGamepadProvider = hud._gamepad_provider
	var cuts := []
	hud._mouse_provider.slash_detected.connect(func(a, b, _s): cuts.append(b - a))
	blade.slash_detected.connect(func(a, b, _s): cuts.append(b - a))
	check(hud.simulation and hud._state == 0, "大厅减号进入 JoyFruit")
	check_restart("水果首页")
	check(hud._state == 0, "Command + R 不会进入冒险")
	key_event(KEY_SHIFT, true, true)
	check(hud._overlay == GameHud.OVERLAY_NONE, "Shift 按下等待判断组合键")
	tap(KEY_K, true)
	key_event(KEY_SHIFT, false)
	tap(KEY_B)
	check(not lobby.guide.visible and hud._overlay == GameHud.OVERLAY_NONE, "模拟说明组合键不触发连接帮助")
	tap(KEY_SHIFT)
	check(hud._overlay == GameHud.OVERLAY_TROUBLESHOOT, "轻按 Shift 模拟按下摇杆")
	tap(KEY_B)
	tap(KEY_Y)
	check(hud._overlay == GameHud.OVERLAY_GUIDE, "Y 打开玩法")
	check_restart("玩法帮助")
	tap(KEY_B)
	key_event(KEY_SHIFT, true, true)
	key_event(KEY_EQUAL, true, true)
	key_event(KEY_EQUAL, false, true)
	key_event(KEY_SHIFT, false)
	check(hud._overlay == GameHud.OVERLAY_SETTINGS, "Shift + = 只打开设置")
	check_restart("设置")
	var music := hud._sound_bank.is_music_on()
	var voice := hud._sound_bank.voice_enabled
	var reduced := hud._slicer.reduced_motion
	tap(KEY_A)
	tap(KEY_DOWN)
	tap(KEY_A)
	tap(KEY_DOWN)
	tap(KEY_A)
	check(hud._sound_bank.is_music_on() != music and hud._sound_bank.voice_enabled != voice and hud._slicer.reduced_motion != reduced, "设置页逐项切换")
	tap(KEY_UP)
	check(hud._setting_row == 1, "向上选择设置项")
	tap(KEY_B)
	tap(KEY_V)
	tap(KEY_J)
	check(hud._overlay == GameHud.OVERLAY_NONE and hud._sound_bank.is_music_on() != music and hud._sound_bank.voice_enabled != voice and hud._slicer.reduced_motion != reduced, "B 只返回，旧快捷键不改变设置")
	hover(650,780)
	check(hud._home_choice == 2, "悬停选中畅切")
	tap(KEY_A)
	check(hud._last_mode == FruitSlicer.Mode.SURF and cuts.is_empty(), "A 固定追浪，开局不挥刀")
	tap(KEY_PLUS)
	check(hud._paused, "加号暂停追浪")
	check_restart("追浪暂停")
	tap(KEY_A)
	check(not hud._paused and cuts.is_empty(), "A 继续不挥刀")
	check_restart("追浪进行中")
	tap(KEY_EQUAL)
	tap(KEY_X)
	check(hud._state == 0, "暂停 X 回首页")
	tap(KEY_L)
	check(hud._last_mode == FruitSlicer.Mode.CLASSIC, "L 进入海岛冒险")
	var center := blade.get_cursor_position()
	blade.simulate_axis_move(Vector2.RIGHT, 0.1)
	check(blade.get_cursor_position() != center, "移动瞄准点")
	tap(KEY_Y)
	check(blade.get_cursor_position() == center and blade.keyboard_aiming, "Y 回中并显示准星")
	cuts.clear()
	tap(KEY_A)
	check(cuts.size() == 1 and cuts[0].x < 0, "游戏中的 A 仍可向左快切")
	key_event(KEY_SPACE, true)
	tap(KEY_MINUS)
	tap(KEY_KP_ADD)
	key_event(KEY_SPACE, false)
	check(not hud._paused and cuts.size() == 1, "暂停取消蓄力，继续后松手不出刀")
	tap(KEY_ESCAPE)
	tap(KEY_B)
	tap(KEY_X)
	check(hud._last_mode == FruitSlicer.Mode.ZEN, "暂停 B 回首页，X 进入畅切")
	hud._slicer._end_run()
	tap(KEY_A)
	check(hud._state == 1 and hud._last_mode == FruitSlicer.Mode.ZEN and cuts.size() == 1, "结算 A 重试不出刀")
	hud._slicer._end_run()
	tap(KEY_B)
	check(hud._state == 0, "结算 B 回首页")
	check_restart("水果返回首页")
	tap(KEY_B)
	await process_frame
	check(lobby.active == null and lobby.simulation, "JoyFruit 首页 B 回大厅")
	tap(KEY_LEFT)

func check_monster_keys() -> void:
	tap(KEY_LEFT)
	tap(KEY_LEFT)
	check(lobby.selected == 2 and lobby.visible_games() == [0,1,2,3], "四张卡片同屏，可选怪兽")
	tap(KEY_K,true)
	check_guide(&"lobby","选中的游戏",["合击"])
	tap(KEY_B)
	await shot("monster-card")
	click(793,300)
	var game := lobby.controls as MonsterGame
	var b := game.battle
	check(game.simulation and game.settings.path.is_empty() and game.can_restart_for_update(), "怪兽模拟不写正式设置")
	await shot("monster-home")
	tap(KEY_Y)
	check(game.panel == "guide" and not game.can_restart_for_update(), "怪兽玩法页")
	tap(KEY_B)
	tap(KEY_SHIFT)
	check(game.panel == "help", "轻按摇杆显示连接帮助")
	tap(KEY_B)
	tap(KEY_PLUS)
	tap(KEY_DOWN)
	tap(KEY_A)
	check(game.settings.muted and game.sounds.muted, "切换静音")
	tap(KEY_A)
	tap(KEY_B)
	tap(KEY_A)
	check(game.page == "fight" and b.shots.is_empty(), "开始不穿透")
	key_event(KEY_F,true)
	key_event(KEY_F,true,false,false,true)
	key_event(KEY_F,false)
	tap(KEY_J)
	check(b.attacks == [1,1] and b.links == 1, "长按不连发，双人合击")
	# 用固定步长跑完第一发，同时保留游戏实际的输入和反馈路径。
	for i in 21: game._physics_process(1.0/60)
	check(b.hp == 234 and game.score == 260, "冰火合击只结算一次")
	tap(KEY_L)
	tap(KEY_R)
	check(b.guard[0]>3 and b.guard[1]>3, "双人保护罩")
	key_event(KEY_D,true)
	tap(KEY_K,true)
	check_guide(&"monster", "合击", ["转腕","追浪","切水果"])
	check(game.page == "pause" and game.held[0] == -1, "说明暂停，蓄力丢弃")
	await shot("monster-guide")
	tap(KEY_B)
	key_event(KEY_D,false)
	tap(KEY_A)
	tap(KEY_SPACE)
	check(b.attacks == [2,2], "空格让双方各挥一次")
	tap(KEY_ESCAPE)
	tap(KEY_B)
	check(game.page == "home", "暂停回首页")
	tap(KEY_A)
	for i in 10:
		tap(KEY_F)
		check(b.attacks[0] == i+1 and b.shots.size() == mini(4,i+1), "快速连续输入 %d" % i)
		for frame in 6:
			game._physics_process(1.0/60)
		check(game.score == maxi(0,i-2)*60, "飞弹逐次命中")
	for frame in 60: game._physics_process(1.0/60)
	check(game.score == 600 and b.shots.is_empty(), "停手后没有多余伤害")
	click(270,320)
	click(1000,320)
	check(b.attacks == [11,1], "鼠标分区出招")
	tap(KEY_MINUS)
	tap(KEY_B)
	tap(KEY_B)
	await process_frame
	check(lobby.active == null and lobby.selected == 2 and not is_instance_valid(game), "返回大厅释放场景")
	tap(KEY_RIGHT)
	await check_cloud_post()
	tap(KEY_RIGHT)

func check_cloud_post() -> void:
	check(lobby.selected == 3, "怪兽右侧是邮局")
	click(1099,300)
	var post := lobby.controls
	check(post.simulation and post.page == "title" and post.journal.path.is_empty(), "邮局模拟存档隔离")
	tap(KEY_ENTER)
	check(post.page == "hello" and post.hug == 0, "开始键不会触发拥抱")
	tap(KEY_K,true)
	check_guide(&"cloud_post","兔子云",["合击","挥刀","转腕"])
	check(post.panel == "pause", "打开说明会暂停送信")
	tap(KEY_B)
	tap(KEY_A)
	tap(KEY_ESCAPE)
	tap(KEY_B)
	check(post.page == "title", "暂停 B 回邮局")
	tap(KEY_B)
	await process_frame
	check(lobby.active == null and not is_instance_valid(post), "邮局释放输入、声音与场景")

func check_guide(expected: StringName, included: String, excluded: Array) -> void:
	var current: StringName = lobby.guide.page_id()
	check(lobby.guide.visible and current == expected, "说明匹配当前场景 " + str(expected))
	var content := str(lobby.guide.PAGES[current])
	check(included in content, "说明包含当前操作 " + included)
	for value: String in excluded:
		check(value not in content, "说明不混入其他页面操作 " + value)

func run() -> void:
	check(ProjectSettings.get_setting("display/window/size/mode") == Window.MODE_FULLSCREEN, "默认全屏启动")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("capture"):
		check(root.mode == Window.MODE_FULLSCREEN, "图形回归确认启动时已进入全屏")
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
	for code in [KEY_A, KEY_B, KEY_X, KEY_Y, KEY_L, KEY_R, KEY_PLUS, KEY_EQUAL, KEY_MINUS, KEY_SHIFT]:
		tap(code)
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	click(900,300)
	tap(KEY_K)
	check(lobby.selected == 0 and lobby.active == null and not lobby.guide.visible,"大厅键鼠默认锁定")
	check(not lobby.guide.preview_restart_requested.has_connections(), "普通运行没有云端更新服务")
	lobby.guide.preview_restart_requested.connect(func() -> void: restart_requests += 1)
	send_r(false)
	send_r(false, true)
	send_r(true, true)
	send_r(true, false, true)
	send_r(true, false, false, true)
	send_r(true, false, false, false, true)
	check(restart_requests == 0, "单按 R、Ctrl、额外修饰键和按住重复都不触发")
	check_restart("大厅")
	tap(KEY_K,true)
	check(lobby.guide.visible and not lobby.simulation,"仅打开说明")
	check_guide(&"lobby", "进入选中的游戏", ["转腕", "追浪", "暂停", "挥刀"])
	check_restart("键鼠说明")
	tap(KEY_K,true)
	check(not lobby.guide.visible and not lobby.simulation, "再次按快捷键关闭说明，保持手柄模式")
	tap(KEY_K,true)
	await shot("help")
	tap(KEY_RIGHT)
	button(JOY_BUTTON_A)
	check(lobby.active == null and lobby.selected == 0,"说明不穿透")
	tap(KEY_ESCAPE)
	check(not lobby.guide.visible and not lobby.simulation,"取消保持锁定")
	tap(KEY_K,true)
	tap(KEY_A)
	check(lobby.simulation and not lobby.active, "说明 A 仅启用模拟")
	check_selection_sound()
	await check_rope_keys()
	await check_fruit_keys()
	await check_monster_keys()
	tap(KEY_PLUS)
	check(lobby.active != null and lobby.active.has_node("Game"), "大厅加号进入选中的游戏")
	tap(KEY_K,true)
	tap(KEY_BACKSPACE)
	hover(487,300)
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
	tap(KEY_R)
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
	check_guide(&"rope", "转腕", ["追浪", "挥刀", "选中的游戏"])
	await shot("rope-guide")
	tap(KEY_ENTER)
	tap(KEY_B)
	check(game.panel == "summary","结束本组")
	tap(KEY_ENTER)
	check(game.session.state == &"playing" and game.session.score == 0,"重试")
	tap(KEY_TAB)
	await process_frame
	check(lobby.active == null and lobby.simulation,"回到大厅保留模拟")
	tap(KEY_RIGHT)
	await shot("second")
	tap(KEY_K,true)
	check_guide(&"lobby", "进入选中的游戏", ["转腕", "追浪", "暂停", "挥刀"])
	tap(KEY_ESCAPE)
	tap(KEY_ENTER)
	hud = lobby.active.get_node("GameHud")
	check(hud.simulation and not hud.save_scores,"模拟分数隔离")
	await shot("fruit")
	tap(KEY_RIGHT)
	tap(KEY_ENTER)
	check(hud._state == 1 and hud._last_mode == FruitSlicer.Mode.CLASSIC,"JoyFruit 方向键选模式后回车")
	tap(KEY_ESCAPE)
	tap(KEY_B)
	tap(KEY_R)
	check(hud._state == 1 and hud._last_mode == FruitSlicer.Mode.CLASSIC,"键盘开始冒险")
	tap(KEY_K,true)
	check_guide(&"fruit", "挥刀", ["跳绳", "转腕", "选中的游戏"])
	await shot("fruit-help")
	tap(KEY_SPACE)
	click(950,790)
	check(hud._paused and lobby.guide.visible,"说明遮挡时暂停")
	click(570,920)
	check(not lobby.guide.visible and lobby.simulation and hud._paused,"高分辨率下点击关闭说明不穿透")
	tap(KEY_B)
	tap(KEY_TAB)
	await process_frame
	click(487,300)
	check(lobby.active != null and lobby.active.has_node("GameHud"),"鼠标进入 JoyFruit")
	click(650,780)
	check(lobby.controls._state == 1 and lobby.controls._last_mode == FruitSlicer.Mode.ZEN, "鼠标进入畅切")
	tap(KEY_TAB)
	await process_frame
	click(260,300)
	check(lobby.active.has_node("Game"),"鼠标选游戏")
	check_rope_taps()
	tap(KEY_K,true)
	tap(KEY_BACKSPACE)
	tap(KEY_A)
	tap(KEY_ENTER)
	check(not lobby.simulation and lobby.active == null,"退出模拟并恢复默认")
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_A)
	check(lobby.controls.connecting(), "怪兽无设备显示连接")
	tap(KEY_A)
	tap(KEY_SPACE)
	check(lobby.controls.page == "home" and lobby.controls.battle.attacks == [0,0], "怪兽默认键鼠无效")
	await shot("monster-connect")
	tap(KEY_K, true)
	tap(KEY_ENTER)
	check(lobby.controls.simulation and not lobby.controls.connecting(), "无设备启用怪兽模拟")
	tap(KEY_K, true)
	tap(KEY_BACKSPACE)
	check(not lobby.simulation and not lobby.active, "退出怪兽模拟")
	lobby.free()
	await create_timer(0.4).timeout
	print("LOBBY CHECKS %d FAILED %d" % [checks, failures])
	quit(1 if failures else 0)
