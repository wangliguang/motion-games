extends Node
signal return_requested
signal visual(kind: StringName, player: int, value: int)

const Hub = preload("res://addons/motion_game_core/runtime/controller_hub.gd")
const SwitchKeys = preload("res://hub/switch_keys.gd")
const Battle = preload("battle.gd")
const Settings = preload("res://addons/motion_game_core/runtime/controller_settings.gd")
const CHARGE_MS := 600
const SETTINGS := ["轻挥识别", "静音", "手柄震动", "减弱动态"]
var battle := Battle.new()
var settings := Settings.new()
var pads: Array[Hub] = []
var simulation := false
var confirmed := false
var swapped := false
var focused := true
var guide_open := false
var issue := ""
var last_tap_ms := -1
var page := "home"
var panel := ""
var row := 0
var shift_only := false
var held := [-1, -1]
var tested := [false, false]
var axes := {}
var upright_since := [-1, -1]
var raised := [true, true]
var score := 0
var checkpoint := 0
var result_delay := 0.0
@onready var sounds := $Sounds

func _ready() -> void:
	simulation = get_parent().get_meta("simulation", false)
	settings.path = "" if simulation else "user://monster_controls.cfg"
	settings.restore()
	settings.changed.connect(_apply)
	battle.start(0)
	battle.effect.connect(_effect)
	if not simulation:
		for p in 2:
			var pad := Hub.new()
			pad.auto_bind = false
			pad.player_id = p + 1
			# 共享本场设置，避免第二个手柄覆盖第一个的配置。
			pad.settings = settings
			pad.action.connect(_motion.bind(p))
			pad.interrupted.connect(_interrupted)
			pad.changed.connect(_status)
			pads.append(pad)
			add_child(pad)
			pad.set_process_input(false)
			pad.hands[0].detector.cooldown_ms = 180
			pad.hands[0].detector.rest_ms = 55
		Input.joy_connection_changed.connect(_connection)
		scan()
	_apply()

func _apply() -> void:
	sounds.muted = settings.muted
	if settings.muted: sounds.silence()

func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_connection):
		Input.joy_connection_changed.disconnect(_connection)

func _connection(_id: int, _online: bool) -> void:
	scan.call_deferred()

func slot(id: int) -> int:
	for p in pads.size():
		if pads[p].slot_of(id) == 0: return p
	return -1

func bind(p: int, id: int) -> void:
	if slot(id) >= 0 or pads[p].hands[0].device >= 0: return
	if Hub.side(Input.get_joy_name(id)) not in [p, -1]: return
	if not pads[p].bind_hand(0, id):
		issue = "体感不可用，请断开后重新配对支持体感的手柄"
	else:
		issue = ""

func scan() -> void:
	issue = ""
	for id in Input.get_connected_joypads():
		if slot(id) != -1: continue
		var p := Hub.side(Input.get_joy_name(id))
		if p == -2: issue = "当前为合并设备，请分开配对左右手柄"
		elif p == -1: issue = "请分别按左手柄 L 和右手柄 R 绑定"
		else: bind(p, id)
	_status()

func _status() -> void:
	if ready_pair(): issue = ""

func ready_pair() -> bool:
	return pads.size() == 2 and pads[0].calibrated() and pads[1].calibrated() and pads[0].hands[0].device != pads[1].hands[0].device

func connecting() -> bool:
	return not simulation and (not confirmed or not ready_pair())

func can_restart_for_update() -> bool:
	return page == "home" and panel.is_empty() and not guide_open and not connecting()

func _reset_input() -> void:
	last_tap_ms = -1
	held = [-1, -1]
	raised = [true, true]
	upright_since = [-1, -1]
	axes.clear()
	shift_only = false
	battle.cancel()
	for pad in pads:
		pad.cancel()
		pad.stop_rumble()

func _interrupted(reason: StringName) -> void:
	if reason == &"disconnected":
		confirmed = false
		tested = [false, false]
		panel = ""
	_pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		focused = false
		_pause()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		focused = true
		if page == "home" and confirmed:
			for pad in pads: pad.active = true

func set_guide_open(open: bool) -> void:
	guide_open = open
	if open: _pause()

func _pause() -> void:
	if page == "fight": page = "pause"
	_reset_input()
	sounds.silence()

func _enter(next: String, cue := &"enter") -> void:
	_reset_input()
	if next == "home": visual.emit(&"clear", -1, 0)
	panel = ""
	page = next
	if focused and confirmed:
		for pad in pads: pad.active = true
	sounds.play(cue)

func _begin(level: int) -> void:
	if level == 0: score = 0
	if page == "lose": score = checkpoint
	checkpoint = score
	battle.start(level)
	visual.emit(&"clear", -1, 0)
	_enter("fight")

func _effect(kind: StringName, p: int, amount: int) -> void:
	visual.emit(kind, p, amount)
	sounds.play(kind)
	match kind:
		&"hit", &"fusion", &"dragon":
			score += amount * 10
			if not simulation:
				if kind == &"hit": pads[p].rumble(0.28, 0.045)
				else:
					for pad in pads: pad.rumble(0.55, 0.1)
		&"block", &"break", &"revive":
			score += 100
			if not simulation: pads[p].rumble()
		&"hurt":
			if not simulation: pads[p].rumble(0.48, 0.12)
		&"win", &"lose":
			_reset_input()
			page = String(kind)
			result_delay = 0.75

func _physics_process(delta: float) -> void:
	if not focused or guide_open or connecting(): return
	result_delay = maxf(0, result_delay - delta)
	if page != "fight": return
	if not simulation:
		var ms := Time.get_ticks_msec()
		for p in 2:
			var id := pads[p].hands[0].device
			if id not in Input.get_connected_joypads(): continue
			var gravity: Vector3 = Input.call("get_joy_gravity", id)
			tilt(p, gravity, ms)
	battle.tick(delta)

# 先回平再竖起约 120 ms。重力不可靠时仍可用肩键。
func tilt(p: int, gravity: Vector3, ms: int) -> void:
	if not gravity.is_finite() or gravity.is_zero_approx(): return
	var vertical := absf(gravity.normalized().y)
	if vertical < 0.55: raised[p] = false
	if vertical < 0.84 or raised[p]:
		upright_since[p] = -1
	elif upright_since[p] < 0:
		upright_since[p] = ms
	elif ms - upright_since[p] >= 120:
		raised[p] = true
		battle.protect(p, ms)

func _motion(event: Dictionary, p: int) -> void:
	if event.action != &"swing" or not focused or guide_open or connecting() or not panel.is_empty(): return
	if page == "home":
		tested[p] = true
		visual.emit(&"cast", p, 0)
		sounds.play(&"cast")
	elif page == "fight":
		var axis: Vector3 = event.direction
		var spell := Battle.Spell.BOLT
		if absf(axis.y) > 0.72 or absf(axis.z) > 0.72: spell = Battle.Spell.SWEEP
		elif p == 0 and axis.x < -0.72: spell = Battle.Spell.QUAKE
		_attack(p, event.time_ms, spell)

func _attack(p: int, ms: int, spell := Battle.Spell.BOLT) -> void:
	# 两个不同的按键事件可能落在同一毫秒，仍保留事件顺序。
	if simulation:
		ms = maxi(ms, last_tap_ms + 1)
		last_tap_ms = ms
	if held[p] >= 0 and ms - held[p] >= CHARGE_MS: spell = Battle.Spell.POWER
	held[p] = -1
	battle.swing(p, ms, spell)

func _menu(button: int, p := 1, down := true) -> void:
	var accept := button == JOY_BUTTON_A
	var back := button == JOY_BUTTON_B
	var pause := button in [JOY_BUTTON_START, JOY_BUTTON_BACK]
	if not down:
		if accept: held[p] = -1
		return
	if not panel.is_empty():
		if back or (panel != "settings" and accept):
			_enter(page, &"back")
		elif panel == "settings":
			if button in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
				row = posmod(row + (1 if button == JOY_BUTTON_DPAD_DOWN else -1), SETTINGS.size())
				sounds.play(&"move")
			elif accept:
				settings.toggle(row)
				sounds.play(&"enter")
		return
	match page:
		"home":
			if back:
				return_requested.emit()
			elif accept:
				_begin(0)
			elif button in [JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK] or pause:
				panel = "settings" if pause else ("guide" if button in [JOY_BUTTON_Y, JOY_BUTTON_X] else "help")
				sounds.play(&"enter")
			elif button == JOY_BUTTON_RIGHT_SHOULDER:
				tested = [false, false]
				confirmed = false
				for pad in pads: pad.recenter()
				sounds.play(&"move")
		"fight":
			if pause:
				_pause()
				sounds.play(&"back")
			elif accept:
				if held[p] < 0: held[p] = Time.get_ticks_msec()
			elif button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
				battle.protect(p, Time.get_ticks_msec())
		"pause":
			if pause or accept: _enter("fight")
			elif back: _enter("home", &"back")
		"win", "lose":
			if result_delay > 0: return
			if back: _enter("home", &"back")
			elif accept:
				if page == "lose": _begin(battle.level)
				else: _begin((battle.level + 1) % Battle.HP.size())

func _joy(event: InputEventJoypadButton) -> void:
	var p := slot(event.device)
	var button := event.button_index
	if connecting():
		if not event.pressed: return
		if p < 0 and button in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			bind(0 if button == JOY_BUTTON_LEFT_SHOULDER else 1, event.device)
		elif ready_pair() and p == 1 and button in [JOY_BUTTON_A, JOY_BUTTON_B]:
			swapped = button == JOY_BUTTON_B
			confirmed = true
			_reset_input()
			for pad in pads: pad.active = true
			sounds.play(&"enter")
		elif button in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_B] and event.device in Input.get_connected_joypads():
			return_requested.emit()
		return
	if p < 0: return
	if p == 0:
		button = {JOY_BUTTON_DPAD_RIGHT:JOY_BUTTON_A, JOY_BUTTON_DPAD_LEFT:JOY_BUTTON_B,
			JOY_BUTTON_DPAD_UP:JOY_BUTTON_X, JOY_BUTTON_DPAD_DOWN:JOY_BUTTON_Y}.get(button, button)
	elif swapped:
		button = {JOY_BUTTON_A:JOY_BUTTON_B, JOY_BUTTON_B:JOY_BUTTON_A,
			JOY_BUTTON_X:JOY_BUTTON_Y, JOY_BUTTON_Y:JOY_BUTTON_X}.get(button, button)
	_menu(button, p, event.pressed)

func _simulate(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if page == "fight": _attack(0 if event.position.x < 640 else 1, Time.get_ticks_msec())
			elif page == "home" and panel.is_empty() and Rect2(474,520,332,85).has_point(event.position):
				_menu(JOY_BUTTON_A)
	if not event is InputEventKey: return
	var key: Key = event.keycode
	if key == KEY_SHIFT:
		if event.pressed: shift_only = true
		elif shift_only:
			shift_only = false
			_menu(JOY_BUTTON_LEFT_STICK)
		return
	shift_only = false
	if key == KEY_ESCAPE and event.pressed:
		_menu(JOY_BUTTON_START if page in ["fight","pause"] else JOY_BUTTON_B)
		return
	if page == "fight":
		var ms := Time.get_ticks_msec()
		if key in [KEY_D, KEY_K]:
			_menu(JOY_BUTTON_A, 0 if key == KEY_D else 1, event.pressed)
			return
		if event.pressed:
			match key:
				KEY_F, KEY_J: _attack(0 if key == KEY_F else 1, ms)
				KEY_G, KEY_H: _attack(0 if key == KEY_G else 1, ms, Battle.Spell.SWEEP)
				KEY_V: _attack(0, ms, Battle.Spell.QUAKE)
				KEY_SPACE:
					_attack(0, ms)
					_attack(1, ms)
	var button := SwitchKeys.button(key)
	if button != JOY_BUTTON_INVALID:
		_menu(button, 0 if key == KEY_L else 1, event.pressed)

func _input(event: InputEvent) -> void:
	if guide_open or not focused or event.is_echo(): return
	if simulation:
		_simulate(event)
	elif event is InputEventJoypadButton:
		_joy(event)
	elif event is InputEventJoypadMotion and panel == "settings" and slot(event.device) >= 0:
		if event.axis not in [JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y]: return
		var axis := Vector2i(event.device, event.axis)
		if absf(event.axis_value) < 0.35: axes.erase(axis)
		elif absf(event.axis_value) > 0.7 and not axes.has(axis):
			axes[axis] = true
			_menu(JOY_BUTTON_DPAD_DOWN if event.axis_value > 0 else JOY_BUTTON_DPAD_UP)
