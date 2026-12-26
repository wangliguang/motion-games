extends SceneTree
const Cup = preload("res://games/rope/scripts/cup.gd")
var count := 0
var failures := 0

func check(ok: bool, title: String) -> void:
	count += 1
	if not ok:
		push_error(title)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var cup := Cup.new()
	for i in 8: cup.hit(i+1)
	check(cup.stars==1 and cup.points==1200,"热身和双倍积分")
	check(not cup.hit(9) and cup.stars==1,"不重复发星")
	cup.step(30.0,0.001)
	check(cup.stage==1 and cup.streak==0,"第二赛段重置局部连击")
	for i in 6: cup.hit(i+10)
	cup.streak = 0
	for i in 7: cup.hit(i+1)
	check(cup.progress[1]==7 and cup.stars==1,"错拍后重新累计")
	check(cup.hit(8) and cup.stars==2,"连跳星")
	cup.step(14.60,0.4)
	cup.hit(9)
	check(cup.stage==2 and cup.progress[2]==0 and cup.gain==200,"节拍外仍计数")
	for i in range(1,11):
		check(cup.step(15-i*0.75,0.75),"每拍一次")
		cup.hit(9+i)
	check(cup.stars==3 and cup.progress[2]==10 and cup.gain==300,"三星与踩点加分")
	check(not cup.step(7.49,0.01),"拍内不重复")
	var scene := preload("res://games/rope/scenes/arcade.tscn").instantiate()
	root.add_child(scene)
	var g: Game = scene.get_node("Game")
	g.arcade = false
	g.fx.muted = true
	g.begin(true)
	for i in 5:
		g.handle({"action":&"swing","source":&"keyboard","time_ms":i*600},0)
		g.handle({"action":&"swing","source":&"keyboard","time_ms":i*600+12},1)
		for f in 24: g._physics_process(1.0/60)
	check(g.landing>0 and g.burst>0 and g.cup.points==600,"落地与连击")
	g.pause_game()
	var snapshot := g.clock
	g._physics_process(5)
	check(g.clock==snapshot and g.cup.points==600,"暂停保留赛况")
	g.fx.muted = true
	g.begin(true)
	g.clock=0.001
	g._physics_process(0.01)
	g.fx.muted = true
	g.begin(true)
	check(g.cup.stars==0 and g.cup.points==0 and g.burst==0,"重开清除")
	for track: AudioStreamPlayer in g.fx.tracks.values():
		var data: PackedByteArray = track.stream.data
		var peak := 0
		for i in range(0,data.size(),2): peak = maxi(peak,absi(data.decode_s16(i)))
		check(peak>500 and peak<30000,"检查音效峰值")
	print("CUP CHECKS ",count," FAILED ",failures)
	quit(failures)
const Game = preload("res://games/rope/scripts/game.gd")
