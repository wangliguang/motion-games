extends SceneTree
const Rush = preload("res://games/rope/scripts/rush.gd")
const Game = preload("res://games/rope/scripts/game.gd")
var checks := 0
var errors := 0

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		push_error(title)
		errors += 1

func judge(index: int, mask: int, offset := 0.0, gap := 0.0) -> String:
	var r := Rush.new()
	r.index = index
	r.advance(index*r.STEP+offset)
	if mask&1: r.input(0)
	if mask&2:
		r.time += gap
		r.input(1)
	var result := r.advance(index*r.STEP+0.22)
	check(r.advance(index*r.STEP+0.23)=="","仅结算一次")
	return result

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	check(judge(2,3)=="完美","双手齐摇")
	check(judge(2,3,-0.15,0.17)=="命中","双手允许轻微误差")
	check(judge(2,3,-0.12,0.20)=="不同步","双手间隔过长")
	check(judge(2,1)=="要双手","单侧不能跳双手")
	check(judge(4,3)=="换手","双按不能蒙单手")
	check(judge(4,1)=="完美" and judge(5,2)=="完美","换手")
	check(judge(4,2)=="换手","反向")
	check(judge(11,0)=="停稳" and judge(11,2)=="该停拍","停拍")
	check(judge(4,1,-0.25)=="漏拍","太早")
	var scene := preload("res://games/rope/scenes/arcade.tscn").instantiate()
	root.add_child(scene)
	var g: Game = scene.get_node("Game")
	g.set_physics_process(false)
	g.fx.muted = true
	g.begin(true)
	g.toggle_mode()
	check(g.arcade,"局内锁模式")
	g.pause_game()
	g._physics_process(1)
	check(g.rush.time==0,"暂停冻结")
	g.begin(true)
	var jumps := 0
	for frame in 2700:
		if frame%45==0 and frame>=90:
			var note := g.rush.note(frame/45)
			if note>0: jumps += 1
			for side in 2:
				if note & (1<<side):
					g.handle({"action":&"swing","source":&"keyboard"},side)
		g._physics_process(1.0/60)
	check(g.session.state==&"finished","结算")
	check(g.session.score==jumps and g.rush.perfects==jumps and g.rush.misses==0,"全程完美")
	check(g.cup.stars==3,"三星")
	g.toggle_mode()
	check(not g.arcade and g.session.state==&"ready","切回海风杯")
	g.toggle_mode()
	g.begin(true)
	check(g.cup.points==0 and g.rush.index==2,"重开复位")
	print("RUSH CHECKS ",checks," FAILED ",errors)
	quit(errors)
