extends SceneTree
const Replay = preload("res://addons/motion_game_core/runtime/replay.gd")
const Game = preload("res://games/rope/scripts/game.gd")
var game: Game
var checks := 0
var failures := 0

func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(name)

func key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func frames(n: int) -> void:
	for i in n:
		game._physics_process(1.0/60)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scene := preload("res://games/rope/scenes/arcade.tscn").instantiate()
	root.add_child(scene)
	game = scene.get_node("Game")
	game.arcade = false
	game.muted = true
	game.fx.muted = true
	game.set_physics_process(false)
	check(game.session.state == &"ready","启动")
	game.begin(false)
	check(game.session.state == &"ready","无体感不启动体感模式")
	key(KEY_ENTER)
	check(game.session.state == &"playing","回车开始")
	key(KEY_F)
	key(KEY_F)
	check(game.session.score==0,"左手不能独自跳")
	game.expire(Time.get_ticks_msec()+181)
	key(KEY_J)
	check(game.session.score==0,"超时不匹配")
	key(KEY_F)
	check(game.session.score==1,"键盘同步")
	key(KEY_F)
	key(KEY_J)
	check(game.session.score==1,"冷却")
	key(KEY_ESCAPE)
	frames(120)
	check(game.session.state==&"paused" and game.clock==45,"暂停冻结")
	key(KEY_ENTER)
	frames(60)
	for i in 29:
		key(KEY_F)
		key(KEY_J)
		frames(60)
	check(game.session.score==30 and game.session.best_combo==30,"连续跳绳")
	frames(900)
	check(game.session.state==&"finished","45 秒结算")
	key(KEY_ENTER)
	check(game.clock==45 and game.session.score==0,"重开")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.session.state==&"paused","失焦暂停")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	var rest: Array = []
	for i in 51: rest.append([i*20,0.01,0,0])
	for i in 2:
		var hand := game.hands[i]
		hand.set_physics_process(false)
		hand.device = 880+i
		check(Replay.play(rest,hand.sample) and hand.calibrated,"独立校准")
	game.hands[1].device = 880
	check(not game.ready_pair(),"同设备禁止")
	game.hands[1].device = 881
	game.begin(false)
	check(not game.keys and game.session.state==&"playing","切换体感")
	var a := game.hands[0]
	var b := game.hands[1]
	Replay.play([[1020,4,0,0],[1040,4,0,0]],a.sample)
	key(KEY_J)
	check(game.session.score==0,"不能混用输入")
	Replay.play([[1200,-4,0,0],[1220,-4,0,0]],b.sample)
	check(game.session.score==1,"双手边界 180 ms")
	Replay.play([[1240,4,0,0],[1260,4,0,0]],b.sample)
	check(game.session.score==1,"回摆")
	frames(40)
	for hand in game.hands:
		Replay.play([[1500,0,0,0],[1580,0,0,0]],hand.sample)
	Replay.play([[1600,4,0,0],[1620,4,0,0]],a.sample)
	Replay.play([[1781,4,0,0],[1801,4,0,0]],b.sample)
	check(game.session.score==1 and game.session.combo==0,"181 ms 断连")
	a._connection(880,false)
	check(game.session.state==&"paused" and game.stamps==[-1,-1],"断线清空")
	game.begin(false)
	check(game.session.state==&"paused","缺一只不可继续")
	key(KEY_ENTER)
	check(game.keys and game.session.state==&"playing","键盘接管")
	b.unbind()
	print("CHECKS ",checks," FAILED ",failures)
	quit(failures)
