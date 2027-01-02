extends Node

signal return_requested

const Pad = preload("pad.gd")
const Flight = preload("flight.gd")
const Journal = preload("journal.gd")
const Settings = preload("res://addons/motion_game_core/runtime/controller_settings.gd")
const Sound = preload("sound.gd")
const BALLOONS := [995.0, 1480.0]
const BOX_X := 263.0
const FRIEND_X := 666.0
const OPTIONS := ["摇杆灵敏度","全部静音","手柄震动","减弱动态","背景音乐","图案辅助","中文提示","七岁生日彩蛋"]
var pad := Pad.new()
var journal := Journal.new()
var settings := Settings.new()
var flight := Flight.new()
var simulation := false
var guide_open := false
var lost := false
var focused := true
var page := "title"
var panel := ""
var row := 0
var clock := 0.0
var elapsed := 0.0
var x := 430.0
var facing := 1.0
var velocity := 0.0
var stride := 0.0
var hug := 0.0
var pet_x := FRIEND_X
var sneeze := 0.0
var buffer := 0.0
var blue := false
var ball_red := 1
var sample_delay := 0.0
var lit := 0
var light_age := 0.0
var last_cue: Array = []
var transition := 0.0
var visit := false
var returning := false
@onready var sound: Sound = $Sound
@onready var view: Node2D = $View

func _ready() -> void:
	simulation = get_parent().get_meta("simulation",false)
	settings.path = "" if simulation else "user://cloud_post_controls.cfg"
	journal.path = "" if simulation else "user://cloud_post.cfg"
	settings.restore()
	journal.restore()
	settings.changed.connect(_sync_audio)
	blue = journal.blue
	var id: int = get_parent().get_meta("controller",-1)
	if id >= 0: pad.bind(id,Input.get_joy_name(id))
	Input.joy_connection_changed.connect(_connection)
	_sync_audio()
	view.queue_redraw()

func _exit_tree() -> void:
	_store()
	cancel()
	sound.say([])
	sound.music.stop()

func connecting() -> bool:
	return not simulation and Input.get_connected_joypads().is_empty()

func frozen() -> bool:
	return lost or guide_open or not focused or not panel.is_empty()

func _sync_audio() -> void:
	sound.configure(settings.muted, journal.music, frozen())
	if not settings.vibration: _rumble_stop()
	view.queue_redraw()

func _connection(id: int, online: bool) -> void:
	if online and pad.device == -1 and not simulation:
		pad.bind(id,Input.get_joy_name(id))
	if not online and pad.device == id:
		pad.bind(-1, "")
		if not simulation:
			lost = true
			_suspend()
	view.queue_redraw()

func _notification(what: int) -> void:
	if not is_node_ready(): return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		focused = false
		_suspend()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true
		_sync_audio()

func set_guide_open(value: bool) -> void:
	guide_open = value
	if value: _suspend()
	else: _sync_audio()

func cancel() -> void:
	_rumble_stop()
	pad.clear()
	buffer = 0
	velocity = 0
	flight.velocity = 0

func _suspend() -> void:
	cancel()
	if page != "title" and panel.is_empty(): panel = "pause"
	_store()
	_sync_audio()

func _rumble_stop() -> void:
	if pad.device >= 0: Input.stop_joy_vibration(pad.device)

func pulse(strength := 0.24) -> void:
	if settings.vibration and pad.device >= 0 and not simulation:
		Input.start_joy_vibration(pad.device,strength,0.06,0.085)

func say(cues: Array) -> void:
	last_cue = cues
	sound.say(cues)

func _store() -> void:
	if page == "title" or visit: return
	journal.checkpoint = "flight" if page == "wind" else page
	if page in ["flight","wind"]:
		journal.flight_time = flight.time
		journal.flight_height = flight.y
		journal.stars = flight.stars
		journal.direct = flight.direct
		journal.bunnies = flight.bunnies
	journal.save()

func _go(next: String) -> void:
	var old := page
	page = next
	elapsed = 0
	buffer = 0
	sample_delay = 0
	velocity = 0
	sneeze = 0
	hug = 0
	if next in ["title","hello","flight","open","night","card"] or old == "title":
		transition = 0.32 if not settings.reduced_motion else 0.0
	match page:
		"title":
			visit = false
			say([])
		"hello": say(["hello"])
		"mail": say(["letter"])
		"find": say(["please"])
		"wind": say(["thanks"])
		"flight":
			if flight.time >= Flight.DURATION: say(["yours"])
			elif flight.time < 2.6:
				say(["fly"])
				sound.play("wind")
			else: say(["up" if flight.time < 6.2 else "down"] if flight.time < 10 else ["fly"])
		"open": say(["did_it"])
		"pillow":
			blue = journal.blue
			say(["yours"])
			sample_delay = 2.15
		"stars":
			lit = 0
			light_age = 0
			say([])
		"card":
			say(["birthday"])
			sound.play("shine")
			pulse(0.4)
		"night":
			say(["sleep"])
			journal.done = true
			journal.blue = blue
			journal.checkpoint = "night"
			journal.save()
	_store()
	view.queue_redraw()

func _start(replay: bool) -> void:
	flight = Flight.new()
	x = 430
	pet_x = FRIEND_X
	facing = 1
	blue = journal.blue
	if replay:
		journal.checkpoint = "hello"
	if journal.checkpoint == "hello":
		journal.replays = 0
		journal.retries = 0
		journal.runs += 1
	ball_red = journal.runs % 2
	match journal.checkpoint:
		"flight":
			flight.time = journal.flight_time
			flight.y = journal.flight_height
			flight.stars = journal.stars
			flight.direct = journal.direct
			flight.bunnies = journal.bunnies
		"find": x = BOX_X + 165
		"mail": x = FRIEND_X
	_go(journal.checkpoint)

func _unhandled_input(event: InputEvent) -> void:
	if guide_open or not focused or returning: return
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		if event.device != pad.device:
			if pad.device != -1 or event is InputEventJoypadMotion or not event.pressed: return
			pad.bind(event.device, Input.get_joy_name(event.device))
		if event is InputEventJoypadMotion:
			pad.motion(event)
			navigate(pad.step())
			return
	elif not (simulation and event is InputEventKey): return
	if event.is_echo(): return
	var key := pad.button(event)
	if key in Pad.ARROWS:
		if event.pressed: pad.held[key] = true
		else: pad.held.erase(key)
		navigate(pad.step())
	elif event.pressed:
		if event is InputEventKey and event.keycode == KEY_ESCAPE:
			key = JOY_BUTTON_B if page == "title" or panel != "" else JOY_BUTTON_START
		command(key)
	get_viewport().set_input_as_handled()

func navigate(step: Vector2) -> void:
	if lost or step == Vector2.ZERO: return
	if panel == "settings":
		if step.y:
			row = posmod(row + int(step.y),OPTIONS.size())
			sound.play("pop")
	elif panel.is_empty() and page == "pillow" and step.x:
		var next_blue := step.x > 0
		if blue == next_blue: return
		blue = next_blue
		sample_delay = 0.08
		sound.play("pop",1.2)
		pulse(0.12)
	view.queue_redraw()

func _set_panel(value: String) -> void:
	panel = value
	row = 0
	cancel()
	_sync_audio()
	view.queue_redraw()

func option_values() -> Array:
	return [settings.sensitive, settings.muted, settings.vibration, settings.reduced_motion,
		journal.music, journal.patterns, journal.chinese, journal.birthday]

func _toggle_option() -> void:
	if row < 4: settings.toggle(row)
	else:
		match row:
			4: journal.music = not journal.music
			5: journal.patterns = not journal.patterns
			6: journal.chinese = not journal.chinese
			7: journal.birthday = not journal.birthday
		journal.save()
	_sync_audio()
	sound.play("pop")

func command(key: int) -> void:
	var menu := key in [JOY_BUTTON_START,JOY_BUTTON_BACK]
	if lost:
		if key == JOY_BUTTON_A and pad.device >= 0:
			lost = false
			_set_panel("" if panel == "pause" else panel)
		return
	if panel == "settings":
		if key == JOY_BUTTON_A: _toggle_option()
		elif key == JOY_BUTTON_B or menu: _set_panel("")
		return
	if panel == "report":
		if key in [JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_A]: _set_panel("")
		return
	if panel == "pause":
		if key == JOY_BUTTON_A or menu: _set_panel("")
		elif key == JOY_BUTTON_B:
			_store()
			_set_panel("")
			_go("title")
		return
	if page == "title":
		if menu: _set_panel("settings")
		match key:
			JOY_BUTTON_A: _start(false)
			JOY_BUTTON_B:
				returning = true
				return_requested.emit()
			JOY_BUTTON_Y:
				if journal.done: _start(true)
			JOY_BUTTON_X: _set_panel("report")
		return
	if menu or key == JOY_BUTTON_B:
		if key == JOY_BUTTON_B and page in ["night","card","pillow"]:
			if page == "card": _go("night")
			elif page == "pillow" and visit:
				blue = journal.blue
				_go("night")
			else:
				_store()
				_go("title")
		else: _suspend()
		return
	if key == JOY_BUTTON_X:
		if page == "find":
			journal.replays += 1
			say(["please"])
		elif page == "pillow":
			sample_delay = 0
			say(["blue" if blue else "red"])
		else: sound.say(last_cue)
		return
	if page == "night" and key == JOY_BUTTON_Y and journal.birthday:
		_go("card")
		return
	if key != JOY_BUTTON_A: return
	match page:
		"hello","mail","find":
			buffer = 0.16
			_try_reach()
		"flight":
			if flight.time >= Flight.DURATION and flight.catch_time == 0:
				flight.catch_time = 0.001
				flight.velocity = 0
				sound.play("wind")
				pulse()
		"open":
			sound.play("wind",1.5)
			_go("pillow")
		"pillow":
			journal.blue = blue
			sound.play("shine",1.2)
			_go("night" if visit else "stars")
		"stars": _light()
		"card": _go("night")
		"night":
			visit = true
			_go("pillow")

func nearby() -> int:
	if page == "hello": return 0 if absf(x - FRIEND_X) < 270 else -1
	if page == "mail": return 0 if absf(x - BOX_X) < 157 else -1
	if page == "find":
		for i in 2:
			if absf(x - BALLOONS[i]) < 171: return i
	return -1

func _try_reach() -> void:
	var i := nearby()
	if i < 0 or hug > 0: return
	buffer = 0
	pulse()
	match page:
		"hello":
			facing = 1 if x <= FRIEND_X else -1
			hug = 1.35
			sound.play("pop")
		"mail":
			facing = 1
			sound.play("wind",1.3)
			_go("find")
		"find":
			if i == ball_red:
				journal.result = "alone"
				if journal.retries >= 2: journal.result = "example"
				elif journal.retries: journal.result = "retry"
				elif journal.replays: journal.result = "replay"
				sound.play("pop",1.4)
				_go("wind")
			elif sneeze < 2.28:
				journal.retries += 1
				sneeze = 2.75
				say(["sneeze","blue","please"])
				sound.play("pop",0.75)

func _light() -> void:
	if lit >= 7 or (lit > 0 and light_age < 0.14): return
	lit += 1
	light_age = 0
	pulse(0.12)
	sound.play("pop",0.87 + lit * 0.08)

func _process(delta: float) -> void:
	if frozen(): return
	view.queue_redraw()
	var dt := minf(delta,0.05)
	clock += dt
	elapsed += dt
	transition = maxf(0,transition - dt)
	sound.update_mix(dt,page == "night")
	if page in ["hello","mail","find"]: _walk(dt)
	elif page == "wind" and elapsed >= 2.7: _go("flight")
	elif page == "flight": _fly(dt)
	elif page == "pillow" and sample_delay > 0:
		sample_delay -= dt
		if sample_delay <= 0: say(["blue" if blue else "red"])
	elif page == "stars":
		light_age += dt
		if lit < 7 and light_age >= (0.65 if lit == 0 else 0.86): _light()
		if lit == 7 and light_age >= 1.45: _go("card" if journal.birthday else "night")

func _walk(dt: float) -> void:
	if hug > 0:
		hug = maxf(0,hug - dt)
		if hug == 0:
			pet_x = x + facing*112
			_go("mail")
		return
	sneeze = maxf(0,sneeze - dt)
	var axis := pad.speed(pad.direction().x, settings.sensitive)
	if axis: facing = signf(axis)
	var target := axis * 620.0
	if target * velocity < 0: velocity = 0
	velocity = move_toward(velocity, target, (7200.0 if axis else 9800.0) * dt)
	var before := x
	x = clampf(x + velocity * dt,220,1695)
	if page != "hello":
		var target_x := clampf(x - facing*226,370,1540)
		if page == "find" and journal.retries >= 2: target_x = BALLOONS[ball_red] - 205
		pet_x = lerpf(pet_x,target_x,1.0-exp(-dt*6.4))
	stride += absf(x - before) / 51.0
	if before == x: velocity = 0
	if buffer > 0:
		_try_reach()
		buffer = maxf(0,buffer - dt)

func _fly(dt: float) -> void:
	if flight.catch_time > 0:
		flight.catch_time += dt
		if flight.catch_time >= Flight.CATCH_DURATION: _go("open")
		return
	var previous := flight.time
	flight.advance(dt,pad.speed(pad.direction().y,settings.sensitive))
	if previous < 2.6 and flight.time >= 2.6: say(["up"])
	if previous < 6.2 and flight.time >= 6.2: say(["down"])
	if previous < Flight.DURATION and flight.time == Flight.DURATION:
		say(["yours"])
	if flight.cue != "":
		sound.play("wind" if flight.cue == "bunny" else "shine",1.23)
		if flight.cue != "help": pulse()
