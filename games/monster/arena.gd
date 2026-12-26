extends Node2D
const Game = preload("game.gd")
const Battle = preload("battle.gd")
const SKY := preload("assets/sky.png")
const HEROES := preload("assets/heroes.png")
const BEASTS := preload("assets/beasts.png")
const PADS := preload("res://games/fruit/assets/textures/joycon_pair.svg")
const BEAST := [Rect2(0,0,490,512),Rect2(512,0,512,512),Rect2(1040,0,496,512),
	Rect2(0,512,497,512),Rect2(497,512,538,512),Rect2(1035,512,501,512)]
const FRAMES := [Rect2(0,0,450,480), Rect2(520,0,438,480), Rect2(1000,0,536,480),
	Rect2(0,515,450,505), Rect2(510,515,440,505), Rect2(997,515,539,505)]
const INK := Color("192048")
const PAPER := Color("fff9dc")
const GOLD := Color("ffda45")
const MINT := Color("96fff5")
const RED := Color("f54435")
const TEAM := [Color("ed3a30"), Color("1672ed")]
const GLOW := [Color("ff9f32"), Color("52eeff")]
const NAMES := ["火焰战士", "冰雪法师"]
const FEET := [Vector2(208,540), Vector2(1072,540)]
const CENTER := Vector2(640,325)
@onready var g: Game = $"../Game"
@onready var b: Battle = g.battle
var font := SystemFont.new()
var t := 0.0
var flash := 0.0
var hurt := [0.0, 0.0]
var stamp := [-5.0, -5.0]
var duration := [0.23, 0.23]
var sparks: Array[Dictionary] = []
var banner := ""
var banner_time := 0.0
var dragon := 0.0
var pops := 0

func _ready() -> void:
	font.font_names = PackedStringArray(["PingFang SC","Heiti SC","Noto Sans CJK SC","Arial"])
	font.font_weight = 900
	g.visual.connect(_effect)

func _process(delta: float) -> void:
	if not g.guide_open and g.page != "pause" and g.focused:
		t += delta
		for p in 2: hurt[p] = maxf(0, hurt[p] - delta)
		flash = maxf(0, flash - delta)
		dragon = maxf(0, dragon - delta)
		banner_time -= delta
		while not sparks.is_empty() and t - sparks[0].time > 0.6: sparks.pop_front()
	queue_redraw()

func _effect(kind: StringName, p: int, value: int) -> void:
	var message := ""
	var point: Vector2 = FEET[p] - Vector2(0,325)
	var tint := PAPER
	match kind:
		&"clear":
			stamp = [-5.0, -5.0]
			hurt = [0.0, 0.0]
			sparks.clear()
			flash = 0
			banner_time = 0
			dragon = 0
			pops = 0
		&"cast":
			duration[p] = clampf((t - stamp[p]) * 0.9, 0.08, 0.22)
			stamp[p] = t
			if value != Battle.Spell.BOLT:
				message = Battle.SPELLS[p][value]
				tint = GLOW[p]
		&"hit", &"fusion", &"dragon":
			flash = 0.13
			pops += 1
			point = CENTER + Vector2((-1 if p == 0 else 1) * (83 + pops % 3 * 27), 25 - pops % 4 * 18)
			tint = GOLD if kind != &"hit" else GLOW[p]
			message = "−%d" % value
			if kind != &"hit":
				banner = "神龙降临！" if kind == &"dragon" else "冰火合击！"
				banner_time = 0.76
				if kind == &"dragon": dragon = 0.76
		&"barrier", &"revive", &"armor":
			banner = {&"barrier":"双人保护罩！",&"revive":"伙伴归队！",&"armor":"一起挥，击破龙鳞！"}[kind]
			banner_time = 1.0
		&"block": message = "挡住啦！"
		&"break": message = "击破！"
		&"hurt":
			hurt[p] = 0.38
			message = "下次举盾！" if value > 0 else "救救我！"
			tint = Color("ff9891")
	if message:
		sparks.append({"time":t, "v":point, "text":message, "color":tint, "index":pops})

func _text(s: String, x: float, y: float, size: int, color := PAPER, edge := 0) -> void:
	var pos := Vector2(x - font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x/2,
		y + (font.get_ascent(size) - font.get_descent(size))/2).round()
	if edge: draw_string_outline(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,edge,INK)
	draw_string(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _box(rect: Rect2, fill: Color, radius := 18, line := 0, border := INK) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_border_width_all(line)
	style.border_color = border
	draw_style_box(style, rect)

func _star(v: Vector2, r: float, color := GOLD, n := 4, turn := 0.0) -> void:
	var points := PackedVector2Array()
	for j in n * 2:
		points.append(v + Vector2.UP.rotated(turn + PI*j/n)*r*(0.42 if j%2 else 1.0))
	draw_colored_polygon(points, color)

func _ellipse(v: Vector2, w: float, h: float, color: Color) -> void:
	draw_set_transform(v, 0, Vector2(1,h/w))
	draw_circle(Vector2.ZERO,w,color)
	draw_set_transform(Vector2.ZERO)

func _sprite(texture: Texture2D, rect: Rect2, base: Vector2, height: float, left := false, color := Color.WHITE) -> void:
	var width := height * rect.size.x / rect.size.y
	draw_set_transform(base, 0, Vector2(-1 if left else 1, 1))
	draw_texture_rect_region(texture,Rect2(-width/2,-height,width,height),rect,color)
	draw_set_transform(Vector2.ZERO)

func _boss(id: int, v: Vector2, h: float, jump := 0.0) -> void:
	_ellipse(v,h*0.42-jump*0.45,h*0.067,Color("52274366"))
	_ellipse(v,h*0.31-jump*0.32,h*0.043,Color("51254355"))
	var tint := Color.WHITE
	if g.page == "fight":
		if b.frozen > 0: tint = Color("8fffff")
		if flash > 0 and not g.settings.reduced_motion: tint = Color(1.45,1.22,1.1)
	_sprite(BEASTS, BEAST[id],v - Vector2(0,jump),h,false,tint)

func _glow(v: Vector2, radius: float, tint: Color) -> void:
	for j in 5:
		draw_circle(v,radius*(1.0-j*0.15),Color(tint,0.07+j*0.025))

func _ball(p: int, v: Vector2, size: float, angle: float) -> void:
	var dir := Vector2.RIGHT.rotated(angle)
	_glow(v, size * 2.3, GLOW[p])
	for j in 3:
		var length := size * (3.6 - j*0.9)
		var width := size * (1.0 - j*0.29)
		var poly := PackedVector2Array([v-dir*length,v+dir.orthogonal()*width,
			v+dir*width,v-dir.orthogonal()*width])
		var col: Color = [TEAM[p], GLOW[p], PAPER][j]
		draw_colored_polygon(poly,col)
		if p == 0: draw_circle(v,width,col)
	_star(v+dir*size*0.38, size*0.65, Color.WHITE)

func _hero(p: int, v: Vector2, h: float) -> void:
	var sign_x := 1 if p == 0 else -1
	var active := g.page != "home"
	var down := active and b.hearts[p] == 0
	var guarding := active and b.guard[p] > 0
	var power: bool = active and g.held[p] >= 0
	var motion := not g.settings.reduced_motion
	var phase: float = (t - stamp[p]) / duration[p]
	var frame := 1 if power else 0
	if phase < 1: frame = 1 if phase < 0.2 else 2
	_ellipse(v, h*0.42, h*0.069, Color("59213477"))
	_ellipse(v, h*0.33, h*0.042, Color("4d283577"))
	if frame == 2: v.x += sign_x*h*0.14
	elif frame == 1: v.x -= sign_x*h*0.03
	if motion and phase < 1.0: v.y -= sin(phase*PI)*7
	if down:
		h *= 0.75
		frame = 0
	if active and hurt[p] > 0 and motion: v.x -= sign_x*18*sin(hurt[p]*8)
	var color := Color("998fae") if down else (Color("ff9292") if active and hurt[p] > 0 else Color.WHITE)
	if power:
		var charged: bool = Time.get_ticks_msec() - g.held[p] >= g.CHARGE_MS
		_glow(v-Vector2(0,h*0.4),h*0.64,GOLD if charged else GLOW[p])
		if charged: _text("蓄力完成",v.x,191,23,GOLD,7)
	_sprite(HEROES,FRAMES[p*3+frame],v,h,p == 1,color)
	if guarding:
		var mid := v - Vector2(0,h*0.48)
		draw_circle(mid,h*0.59, Color(GLOW[p],0.24))
		draw_arc(mid,h*0.59,0,TAU,64,GLOW[p],8,true)
		draw_arc(mid,h*0.55,PI,PI*1.58,24,PAPER,5,true)
		_star(mid+Vector2(sign_x*94,-70),18,PAPER)
	if down and not b.finished: _text("伙伴挥击救援  %d/3" % b.rescue,v.x,v.y-h-25,21,GOLD,7)

func _entry() -> void:
	_box(Rect2(469,523,342,86),INK,42)
	_box(Rect2(469,516,342,85),Color("ff9825"),42,5)
	_box(Rect2(475,522,330,63),GOLD,33,3,PAPER)
	draw_circle(Vector2(526,555),23,INK)
	_text("A",526,553,27)
	_text("开始冒险",667,553,36,INK)
	_star(Vector2(770,541),11,PAPER)

func _home() -> void:
	var wave := 0.0 if g.settings.reduced_motion else sin(t*2.6)
	_boss(4,Vector2(640,479),294,8+wave*7)
	for p in 2:
		var x := 235 + p*810
		_hero(p,Vector2(x,530),287)
		_box(Rect2(x-124,536,248,55),INK,28)
		_box(Rect2(x-119,541,70,45),TEAM[p],23)
		_text("%dP" % (p+1), x-84,562,25)
		_text(NAMES[p], x+34,562,27)
		if not g.simulation:
			_text("试挥成功" if g.tested[p] else "轻挥试试",x,214,22,MINT if g.tested[p] else PAPER,7)
	# 手绘标题轮廓，火、冰两色和金色收尾。
	var title := "双人怪兽大作战"
	for i in title.length():
		var x := 640+(i-3)*93
		var y := 86 + (i-3)*(i-3)*2
		var tone: Color = [Color("ff8355"),Color("66eeff"),PAPER,PAPER,GOLD,GOLD,GOLD][i]
		_text(title[i],x,y+7,92,INK,21)
		_text(title[i],x,y,92,tone,14)
		_text(title[i],x,y-2,92,tone)
	_star(Vector2(263,101),32,GOLD,5,-0.3)
	_star(Vector2(1017,101),32,GOLD,5,0.3)
	_star(Vector2(214,63),12,PAPER)
	_star(Vector2(1066,63),12,PAPER)
	_entry()
	_box(Rect2(131,630,1018,62),INK,31)
	_text("Y  玩法",248,659,22,MINT)
	_text("＋ / −  设置",448,659,22)
	_text("R  重校",639,659,22)
	_text("按摇杆  连接",831,659,22)
	_text("B  回大厅",1032,659,22)

func _heart(v: Vector2, full: bool) -> void:
	var col := Color("ff525c") if full else Color("50567b")
	draw_circle(v+Vector2(-6,-3),7.5,col)
	draw_circle(v+Vector2(6,-3),7.5,col)
	draw_colored_polygon(PackedVector2Array([v+Vector2(-13,0),v+Vector2(13,0),v+Vector2(0,13)]),col)
	if full: draw_circle(v+Vector2(-7,-6),2.7,PAPER)

func _hud() -> void:
	_box(Rect2(28,25,245,82),INK,24)
	_text("第 %d 关" % (b.level+1),150,50,24,GOLD)
	for i in 5: _star(Vector2(81+i*35,83),13,GOLD if i<=b.level else Color("5c5d83"),5)
	_box(Rect2(348,20,584,94),INK,27)
	_text(b.NAMES[b.level],640,49,29)
	_box(Rect2(368,74,544,22),Color("565075"),11)
	var width: float = 544.0*b.hp/b.HP[b.level]
	if width > 0:
		_box(Rect2(368,74,maxf(4,width),22),RED,11)
		if width>14: _box(Rect2(373,77,width-10,6),Color("ff9070"),3)
	_box(Rect2(1007,25,245,82),INK,24)
	_text("小队得分",1129,47,18,MINT)
	_text("%06d" % g.score,1129,80,29,GOLD)
	for p in 2:
		var x := 28 + p*906
		_box(Rect2(x,573,318,119),INK,24)
		_box(Rect2(x+12,586,68,37),TEAM[p],19)
		_text("%dP" % (p+1),x+46,603,21)
		_text(NAMES[p],x+151,603,24)
		for j in 5: _heart(Vector2(x+36+j*36,655),j<b.hearts[p])
		var shield := "L 盾" if p == 0 else "R 盾"
		if b.cooldown[p]>0: shield = "%.1f 秒" % b.cooldown[p]
		_box(Rect2(x+212,636,93,38),Color("373e6a"),16)
		_text(shield,x+258,654,19,MINT if b.cooldown[p]<=0 else PAPER)
	_box(Rect2(371,573,538,119),INK,24)
	_text("合击  × %d" % b.links,500,604,24,GOLD)
	for j in 3: _star(Vector2(611+j*48,605),20,GOLD if j < b.links%3 else Color("575a81"),5)
	_text("召唤神龙",798,604,20,MINT)
	var tip: String = b.TIPS[b.level]
	if 0 in b.hearts: tip = "伙伴倒下了！另一人挥三次救援"
	elif b.hp == 1 and b.level == 4: tip = "龙鳞护体！现在一起挥！"
	elif b.targets:
		var protected := true
		for p in 2:
			if (b.targets & (1 << p)) and b.guard[p] < b.until_strike: protected = false
		if protected: tip = "已经挡好，继续挥击！"
		elif b.level not in [1,3]: tip = "手柄竖起，或按 L / R 举盾！"
	_text(tip,640,657,21)
	_text("＋ / −  暂停",640,541,18,PAPER,6)

func _hazard(p: int, ratio: float) -> void:
	var v: Vector2 = FEET[p] - Vector2(0,272)
	var safe := b.guard[p] >= b.until_strike
	var text := "举盾！"
	if b.level == 1: text = "挥击破网！"
	if b.level == 3: text = "挥击触手！"
	if safe: text = "护盾就绪"
	_box(Rect2(v-Vector2(106,32),Vector2(212,64)),Color("10847b") if safe else RED,24,4)
	_text(text,v.x,v.y-5,24)
	_box(Rect2(v.x-78,v.y+13,156*(1-ratio)+2,7),GOLD,4)
	var pos := CENTER.lerp(FEET[p] - Vector2(0,105),ratio)
	if b.level == 1:
		for i in 8: draw_line(pos,pos+Vector2.RIGHT.rotated(i*PI/4)*48,INK,4)
		for r in [15,30,45]:
			draw_arc(pos,r,0,TAU,8,INK,7,true)
			draw_arc(pos,r,0,TAU,8,PAPER,4,true)
	elif b.level == 3:
		for i in 15:
			var a := float(i)/14
			var knot := CENTER.lerp(pos,a)+Vector2(0,80*sin(a*PI))
			draw_circle(knot,30-a*10,Color("332569"))
			draw_circle(knot,24-a*10,Color("8051cb"))
			draw_circle(knot+Vector2(0,6),8,Color("ff99c8"))
	else:
		_ball(0,pos,31,(FEET[p]-CENTER).angle())

func _fight() -> void:
	var ratio: float = clampf(1.0-b.until_strike/b.WARNING[b.level],0,1)
	var jump := 0.0
	if not g.settings.reduced_motion:
		jump = 19*pow(absf(sin(t*2.2)),3) + 40*sin(ratio*PI)
		if b.level == 1: jump += 22
		jump = minf(jump,32 if b.level == 4 else 48)
		if b.frozen > 0: jump = 0
	_boss(b.level,Vector2(640,470),305 if b.level != 4 else 322,jump)
	for p in 2:
		_hero(p, FEET[p],219)
		if b.targets & (1 << p) and not b.finished: _hazard(p,ratio)
	for shot in b.shots:
		var p: int = shot.p
		var a: float = clampf(shot.age / b.FLIGHT,0,1)
		var origin: Vector2 = FEET[p] + Vector2(112 if p==0 else -112,-99)
		var v := origin.lerp(CENTER,a)
		v.y -= 33*sin(PI*a)
		var size := 36 if shot.combo or shot.spell == Battle.Spell.POWER else 24
		var angle := (CENTER-origin).angle()-0.32*cos(PI*a)*(1 if p==0 else -1)
		if shot.spell == Battle.Spell.QUAKE:
			v.y += 120*sin(PI*a)
			var rock := Vector2(v.x,465)
			_star(rock,50,RED,7)
			_star(rock,32,GOLD,7)
		elif shot.spell == Battle.Spell.STORM:
			for k in [-1,1]:
				_ball(p,v+Vector2(12,k*55*sin(a*PI)),15,angle+k*0.24)
		elif shot.spell == Battle.Spell.SWEEP:
			draw_arc(v,46,angle-1.3,angle+1.3,25,GLOW[p],12,true)
			draw_arc(v,52,angle-1.1,angle+1.1,25,PAPER,5,true)
		_ball(p,v,size,angle)
	if dragon>0:
		var spirit := Vector2(411,345)
		_glow(spirit-Vector2(0,95),137,GOLD)
		_sprite(BEASTS,BEAST[5],spirit,190)
		if not g.settings.reduced_motion:
			for i in 12:
				var angle := TAU*i/12 + 2*dragon
				_star(CENTER+Vector2.RIGHT.rotated(angle)*(142+40*dragon),17*dragon,GOLD,5)
	_hud()
	for spark in sparks:
		var age: float = (t-spark.time)/0.6
		var v: Vector2 = spark.v
		if not g.settings.reduced_motion:
			for i in 6: _star(v+Vector2.RIGHT.rotated(i*TAU/6+spark.index)*(24+age*58),10*(1-age),spark.color)
			v.y -= age*75
		_text(spark.text,v.x,v.y,27,spark.color,7)
	if banner_time > 0: _text(banner,640,151,38,GOLD,10)
	if g.page == "win" and not g.settings.reduced_motion:
		for i in 56:
			_star(Vector2(fmod(i*137.0,1280),fmod(i*89+t*188,720)),6+i%8,[MINT,PAPER,GOLD][i%3],5,t+i)

func _panel(title: String, footer: String) -> void:
	draw_rect(Rect2(0,0,1280,720),Color("0a14469e"))
	_box(Rect2(133,53,1014,614),INK,38,5,PAPER)
	_text(title,640,116,46,GOLD)
	_star(Vector2(352,117),21,GOLD,5)
	_star(Vector2(928,117),21,GOLD,5)
	draw_line(Vector2(191,170),Vector2(1089,170),Color("47517a"),2)
	_text(footer,640,609,24,MINT)

func _connect(help: bool) -> void:
	_panel("连接双手柄", "B  返回" if help else "静置一秒，按右手柄实体 A 确认   ·   左手柄方向左返回")
	draw_texture_rect(PADS, Rect2(212,217,254,281),false)
	_text("1P  左",263,525,23,GLOW[0])
	_text("2P  右",415,525,23,GLOW[1])
	_text("打开系统蓝牙，逐只配对 Joy-Con",785,226,27)
	_text("长按侧轨 SYNC 小圆键，直到指示灯滚动",785,281,23)
	_text("选择左、右两个设备，分别平放静置",785,327,23)
	if help:
		_text("系好腕带，保持间距，轻挥手腕即可",785,407,24,GOLD)
		_text("首页按 R 重新校准，校准后可试挥",785,465,24)
	else:
		for p in 2:
			var hand := g.pads[p].hands[0]
			var info: String = "等待连接" if hand.device<0 else ("已校准" if hand.calibrated else hand.status)
			_text(("左手柄    " if not p else "右手柄    ")+info,785,395+p*49,21,GLOW[p])
		_text(g.issue if g.issue else "系好腕带，清空周围，站稳后两人伸臂不相碰",785,521,21,GOLD)

func _overlay() -> void:
	if g.panel == "help":
		_connect(true)
	elif g.panel == "guide":
		_panel("冒险手册", "系好腕带，两人保持间距     ·     A 或 B 返回")
		for i in 6:
			var y := 214+i*61
			_text(["轻挥","横扫","蓄力","举盾","合击","救援"][i],290,y,25,GOLD)
			_text(["左手柄发火球，右手柄发冰箭。手腕轻甩即可",
				"火焰横扫或冰封。左侧下挥地震，右侧连挥三次暴雪",
				"左侧按住方向右，右侧按住 A，蓄满再挥",
				"手柄从平到竖，或按 L / R。一起举盾延长保护",
				"同时挥出冰火合击，累计三次召唤神龙",
				"队友倒下后，另一人挥三次就能救起"][i],711,y,23)
	elif g.panel == "settings":
		_panel("冒险设置", "摇杆上下选择     ·     A 切换     ·     B 返回")
		for i in g.SETTINGS.size():
			var y := 234+86*i
			var current := g.row == i
			_box(Rect2(310,y-33,660,67), GOLD if current else Color("353e6b"),20)
			_text(g.SETTINGS[i],460,y,27,INK if current else PAPER)
			_text("开" if g.settings.get(g.settings.KEYS[i]) else "关",865,y,26,INK if current else MINT)
	else:
		var win := g.page == "win"
		var last := win and b.level == 4
		var paused := g.page == "pause"
		var action := ("再玩一次" if last else "下一关") if win else ("继续" if paused else "重试本关")
		_panel(("五关全胜！" if last else "闯关成功！") if win else ("休息一下" if paused else "再来一次！"),
			"A  "+action+"       ·       B  回首页")
		var id := (5 if last else b.level+1) if win else b.level
		_sprite(BEASTS, BEAST[id], Vector2(640,378),190)
		_text("小队得分  %d      本关合击  %d" % [g.score,b.links],640,426,30,GOLD)
		if last: _text("冰火双侠守住了云顶遗迹！",640,515,27)
		elif paused: _text("站稳，确认两人挥动范围不会重叠再继续",640,515,24)
		else:
			_text(("下一关    " if win else "第 %d 关    " % (id+1))+b.NAMES[id],640,490,28)
			_text(b.TIPS[id],640,544,24)

func _draw() -> void:
	draw_texture_rect(SKY,Rect2(0,0,1280,720),false)
	if not g.settings.reduced_motion:
		for i in 17:
			var v := Vector2(fmod(i*211+14*t,1280),167+fmod(i*109+530-fmod(t*22,530),530))
			_star(v,4+3*sin(t*2+i),PAPER)
	if g.page == "home": _home()
	else: _fight()
	if g.connecting(): _connect(false)
	elif not g.panel.is_empty() or g.page == "pause" or (g.page in ["win","lose"] and g.result_delay <= 0):
		_overlay()
