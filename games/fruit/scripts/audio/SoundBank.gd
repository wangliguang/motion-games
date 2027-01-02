## Offline arcade sound bank: layered stereo SFX + punchy Chinese cheer voices.
## Combo-sensitive pitch/voice variants, voice ducking and master bus limiting
## give rapid slicing a satisfying "arcade" punch without clipping.
## See the project README.md for credits.
class_name SoundBank
extends Node

@export var pool_size: int = 16
@export var voice_volume_db: float = 0.0
@export var slicer_path: NodePath

const KEYS: Array[String] = [
	"whoosh", "ui_pop", "bomb", "gameover", "start", "freeze", "double", "frenzy",
]
const SLICE_VARIANTS: Array[String] = ["slice_1", "slice_2", "slice_3", "slice_4"]
const COMBO_VARIANTS: Array[String] = ["combo_1", "combo_2", "combo_3", "combo_4", "combo_5", "combo_6"]
const VOICE_KEYS: Array[String] = [
	"voice_start", "voice_combo_1", "voice_combo_2", "voice_combo_3",
	"voice_combo_4", "voice_combo_5", "voice_combo_6",
	"voice_freeze", "voice_double", "voice_frenzy", "voice_bomb",
	"voice_milestone", "voice_newbest", "voice_gameover",
]
# One short pending callout lets same-frame events compete before speech starts.
const PRAISE: Array[String] = ["voice_combo_1", "voice_combo_2", "voice_combo_6"]
enum Priority { NONE, CHEER, MILESTONE, POWER, DAMAGE, RESULT }
const VOICE_GAP: float = 0.55
const WHOOSH_COOLDOWN_MS: int = 65
const DUCK_DB: float = -4.5
const BGM_DB: float = -9.0
const BGM_PAUSE_DB: float = -24.0
const BGM_FRENZY_DB: float = -6.0
const BGM_MUTE_DB: float = -60.0

var _game: FruitSlicer
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _voice: AudioStreamPlayer
var voice_enabled: bool = true:
	set(value):
		voice_enabled = value
		if not value:
			_clear_voice()
var _pending_voice: String = ""
var _priority: Priority = Priority.NONE
var _voice_delay: float = 0.0
var _voice_gap: float = 0.0
var _previous_score: int = 0
var _slice_pitch: float = 1.0
var _player_base_db: Array[float] = []
var _next_player: int = 0
var _slice_index: int = 0
var _combo_voice_index: int = 0
var _combo_level: int = 0
var _last_whoosh_ms: int = -10000
var _duck_level: float = 0.0
var _bgm_player: AudioStreamPlayer = null
var _bgm_current_db: float = BGM_MUTE_DB
var _bgm_playing: bool = false
var _bgm_paused: bool = false
var _bgm_muted: bool = false
var _bgm_boost_timer: float = 0.0

func _ready() -> void:
	var slicer: FruitSlicer = get_node_or_null(slicer_path) as FruitSlicer
	_game = slicer
	if slicer != null:
		slicer.blade_swung.connect(_on_blade_swung)
		slicer.cut_landed.connect(_on_cut_landed)
		slicer.bomb_hit.connect(_on_bomb_hit)
		slicer.score_changed.connect(_on_score_changed)
		slicer.run_started.connect(_on_run_started)
		slicer.run_aborted.connect(_on_run_aborted)
		slicer.run_paused.connect(_on_run_paused)
		slicer.run_resumed.connect(_on_run_resumed)
		slicer.special_activated.connect(_on_special_activated)
	var all_keys: Array[String] = KEYS + SLICE_VARIANTS + COMBO_VARIANTS + VOICE_KEYS
	for key in all_keys:
		_streams[key] = load("res://games/fruit/assets/audio/%s.wav" % key) as AudioStream
	for _i in pool_size:
		_players.append(_make_player())
		_player_base_db.append(0.0)
	_voice = _make_player()
	_setup_bgm()
	_install_master_glue()

func _setup_bgm() -> void:
	var stream: AudioStream = load("res://games/fruit/assets/audio/surf.ogg") as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_bgm_player = _make_player()
	_bgm_player.stream = stream
	_bgm_player.volume_db = BGM_MUTE_DB

func _bgm_target_db() -> float:
	if _bgm_muted or not _bgm_playing:
		return BGM_MUTE_DB
	if _bgm_paused:
		return BGM_PAUSE_DB
	if _bgm_boost_timer > 0.0:
		return BGM_FRENZY_DB - 6.0 * _duck_level
	return BGM_DB - 6.0 * _duck_level

func toggle_music() -> bool:
	_bgm_muted = not _bgm_muted
	return not _bgm_muted

func is_music_on() -> bool:
	return not _bgm_muted

func _process(delta: float) -> void:
	if not _bgm_paused:
		_voice_gap = maxf(0.0, _voice_gap - delta)
		if not _pending_voice.is_empty():
			_voice_delay -= delta
			if _voice_delay <= 0.0:
				_voice.stream = _streams[_pending_voice]
				_voice.volume_db = voice_volume_db
				_voice.play()
				_voice_gap = _voice.stream.get_length()
				if _pending_voice != "voice_start":
					_voice_gap += VOICE_GAP
				_pending_voice = ""
		elif not _voice.playing:
			_priority = Priority.NONE
	var target: float = 1.0 if _voice.playing and not _bgm_paused else 0.0
	_duck_level = lerpf(_duck_level, target, clampf(delta * 18.0, 0.0, 1.0))
	var duck_db: float = DUCK_DB * _duck_level
	for i in _players.size():
		_players[i].volume_db = _player_base_db[i] + duck_db
	if not _bgm_paused:
		_bgm_boost_timer = maxf(0.0, _bgm_boost_timer - delta)
	if _bgm_player != null:
		_bgm_current_db = lerpf(_bgm_current_db, _bgm_target_db(), clampf(delta * 3.2, 0.0, 1.0))
		_bgm_player.volume_db = _bgm_current_db

func _make_player() -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	add_child(player)
	return player

## Master compressor + limiter keep stacked slices, combos and voice loud but clean.
var _installed: Array[AudioEffect] = []

func _exit_tree() -> void:
	var bus := AudioServer.get_bus_index("Master")
	for i in range(AudioServer.get_bus_effect_count(bus)-1, -1, -1):
		if AudioServer.get_bus_effect(bus,i) in _installed:
			AudioServer.remove_bus_effect(bus,i)

func _install_master_glue() -> void:
	var bus: int = AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	var has_compressor: bool = false
	var has_limiter: bool = false
	for i in AudioServer.get_bus_effect_count(bus):
		var effect: AudioEffect = AudioServer.get_bus_effect(bus, i)
		if effect is AudioEffectCompressor:
			has_compressor = true
		elif effect is AudioEffectLimiter:
			has_limiter = true
	if not has_compressor:
		var comp: AudioEffectCompressor = AudioEffectCompressor.new()
		comp.threshold = -11.0
		comp.ratio = 3.0
		comp.attack_us = 4000.0
		comp.release_ms = 110.0
		AudioServer.add_bus_effect(bus, comp)
		_installed.append(comp)
	if not has_limiter:
		var lim: AudioEffectLimiter = AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		lim.soft_clip_db = 3.0
		lim.soft_clip_ratio = 8.0
		AudioServer.add_bus_effect(bus, lim)
		_installed.append(lim)

func play(key: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _players.is_empty():
		return
	if key == "whoosh":
		var now: int = Time.get_ticks_msec()
		if now - _last_whoosh_ms < WHOOSH_COOLDOWN_MS:
			return
		_last_whoosh_ms = now
	var resolved: String = key
	if key == "slice":
		resolved = SLICE_VARIANTS[_slice_index % SLICE_VARIANTS.size()]
		_slice_index += 1
		pitch = _slice_pitch
	elif key == "combo":
		resolved = COMBO_VARIANTS[clampi(_combo_level - 1, 0, COMBO_VARIANTS.size() - 1)]
		pitch = randf_range(0.99, 1.02)
	var stream: AudioStream = _streams.get(resolved) as AudioStream
	if stream == null:
		return
	var idx: int = _next_player
	var player: AudioStreamPlayer = _players[idx]
	_next_player = (idx + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = pitch
	_player_base_db[idx] = volume_db
	player.volume_db = volume_db + DUCK_DB * _duck_level
	player.play()

func _clear_voice() -> void:
	_pending_voice = ""
	_priority = Priority.NONE
	_voice_gap = 0.0
	if _voice != null:
		_voice.stop()
		_voice.stream_paused = false

func _announce(key: String, priority: Priority, delay: float = 0.075) -> void:
	if not voice_enabled or priority < _priority:
		return
	if _voice_gap > 0.0 and priority <= Priority.MILESTONE:
		return
	if _voice.playing and priority <= _priority:
		return
	_pending_voice = key
	_priority = priority
	_voice_delay = delay

func announce_result(new_best: bool) -> void:
	_on_run_aborted()
	play("gameover", -9.0)
	_announce("voice_newbest" if new_best else "voice_gameover", Priority.RESULT, 0.36)

func menu_pop(back: bool = false) -> void:
	play("ui_pop", -8.0, 0.85 if back else 1.17)

func _on_blade_swung(strength: float) -> void:
	play("whoosh", -18.0 + strength * 5.0)

func _on_cut_landed(count: int, _points: int, _center: Vector2, streak: int) -> void:
	# One attack per blade stroke keeps a six-fruit cut from clipping.
	_combo_level = count
	_slice_pitch = 1.0 + 0.045 * mini(streak - 1, 6)
	play("slice", -2.5)
	if count >= 2 or streak >= 3:
		_combo_level = maxi(count, mini(streak, 6))
		play("combo", -6.0 if count >= 2 else -9.0)
	if _game._mode == FruitSlicer.Mode.SURF:
		if _game.wave.result == "精准 ×2":
			play("ui_pop", -7.0, 1.55)
		if streak % 5 == 0:
			_announce("voice_combo_5", Priority.CHEER)
		return
	if count == 3:
		_announce("voice_combo_3", Priority.CHEER)
	elif count >= 4 or streak >= 6:
		_announce("voice_combo_5", Priority.CHEER)
	elif streak >= 4:
		_announce("voice_combo_4", Priority.CHEER)
	elif count == 2 or streak == 3:
		_announce(PRAISE[_combo_voice_index % PRAISE.size()], Priority.CHEER)
		_combo_voice_index += 1

func _on_score_changed(score: int) -> void:
	if _game._mode != FruitSlicer.Mode.SURF and score / 30 > _previous_score / 30:
		_announce("voice_milestone", Priority.MILESTONE)
	_previous_score = score

func _on_bomb_hit() -> void:
	play("bomb", -4.0)
	_announce("voice_bomb", Priority.DAMAGE, 0.16)

func _on_run_started() -> void:
	_clear_voice()
	for player in _players:
		player.stop()
	_combo_level = 0
	_slice_pitch = 1.0
	_last_whoosh_ms = -10000
	_bgm_paused = false
	_bgm_boost_timer = 0.0
	_bgm_playing = true
	_bgm_player.play()
	play("start", -7.0)
	_announce("voice_start", Priority.CHEER, 0.04)

func _on_run_aborted() -> void:
	_clear_voice()
	_bgm_paused = false
	_bgm_playing = false
	_bgm_boost_timer = 0.0

func _on_run_paused() -> void:
	_bgm_paused = true
	_voice.stream_paused = true
	menu_pop(true)

func _on_run_resumed() -> void:
	_bgm_paused = false
	_voice.stream_paused = false
	menu_pop()

func _on_special_activated(kind: String, duration: float) -> void:
	if kind == "frenzy":
		_bgm_boost_timer = duration
	play(kind, -6.0)
	_announce("voice_" + kind, Priority.POWER)
