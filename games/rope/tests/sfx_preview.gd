extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var fx := preload("res://games/rope/scripts/impact.gd").new()
	root.add_child(fx)
	var wav := AudioStreamWAV.new()
	wav.mix_rate = fx.RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(2*fx.RATE*4)
	for event in [[0.0,"launch"],[0.39,"land"],[0.75,"launch"],[0.75,"chain"],[1.14,"land"],[1.5,"launch"],[1.5,"star"],[1.89,"land"],[2.25,"tick"],[2.55,"miss"],[3.0,"finish"]]:
		var sound: AudioStreamWAV = fx.tracks[event[1]].stream
		var pcm := sound.data
		var offset := int(event[0]*fx.RATE)*2
		for i in range(0,pcm.size(),2):
			var v := data.decode_s16(i+offset)+pcm.decode_s16(i)
			assert(absi(v)<32768)
			data.encode_s16(i+offset,v)
	wav.data = data
	if wav.save_to_wav("res://games/rope/预览/动作音效.wav")!=OK: quit(1)
	else: quit()
