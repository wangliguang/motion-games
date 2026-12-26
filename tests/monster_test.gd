extends SceneTree
const Game = preload("res://games/monster/game.gd")
const Battle = Game.Battle
const Replay = preload("res://addons/motion_game_core/runtime/replay.gd")
var failures := 0
var checks := 0
var events := []

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func advance(b: Battle, seconds: float) -> void:
	for i in ceili(seconds*60.0): b.tick(1.0/60.0)

func rules() -> void:
	var b := Battle.new()
	b.effect.connect(func(kind, p, amount): events.append([kind,p,amount]))
	for gap in [299,300,301]:
		b.start(0)
		b.swing(0,100)
		b.swing(1,100+gap)
		check(b.links == (1 if gap<=300 else 0), "合击窗口 %d" % gap)
		b.swing(1,450)
		check(b.links < 2, "配对只消耗一次")
	b.start(0)
	b.swing(0,100)
	b.cancel()
	b.swing(1,130)
	check(b.links == 0, "暂停清空未配对的攻击")
	b.protect(0,400)
	b.protect(1,500)
	check(b.guard[0] > 3 and b.guard[1] > 3, "同时举盾延长保护")
	for stage in [1,3]:
		b.start(stage)
		advance(b,3)
		check(b.targets == (1 if stage == 1 else 3), "蛛网或触手点名")
		b.swing(1,400)
		check(b.targets == 1, "冰不能拦截火的目标")
		b.swing(0,800)
		check(b.targets == 0, "双方解除威胁")
		advance(b,2.1)
		check(b.hearts == [5,5], "击破后不扣血")
	b.start(2)
	advance(b,3.5)
	b.protect(0,3500)
	advance(b,1.6)
	check(b.hearts == [5,3], "单人举盾只保护本人")
	advance(b,10)
	check(b.hearts == [1,0], "队友倒下")
	b.swing(1,15200)
	check(b.attacks == [0,0], "倒下后不能出招")
	for i in 3: b.swing(0,15500+300*i)
	check(b.hearts == [1,3] and b.shots.is_empty(), "三挥救援不重复伤害")
	advance(b,12)
	check(b.finished and b.hp > 0 and b.hearts == [0,0], "双双倒下")
	b.start(4)
	b.hp = 2
	b.swing(1,0)
	advance(b,0.4)
	b.swing(1,400)
	advance(b,0.4)
	check(b.hp == 1 and not b.finished and events[-1][0] == &"armor", "最后一击需要合击")
	b.swing(0,900)
	b.swing(1,1000)
	advance(b,0.4)
	check(b.finished and b.hp == 0, "冰火破鳞")
	for stage in 5:
		b.start(stage)
		events.clear()
		for i in 60:
			b.swing(0,i*600)
			b.swing(1,i*600+120)
			advance(b,0.6)
			if b.finished: break
		check(b.finished and b.hp == 0 and events[-1][0] == &"win", "正常血量通关 %d" % stage)
		check(events.any(func(e): return e[0] == &"dragon"), "第三次合击召唤神龙")

func replay() -> void:
	var main := preload("res://games/monster/main.tscn").instantiate()
	root.add_child(main)
	var g: Game = main.get_node("Game")
	check(g.connecting() and not g.can_restart_for_update(), "未校准不放行")
	# 独立的合成数据，不启用任何真实设备。
	g.sounds.muted = true
	g.confirmed = true
	for p in 2:
		var pad := g.pads[p]
		var hand := pad.hands[0]
		hand.device = 700 + p
		pad.active = true
		var rest := []
		for i in 60: rest.append([i*17,0.03,0,0])
		check(Replay.play(rest,hand.sample) and hand.calibrated, "静止校准")
	check(g.ready_pair(), "两路独立")
	g._menu(JOY_BUTTON_A)
	var at := 1020
	const GAPS := [51,24,18,18,18,18,18,18,18,18,18,18,18,24,51]
	var trace := []
	for gap in GAPS:
		for i in gap:
			var rate := 0.15 if i%2 == 0 else -0.18
			if i in [0,1,2]: rate = 4.3
			if i in [4,5,6]: rate = -4.1
			trace.append([at,rate,0,0])
			at += 17
	for i in 60: trace.append([at+i*17,0,0,0])
	var dispatch := func(rate: Vector3, ms: int) -> void:
		for p in 2: g.pads[p].hands[0].sample(rate,ms)
	var expected := 0
	var offset := 0
	for gap in GAPS:
		expected += 1
		check(Replay.play(trace.slice(offset,offset+gap),dispatch), "按时间顺序回放两路样本")
		offset += gap
		check(g.battle.attacks == [expected,expected] and g.battle.links == expected, "有效挥击、回摆、合击 %d" % expected)
	check(Replay.play(trace.slice(offset),dispatch) and g.battle.links == expected, "停手一秒")
	at += 1020
	for p in 2:
		var hand := g.pads[p].hands[0]
		var count: int = g.battle.attacks[p]
		hand.sample(Vector3(5,0,0),at)
		hand.sample(Vector3(5,0,0),at)
		hand.sample(Vector3(5,0,0),at+200)
		hand.sample(Vector3.ZERO,at+217)
		check(g.battle.attacks[p] == count, "重复时间戳和断流不误判")
	g.tilt(0,Vector3.BACK,0)
	g.tilt(0,Vector3.UP,50)
	g.tilt(0,Vector3.UP,171)
	check(g.battle.guard[0]>0 and g.battle.guard[1]==0, "回平再竖起单侧盾")
	for pad in g.pads: pad._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(g.page == "pause" and g.held == [-1,-1], "失焦暂停")
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	for pad in g.pads: pad._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	g._menu(JOY_BUTTON_A)
	check(g.pads[0].active and g.pads[1].active, "失焦继续后两路均可挥击")
	g.pads[1].hands[0]._connection(701,false)
	check(g.page == "pause" and not g.confirmed and g.connecting(), "断开暂停")
	var before: int = g.battle.attacks[0]
	g._motion({"action":&"swing"},0)
	check(g.battle.attacks[0] == before, "断开时另一手不出招")
	var other := g.pads[1].hands[0]
	other.device = 812
	other.calibrated = true
	var key := InputEventJoypadButton.new()
	key.device = 812
	key.button_index = JOY_BUTTON_B
	key.pressed = true
	g._joy(key)
	check(not g.connecting() and g.page == "pause" and g.swapped, "新编号重绑确认不穿透")
	g._joy(key)
	check(g.page == "fight", "已学习按钮交换，第二次按下继续")
	main.free()

func progression() -> void:
	var main := preload("res://games/monster/main.tscn").instantiate()
	main.set_meta("simulation",true)
	root.add_child(main)
	var game: Game = main.get_node("Game")
	game.sounds.muted = true
	game._menu(JOY_BUTTON_A)
	game.held[0] = 1000
	game._attack(0,1600)
	game._attack(0,1700)
	check(game.battle.shots[0].spell == Battle.Spell.POWER and game.battle.shots[1].spell == Battle.Spell.BOLT, "蓄满一击清空")
	for level in 5:
		check(game.page == "fight" and game.battle.level == level, "本关开始 %d" % level)
		if level == 2:
			var previous := game.score
			game._attack(0,0)
			for i in 1100: game._physics_process(1.0/60)
			check(game.page=="lose" and game.score>previous, "失败进入结算")
			game._menu(JOY_BUTTON_A)
			check(game.battle.level==2 and game.score==previous, "本关重试不重复累计")
		for attack in 60:
			game._attack(0,2000+600*attack)
			game._attack(1,2100+600*attack)
			for i in 36: game._physics_process(1.0/60)
			if game.page=="win": break
		check(game.page=="win", "完成本关 %d" % level)
		for i in 60: game._physics_process(1.0/60)
		game._menu(JOY_BUTTON_A)
	check(game.page=="fight" and game.battle.level==0 and game.score==0, "通关再次开始")
	main.free()

func run() -> void:
	rules()
	replay()
	progression()
	await create_timer(0.5).timeout
	print("MONSTER CHECKS %d FAILED %d" % [checks,failures])
	quit(1 if failures else 0)
