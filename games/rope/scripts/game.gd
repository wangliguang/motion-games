extends Node

const Motion = preload("res://addons/motion_game_core/runtime/motion_input.gd")
const WINDOW_MS := 180
const DURATION := 45.0
const CYCLE := 0.48
const GOAL := 30
var session := preload("res://addons/motion_game_core/runtime/round.gd").new()
var hands: Array[Motion] = []
var stamps: Array[int] = [-1,-1]
var keys := true
var easy := false
var muted := false
var clock := DURATION
var cycle := 0.0
var flash := 0.0
var feedback := ""
var waiting := 0.0
var best := 0
const Cup = preload("res://games/rope/scripts/cup.gd")
var cup := Cup.new()
const Rush = preload("res://games/rope/scripts/rush.gd")
var rush := Rush.new()
var arcade := true
var direction := 0
var impact := 0.0
var rush_best := 0
var rush_points := 0
var fx := preload("res://games/rope/scripts/impact.gd").new()
var vibration := true
var reduced := false
var landing := 0.0
var burst := 0.0
var best_points := 0
var config := ConfigFile.new()

func _ready() -> void:
	config.load("user://record.cfg")
	rush_best = config.get_value("play","rush_best",0)
	rush_points = config.get_value("play","rush_points",0)
	best = config.get_value("play","best",0)
	muted = config.get_value("play","mute",false)
	easy = config.get_value("play","easy",false)
	best_points = config.get_value("play","points",0)
	vibration = config.get_value("play","vibration",true)
	reduced = config.get_value("play","reduced",false)
	add_child(fx)
	fx.muted = muted
	for i in 2:
		var hand := Motion.new()
		hand.keyboard = false
		hand.auto_bind = false
		hand.player_id = i+1
		hand.detector.threshold = 2.0 if easy else 3.0
		hands.append(hand)
		add_child(hand)
		hand.action.connect(handle.bind(i))
		hand.status_changed.connect(_status)
	var bindings := {"left_hand":KEY_F,"right_hand":KEY_J,"center":KEY_R,"mode":KEY_TAB,"mute":KEY_M,"rumble":KEY_V,"reduce":KEY_H,"level":KEY_S,"start_keys":KEY_ENTER,"stop_game":KEY_ESCAPE}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var binding := InputEventKey.new()
			binding.physical_keycode = bindings[action]
			InputMap.action_add_event(action,binding)
	Input.joy_connection_changed.connect(_connection)
	scan()

func pulse(weak: float, strong: float, duration: float) -> void:
	if not vibration or keys or not ready_pair(): return
	for hand in hands:
		if hand.device in Input.get_connected_joypads():
			Input.start_joy_vibration(hand.device, weak, strong, duration)

func stop_rumble() -> void:
	if keys: return
	for hand in hands:
		if hand.device in Input.get_connected_joypads():
			Input.stop_joy_vibration(hand.device)

func save_settings() -> void:
	config.set_value("play","rush_best",rush_best)
	config.set_value("play","rush_points",rush_points)
	config.set_value("play","best",best)
	config.set_value("play","points",best_points)
	config.set_value("play","vibration",vibration)
	config.set_value("play","reduced",reduced)
	config.set_value("play","mute",muted)
	config.set_value("play","easy",easy)
	if OS.get_cmdline_args().has("--script"): return
	config.save("user://record.cfg")

func _connection(_id: int, _connected: bool) -> void:
	scan.call_deferred()

func scan() -> void:
	for id in Input.get_connected_joypads():
		var title := Input.get_joy_name(id).to_lower()
		if "joy-con" not in title and "joycon" not in title:
			continue
		if "(l)" in title or "left" in title:
			bind_hand(0,id)
		elif "(r)" in title or "right" in title:
			bind_hand(1,id)

func bind_hand(side: int, id: int) -> void:
	if hands[side].device < 0 and hands[1-side].device != id:
		hands[side].bind_device(id)

func ready_pair() -> bool:
	return hands[0].device >= 0 and hands[1].device >= 0 and hands[0].device != hands[1].device and hands[0].calibrated and hands[1].calibrated

func _status(_message: String) -> void:
	if not keys and not ready_pair():
		pause_game()

func clear_pair() -> void:
	rush.clear()
	stamps.fill(-1)
	for hand in hands:
		hand.cancel()

func pause_game() -> void:
	stop_rumble()
	fx.stop()
	clear_pair()
	session.apply(&"disconnected")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		pause_game()

func begin(keyboard: bool) -> void:
	if session.state == &"playing" or (not keyboard and not ready_pair()):
		return
	keys = keyboard
	clear_pair()
	if session.state != &"paused":
		cup = Cup.new()
		rush = Rush.new()
		direction = 0
		impact = 0
		landing = 0
		burst = 0
		clock = DURATION
		cycle = 0
		flash = 0
		waiting = 0
	session.apply(&"confirm")

func toggle_mode() -> void:
	if session.state not in [&"ready",&"finished"]: return
	arcade = not arcade
	session.state = &"ready"
	session.score = 0
	session.combo = 0
	cup = Cup.new()
	rush = Rush.new()
	cycle = 0
	landing = 0

func _input(e: InputEvent) -> void:
	if e.is_echo(): return
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index == JOY_BUTTON_X and e.device in [hands[0].device,hands[1].device]: toggle_mode()
		if e.button_index == JOY_BUTTON_LEFT_SHOULDER: bind_hand(0,e.device)
		if e.button_index == JOY_BUTTON_RIGHT_SHOULDER: bind_hand(1,e.device)
	if e is InputEventKey and e.pressed:
		if e.is_action_pressed("mode"): toggle_mode()
		if e.is_action_pressed("start_keys"): begin(true)
		if e.is_action_pressed("stop_game"): toggle_pause()
		if e.is_action_pressed("center"):
			for hand in hands: hand.recenter()
			scan()
		if e.is_action_pressed("rumble"): toggle_rumble()
		if e.is_action_pressed("reduce"): toggle_effects()
		if e.is_action_pressed("level"): sensitivity()
		if e.is_action_pressed("mute"): mute()
		for i in 2:
			if e.is_action_pressed(["left_hand","right_hand"][i]):
				handle({"action":&"swing","source":&"keyboard","time_ms":Time.get_ticks_msec()},i)
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if session.state==&"playing":
			if Rect2(1100,615,160,82).has_point(e.position): pause_game()
		elif Rect2(920,576,295,72).has_point(e.position): toggle_mode()
		elif Rect2(446,578,390,90).has_point(e.position):
			begin(not ready_pair())
		elif Rect2(24,24,164,48).has_point(e.position):
			mute()
		elif Rect2(24,76,164,48).has_point(e.position):
			toggle_rumble()
		elif Rect2(1068,24,188,48).has_point(e.position):
			sensitivity()
		elif Rect2(1068,76,188,48).has_point(e.position):
			toggle_effects()

func toggle_rumble() -> void:
	vibration = not vibration
	stop_rumble()
	save_settings()

func toggle_effects() -> void:
	reduced = not reduced
	save_settings()

func mute() -> void:
	muted = not muted
	fx.muted = muted
	if muted: fx.stop()
	save_settings()

func sensitivity() -> void:
	easy = not easy
	for hand in hands:
		hand.detector.threshold = 2.0 if easy else 3.0
	save_settings()

func toggle_pause() -> void:
	if session.state == &"paused":
		begin(keys)
	elif session.state == &"playing":
		pause_game()

func handle(event: Dictionary, side: int) -> void:
	match event.action:
		&"disconnected":
			if not keys: pause_game()
		&"pause":
			if not keys: toggle_pause()
		&"confirm":
			begin(false)
		&"swing":
			if session.state != &"playing" or keys != (event.source == &"keyboard"): return
			if arcade:
				rush.input(side)
				return
			if cycle > 0.080001: return
			var ms: int = event.time_ms
			expire(ms)
			if stamps[side] != -1: return
			stamps[side] = ms
			if stamps[1-side] != -1:
				stamps.fill(-1)
				cycle = CYCLE
				waiting = 0
				landing = 0.0
				flash = 0.4
				session.record(true)
				var won := cup.hit(session.combo)
				var milestone := session.combo % 5 == 0
				feedback = "踩准！" if cup.perfect else ("再跟拍" if cup.stage==2 else "漂亮！")
				fx.play("launch",1.0+minf(session.combo,10)*0.025)
				pulse(0.45,0.22,0.055)
				if milestone or won:
					burst = 0.65
					fx.play("star" if won else "chain",1.0+minf(0.3,session.combo*0.008))

func expire(ms: int) -> void:
	for i in 2:
		if stamps[i] >= 0 and ms-stamps[i] > WINDOW_MS:
			stamps.fill(-1)
			session.record(false)
			feedback = "等一等" + ("右手" if i == 0 else "左手")
			flash = 0.55
			cup.streak = 0
			fx.play("miss")
			return

func resolve_rush() -> void:
	var result := rush.advance(DURATION-clock)
	if rush.beat:
		fx.play("tick",1.32 if rush.last_tick%4==0 else 0.86)
	if result.is_empty(): return
	var stage := (rush.index-1)/20
	feedback = result
	flash = 0.48
	cup.gain = 0
	if result=="停稳":
		cup.points += 50
		cup.gain = 50
		return
	if result not in ["完美","命中"]:
		session.record(false)
		fx.play("miss")
		return
	session.record(true)
	direction = [-1,-1,1,0][rush.last_action]
	cycle = CYCLE
	landing = 0
	cup.perfect = result=="完美"
	cup.gain = (200 if cup.perfect else 100)*(2 if session.combo>=5 else 1)
	cup.points += cup.gain
	cup.progress[stage] += 1
	var won: bool = cup.progress[stage]==rush.GOALS[stage]
	if won:
		cup.stars += 1
		cup.award = 1
	impact = 0.29 if cup.perfect else 0.16
	fx.play("launch",1.0+direction*0.16)
	fx.play("land",0.78 if direction==0 else 1.32)
	pulse(0.7,0.9 if cup.perfect else 0.45,0.073)
	if won or session.combo%5==0:
		burst = 0.65
		fx.play("star" if won else "chain",1.18)

func _physics_process(delta: float) -> void:
	if session.state != &"playing": return
	expire(Time.get_ticks_msec())
	clock = maxf(0,clock-delta)
	flash = maxf(0,flash-delta)
	landing = maxf(0,landing-delta)
	burst = maxf(0,burst-delta)
	impact = maxf(0,impact-delta)
	if arcade:
		cup.award = maxf(0,cup.award-delta)
		resolve_rush()
	elif cup.step(clock,delta):
		fx.play("tick")
	var prior := cycle
	cycle = maxf(0,cycle-delta)
	if prior > 0.09 and cycle <= 0.09:
		landing = 0.24
		fx.play("land",1.08 if session.combo<5 else 0.92)
		pulse(0.65,0.95 if burst>0 else 0.55,0.105 if burst>0 else 0.065)
	waiting += delta
	if not arcade and waiting > 2.0 and session.combo > 0:
		session.record(false)
		cup.streak = 0
	if clock <= 0.00001:
		session.apply(&"finish")
		clear_pair()
		cycle = 0
		stop_rumble()
		if arcade:
			rush_points = maxi(rush_points,cup.points)
			rush_best = maxi(rush_best,session.score)
		else:
			best_points = maxi(best_points,cup.points)
			best = maxi(best,session.score)
		save_settings()
		fx.play("finish")
