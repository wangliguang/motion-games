## Isolated verification for the full offline gameplay loop.
## Run: Godot --headless --path . --script res://games/fruit/tests/test_phase1.gd
extends SceneTree

var _failed: bool = false
var _started: bool = false

func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	_run_tests()
	return false

func _run_tests() -> void:
	var main: Node = load("res://games/fruit/scenes/Main.tscn").instantiate()
	root.add_child(main)
	var provider: VirtualInputProvider = main.get_node("VirtualInputProvider") as VirtualInputProvider
	var recognizer: MotionRecognizer = provider.get_node("MotionRecognizer") as MotionRecognizer
	var slicer: FruitSlicer = main.get_node("FruitSlicer") as FruitSlicer
	var sound: SoundBank = main.get_node("SoundBank") as SoundBank
	var hud: GameHud = main.get_node("GameHud") as GameHud
	hud.save_scores = false
	hud._records[FruitSlicer.Mode.CLASSIC] = 1000000
	var wood: WoodBackground = main.get_node("WoodBackground") as WoodBackground
	_check(sound != null and hud != null and wood != null, "all subsystems present")
	_check(sound._streams.get("voice_start") != null and sound._streams.get("voice_combo_1") != null, "cheer voice lines loaded")
	_check(sound._streams.get("slice_4") != null and sound._streams.get("combo_6") != null
		and sound._streams.get("voice_combo_6") != null, "arcade audio variants loaded")
	_check(sound._bgm_player != null and sound._bgm_player.stream != null, "looping BGM loaded")
	_check(sound._bgm_player.stream is AudioStreamOggVorbis
		and (sound._bgm_player.stream as AudioStreamOggVorbis).loop, "BGM loops seamlessly")
	var music_on: bool = sound.is_music_on()
	slicer.reduced_motion = false
	sound.voice_enabled = true
	_check(sound.toggle_music() != music_on and sound.toggle_music() == music_on, "BGM toggle works")
	var master: int = AudioServer.get_bus_index("Master")
	var has_comp: bool = false
	var has_lim: bool = false
	for i in AudioServer.get_bus_effect_count(master):
		var fx: AudioEffect = AudioServer.get_bus_effect(master, i)
		if fx is AudioEffectCompressor:
			has_comp = true
		elif fx is AudioEffectLimiter:
			has_lim = true
	_check(has_comp and has_lim, "master compressor and limiter installed")

	var segments: Array[Vector2] = []
	recognizer.slash_recognized.connect(_collect_segment.bind(segments))
	provider.simulate_swipe(Vector2.RIGHT, 0.9)
	_check(segments.size() == 2, "recognizer emitted one segment")
	_check(segments[1].x > segments[0].x, "swipe direction is right")
	_check(is_equal_approx(segments[0].y, segments[1].y), "swipe is horizontal")

	# Global mouse movement must not accidentally start the game from the title screen
	provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
	_check(slicer._state == FruitSlicer.RunState.TITLE, "title screen ignores stray slashes")

	slicer.start_run()
	_check(slicer._lives == 3 and hud._lives == 3, "run starts with 3 lives")
	_check(slicer._run_time <= 0.0, "run starts with a calm preparation window")
	for _i in 30:
		slicer._fruits.clear()
		slicer._spawn_wave()
		for f in slicer._fruits:
			_check(not (f["bomb"] as bool), "no bombs during opening grace period")
	slicer._fruits.clear()

	slicer._fruits.append(_make_fruit(Vector2(960.0, 540.0), false))
	provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
	_check(slicer._score == 1, "fruit on blade segment is sliced")
	_check(slicer._fruits.is_empty(), "sliced fruit removed")
	_check(slicer._particles.size() == 26, "two textured halves plus 24 juice drops")
	_check(wood._splatters.size() == 1, "wall juice splatter created")

	provider.slash_detected.emit(Vector2(100.0, 100.0), Vector2(200.0, 100.0), 1.0)
	_check(slicer._score == 1, "off-target slash does not score")

	slicer._fruits.append(_make_fruit(Vector2(850.0, 540.0), false))
	slicer._fruits.append(_make_fruit(Vector2(1050.0, 540.0), false))
	provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
	_check(slicer._score == 5, "two-fruit combo awards 2 + 2 bonus")
	var feedback: CutFeedback = main.get_node("CutFeedback")
	_check(feedback._hits.size() == 1, "nearby hits replace overlapping labels")
	_check(feedback._hits.back().count == 2 and feedback._hits.back().points == 4, "cut shows total gain")
	_check(sound._combo_level == 2, "sound bank tracks combo level")
	_check(sound._pending_voice == "voice_combo_1", "single callout selected for combo")
	sound._process(0.10)
	_check(sound._voice.playing and sound._duck_level > 0.0, "voice ducking engaged on combo")
	_check(sound._slice_pitch > 1.0 and slicer.current_streak() == 2, "successive strokes raise pitch")
	slicer.pause()
	slicer._physics_process(2.0)
	_check(slicer.current_streak() == 2 and sound._voice.stream_paused, "pause holds streak and voice")
	slicer.resume()
	slicer._physics_process(1.3)
	slicer._fruits.clear()
	_check(slicer.current_streak() == 0, "streak expires")
	sound.play("combo", 0.0)
	var last_sfx: AudioStreamPlayer = sound._players[(sound._next_player + sound._players.size() - 1) % sound._players.size()]
	_check(last_sfx.stream != null and last_sfx.stream.resource_path.ends_with("combo_2.wav"), "combo SFX pitch scales with hit count")

	# One bomb touched by a FAST swing: the swing emits many slash events in a
	# fraction of a second, all crossing the SAME bomb. It must cost exactly one
	# life, and a second bomb inside the lock window costs nothing.
	slicer._fruits.append(_make_fruit(Vector2(960.0, 540.0), true, "", -1))
	for _i in 12:
		provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
		slicer._physics_process(0.04)
	_check(slicer._lives == 2 and slicer._state == FruitSlicer.RunState.PLAYING, "fast swing on one bomb costs exactly one life")
	_check(hud._state == 1, "hud stays in game after a bomb")
	_check(sound._pending_voice == "voice_bomb", "bomb takes precedence over praise")
	var below: float = main.get_viewport_rect().size.y + 300.0
	for _i in 3:
		slicer._fruits.append(_make_fruit(Vector2(960.0, 540.0), true, "", -1))
		provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
	_check(slicer._lives == 2, "bomb lock blocks a rapid second bomb")
	# After the lock expires, the second and third bombs end the run one by one.
	slicer._damage_cooldown = 0.0
	slicer._bomb_lock = false
	slicer._fruits.append(_make_fruit(Vector2(960.0, 540.0), true, "", -1))
	provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
	_check(slicer._lives == 1 and slicer._state == FruitSlicer.RunState.PLAYING, "second bomb costs one more life")
	slicer._damage_cooldown = 0.0
	slicer._bomb_lock = false
	slicer._fruits.append(_make_fruit(Vector2(960.0, 540.0), true, "", -1))
	provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
	_check(slicer._state == FruitSlicer.RunState.GAME_OVER, "run ends when the last life is lost")
	_check(hud._state == 2, "hud switched to game over")
	_check(sound._pending_voice == "voice_gameover", "fatal bomb only announces result")
	_check(feedback._hits.is_empty(), "clear feedback on finish")
	provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
	_check(slicer._score == 5, "slashes ignored after game over")

	slicer.start_run()
	_check(slicer._state == FruitSlicer.RunState.PLAYING and slicer._score == 0, "restart resets state")
	_check(wood._splatters.is_empty(), "restart clears wall splatters")
	_check(sound._pending_voice == "voice_start", "restart clears queued result")
	sound.voice_enabled = false
	_check(sound._pending_voice.is_empty() and not sound._voice.playing, "mute cancels queued voice")
	for frame in 71:
		slicer._physics_process(1.0 / 60.0)
	_check(slicer._fruits.size() == 3, "opening wave ready within 1.2 seconds")
	provider.simulate_swipe(Vector2.RIGHT, 0.9)
	_check(slicer._score == 9 and sound._slice_pitch == 1.0, "opening triple and fresh pitch")
	_check(sound._pending_voice.is_empty(), "muted triple still scores")
	slicer.start_run()

	# Falling fruit is never counted or punished in Classic mode.
	for _i in 6:
		slicer._fruits.append(_make_fruit(Vector2(960.0, below), false))
		slicer._update_fruits(0.016)
	_check(slicer._lives == 3 and slicer._state == FruitSlicer.RunState.PLAYING, "missed fruit costs no life")
	_check(slicer._fruits.is_empty(), "falling fruit is simply removed")

	# Bomb frequency is raised after the opening grace window, still at most one per wave.
	seed(20261223)
	slicer._run_time = 15.0
	var bombs: int = 0
	var max_wave_bombs: int = 0
	for _i in 60:
		slicer._fruits.clear()
		slicer._last_bomb_spawn = -10.0
		slicer._spawn_wave()
		var wave_bombs: int = 0
		for f in slicer._fruits:
			if f["bomb"] as bool:
				wave_bombs += 1
				var bomb_x: float = (f["pos"] as Vector2).x
				var width: float = slicer.get_viewport_rect().size.x
				_check(bomb_x == 170.0 or bomb_x == width - 170.0, "bomb uses the reserved side")
				for other in slicer._fruits:
					if not other["bomb"]:
						_check(absf((other["pos"] as Vector2).x - bomb_x) >= 300.0, "safe spawn gap")
		bombs += wave_bombs
		max_wave_bombs = maxi(max_wave_bombs, wave_bombs)
	_check(bombs >= 10, "bomb frequency raised after opening grace")
	_check(max_wave_bombs <= 1, "at most one bomb per wave")
	slicer._fruits.clear()
	slicer._last_bomb_spawn = -10.0
	slicer._run_time = 0.0

	# Freeze banana activates slow motion
	slicer._fruits.append(_make_fruit(Vector2(960.0, 540.0), false, "freeze", -1))
	provider.slash_detected.emit(Vector2(700.0, 540.0), Vector2(1200.0, 540.0), 1.0)
	_check(slicer.get_status()["freeze"] > 0.0, "freeze banana activates freeze mode")

	# Zen mode: no bombs, no life loss on misses, countdown active
	slicer.start_run(FruitSlicer.Mode.ZEN)
	_check(slicer.get_status()["mode"] == int(FruitSlicer.Mode.ZEN), "zen mode selected")
	for _i in 30:
		slicer._fruits.clear()
		slicer._spawn_wave()
		for f in slicer._fruits:
			_check(not (f["bomb"] as bool), "zen mode never spawns bombs")
	slicer._fruits.clear()
	for _i in 5:
		slicer._fruits.append(_make_fruit(Vector2(960.0, below), false))
		slicer._update_fruits(0.016)
	_check(slicer._lives == 3, "zen mode never penalizes missed fruit")
	_check(slicer.get_status()["zen_left"] > 0.0, "zen mode has a countdown")

	main.free()
	# Let the audio mixer retire pending playback before the engine exits.
	await process_frame
	await create_timer(0.5).timeout
	if _failed:
		quit(1)
		return
	print("PHASE1 TESTS PASSED")
	quit(0)

func _make_fruit(pos: Vector2, is_bomb: bool, special: String = "", kind: int = 1) -> Dictionary:
	return {
		"pos": pos, "vel": Vector2.ZERO, "kind": kind, "color": Color.RED,
		"bomb": is_bomb, "special": special, "angle": 0.0, "spin": 0.0,
		"radius": 82.0,
	}

func _collect_segment(from: Vector2, to: Vector2, _strength: float, out: Array[Vector2]) -> void:
	out.append(from)
	out.append(to)

func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error("PHASE1 TEST FAILED: " + message)
		_failed = true
