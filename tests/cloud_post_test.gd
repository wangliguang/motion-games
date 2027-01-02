extends SceneTree
const Story = preload("res://games/cloud_post/story.gd")
const Flight = preload("res://games/cloud_post/flight.gd")
var game: Story
var count := 0
var failed := 0

func _initialize() -> void:
	start.call_deferred()

func verify(value: bool, msg: String) -> void:
	count += 1
	if not value:
		push_error(msg)
		failed += 1

func key(button: int) -> void:
	for pressed in [true,false]:
		var e := InputEventJoypadButton.new()
		e.device = 77
		e.button_index = button
		e.pressed = pressed
		root.push_input(e)

func axis(id: int, amount: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = id
	e.axis_value = amount
	e.device = 77
	root.push_input(e)

func tick(seconds: float) -> void:
	for frame in ceili(seconds*60):
		game._process(1.0/60)

func shot(id: String) -> void:
	if not OS.get_cmdline_user_args().has("capture"): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/post-"+id+".png")

func start() -> void:
	var lobby = load("res://hub/lobby.tscn").instantiate()
	root.add_child(lobby)
	lobby.set_simulation(true)
	lobby.selected = 3
	await shot("lobby")
	key(JOY_BUTTON_A)
	game = lobby.controls
	verify(game.pad.device == 77 and game.page == "title","大厅进入时绑定原手柄，第一次按键不穿透")
	game.set_process(false)
	tick(0.6)
	await shot("title")
	verify(game.journal.path == "" and game.settings.path == "", "沙盒不写存档和设置")
	key(JOY_BUTTON_START)
	axis(JOY_AXIS_LEFT_Y,0.81)
	axis(JOY_AXIS_LEFT_Y,0.91)
	verify(game.row == 1, "持续推一次只选一行")
	axis(JOY_AXIS_LEFT_Y,0)
	key(JOY_BUTTON_A)
	verify(game.settings.muted, "静音生效")
	key(JOY_BUTTON_A)
	await shot("settings")
	key(JOY_BUTTON_B)
	key(JOY_BUTTON_A)
	tick(0.8)
	await shot("hello")
	axis(JOY_AXIS_LEFT_X,0.11)
	tick(1)
	verify(game.x == 430, "小幅漂移不移动")
	key(JOY_BUTTON_A)
	tick(0.7)
	await shot("hug")
	tick(1.2)
	verify(game.page=="mail", "抱抱后去取信")
	await shot("mail")
	axis(JOY_AXIS_LEFT_X,-1)
	tick(0.27)
	key(JOY_BUTTON_A)
	axis(JOY_AXIS_LEFT_X,0)
	tick(1.0)
	verify(game.page=="find", "走近邮筒取信")
	await shot("yard")
	key(JOY_BUTTON_X)
	key(JOY_BUTTON_X)
	verify(game.journal.replays==2 and game.sound.pending.is_empty(), "两次重播不叠音")
	axis(JOY_AXIS_LEFT_X,1)
	tick(1.1)
	axis(JOY_AXIS_LEFT_X,0)
	tick(0.1)
	verify(game.nearby()==0, "可拿蓝色")
	key(JOY_BUTTON_A)
	tick(0.4)
	verify(game.page=="find" and game.journal.retries==1, "蓝气球有反馈，不丢进度")
	await shot("blue")
	tick(2.3)
	key(JOY_BUTTON_A)
	tick(3)
	verify(game.journal.retries==2, "第二次示范")
	await shot("help")
	axis(JOY_AXIS_LEFT_X,1)
	tick(0.48)
	key(JOY_BUTTON_A)
	tick(0.15)
	axis(JOY_AXIS_LEFT_X,0)
	verify(game.page=="wind" and game.journal.result=="example", "移动中短按缓冲，示范独立记录")
	await shot("wind")
	tick(3.2)
	verify(game.page=="flight", "风吹走信后起飞")
	tick(1.9)
	await shot("flight")
	var when := game.flight.time
	key(JOY_BUTTON_BACK)
	tick(1.5)
	await shot("pause")
	verify(game.flight.time == when, "暂停冻结")
	key(JOY_BUTTON_A)
	axis(JOY_AXIS_LEFT_Y,-1)
	tick(0.42)
	axis(JOY_AXIS_LEFT_Y,0)
	tick(2.28)
	verify(game.flight.direct==1,"直接接星")
	axis(JOY_AXIS_RIGHT_Y,1)
	tick(0.85)
	axis(JOY_AXIS_RIGHT_Y,0)
	tick(2.22)
	await shot("bunny")
	verify(game.flight.ears>0,"兔子云奖励耳朵")
	key(JOY_BUTTON_START)
	key(JOY_BUTTON_B)
	when = game.flight.time
	var height := game.flight.y
	key(JOY_BUTTON_A)
	verify(is_equal_approx(game.flight.time,when) and game.flight.stars==1 and game.flight.y == height,"从飞行中断点恢复")
	game.simulation = false
	var keyboard := InputEventKey.new()
	keyboard.pressed = true
	keyboard.keycode = KEY_PLUS
	root.push_input(keyboard)
	verify(game.panel == "", "正式模式忽略键盘")
	game._connection(77,false)
	tick(1)
	verify(game.lost and game.flight.time==when,"断线冻结")
	key(JOY_BUTTON_A)
	verify(not game.lost and game.panel.is_empty(),"重连确认不穿透")
	game.simulation = true
	tick(5.25)
	await shot("assist")
	tick(57)
	verify(game.flight.stars == 7 and game.flight.direct<7,"漏星由泡泡接回")
	await shot("arrival")
	key(JOY_BUTTON_START)
	key(JOY_BUTTON_B)
	key(JOY_BUTTON_A)
	verify(game.flight.time == Flight.DURATION, "到站时保存再进仍能接信")
	key(JOY_BUTTON_A)
	tick(0.64)
	verify(game.page=="flight" and game.flight.catch_time>0, "接信飞扑中")
	await shot("catch")
	tick(1.35)
	await shot("open")
	key(JOY_BUTTON_A)
	tick(3)
	await shot("pillow")
	axis(JOY_AXIS_LEFT_X,0.86)
	tick(0.4)
	verify(game.blue and game.last_cue==["blue"], "选蓝抱枕，会念出 blue")
	await shot("pillow-blue")
	key(JOY_BUTTON_A)
	tick(2.5)
	await shot("lighting")
	tick(3.7)
	await shot("stars")
	tick(2)
	verify(game.page=="card" and game.lit==7, "点亮七星后打开贺卡")
	await shot("card")
	key(JOY_BUTTON_A)
	tick(1)
	await shot("night")
	verify(game.page=="night" and game.journal.blue and game.journal.done, "晚安记住抱枕")
	key(JOY_BUTTON_B)
	key(JOY_BUTTON_A)
	verify(game.page=="night" and game.blue, "再进小屋保留颜色")
	key(JOY_BUTTON_A)
	axis(JOY_AXIS_LEFT_X,-0.8)
	key(JOY_BUTTON_A)
	verify(game.page=="night" and not game.journal.blue and game.journal.result=="example","换色不计听力")
	key(JOY_BUTTON_B)
	key(JOY_BUTTON_X)
	await shot("report")
	key(JOY_BUTTON_B)
	key(JOY_BUTTON_Y)
	verify(game.page=="hello" and game.ball_red == 0 and game.journal.retries==0, "再送信调换气球位置")
	game._go("find")
	game.x = 995
	key(JOY_BUTTON_A)
	verify(game.journal.result == "alone", "独立找对记录")
	game.journal.birthday = false
	game._go("stars")
	tick(7.5)
	verify(game.page=="night", "关闭生日彩蛋自动进入晚安")
	test_save()
	game.pad.bind(77,"Joy-Con (L)")
	key(JOY_BUTTON_DPAD_LEFT)
	verify(game.page=="title", "单左手柄方向左返回")
	key(JOY_BUTTON_DPAD_RIGHT)
	verify(game.page=="night", "单左手柄方向右确认")
	test_response()
	lobby.free()
	await process_frame
	print("CLOUD POST CHECKS %d FAILED %d" % [count,failed])
	quit(int(failed>0))

func test_save() -> void:
	var record := Story.Journal.new()
	record.path = "user://cloud_post_test_%d.cfg" % OS.get_process_id()
	record.blue = true
	record.checkpoint = "flight"
	record.flight_time = 60
	record.flight_height = 713.5
	record.save()
	var loaded := Story.Journal.new()
	loaded.path = record.path
	loaded.restore()
	verify(loaded.blue and loaded.checkpoint=="flight" and loaded.flight_time==60 and loaded.flight_height==713.5, "独立文件读写回归")
	DirAccess.remove_absolute(record.path)

func test_response() -> void:
	var pad := Story.Pad.new()
	verify(pad.speed(0.18,false)==0 and pad.speed(0.18,true)>0,"两档死区")
	verify(pad.speed(-1,false)==-1 and pad.speed(1,false)==1,"满杆范围对称")
	for hz in [30,60,120]:
		var flight := Flight.new()
		var dt := 1.0 / float(hz)
		flight.advance(dt,1)
		verify(flight.y > 540, "首次拨杆在当前逻辑帧移动 %d Hz" % hz)
		for i in int(hz*0.2): flight.advance(dt,1)
		var start := flight.y
		flight.advance(dt,-1)
		verify(flight.y < start, "反向在当前逻辑帧生效 %d Hz" % hz)
		for i in int(hz*0.2): flight.advance(dt,-1)
		start = flight.y
		for i in ceili(hz*0.07): flight.advance(dt,0)
		verify(flight.velocity == 0 and start-flight.y < 20, "松杆在 20 像素内停住 %d Hz" % hz)
		for i in 60*hz:
			flight.advance(dt,0)
		verify(flight.stars == 7, "放开摇杆仍能到站集齐星星 %d Hz" % hz)
