extends Node
## 复用乐园短音效。按事件单独限复音数，不改变其他游戏的总线。
const POP := preload("res://games/fruit/assets/audio/ui_pop.wav")
const SWISH := preload("res://games/fruit/assets/audio/whoosh.wav")
const HIT := preload("res://games/fruit/assets/audio/slice_2.wav")
const FROST := preload("res://games/fruit/assets/audio/freeze.wav")
const STAR := preload("res://games/fruit/assets/audio/double.wav")
const THUD := preload("res://games/fruit/assets/audio/bomb.wav")
const FX := {
	"move":[POP,1.2], "enter":[POP,1.5], "back":[POP,0.8], "warn":[POP,0.62],
	"cast":[SWISH,1.5], "hit":[HIT,1.2], "block":[HIT,0.7], "guard":[FROST,1.6],
	"fusion":[STAR,1.3], "dragon":[preload("res://games/fruit/assets/audio/frenzy.wav"),1.0],
	"break":[HIT,1.6], "hurt":[THUD,1.3], "barrier":[FROST,1.1], "revive":[STAR,1.0],
	"rescue":[POP,1.1], "armor":[POP,0.7], "lose":[preload("res://games/fruit/assets/audio/gameover.wav"),1.0],
	"win":[preload("res://games/fruit/assets/audio/start.wav"),1.0]
}
var players := {}
var muted := false

func _ready() -> void:
	for cue: String in FX:
		var audio := AudioStreamPlayer.new()
		audio.stream = FX[cue][0]
		audio.pitch_scale = FX[cue][1]
		audio.max_polyphony = 4
		audio.volume_db = -15 if cue in ["cast", "hit"] else -8
		add_child(audio)
		players[cue] = audio

func play(cue: StringName) -> void:
	if not muted and players.has(cue):
		players[cue].play()

func silence() -> void:
	for audio: AudioStreamPlayer in players.values(): audio.stop()
