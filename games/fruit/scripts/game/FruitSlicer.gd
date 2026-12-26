## JoyFruit Classic/Zen core: textured fruit waves, continuous blade trail, juicy slicing,
## bombs, 3 lives, combo bonuses, special bananas and frenzy. Communicates via typed signals.
## Classic mode penalizes bomb hits only; fruit falling off screen is never counted or punished.
class_name FruitSlicer
extends Node2D

signal score_changed(new_score: int)
signal lives_changed(lives: int)
signal run_started
signal run_ended(final_score: int)
signal run_paused
signal run_resumed
signal run_aborted
signal blade_swung(strength: float)
signal cut_landed(count: int, points: int, center: Vector2, streak: int)
signal bomb_hit
signal splatter_created(pos: Vector2, color: Color, scale: float)
signal special_activated(kind: String, duration: float)

enum RunState { TITLE, PLAYING, GAME_OVER }
enum Mode { CLASSIC, ZEN, SURF }

var wave := SurfWave.new()
var fruit_total := 0

@export var input_provider_path: NodePath

const ATLAS := preload("res://games/fruit/assets/textures/island.png")
# 各精灵在透明图集里的独立边界，避开相邻果梗。
const REGIONS := [
	Rect2(24, 5, 295, 315), Rect2(328, 16, 294, 298), Rect2(636, 7, 294, 305), Rect2(942, 49, 293, 255),
	Rect2(13, 326, 301, 300), Rect2(320, 329, 298, 290), Rect2(626, 315, 305, 303), Rect2(940, 324, 298, 301),
	Rect2(15, 658, 286, 269), Rect2(344, 621, 245, 314), Rect2(640, 625, 264, 309), Rect2(932, 639, 301, 282),
	Rect2(13, 952, 298, 302), Rect2(335, 937, 261, 315), Rect2(638, 937, 273, 315), Rect2(944, 923, 286, 331),
]
const FRUIT_NAMES: Array[String] = ["watermelon", "orange", "apple", "lemon", "kiwi", "pineapple", "strawberry"]
const FRUIT_COLORS: Array[Color] = [
	Color(0.94, 0.16, 0.22), Color(0.98, 0.48, 0.04), Color(0.90, 0.12, 0.16),
	Color(0.98, 0.82, 0.08), Color(0.44, 0.74, 0.16), Color(0.98, 0.74, 0.12),
	Color(0.96, 0.14, 0.22),
]
const BANANA_COLOR: Color = Color(1.0, 0.88, 0.22)
const MAX_LIVES: int = 3
const FRUIT_RADIUS: float = 82.0
const GRAVITY: float = 980.0
const GRACE_TIME: float = 8.0
const ZEN_DURATION: float = 60.0
## A fast physical swing / IMU sweep emits many slash events in a fraction of a
## second, and all of them can cross the SAME bomb. Damage is locked for a full
## recovery window so one bomb hit costs exactly one life, never three.
const BOMB_GRACE: float = 2.2
const BOMB_MIN_GAP: float = 1.5

const RoundState = preload("res://addons/motion_game_core/runtime/round.gd")

# Keep the public screen enum for existing views. Pausing overlays the playing screen.
var _round: RoundState = RoundState.new()
var _state: RunState:
	get:
		match _round.state:
			&"ready": return RunState.TITLE
			&"finished": return RunState.GAME_OVER
			_: return RunState.PLAYING
var _paused: bool:
	get: return _round.state == &"paused"
var _mode: Mode = Mode.CLASSIC
var _score: int:
	get: return _round.score
var _lives: int = MAX_LIVES
var _run_time: float = 0.0
var _zen_left: float = ZEN_DURATION
var _damage_cooldown: float = 0.0
var _bomb_lock: bool = false
var _last_bomb_spawn: float = -10.0
var _spawn_timer: float = 0.0
var _frenzy_clock: float = 0.0
var _freeze_left: float = 0.0
var _double_left: float = 0.0
var _frenzy_left: float = 0.0
const STREAK_WINDOW: float = 1.25
var streak_left: float = 0.0
var reduced_motion: bool = false
var _impact_left: float = 0.0
var _opening_wave: bool = false
var _shake_timer: float = 0.0
var _flash_timer: float = 0.0
var _crack_timer: float = 0.0
var _crack_center: Vector2 = Vector2.ZERO
var _fruits: Array[Dictionary] = []
var _trail: Array[Dictionary] = []
var _particles: Array[Dictionary] = []

var _whole_tex: Array[Texture2D] = []
var _half_tex: Array[Texture2D] = []
var _bomb_tex: Texture2D = null
var _banana_tex: Texture2D = null

func _sprite(index: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ATLAS
	texture.region = REGIONS[index]
	texture.filter_clip = true
	return texture

func _ready() -> void:
	for index in [0, 1, 2, 3, 8, 9, 10]:
		_whole_tex.append(_sprite(index))
		_half_tex.append(_sprite(index + 4))
	_bomb_tex = _sprite(15)
	_banana_tex = _sprite(11)
	var provider: MotionInputProvider = get_node_or_null(input_provider_path) as MotionInputProvider
	if provider == null:
		push_warning("FruitSlicer: no MotionInputProvider; input disabled.")
		return
	provider.slash_detected.connect(_on_slash_detected)

func _unhandled_input(event: InputEvent) -> void:
	if not get_parent().get_meta("simulation", false) or not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	# F is the primary toggle: macOS grabs F11 for "Show Desktop" before it reaches the game.
	if key.keycode == KEY_F or key.keycode == KEY_F11:
		var window: Window = get_window()
		if window != null:
			if window.mode != Window.MODE_FULLSCREEN:
				# HDMI TV: fullscreen on the display the cursor is currently on.
				var target_screen: int = ScreenCursor.screen_under_cursor()
				if target_screen >= 0:
					DisplayServer.window_set_current_screen(target_screen)
			window.mode = Window.MODE_FULLSCREEN if window.mode != Window.MODE_FULLSCREEN else Window.MODE_WINDOWED
		return

func current_streak() -> int:
	return _round.combo

func get_status() -> Dictionary:
	return {
		"state": int(_state),
		"mode": int(_mode),
		"score": _score,
		"lives": _lives,
		"run_time": _run_time,
		"zen_left": _zen_left,
		"freeze": _freeze_left,
		"double": _double_left,
		"frenzy": _frenzy_left,
	}

func _physics_process(delta: float) -> void:
	if _paused:
		queue_redraw()
		return
	if _mode != Mode.SURF and streak_left > 0.0:
		streak_left = maxf(0.0, streak_left - delta)
		if streak_left == 0.0:
			_round.record(false)
	_impact_left = maxf(0.0, _impact_left - delta)
	_shake_timer = maxf(0.0, _shake_timer - delta)
	_flash_timer = maxf(0.0, _flash_timer - delta)
	_crack_timer = maxf(0.0, _crack_timer - delta)
	_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
	if _damage_cooldown <= 0.0:
		_bomb_lock = false
	position = Vector2(randf_range(-11.0, 11.0), randf_range(-11.0, 11.0)) if _shake_timer > 0.0 and not reduced_motion else Vector2.ZERO

	if _state == RunState.PLAYING:
		_run_time += delta
		if _mode == Mode.SURF:
			_tick_surf(delta)
			_update_trail(delta)
			_update_particles(delta)
			queue_redraw()
			return
		if _mode == Mode.ZEN:
			_zen_left = maxf(0.0, _zen_left - delta)
			if _zen_left <= 0.0:
				_end_run()
				return
		_freeze_left = maxf(0.0, _freeze_left - delta)
		_double_left = maxf(0.0, _double_left - delta)
		_frenzy_left = maxf(0.0, _frenzy_left - delta)
		_frenzy_clock += delta
		if _frenzy_clock >= 32.0:
			_frenzy_clock = 0.0
			_activate_special("frenzy", 8.0)
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_wave()
			_spawn_timer = _next_wave_interval()
		# Briefly hold the remaining targets, keeping input, particles and clocks live.
		_update_fruits(delta * 0.12 if _impact_left > 0.0 and not reduced_motion else delta)

	_update_trail(delta)
	_update_particles(delta)
	queue_redraw()

func _next_wave_interval() -> float:
	if _frenzy_left > 0.0:
		return 0.34
	if _mode == Mode.ZEN:
		return randf_range(0.44, 0.68)
	if _run_time < GRACE_TIME:
		return randf_range(0.88, 1.10)
	if _run_time < 25.0:
		return randf_range(0.72, 0.94)
	return randf_range(0.62, 0.90)

func _reset_run() -> void:
	_round = RoundState.new()
	wave = SurfWave.new()
	fruit_total = 0
	streak_left = 0.0
	_impact_left = 0.0
	_opening_wave = false
	position = Vector2.ZERO
	_lives = MAX_LIVES
	_run_time = 0.0
	_zen_left = ZEN_DURATION
	_damage_cooldown = 0.0
	_bomb_lock = false
	_last_bomb_spawn = -10.0
	_spawn_timer = 0.0
	_frenzy_clock = 0.0
	_freeze_left = 0.0
	_double_left = 0.0
	_frenzy_left = 0.0
	_shake_timer = 0.0
	_flash_timer = 0.0
	_crack_timer = 0.0
	_fruits.clear()
	_trail.clear()
	_particles.clear()

func start_run(mode: Mode = Mode.CLASSIC) -> void:
	_reset_run()
	_round.apply(&"confirm")
	_mode = mode
	_spawn_timer = 0.38
	_opening_wave = true
	score_changed.emit(0)
	lives_changed.emit(_lives)
	run_started.emit()

func _tick_surf(delta: float) -> void:
	if _run_time >= SurfWave.DURATION - 0.00001:
		_end_run()
		return
	var viewport := get_viewport_rect().size
	wave.result_left = maxf(0.0, wave.result_left - delta)
	if wave.advance(_run_time, viewport):
		_fruits.clear()
		for slot in wave.count:
			var kind := (wave.index * 3 + slot * 2) % FRUIT_NAMES.size()
			var fruit := _make_fruit(Vector2.ZERO, Vector2.ZERO, kind, false, "")
			fruit.radius = 106.0
			fruit.angle = randf_range(-0.4, 0.4)
			_fruits.append(fruit)
	for slot in _fruits.size():
		var fruit: Dictionary = _fruits[slot]
		fruit.pos = wave.position_at(slot, viewport.y)
		fruit.angle += fruit.spin * delta * 0.42
	if not wave.resolved and wave.offset > SurfWave.WINDOW:
		wave.judge()
		_round.record(false)

func _spawn_wave() -> void:
	var viewport: Vector2 = get_viewport_rect().size
	var opening: bool = _opening_wave and _run_time < GRACE_TIME
	_opening_wave = false
	if opening:
		# Cross the starting aim after 0.8 s even on a tall viewport.
		var rise: float = viewport.y * 0.5 + 80.0
		var launch_speed: float = rise / 0.8 + GRAVITY * 0.4
		for offset in [-1, 0, 1]:
			var start: Vector2 = Vector2(viewport.x * 0.5 + offset * 132.0, viewport.y + 80.0)
			var velocity: Vector2 = Vector2(offset * 36.0, -launch_speed)
			_fruits.append(_make_fruit(start, velocity, offset + 1, false, ""))
		return
	var count: int
	var bomb_chance: float = 0.0
	if _mode == Mode.ZEN:
		count = randi_range(3, 4) if _frenzy_left <= 0.0 else randi_range(5, 6)
	elif _frenzy_left > 0.0:
		count = randi_range(4, 6)
		bomb_chance = 0.16 if _run_time >= GRACE_TIME else 0.0
	elif _run_time < GRACE_TIME:
		count = 2 if randf() < 0.6 else 3
	else:
		count = randi_range(3, 4)
		bomb_chance = clampf(0.18 + (_run_time - GRACE_TIME - 2.0) * 0.008, 0.18, 0.36)

	# At most one bomb on screen at a time, with a spacing gap, for fairness.
	var active_bombs: int = 0
	for f in _fruits:
		if f["bomb"] as bool:
			active_bombs += 1
	if active_bombs > 0 or _run_time - _last_bomb_spawn < BOMB_MIN_GAP:
		bomb_chance = 0.0
	var bomb_slot: int = -1 if (bomb_chance <= 0.0 or randf() >= bomb_chance) else randi_range(0, count - 1)
	var bomb_x: float = -1.0
	if bomb_slot >= 0:
		bomb_x = 170.0 if randf() < 0.5 else viewport.x - 170.0
	var banana_slot: int = -1
	if bomb_slot != 0 and randf() < 0.07:
		var candidates: Array[int] = []
		for i in count:
			if i != bomb_slot:
				candidates.append(i)
		if not candidates.is_empty():
			banana_slot = candidates[randi_range(0, candidates.size() - 1)]

	for i in count:
		var x: float = bomb_x if i == bomb_slot else _pick_wave_x(viewport, bomb_x)
		var pos: Vector2 = Vector2(x, viewport.y + 80.0 + randf_range(0.0, 50.0))
		var vel: Vector2 = Vector2(randf_range(-210.0, 210.0), -randf_range(1020.0, 1280.0) * sqrt(viewport.y / 1080.0))
		var kind: int = randi_range(0, FRUIT_NAMES.size() - 1)
		var special: String = ""
		if i == banana_slot:
			kind = -1
			special = "freeze" if randf() < 0.5 else "double"
		_fruits.append(_make_fruit(pos, vel, kind, i == bomb_slot, special))

func _pick_wave_x(viewport: Vector2, bomb_x: float) -> float:
	if bomb_x < 0.0:
		return randf_range(150.0, maxf(150.0, viewport.x - 150.0))
	var x: float = 0.0
	for _attempt in 8:
		x = randf_range(150.0, maxf(150.0, viewport.x - 150.0))
		if absf(x - bomb_x) >= 300.0:
			return x
	return viewport.x - bomb_x

func _make_fruit(pos: Vector2, vel: Vector2, kind: int, is_bomb: bool, special: String) -> Dictionary:
	if is_bomb:
		_last_bomb_spawn = _run_time
	return {
		"pos": pos, "vel": vel, "kind": kind, "bomb": is_bomb, "special": special,
		"angle": randf_range(0.0, TAU), "spin": randf_range(-2.4, 2.4),
		"radius": FRUIT_RADIUS * randf_range(0.88, 1.08),
	}

func _update_fruits(delta: float) -> void:
	var viewport: Vector2 = get_viewport_rect().size
	var scale: float = 0.42 if _freeze_left > 0.0 else 1.0
	var dt: float = delta * scale
	for i in range(_fruits.size() - 1, -1, -1):
		var fruit: Dictionary = _fruits[i]
		var pos: Vector2 = (fruit["pos"] as Vector2) + (fruit["vel"] as Vector2) * dt
		var vel: Vector2 = (fruit["vel"] as Vector2) + Vector2.DOWN * GRAVITY * dt
		fruit["pos"] = pos
		fruit["vel"] = vel
		fruit["angle"] = (fruit["angle"] as float) + (fruit["spin"] as float) * dt
		if pos.y > viewport.y + 140.0:
			# Fruit falling off the bottom is simply removed: no count, no penalty.
			_fruits.remove_at(i)

## Returns true only when a life was actually deducted (bomb lock may block it).
func _lose_life() -> bool:
	# A fast swing emits many slash events in a fraction of a second, all crossing
	# the SAME bomb. The lock survives until the cooldown fully expires, so one
	# bomb hit costs exactly one life, no matter how fast the swing is.
	if _damage_cooldown > 0.0 or _bomb_lock:
		return false
	_lives = maxi(0, _lives - 1)
	lives_changed.emit(_lives)
	_bomb_lock = true
	_damage_cooldown = BOMB_GRACE
	if _lives <= 0:
		_end_run()
	return true

func is_paused() -> bool:
	return _paused

func pause() -> void:
	if _state != RunState.PLAYING or _paused:
		return
	_round.apply(&"pause")
	run_paused.emit()

func resume() -> void:
	if not _paused:
		return
	_round.apply(&"confirm")
	run_resumed.emit()

## Abandon the current run and return to the title screen (no score is kept).
func abort_to_title() -> void:
	if _state == RunState.TITLE:
		return
	_reset_run()
	run_aborted.emit()

func _on_slash_detected(from: Vector2, to: Vector2, strength: float) -> void:
	if _state != RunState.PLAYING or _paused:
		return
	var timing := 1
	if _mode == Mode.SURF:
		if wave.index < 0 or wave.resolved:
			return
		timing = wave.judge()
		if timing == 0:
			_trail.append({"from": from, "pos": to, "life": 0.14, "max_life": 0.14})
			_round.record(false)
			blade_swung.emit(strength)
			return
		var middle: Vector2 = Vector2(wave.center.x, _fruits[0].pos.y)
		var reach := Vector2.RIGHT * (wave.count * SurfWave.SPACING * 0.5 + 60.0)
		if to.x < from.x:
			reach = -reach
		from = middle - reach
		to = middle + reach
	_trail.append({"from": from, "pos": to, "life": 0.17, "max_life": 0.17})
	if _trail.size() > 28:
		_trail.remove_at(0)
	blade_swung.emit(strength)

	var blade_dir: Vector2 = (to - from).normalized()
	if blade_dir == Vector2.ZERO:
		blade_dir = Vector2.RIGHT
	var hit_positions: Array[Vector2] = []
	var bomb_position: Vector2 = Vector2.INF
	for i in range(_fruits.size() - 1, -1, -1):
		var fruit: Dictionary = _fruits[i]
		var is_bomb: bool = fruit["bomb"] as bool
		var radius: float = fruit["radius"] as float
		# Tighter bomb hitbox so near misses do not end the run unfairly.
		var hit_radius: float = radius * (0.68 if is_bomb else 1.08)
		if not _segment_hits_circle(from, to, fruit["pos"] as Vector2, hit_radius):
			continue
		_fruits.remove_at(i)
		if is_bomb:
			bomb_position = fruit["pos"] as Vector2
			continue
		hit_positions.append(fruit["pos"] as Vector2)
		var special: String = fruit["special"] as String
		if special == "freeze":
			_activate_special("freeze", 6.5)
		elif special == "double":
			_activate_special("double", 10.0)
		else:
			var kind: int = fruit["kind"] as int
			_spawn_slices(fruit["pos"] as Vector2, FRUIT_COLORS[kind], blade_dir, kind)
			splatter_created.emit(fruit["pos"] as Vector2, FRUIT_COLORS[kind], randf_range(0.75, 1.25))

	var hit_count: int = hit_positions.size()
	# Apply a double banana to the whole stroke regardless of spawn order.
	var multiplier: int = 2 if _double_left > 0.0 else 1
	var bonus: int = hit_count * (hit_count - 1) * multiplier
	if hit_count > 0:
		fruit_total += hit_count
		var points: int = (hit_count * multiplier + bonus) * timing
		_round.record(true, points)
		streak_left = 0.0 if _mode == Mode.SURF else STREAK_WINDOW
		var center: Vector2 = Vector2.ZERO
		for p in hit_positions:
			center += p
		center /= float(hit_positions.size())
		cut_landed.emit(hit_count, points, center, _round.combo)
		if hit_count >= 2:
			_impact_left = 0.065
		score_changed.emit(_score)
	# Resolve all contacts before a fatal bomb can clear the fruit array.
	if bomb_position.is_finite():
		_end_by_bomb(bomb_position)

func _activate_special(kind: String, duration: float) -> void:
	match kind:
		"freeze": _freeze_left = duration
		"double": _double_left = duration
		"frenzy": _frenzy_left = duration
	special_activated.emit(kind, duration)

## A bomb costs exactly one life (never an instant game over) and keeps the
## visual punch. A fast swing emits many slash events that all cross the same
## bomb; subsequent hits in the lock window vanish with a small puff only.
func _end_by_bomb(pos: Vector2) -> void:
	var blocked: bool = _damage_cooldown > 0.0 or _bomb_lock
	var count: int = 8 if blocked else 34
	for _i in count:
		var angle: float = randf_range(0.0, TAU)
		var vel: Vector2 = Vector2(cos(angle), sin(angle)) * randf_range(220.0, 880.0)
		_particles.append({
			"kind": "drop", "pos": pos, "vel": vel,
			"color": Color(1.0, randf_range(0.25, 0.7), 0.08),
			"life": randf_range(0.45, 0.9), "max_life": 0.9, "size": randf_range(5.0, 14.0),
		})
	if blocked:
		return
	# Clear any other bombs on screen without damage so the tail of the same
	# swing cannot touch a second bomb once the lock window ends.
	for j in range(_fruits.size() - 1, -1, -1):
		if _fruits[j]["bomb"] as bool:
			_fruits.remove_at(j)
	_crack_center = pos
	_crack_timer = 0.65
	_shake_timer = 0.18
	_flash_timer = 0.12
	streak_left = 0.0
	_round.record(false)
	bomb_hit.emit()
	_lose_life()

func _end_run() -> void:
	if _round.state != &"playing":
		return
	_round.apply(&"finish")
	_fruits.clear()
	_trail.clear()
	run_ended.emit(_score)

func _segment_hits_circle(from: Vector2, to: Vector2, center: Vector2, radius: float) -> bool:
	var ab: Vector2 = to - from
	var length_sq: float = ab.length_squared()
	if length_sq <= 0.0001:
		return from.distance_to(center) <= radius
	var t: float = clampf((center - from).dot(ab) / length_sq, 0.0, 1.0)
	return (from + ab * t).distance_to(center) <= radius

func _spawn_slices(pos: Vector2, color: Color, blade_dir: Vector2, kind: int) -> void:
	var perp: Vector2 = Vector2(-blade_dir.y, blade_dir.x).normalized()
	for side in [-1.0, 1.0]:
		_particles.append({
			"kind": "half", "pos": pos + perp * 18.0 * side,
			"vel": perp * randf_range(225.0, 350.0) * side + Vector2.UP * randf_range(120.0, 220.0),
			"angle": randf_range(-0.4, 0.4), "spin": randf_range(1.9, 4.6) * side,
			"tex_kind": kind, "flip": side > 0.0,
			"life": 1.1, "max_life": 1.1, "radius": FRUIT_RADIUS * 0.78,
		})
	for _i in (6 if reduced_motion else 24):
		var angle: float = randf_range(0.0, TAU)
		var vel: Vector2 = Vector2(cos(angle), sin(angle)) * randf_range(90.0, 520.0)
		var col: Color = color.lightened(randf_range(0.0, 0.16))
		_particles.append({
			"kind": "drop", "pos": pos, "vel": vel, "color": col,
			"life": randf_range(0.35, 0.85), "max_life": 0.85, "size": randf_range(4.0, 13.0),
		})

func _update_trail(delta: float) -> void:
	for i in range(_trail.size() - 1, -1, -1):
		var pt: Dictionary = _trail[i]
		pt["life"] = (pt["life"] as float) - delta
		if (pt["life"] as float) <= 0.0:
			_trail.remove_at(i)

func _update_particles(delta: float) -> void:
	for i in range(_particles.size() - 1, -1, -1):
		var particle: Dictionary = _particles[i]
		particle["pos"] = (particle["pos"] as Vector2) + (particle["vel"] as Vector2) * delta
		particle["vel"] = (particle["vel"] as Vector2) + Vector2.DOWN * GRAVITY * 0.72 * delta
		if particle["kind"] as String == "half":
			particle["angle"] = (particle["angle"] as float) + (particle["spin"] as float) * delta
		particle["life"] = (particle["life"] as float) - delta
		if (particle["life"] as float) <= 0.0:
			_particles.remove_at(i)

func _draw() -> void:
	if _mode == Mode.SURF and wave.index >= 0 and not wave.resolved:
		_draw_target()
	for fruit in _fruits:
		var pos: Vector2 = fruit["pos"] as Vector2
		var radius: float = fruit["radius"] as float
		var angle: float = fruit["angle"] as float
		if fruit["bomb"] as bool:
			FruitVisuals.draw_sprite(self, _bomb_tex, pos, radius, angle)
			var pulse: float = 0.8 if reduced_motion else 0.6 + 0.4 * sin(_run_time * 12.0)
			draw_circle(pos + Vector2(0.0, -radius * 0.92), 10.0 * pulse, Color(1.0, 0.75, 0.2, 0.6 * pulse))
		elif (fruit["special"] as String) != "":
			var special: String = fruit["special"] as String
			var tint: Color = Color(0.55, 0.85, 1.0) if special == "freeze" else Color(1.0, 0.82, 0.25)
			draw_circle(pos, radius * 1.28, Color(tint.r, tint.g, tint.b, 0.22))
			draw_arc(pos, radius * 1.22, 0.0, TAU, 32, Color(tint.r, tint.g, tint.b, 0.85), 4.0, true)
			FruitVisuals.draw_sprite(self, _banana_tex, pos, radius, angle)
		else:
			FruitVisuals.draw_sprite(self, _whole_tex[fruit["kind"] as int], pos, radius, angle)

	for particle in _particles:
		if particle["kind"] as String == "half":
			var life: float = clampf(particle["life"] as float / (particle["max_life"] as float), 0.0, 1.0)
			var fade: float = minf(1.0, life * 2.2)
			var col: Color = Color(1.0, 1.0, 1.0, fade)
			FruitVisuals.draw_sprite(
				self, _half_tex[particle["tex_kind"] as int], particle["pos"] as Vector2,
				particle["radius"] as float, particle["angle"] as float,
				particle["flip"] as bool, col
			)
		else:
			FruitVisuals.draw_droplet(self, particle)

	if not _trail.is_empty():
		FruitVisuals.draw_blade(self, _trail, current_streak() >= 3 or _impact_left > 0.0)

	if _freeze_left > 0.0:
		var viewport: Vector2 = get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, viewport), Color(0.35, 0.68, 1.0, 0.16))
	if _crack_timer > 0.0 and not reduced_motion:
		FruitVisuals.draw_cracks(self, _crack_center, get_viewport_rect().size, clampf(_crack_timer / 0.65, 0.0, 1.0))
	if _flash_timer > 0.0 and not reduced_motion:
		var viewport: Vector2 = get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, viewport), Color(1.0, 0.92, 0.72, _flash_timer / 0.12 * 0.38))

func _draw_target() -> void:
	var ready := absf(wave.offset) <= SurfWave.WINDOW
	var perfect := absf(wave.offset) <= SurfWave.PERFECT
	var tint := Color("ffdf37") if perfect else Color.WHITE
	var gap := 0.0 if reduced_motion else maxf(0.0, absf(wave.offset) - SurfWave.PERFECT) * 95.0
	for slot in wave.count:
		var target := wave.center + Vector2.RIGHT * (slot - (wave.count - 1) * 0.5) * SurfWave.SPACING
		draw_circle(target, 108, Color("11396c66"), true, -1, true)
		draw_circle(target, 108, Color("102855"), false, 11, true)
		draw_circle(target, 108, tint if ready else Color("86ecff"), false, 6, true)
		for quadrant in 4:
			var a := quadrant * PI / 2 + 0.3 + (0.0 if reduced_motion else wave.offset * 1.3)
			draw_arc(target, 116 + gap, a, a + 0.96, 22, tint, 9 if perfect else 5, true)
