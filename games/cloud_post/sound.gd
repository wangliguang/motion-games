extends Node

const VOICE := {
	"hello": preload("audio/hello.wav"), "please": preload("audio/please.wav"),
	"blue": preload("audio/blue.wav"), "red": preload("audio/red.wav"),
	"thanks": preload("audio/thanks.wav"), "sneeze": preload("audio/sneeze.wav"),
	"fly": preload("audio/fly.wav"), "letter": preload("audio/letter.wav"),
	"up": preload("audio/up.wav"), "down": preload("audio/down.wav"),
	"yours": preload("audio/yours.wav"), "did_it": preload("audio/did_it.wav"),
	"birthday": preload("audio/birthday.wav"), "sleep": preload("audio/sleep.wav")
}
const FX := {
	"pop": preload("res://games/fruit/assets/audio/ui_pop.wav"),
	"wind": preload("res://games/fruit/assets/audio/whoosh.wav"),
	"shine": preload("res://games/fruit/assets/audio/double.wav")
}
var voice := AudioStreamPlayer.new()
var music := AudioStreamPlayer.new()
var effects := {}
var pending: Array = []
var muted := false

func _ready() -> void:
	add_child(voice)
	voice.finished.connect(_next)
	add_child(music)
	music.stream = preload("audio/breeze.ogg")
	music.volume_db = -14
	for cue: String in FX:
		var fx := AudioStreamPlayer.new()
		fx.stream = FX[cue]
		fx.max_polyphony = 3
		fx.volume_db = -13
		add_child(fx)
		effects[cue] = fx

func play(cue: String, pitch := 1.0) -> void:
	if muted: return
	var fx: AudioStreamPlayer = effects[cue]
	fx.pitch_scale = pitch
	fx.play()

func say(cues: Array) -> void:
	voice.stop()
	pending = cues.duplicate()
	_next()

func _next() -> void:
	if muted or pending.is_empty(): return
	var cue: String = pending.pop_front()
	voice.stream = VOICE[cue]
	voice.pitch_scale = 1.08 if cue in ["blue","birthday"] else 1.0
	voice.play()

func update_mix(delta: float, asleep: bool) -> void:
	var target := -22.0 if voice.playing else (-18.0 if asleep else -11.0)
	music.volume_db = move_toward(music.volume_db, target, delta * (90 if voice.playing else 13))

func configure(silent: bool, with_music: bool, frozen: bool) -> void:
	muted = silent
	if muted:
		say([])
		for fx: AudioStreamPlayer in effects.values(): fx.stop()
	if with_music and not muted and not music.playing: music.play()
	music.stream_paused = frozen or muted or not with_music
	voice.stream_paused = frozen
	if frozen:
		for fx: AudioStreamPlayer in effects.values(): fx.stop()
