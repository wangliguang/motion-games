extends Node

const SwitchKeys = preload("res://hub/switch_keys.gd")

signal return_requested
var simulation := false
var guide_open := false
const Wrist = preload("res://games/rope/scripts/wrist.gd")
const TARGETS := [20,50,100,150,200,300,500,1000]
const GAP_MS := 200
const MIN_CYCLE_MS := Wrist.REARM_MS
const FIRST_TURN := 0.34
const LAND_PHASE := 0.82
const GROUND_FRACTION := 2.0 * (1.0 - LAND_PHASE)
var session := preload("res://addons/motion_game_core/runtime/round.gd").new()
var fx := preload("res://games/rope/scripts/impact.gd").new()
var hands: Array[Wrist] = []
var stamps: Array[int] = [-1,-1]
var last_jump := -1
var last_was_tap := false
enum Setting { SENSITIVITY, SOUND, MUSIC, VIBRATION, REDUCED, OUTFIT }
var setting_row := 0
var pairing_help := false
var pair_confirmed := false
var connection_issue := ""
var vertical_axis := 0
var horizontal_axis := 0
var labels_swapped := false
var focused := true
var panel := ""
var page_before := ""
var day := ""
var today := 0
var goal := 100
var config := ConfigFile.new()
var muted := false
var music_enabled := true
@onready var music: AudioStreamPlayer = $Music
const MUSIC_PLAY_DB := -7.0
const MUSIC_MENU_DB := -13.0
var vibration := true
var easy := true
var reduced := false
var turns_left := 0.0
var turns_per_second := 0.0
var last_wrist_phase := -1.0
var landing := 0.0
var celebrate := 0.0
var pop := 0.0
var hint := ""
var hint_time := 0.0
var idle := 0.0
var check_date := 0.0
var outfit := 0
var file := "user://daily.cfg"
var save_failed := false

func _ready() -> void:
	simulation = get_parent().get_meta("simulation", false)
	if simulation or OS.get_cmdline_args().has("--script"): file = ""
	if file!="": config.load(file)
	load_day(Time.get_date_string_from_system())
	goal = config.get_value("prefs","goal",100)
	if goal not in TARGETS: goal=100
	muted = config.get_value("prefs","muted",false)
	music_enabled = config.get_value("prefs","music_enabled",not muted)
	vibration = config.get_value("prefs","vibration",true)
	easy = config.get_value("prefs","easy",true)
	reduced = config.get_value("prefs","reduced",false)
	outfit = clampi(config.get_value("prefs","outfit",0),0,2)
	add_child(fx)
	fx.muted=muted
	for track: AudioStreamPlayer in fx.tracks.values(): track.volume_db=-6.5
	fx.tracks["launch"].volume_db = -10.5
	for i in 2:
		var hand := Wrist.new()
		hand.keyboard=false
		hand.auto_bind=false
		hand.player_id=i+1
		hand.detector.threshold = 2.0 if easy else 3.0
		hands.append(hand)
		add_child(hand)
		# 菜单统一在本节点读取，避免框架默认确认键与竖握键位重复响应。
		hand.set_process_input(false)
		hand.action.connect(handle.bind(i))
		hand.status_changed.connect(_status)
	if simulation: return
	Input.joy_connection_changed.connect(_connection)
	scan()

# 配乐随场景释放，暂停时保留播放位置。跳跃判定不依赖音乐时钟。
func _process(delta: float) -> void:
	if not music_enabled or not focused or guide_open or connecting() or session.state == &"paused":
		if music.playing and not music.stream_paused:
			music.stream_paused = true
			music.volume_db = -40.0
		return
	if music.stream_paused:
		music.stream_paused = false
	if not music.playing:
		music.play()
	var target := MUSIC_PLAY_DB if session.state == &"playing" else MUSIC_MENU_DB
	if music.volume_db != target:
		music.volume_db = move_toward(music.volume_db, target, 42.0 * delta)

func load_day(date: String) -> void:
	if day==date: return
	day=date
	today=config.get_value("jumps",day,0)
	celebrate=0

func date_back(days: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(day)-86400*days)

func save() -> void:
	config.set_value("jumps",day,today)
	config.set_value("targets",day,goal)
	for prop in ["goal","muted","music_enabled","easy","vibration","reduced","outfit"]:
		config.set_value("prefs",prop,get(prop))
	if file!="": save_failed=config.save(file)!=OK

func change_goal(step: int) -> void:
	goal=TARGETS[clampi(TARGETS.find(goal)+step,0,TARGETS.size()-1)]
	save()

func option(row: int) -> void:
	match row:
		Setting.SENSITIVITY:
			easy=not easy
			for h in hands: h.detector.threshold=2.0 if easy else 3.0
		Setting.SOUND:
			muted=not muted
			fx.muted=muted
			if muted: fx.stop()
		Setting.MUSIC: music_enabled = not music_enabled
		Setting.VIBRATION:
			vibration=not vibration
			if not vibration: stop_rumble()
		Setting.REDUCED: reduced=not reduced
		Setting.OUTFIT: outfit=(outfit+1)%3
	save()

func _connection(_id: int,_connected: bool) -> void:
	scan.call_deferred()

func scan() -> void:
	connection_issue=""
	for id in Input.get_connected_joypads():
		var title := Input.get_joy_name(id).to_lower()
		if "joy-con" not in title and "joycon" not in title:
			if not ready_pair(): connection_issue="请分别连接两只支持体感的 Joy-Con"
			continue
		if "pair" in title or ("(l)" in title and "(r)" in title) or "(l+r)" in title:
			connection_issue="当前为合并手柄，请分别配对后重启游戏"
			continue
		if "(l)" in title or "left" in title: bind_hand(0,id)
		elif "(r)" in title or "right" in title: bind_hand(1,id)
		else: connection_issue="按左手柄 L、右手柄 R 分别绑定"

func bind_hand(i: int,id: int) -> void:
	if id<0 or hands[i].device>=0 or hands[1-i].device==id: return
	if not hands[i].bind_device(id):
		connection_issue="未能启用体感，请断开后重新连接手柄"

func ready_pair() -> bool:
	return hands.size()==2 and hands[0].device>=0 and hands[1].device>=0 and hands[0].device!=hands[1].device and hands[0].calibrated and hands[1].calibrated

func connecting() -> bool:
	return pairing_help or (not simulation and (not pair_confirmed or not ready_pair()))

func _status(_message: String) -> void:
	if not ready_pair():
		pair_confirmed=false
		pairing_help=false
		pause_game()

func pulse() -> void:
	if not vibration or connecting(): return
	for h in hands:
		if h.device in Input.get_connected_joypads():
			Input.start_joy_vibration(h.device,0.28,0.25,0.042)

func stop_rumble() -> void:
	for h in hands:
		if h.device in Input.get_connected_joypads(): Input.stop_joy_vibration(h.device)

func reset_input() -> void:
	stamps.fill(-1)
	vertical_axis=0
	horizontal_axis=0
	last_jump=-1
	last_was_tap=false
	turns_left=0.0
	last_wrist_phase=-1.0
	landing=0.0
	pop=0.0
	for hand in hands: hand.cancel()
	stop_rumble()
	fx.stop()
	hint_time=0

func set_guide_open(value: bool) -> void:
	guide_open = value
	if value: pause_game()
	else: reset_input()

func pause_game() -> void:
	if session.state==&"playing":
		session.apply(&"pause")
		panel="pause"
	reset_input()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		focused=false
		pause_game()
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		focused=true

func open_page(name_: String) -> void:
	if connecting(): return
	if name_=="settings": setting_row=0
	if panel==name_:
		close_page()
		return
	if session.state==&"playing": pause_game()
	if panel not in ["history","settings"]: page_before=panel
	panel=name_
	reset_input()

func close_page() -> void:
	if panel in ["history","settings"]:
		panel=page_before
	elif panel=="pause":
		begin()
	else: panel=""

func begin(auto_start:=false) -> void:
	if panel in ["history","settings"] or session.state==&"playing": return
	if connecting() or not focused: return
	if session.state!=&"paused":
		celebrate=0
		idle=0
	panel=""
	if not auto_start: reset_input()
	session.apply(&"confirm")

func finish() -> void:
	if session.state==&"paused": session.apply(&"confirm")
	if session.state!=&"playing": return
	session.apply(&"finish")
	reset_input()
	celebrate=0
	panel="summary"
	save()

func handle(event: Dictionary, side: int) -> void:
	if side not in [0,1] or event.get("source") != (&"simulation" if simulation else &"joy"): return
	if event.action==&"disconnected":
		pair_confirmed=false
		pause_game()
		return
	if guide_open or event.action!=&"swing" or connecting() or not focused: return
	if panel!="" or session.state==&"paused": return
	var ms: int=event.time_ms
	if ms<=stamps[side]: return
	stamps[side]=ms
	if stamps[1-side]<0 or absi(ms-stamps[1-side])>GAP_MS: return
	stamps.fill(-1)
	# 连续点按有独立的按下沿，无须用手柄的防抖窗口过滤。混用 F/J 和空格仍去重。
	var tap: bool = simulation and event.get("both", false)
	if last_jump>=0 and ms-last_jump<MIN_CYCLE_MS and not (tap and last_was_tap): return
	last_was_tap=tap
	if session.state!=&"playing": begin(true)
	jump(ms)

func jump(ms: int) -> void:
	if connecting() or session.state!=&"playing" or panel!="" or not focused: return
	load_day(Time.get_date_string_from_system())
	var interval := ms-last_jump
	if last_jump>=0 and interval>1800: session.record(false)
	# 输入只增加一整圈，不重置上一圈的进度。提速时在新节拍内转完余量。
	var period := FIRST_TURN if last_jump<0 or interval>1800 else interval/1000.0
	if turns_left<=0: last_wrist_phase=0.0
	turns_left += 1.0
	# 连点时尽量给每圈留出至少 80 毫秒，同帧大量输入也不积压长串动画。
	var limit := maxf(1000.0 / MIN_CYCLE_MS, turns_left / FIRST_TURN)
	turns_per_second = minf(limit, turns_left / maxf(period, MIN_CYCLE_MS / 1000.0))
	last_jump=ms
	session.record(true)
	today+=1
	save()
	hint_time=0
	idle=0
	pop=0.23
	fx.play("launch",1.12)
	if today==goal:
		celebrate=2.4
		fx.play("star")
	elif today%10==0: fx.play("chain",1.08)

func _wrist_phase() -> float:
	if simulation: return -1.0
	var left := hands[0].turn_phase
	var right := hands[1].turn_phase
	if left<0 or right<0: return -1.0
	# 两只手有可能分别在一圈的末尾和开头。
	var gap := wrapf(right-left,-0.5,0.5)
	if absf(gap)>0.25: return -1.0
	return fposmod(left+gap*0.5,1.0)

func rope_phase() -> float:
	return ceilf(turns_left)-turns_left

func _advance_rope(delta: float) -> void:
	if turns_left<=0:
		landing=maxf(0.0,landing-delta/0.19)
		return
	var step := delta*turns_per_second
	var wrist := _wrist_phase()
	if wrist>=0 and last_wrist_phase>=0:
		# 有连续双腕采样时直接跟随转过的角度。停手或样本不可靠时只收完已确认的圈。
		var advance := wrapf(wrist-last_wrist_phase,-0.5,0.5)
		if advance>0 and advance<=0.25:
			step = advance if turns_left<=1.25 else maxf(step,advance)
	last_wrist_phase=wrist
	var before := turns_left
	turns_left = maxf(0.0,turns_left-step)
	# 跨过落地点才发声和震动，动画不参与计分。
	if ceili(before+LAND_PHASE) > ceili(turns_left+LAND_PHASE):
		landing=1.0
		fx.play("land",1.65)
		pulse()
	else:
		# 落地缓冲最迟在下一次起跳前结束。
		landing=maxf(0.0,landing-maxf(delta/0.19,(before-turns_left)/GROUND_FRACTION))

func _physics_process(delta: float) -> void:
	check_date-=delta
	if check_date<=0:
		check_date=1
		load_day(Time.get_date_string_from_system())
	if panel!="": return
	hint_time=maxf(0,hint_time-delta)
	for i in 2:
		if stamps[i]>=0 and Time.get_ticks_msec()-stamps[i]>GAP_MS:
			stamps[i]=-1
			hint="双手一起转腕"
			hint_time=1
	if session.state!=&"playing": return
	idle+=delta
	pop=maxf(0,pop-delta)
	celebrate=maxf(0,celebrate-delta)
	_advance_rope(delta)

func navigate(dx: int,dy: int) -> void:
	if panel=="settings":
		setting_row=posmod(setting_row+dy,Setting.size())
	elif panel=="" and dx!=0:
		change_goal(dx)

func stick(e: InputEventJoypadMotion) -> void:
	if e.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]: return
	var vertical := e.axis==JOY_AXIS_LEFT_Y
	var held := vertical_axis if vertical else horizontal_axis
	var next := held
	if absf(e.axis_value)<0.35: next=0
	elif absf(e.axis_value)>0.7: next=1 if e.axis_value>0 else -1
	if held==next: return
	if vertical: vertical_axis=next
	else: horizontal_axis=next
	if next!=0: navigate(0 if vertical else next,next if vertical else 0)

func _input(e: InputEvent) -> void:
	if not focused: return
	if simulation:
		_simulate(e)
		return
	if e is InputEventJoypadMotion:
		if not connecting() and e.device==hands[0].device: stick(e)
		return
	if not e is InputEventJoypadButton or not e.pressed or e.is_echo() or e.device<0: return
	var key: int=e.button_index
	if not ready_pair() and (key==JOY_BUTTON_B or key==JOY_BUTTON_DPAD_LEFT):
		if e.device in Input.get_connected_joypads():
			return_requested.emit()
		return
	if e.device not in [hands[0].device,hands[1].device]:
		if key==JOY_BUTTON_LEFT_SHOULDER: bind_hand(0,e.device)
		elif key==JOY_BUTTON_RIGHT_SHOULDER: bind_hand(1,e.device)
		return
	if key==JOY_BUTTON_RIGHT_SHOULDER:
		for hand in hands:
			if hand.device>=0: hand.recenter()
		scan()
		return
	if not ready_pair(): return
	# SDL 可能按物理位置或标注上报。用玩家在连接页按下的 A 确认布局。
	if not pair_confirmed:
		if e.device!=hands[1].device or key not in [JOY_BUTTON_A,JOY_BUTTON_B]: return
		labels_swapped=key==JOY_BUTTON_B
		pair_confirmed=true
		reset_input()
		if panel=="pause": begin()
		return
	if labels_swapped:
		match key:
			JOY_BUTTON_A: key=JOY_BUTTON_B
			JOY_BUTTON_B: key=JOY_BUTTON_A
			JOY_BUTTON_X: key=JOY_BUTTON_Y
			JOY_BUTTON_Y: key=JOY_BUTTON_X
	_menu_button(key)

func _menu_button(key: int) -> void:
	if pairing_help:
		if key in [JOY_BUTTON_B,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_A]: pairing_help=false
		return
	match key:
		JOY_BUTTON_LEFT_SHOULDER:
			pause_game()
			pairing_help=true
		JOY_BUTTON_DPAD_LEFT: navigate(-1,0)
		JOY_BUTTON_DPAD_RIGHT: navigate(1,0)
		JOY_BUTTON_DPAD_UP: navigate(0,-1)
		JOY_BUTTON_DPAD_DOWN: navigate(0,1)
		JOY_BUTTON_X: open_page("history")
		JOY_BUTTON_Y: open_page("settings")
		JOY_BUTTON_START,JOY_BUTTON_BACK:
			if panel!="": close_page()
			else: pause_game()
		JOY_BUTTON_A:
			if panel=="settings": option(setting_row)
			elif panel=="history": close_page()
			else: begin()
		JOY_BUTTON_B:
			if panel=="pause": finish()
			elif panel!="": close_page()
			elif session.state != &"playing": return_requested.emit()

func _simulate(event: InputEvent) -> void:
	var code := KEY_NONE
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		code = KEY_SPACE
	elif event is InputEventKey and event.pressed and not event.echo:
		code = event.keycode
	else:
		return
	if code in [KEY_F, KEY_J, KEY_SPACE]:
		var swing := {"action": &"swing", "source": &"simulation", "time_ms": Time.get_ticks_msec()}
		if code == KEY_SPACE:
			stamps.fill(-1)
			swing.both = true
		if code != KEY_J: handle(swing, 0)
		if code != KEY_F: handle(swing, 1)
		return
	if code == KEY_ESCAPE:
		var toggle_pause := not pairing_help and (panel == "pause" or session.state == &"playing")
		_menu_button(JOY_BUTTON_START if toggle_pause else JOY_BUTTON_B)
		return
	var button := SwitchKeys.button(code)
	if button == JOY_BUTTON_RIGHT_SHOULDER:
		# 清除尚未配对的转腕，保留上一跳的冷却时间。
		stamps.fill(-1)
		hint = "转腕动作已重置"
		hint_time = 1.0
	else:
		_menu_button(button)
