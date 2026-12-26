extends SceneTree
const Game = preload("res://games/rope/scripts/daily.gd")
const Replay = preload("res://addons/motion_game_core/runtime/replay.gd")
var checks := 0
var failed := 0
var g: Game

func check(ok: bool,title: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		push_error(title)

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func pair(ms: int,gap:=10) -> void:
	for i in 2:
		g.handle({"action":&"swing","source":&"joy","time_ms":ms+i*gap},i)

func press(button: JoyButton,id:=821) -> void:
	var e := InputEventJoypadButton.new()
	e.device=id
	e.button_index=button
	e.pressed=true
	g._input(e)

func calibrate(i: int) -> void:
	var hand := g.hands[i]
	hand.device=820+i
	hand.recenter()
	var rest: Array=[]
	for j in 51: rest.append([j*20,0.01,0.0,0.0])
	check(Replay.play(rest,hand.sample) and hand.calibrated,"静止校准")

func fake_desktop_input() -> void:
	for k in [KEY_F,KEY_J,KEY_ENTER,KEY_TAB,KEY_S,KEY_ESCAPE,KEY_Q,KEY_M,KEY_C,KEY_R,KEY_LEFT,KEY_RIGHT]:
		key(k)
	for p in [Vector2(600,630),Vector2(1040,52),Vector2(1199,52),Vector2(100,418),Vector2(1180,641)]:
		var e := InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=true
		g._input(e)

func _initialize() -> void:
	run.call_deferred()

func check_cadence() -> void:
	# 每 20 毫秒一帧。两只手镜像转动，途中加速、减速，比较圈内位置和落地次数。
	var periods := [45,10,15,22,45,9,10,10,8,45]
	var ms := 10000
	var landings := 0
	var before := g.today
	g.begin()
	for n: int in periods:
		var error := 0.0
		for j in n:
			var angle := TAU*j/n
			for side in 2:
				var spin := Vector3(4*cos(angle)*(1-2*side),4*sin(angle),0)
				g.hands[side].sample(spin+g.hands[side].bias,ms)
			g._physics_process(0.02)
			error=maxf(error,absf(wrapf(g.rope_phase()-angle/TAU,-0.5,0.5)))
			if g.landing==1.0: landings+=1
			ms+=20
		check(error<0.02,"绳圈跟随双腕转动 %d ms，最大偏差 %.3f 圈"%[n*20,error])
	check(landings==periods.size() and g.today-before==landings,"变速转腕一圈一跳一次落地")
	g._physics_process(2.0)
	check(g.turns_left==0 and g.landing==0 and g.today-before==landings,"停手后没有额外动作")
	g.finish()
	g.close_page()

func run() -> void:
	var scene := preload("res://games/rope/scenes/main.tscn").instantiate()
	root.add_child(scene)
	g=scene.get_node("Game")
	g.set_physics_process(false)
	g.fx.muted=true
	check(g.goal==100 and g.today==0 and g.file=="","默认目标与隔离存档")
	for h in g.hands:
		h.set_physics_process(false)
		h.unbind()
	fake_desktop_input()
	g.begin()
	pair(500)
	check(g.connecting() and g.session.state==&"ready" and g.today==0 and g.panel=="","无手柄禁止开始")
	g._process(1.0)
	check(not g.music.playing,"等待配对时不播放背景音乐")
	calibrate(0)
	press(JOY_BUTTON_A,820)
	pair(600)
	check(g.connecting() and g.today==0,"单只手柄锁定")
	calibrate(1)
	press(JOY_BUTTON_A,820)
	press(JOY_BUTTON_A,999)
	pair(700)
	check(g.ready_pair() and g.connecting() and g.today==0,"仅右手确认配对")
	press(JOY_BUTTON_A)
	check(not g.connecting() and g.session.state==&"ready","完成配对")
	g._process(1.0)
	var song := g.music.stream as AudioStreamOggVorbis
	check(song != null and song.loop and absf(song.get_length()-64.0)<0.05,"配乐是 64 秒循环")
	check(g.music.playing and g.music.volume_db == Game.MUSIC_MENU_DB,"配对后首页轻声播放")
	var playback := g.music.get_stream_playback()
	fake_desktop_input()
	check(g.panel=="" and g.session.state==&"ready" and g.outfit==0 and not g.muted,"禁用桌面快捷键和点击")
	press(JOY_BUTTON_A,999)
	check(g.session.state==&"ready","忽略未绑定设备")
	press(JOY_BUTTON_LEFT_SHOULDER,820)
	check(g.pairing_help,"连接说明")
	press(JOY_BUTTON_B)
	g.handle({"action":&"swing","source":&"keyboard","time_ms":101},0)
	g.handle({"action":&"swing","source":&"joy","time_ms":105},1)
	check(g.today==0,"不能混入键盘事件")
	g.handle({"action":&"swing","source":&"joy","time_ms":109},0)
	check(g.today==1 and g.session.state==&"playing","双手直接起跳")
	g._process(1.0)
	check(g.music.volume_db == Game.MUSIC_PLAY_DB and g.music.volume_db > Game.MUSIC_MENU_DB,"开跳后提高音乐音量")
	fake_desktop_input()
	check(g.session.state==&"playing" and g.today==1 and g.panel=="","游戏中键鼠无效")
	g._physics_process(90)
	check(g.session.state==&"playing" and g.today==1,"休息无倒计时")
	press(JOY_BUTTON_START)
	pair(800)
	check(g.panel=="pause" and g.today==1,"暂停不计数")
	g._process(1.0)
	check(g.music.stream_paused,"暂停时冻结配乐")
	press(JOY_BUTTON_A)
	pair(1000,201)
	check(g.today==1,"超窗")
	g._process(1.0)
	check(g.music.playing and not g.music.stream_paused and g.music.get_stream_playback()==playback,"继续时保留原播放实例")
	pair(2000,200)
	pair(2250,20)
	check(g.today==2,"双手边界和回摆")
	press(JOY_BUTTON_BACK,820)
	press(JOY_BUTTON_B)
	check(g.session.state==&"finished" and g.panel=="summary","结算")
	g._process(1.0)
	check(g.music.playing and g.music.volume_db == Game.MUSIC_MENU_DB,"结算回到首页音量")
	press(JOY_BUTTON_A)
	check(g.session.score==0 and g.today==2,"分组累计")
	press(JOY_BUTTON_DPAD_LEFT,820)
	press(JOY_BUTTON_DPAD_LEFT,820)
	check(g.goal==20,"目标调整")
	for i in 18: pair(3000+i*500)
	check(g.today==20 and g.celebrate>0,"达标")
	pair(14000)
	check(g.today==21 and g.session.score==19,"达标后继续")
	press(JOY_BUTTON_X)
	check(g.panel=="history" and g.session.state==&"paused","记录暂停")
	press(JOY_BUTTON_B)
	check(g.panel=="pause","从记录返回")
	press(JOY_BUTTON_Y)
	press(JOY_BUTTON_DPAD_UP,820)
	press(JOY_BUTTON_A)
	check(g.outfit==1 and g.panel=="settings","切换帽子")
	var axis := InputEventJoypadMotion.new()
	axis.axis=JOY_AXIS_LEFT_Y
	axis.device=820
	axis.axis_value=0.9
	g._input(axis)
	g._input(axis)
	check(g.setting_row==0,"摇杆越阈值只移动一次")
	press(JOY_BUTTON_B)
	press(JOY_BUTTON_B)
	press(JOY_BUTTON_B)
	g.file="user://daily_test_%d.cfg"%Time.get_ticks_usec()
	g.option(Game.Setting.MUSIC)
	g._process(0.5)
	check(not g.music_enabled and g.music.stream_paused and not g.muted,"音乐独立关闭")
	g.load_day("2026-12-31")
	g.today=42
	g.save()
	g.load_day("2027-01-01")
	check(g.today==0 and g.date_back(1)=="2026-12-31","跨年重置")
	g.today=5
	g.save()
	var disk := ConfigFile.new()
	check(disk.load(g.file)==OK and disk.get_value("jumps","2026-12-31")==42 and disk.get_value("jumps","2027-01-01")==5 and disk.get_value("prefs","goal")==20,"本地持久化")
	check(disk.get_value("prefs","music_enabled",true)==false,"保存背景音乐偏好")
	g.option(Game.Setting.MUSIC)
	g._process(1.0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.file))
	g.file=""
	g.load_day(Time.get_date_string_from_system())
	press(JOY_BUTTON_RIGHT_SHOULDER)
	check(g.connecting() and not g.hands[0].calibrated and not g.hands[1].calibrated,"重新校准")
	calibrate(0)
	calibrate(1)
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_A)
	check_cadence()
	g.begin()
	for j in 200:
		var angle:=TAU*j/25.0
		for i in 2:
			g.hands[i].sample(Vector3(4*cos(angle)*(1-2*i)+0.01,4*sin(angle),0),1020+j*20)
	print("8 rotations: ",g.session.score)
	check(g.session.score==8,"左右反向连续八圈")
	for j in 50:
		for i in 2: g.hands[i].sample(Vector3(0.01,0.1,0),5020+j*20)
	check(g.session.score==8,"轻微抖动")
	g.hands[0]._connection(820,false)
	check(g.panel=="pause" and not g.ready_pair(),"断线暂停")
	g._process(1.0)
	check(g.music.stream_paused,"断连时音乐暂停")
	fake_desktop_input()
	press(JOY_BUTTON_A)
	pair(8200)
	check(g.connecting() and g.session.score==8 and g.panel=="pause","断线无降级")
	calibrate(0)
	pair(8600)
	check(g.session.score==8 and g.panel=="pause","重连后等确认")
	press(JOY_BUTTON_B)
	pair(9000)
	check(g.session.score==9 and g.session.state==&"playing","位置式 A 恢复")
	g._process(1.0)
	check(g.music.playing and not g.music.stream_paused,"重连确认后恢复音乐")
	press(JOY_BUTTON_X)
	check(g.panel=="settings","位置式 Y 设置")
	press(JOY_BUTTON_A)
	press(JOY_BUTTON_B)
	g.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(g.panel=="pause","失焦保护")
	g._process(1.0)
	check(g.music.stream_paused,"失焦后不在后台播放")
	g.hands[1].unbind()
	for period in [6,8,10,12,16,25,45]:
		var wrist := preload("res://games/rope/scripts/wrist.gd").new()
		wrist.calibrated=true
		var count := [0]
		wrist.action.connect(func(_event: Dictionary): count[0]+=1)
		for j in 8*period:
			var a: float = TAU*j/period
			wrist.sample(Vector3(cos(a),sin(a),0)*4,100+j*20)
		check(count[0]==8,"连续绕圈 %d ms"%[period*20])
		wrist.free()
	scene.free()
	await create_timer(0.4).timeout
	print("DAILY CHECKS ",checks," FAILED ",failed)
	quit(failed)
