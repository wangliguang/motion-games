extends Node
## 瞬态音效分轨播放，落地和奖励不会截断甩绳声。
const RATE := 32000
const LENGTH := {"launch":0.19,"land":0.165,"chain":0.38,"star":0.54,"miss":0.20,"finish":0.65,"tick":0.066}
var tracks: Dictionary = {}
var muted := false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 741
	for id in LENGTH:
		var player := AudioStreamPlayer.new()
		player.stream = synth(id,LENGTH[id])
		add_child(player)
		tracks[id] = player

func synth(id: String, seconds: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	var count := int(seconds*RATE)
	data.resize(count*2)
	var smooth := 0.0
	var prev := 0.0
	for i in count:
		var t := float(i)/RATE
		var u := t/seconds
		var noise := rng.randf_range(-1,1)
		prev = smooth
		smooth = lerpf(smooth,noise,0.28)
		var v := 0.0
		match id:
			"launch":
				v = (smooth*0.62+(smooth-prev)*0.46)*pow(sin(PI*u),2)
				v += 0.18*sin(TAU*(370*t+1750*t*t))*exp(-18*t)
			"land":
				v = 0.66*sin(TAU*(76*t+2.7*(1-exp(-63*t))))*exp(-24*t)
				v += 0.47*noise*exp(-165*t) + 0.32*smooth*exp(-32*t)
			"miss":
				v = 0.32*sin(TAU*(245*t-365*t*t))*exp(-16*t)
			"tick":
				v = (0.21*sin(TAU*1350*t)+0.25*noise)*exp(-78*t)
			"chain","star","finish":
				var f := 790.0 if id=="chain" else 1060.0
				v = (0.23*sin(TAU*f*t)+0.16*sin(TAU*f*1.51*t)+0.09*sin(TAU*2.07*f*t))*exp(-5*u)
				v += (0.25*smooth+0.13*sin(TAU*(250+900*u)*t))*sin(PI*u)*exp(-2*u)
		var env := minf(1.0,t*1200)*minf(1.0,(seconds-t)*180)
		data.encode_s16(i*2,int(32767*env*clampf(v,-0.85,0.85)))
	wav.data = data
	return wav

func play(id: String, pitch := 1.0) -> void:
	if muted: return
	var player: AudioStreamPlayer = tracks[id]
	player.pitch_scale = pitch
	player.play()

func stop() -> void:
	for player: AudioStreamPlayer in tracks.values():
		player.stop()
