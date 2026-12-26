extends Node2D

const Game = preload("res://games/rope/scripts/game.gd")
@onready var game: Game = $Game
const INK := Color("102045")
const SEA := Color("008eaa")
const PAPER := Color("fffdf2")
const RED := Color("ff4d2e")
const GOLD := Color("ffe239")
const FUR := Color("ed984e")
const BROWN := Color("542d29")
var font := SystemFont.new()
var time := 0.0
var world := Transform2D.IDENTITY

func _ready() -> void:
	font.font_names = PackedStringArray(["PingFang SC","Heiti SC","Arial"])
	font.font_weight = 800

func _process(delta: float) -> void:
	if game.session.state != &"paused": time += delta
	queue_redraw()

func label(s: String, x: float, y: float, size: int, color := INK, border := 0, edge := PAPER) -> void:
	var pos := Vector2(roundf(x-font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*0.5),y)
	if border > 0:
		draw_string_outline(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,border,edge)
	draw_string(font,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func oval(x: float,y: float,rx: float,ry: float,c: Color,rot := 0.0) -> void:
	draw_set_transform_matrix(world*Transform2D(rot,Vector2(rx/ry,1),0.0,Vector2(x,y)))
	draw_circle(Vector2.ZERO,ry,c,true,-1,true)
	draw_set_transform_matrix(world)

func box(x: float,y: float,w: float,h: float,r: float,c: Color) -> void:
	draw_rect(Rect2(x+r,y,w-2*r,h),c)
	draw_rect(Rect2(x,y+r,w,h-2*r),c)
	for a in [x+r,x+w-r]:
		for b in [y+r,y+h-r]:
			draw_circle(Vector2(a,b),r,c,true,-1,true)

func stroke(a: Vector2,b: Vector2,c: Color,w: float) -> void:
	draw_line(a,b,c,w,true)
	draw_circle(a,w/2,c,true,-1,true)
	draw_circle(b,w/2,c,true,-1,true)

func poly(coords: Array, c: Color) -> void:
	var p := PackedVector2Array()
	for i in range(0,coords.size(),2): p.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(p,c)

const COURT := preload("res://games/rope/assets/court.png")

func beach() -> void:
	draw_texture_rect(COURT,Rect2(0,0,1280,720),false)
	if not game.reduced:
		for i in 18:
			var x := fmod(120*i+time*23,1280)
			var y := 592-fmod(69*i+time*(22+i%7),515)
			draw_circle(Vector2(x,y),1.8+i%3,Color(1,0.93,0.57,0.4+0.29*sin(time*2+i)),true,-1,true)

func bear(h: float,phase: float) -> void:
	var lift := 94*h
	var squash := sin(PI*game.landing/0.24)
	var y := 385-lift+sin(time*4)*3+11*squash
	var grip := 462-lift+14*sin(phase)
	for s in [-1,1]:
		var wrist: float = grip-s*game.direction*h*27
		var x: float = 640.0+s*(38+12*h)
		var foot: float = 540-lift-(10+9*s*(game.direction if game.direction!=0 else 1))*h
		stroke(Vector2(x,492-lift),Vector2(x+5*s,foot),BROWN,38)
		stroke(Vector2(x,492-lift),Vector2(x+5*s,foot),FUR,28)
		oval(x+s*5,foot+2,36,20,BROWN,s*0.12)
		oval(x+s*5,foot+2,31,16,PAPER,s*0.12)
		oval(x+s*6,foot-4,30,13,RED,s*0.12)
		stroke(Vector2(x-11,foot+4),Vector2(x+14,foot+4),GOLD,4)
		stroke(Vector2(x-6,foot-9),Vector2(x+4,foot-6),PAPER,4)
		stroke(Vector2(640+s*50,y+51),Vector2(640+s*118,wrist),BROWN,40)
		stroke(Vector2(640+s*50,y+51),Vector2(640+s*118,wrist),FUR,30)
		stroke(Vector2(640+s*105,wrist+10),Vector2(640+s*140,wrist-12),INK,20)
		stroke(Vector2(640+s*105,wrist+10),Vector2(640+s*140,wrist-12),RED if s>0 else Color("00def5"),12)
		oval(640+s*116,wrist,19,19,BROWN)
		oval(640+s*116,wrist,14.5,14.5,FUR)
	oval(640,y+78,70,53,BROWN)
	oval(640,y+78,64,48,INK)
	box(574,y+21,132,90,32,BROWN)
	box(579,y+23,122,81,29,Color("008baa"))
	box(585,y+23,110,72,26,Color("0ec8cd"))
	poly([580,y+57,601,y+75,597,y+95,582,y+87],GOLD)
	poly([700,y+57,679,y+75,683,y+95,698,y+87],GOLD)
	label("07",640,y+97,30,PAPER,4,INK)
	var flap := sin(time*8)*6-17*h
	poly([710,y-60,788,y-88+flap,779,y-64+flap,802,y-60+flap,719,y-38],RED)
	poly([720,y-42,784,y-42+flap,764,y-20+flap,722,y-36],Color("b72432"))
	for s in [-1,1]:
		oval(640+s*74,y-63,37,37,BROWN)
		oval(640+s*74,y-63,31,31,FUR)
		oval(640+s*74,y-63,18,18,Color("b95037"))
	oval(640,y-13,108,84,BROWN)
	oval(640,y-13,102,78,FUR)
	oval(640,y-21,100,69,Color("ffb456"))
	box(535,y-59,210,29,14,BROWN)
	box(539,y-55,202,21,10,PAPER)
	box(539,y-49,202,9,4,RED)
	poly([636,y-62,653,y-62,642,y-46,653,y-46,626,y-25,636,y-42,625,y-42],INK)
	oval(583,y-67,16,4,Color("ffdd91"),-0.28)
	for s in [-1,1]:
		var x: float = 640.0+s*45
		if game.landing>0.16 or fmod(time+1,4)<0.12:
			stroke(Vector2(x-9,y-3),Vector2(x+9,y-3),BROWN,6)
		else:
			oval(x,y-5,9,13,BROWN)
			oval(x-2,y-10,3,4,PAPER)
		if game.session.combo>=5 and game.session.state==&"playing":
			stroke(Vector2(x-11*s,y-19),Vector2(x+10*s,y-25),BROWN,6)
		oval(x+s*19,y+14,15,8,Color("ff7952"))
	oval(640,y+19,41,29,Color("ffe8b3"))
	oval(640,y+7,14,9,BROWN)
	draw_arc(Vector2(640,y+16),13,0.1,PI-0.1,26,BROWN,5,true)

func rope(phase: float,lift: float) -> void:
	var points := PackedVector2Array()
	for i in 81:
		var a := PI*i/80.0
		var d := sin(a)
		var z := d*sin(phase)
		var x := 640-140*cos(a)-148*sin(2*a)*(0.52+0.19*cos(phase))
		var y := 450-94*lift+14*sin(phase)+cos(a)*game.direction*lift*27+d*(14-203*cos(phase)+54*sin(phase))
		points.append(Vector2(x,y+z*14))
	if game.session.combo>=5 and game.session.state==&"playing":
		draw_polyline(points,Color("ff660040"),34,true)
		draw_polyline(points,Color("ff6500cc"),18,true)
	else:
		draw_polyline(points,INK,13,true)
	draw_polyline(points,GOLD,7,true)
	for i in range(4,80,6):
		draw_line(points[i],points[i+1],PAPER,7,true)

const SKY := Color("40f4fc")
const PANEL := Color("0b1935ed")

func plate(x: float,y: float,w: float,h: float,c: Color) -> void:
	var k := 0.17*h
	poly([x+k,y,x+w,y,x+w-k,y+h,x,y+h],c)

func star(x: float,y: float,r: float,c: Color) -> void:
	var p := PackedVector2Array()
	for i in 10:
		p.append(Vector2(x,y)+Vector2.from_angle(PI*(i*0.2-0.5))*r*(1.0 if i%2==0 else 0.48))
	draw_colored_polygon(p,c)

func hand_hint(i: int, playing: bool) -> void:
	var x := 194+i*892 if playing else 255+i*770
	var y := 514 if playing else 414
	var c := RED if i else SKY
	var key := "J" if i else "F"
	var pad := game.hands[i]
	var active := game.stamps[i]>=0 or game.cycle>0.25
	var status := key+"  键"
	if not playing or not game.keys:
		status = "未连接"
		if pad.device >= 0: status = "已就绪" if pad.calibrated else "静置 1 秒"
	if active: status = "同步" if game.cycle>0.25 else "就绪"
	plate(x-99,y-29,198,62,c)
	plate(x-95,y-32,190,59,GOLD if active else PANEL)
	label("右手" if i else "左手",x-44,y+6,22,INK if active else c)
	label(status,x+32,y+6,21,INK if active else PAPER)

func sparks() -> void:
	if game.reduced: return
	if game.landing>0:
		var t := 1-game.landing/0.24
		for i in 2:
			draw_set_transform(Vector2(640,558),0,Vector2(1,0.18))
			draw_arc(Vector2.ZERO,80+170*t+27*i,0,TAU,80,Color(GOLD if i else PAPER,1-t),14*(1-t)+1,true)
			draw_set_transform(Vector2.ZERO)
		for i in 18:
			var dx := (60+fmod(i*57.0,190)*t)*(1 if i%2 else -1)
			var dy := (28+i%5*15)*4*t*(1-t)
			stroke(Vector2(640+dx,556-dy),Vector2(640+dx*1.09,552-dy*1.15),Color(PAPER,1-t),5)
	if game.burst>0:
		var t := 1-game.burst/0.65
		for i in 42:
			var a := i*2.4
			var p := Vector2(640,405)+Vector2.from_angle(a)*(145+t*(190+i%7*25))
			p.y += t*t*155
			var c: Color = [GOLD,RED,SKY,PAPER][i%4]
			if i%3==0:
				star(p.x,p.y,(1-t)*20,c)
			else:
				stroke(p,p+Vector2.from_angle(a+8*t)*14,Color(c,1-t*t),7)
	if game.session.combo>=5 and game.cycle>0:
		for i in 26:
			var p := Vector2(640,386)
			var ray := Vector2.from_angle(i*2.4)*Vector2(1,0.69)
			var d := 380+fmod(time*640+i*31,300)
			draw_line(p+ray*d,p+ray*(d+125),Color("ffef8d83"),4,true)

func hud() -> void:
	var cup := game.cup
	var session := game.session
	var stage := cup.stage
	var left := game.clock-15*(2-stage)
	plate(28,24,298,98,PANEL)
	plate(28,119,279,6,SKY)
	label("%02d" % ceili(game.clock),104,98,66,GOLD if game.clock<=5 else PAPER)
	label("秒",170,96,22,PAPER)
	label("%d 跳" % session.score,249,87,28,SKY)
	plate(954,24,298,98,PANEL)
	plate(954,119,279,6,GOLD)
	label("积分",1026,83,23,PAPER)
	label(str(cup.points),1149,93,48,GOLD)
	plate(346,19,588,116,INK)
	plate(365,29,110,41,GOLD)
	label("第 %d 关" % (stage+1),420,58,20)
	label(cup.NAMES[stage],558,62,33,PAPER)
	for i in 3:
		star(780+44*i,48,19,GOLD if cup.progress[i]>=cup.GOALS[i] else Color("526287"))
	var task: String = ["累计跳绳","本关连续跳绳","跟拍跳绳"][stage]
	var n := cup.streak if stage==1 and cup.progress[1]<8 else cup.progress[stage]
	label("%s   %d / %d" % [task,n,cup.GOALS[stage]],557,106,25,GOLD)
	label("剩 %d 秒" % ceili(left),815,105,22,PAPER)
	plate(347,133,568,10,Color("384776"))
	plate(347,133,maxf(3,568*left/15),10,RED if left<4 else SKY)
	var boost := session.combo>=5
	var size := 62+int(game.flash*33) if not game.reduced else 62
	label("%d" % session.combo,199,346,size,GOLD if boost else PAPER,12,INK)
	plate(91,360,216,48,RED if boost else PANEL)
	label("连跳   积分 ×2" if boost else "连续跳绳",199,393,23,PAPER)
	if cup.award>0:
		label("摘星成功",1080,344,39,GOLD,10,INK)
		star(1080,275,34,GOLD)
	elif game.flash>0:
		label(game.feedback,1080,335,38,PAPER,10,INK)
		if session.combo>0: label("+%d"%cup.gain,1080,390,43,GOLD,10,INK)
	else:
		label("本局最佳",1080,336,25,PAPER,7,INK)
		label("%d 连跳"%session.best_combo,1080,386,36,GOLD,9,INK)
	if stage==2:
		var phase := fmod(cup.beat_time,cup.BEAT)/cup.BEAT
		plate(325,602,630,98,PANEL)
		stroke(Vector2(397,645),Vector2(883,645),Color("45577a"),10)
		stroke(Vector2(584,645),Vector2(696,645),SKY,13)
		for side in [-1,1]:
			draw_circle(Vector2(640+side*242*(1-phase),645),14,PAPER)
		star(640,645,24,GOLD if cup.on_beat() else INK)
		label("光点合拢时一起摇",640,686,19,PAPER)
	else:
		plate(369,623,542,60,PANEL)
		var message := "双手同时轻甩" if not game.keys else "同时按 F 和 J"
		label(message+"   ·   "+("保持双倍积分" if boost else "连跳 5 次积分翻倍"),640,663,23,PAPER)
	label("Esc  暂停",1175,665,22,PAPER,5,INK)

func menu() -> void:
	var state := game.session.state
	var title := "海风跳绳"
	var info := "闪电节拍    /    左右换手 · 双摇 · 停拍" if game.arcade else "海风杯    /    45 秒跳 30 次 · 连跳翻倍"
	var button := "开始挑战"
	if state==&"finished":
		title = "三星通关" if game.cup.stars==3 else ("挑战达标" if game.session.score>=game.GOAL else "挑战结束")
		info = "%d 次   ·   最高连跳 %d   ·   %d 分" % [game.session.score,game.session.best_combo,game.cup.points]
		button = "再来一局"
	elif state==&"paused":
		title = "暂停休息"
		info = "剩余 %d 秒   ·   %d 次   ·   %d 分" % [ceili(game.clock),game.session.score,game.cup.points]
		button = "继续挑战"
	for i in 2:
		plate(27,26+53*i,161,41,PANEL)
		plate(1070,26+53*i,185,41,PANEL)
	label("M  音效 "+("关" if game.muted else "开"),108,54,19,PAPER)
	label("V  震动 "+("开" if game.vibration else "关"),108,107,19,PAPER)
	label("S  "+("轻柔" if game.easy else "标准")+"灵敏度",1162,54,19,PAPER)
	label("H  "+("精简动效" if game.reduced else "完整动效"),1162,107,19,PAPER)
	draw_set_transform(Vector2(640,115),-0.055,Vector2.ONE)
	for i in 3:
		plate(-316+i*19,-42+i*19,620-i*27,11,GOLD if i==0 else RED)
	label(title,0,15,96,RED,23,INK)
	label(title,0,6,96,PAPER,15,INK)
	label(title.substr(2),99,6,96,GOLD)
	draw_set_transform(Vector2.ZERO)
	plate(382,161,516,53,PANEL)
	label(info,640,197,23,PAPER)
	if state!=&"paused":
		plate(920,583,288,58,PANEL)
		label("Tab    切换到"+("海风杯" if game.arcade else "闪电节拍"),1064,621,21,PAPER)
	if state==&"finished":
		var mode = game.rush if game.arcade else game.cup
		plate(125,234,268,116,PANEL)
		for i in 3:
			star(189+67*i,272,29,GOLD if game.cup.progress[i]>=mode.GOALS[i] else Color("526287"))
			label(mode.NAMES[i].left(2),189+67*i,330,20,PAPER)
		plate(901,234,248,116,PANEL)
		label("历史纪录",1025,279,25,SKY)
		label("%d 次   %d 分"%([game.rush_best,game.rush_points] if game.arcade else [game.best,game.best_points]),1025,323,22,PAPER)
	plate(446,589,385,78,INK)
	plate(449,582,385,77,RED)
	plate(452,578,385,72,GOLD)
	label(button,589,628,33)
	plate(688,593,113,44,INK)
	label("A" if game.ready_pair() else "Enter",745,624,23,PAPER)
	var hint := "左右 Joy-Con 静置后按 A    /    键盘按 Enter 开始，F + J 同跳"
	if game.arcade: hint = "Joy-Con 按 A   /   Enter 键盘    ·    左 F   右 J   双 F+J   停 不动"
	if game.ready_pair() and not game.arcade: hint = "双手同步轻甩后回正    /    R 重新校准    /    Enter 键盘模式"
	elif not game.ready_pair() and (game.hands[0].device>=0 or game.hands[1].device>=0): hint = "需要两只独立手柄，静置 1 秒    /    R 重新校准    /    Enter 键盘模式"
	plate(292,673,696,43,PANEL)
	label(hint,640,702,20,PAPER)

const PURPLE := Color("ad86ff")
const TINT := [PURPLE,SKY,Color("ff7754"),GOLD]
const ACTIONS := ["停拍","左摇","右摇","双摇"]

func lightning(a: Vector2, b: Vector2, color: Color, width: float, seed_id: int) -> void:
	var points := PackedVector2Array([a])
	var normal := (b-a).normalized().orthogonal()
	for j in range(1,12):
		var k := sin(23.79*j+seed_id+floorf(time*24))*22
		points.append(a.lerp(b,j/12.0)+normal*k)
	points.append(b)
	draw_polyline(points,Color(color,0.21),width*4,true)
	draw_polyline(points,color,width*1.9,true)
	draw_polyline(points,PAPER,width*0.63,true)

func aura() -> void:
	var r := game.rush
	var a := sqrt(game.impact/0.29)
	var action := r.note(r.index)
	var color: Color = TINT[maxi(0,action)]
	if game.reduced: return
	if a>0:
		color = TINT[r.last_action]
		draw_rect(Rect2(0,0,1280,720),Color(0.03,0.05,0.2,a*0.68))
		var origin := Vector2(640,420)
		for i in 30:
			var ray := Vector2.from_angle(i*TAU/30+0.12)
			var d := 145+(1-a)*220+i%4*27
			var l := ray.orthogonal()*(7+i%3*7)*a
			draw_colored_polygon(PackedVector2Array([origin+ray*d,origin+ray*(d+301)+l,origin+ray*(d+201)-l]),Color(color,0.54*a))
		for i in 2:
			var s := i*2-1
			if game.direction==0 or game.direction==s:
				lightning(Vector2(640+s*90,425),Vector2(640+s*620,184),color,7*a,21+i)
				lightning(Vector2(640+s*90,441),Vector2(640+s*536,558),color,4*a,35+i)
	if game.landing>0 and game.session.combo>0:
		var power := game.landing/0.24
		for i in 6:
			var off := Vector2(1 if i%2 else -1,0)
			lightning(Vector2(640,556)+off*54,Vector2(640,490+48*i%117)+off*(165+i*55),GOLD,4*power,i)
	if action>=0 and game.cycle<=0.1:
		var until := r.index*r.STEP-r.time
		if until>=0 and until<r.STEP:
			for i in 2:
				if action==1+i or action==3:
					var x := 640+(i*2-1)*123
					draw_arc(Vector2(x,452),26+until*70,0,TAU,54,color,6,true)

func rush_hud() -> void:
	var r := game.rush
	var cup := game.cup
	var stage := mini(2,r.index/20)
	plate(24,22,241,106,PANEL)
	label("%02d" % ceili(game.clock),92,98,58,PAPER)
	label("%d 跳"%game.session.score,193,88,24,SKY)
	plate(1016,22,243,106,PANEL)
	label("积分",1071,82,19,PAPER)
	label(str(cup.points),1176,93,41,GOLD)
	plate(271,18,741,121,PANEL)
	label(r.NAMES[stage],382,64,30,PAPER)
	label("命中  %d / %d" % [cup.progress[stage],r.GOALS[stage]],382,106,22,GOLD)
	for i in 3:
		star(322+i*52,163,17,INK)
		star(322+i*52,163,13,GOLD if cup.progress[i]>=r.GOALS[i] else Color("7788a7"))
	# 从右滚入，空心准星固定，图形与文字同时编码手位。
	stroke(Vector2(490,80),Vector2(959,80),Color("435378"),5)
	var center := 567.0
	var pulse := pow(1.0-fposmod(r.time,r.STEP)/r.STEP,4) if not game.reduced else 0.0
	draw_circle(Vector2(center,80),54+7*pulse,Color("ffffff35"))
	draw_arc(Vector2(center,80),49,0,TAU,64,PAPER,4,true)
	if game.flash>0.27 and r.last_action>=0:
		var echo := (game.flash-0.27)/0.21
		draw_circle(Vector2(center,80),39,Color(TINT[r.last_action],echo))
		label(r.WORD[r.last_action],center,92,33,Color(INK,echo))
	for i in range(r.index,mini(r.index+5,r.CHART.size())):
		var x := center+132*(i-r.time/r.STEP)
		if x>959: continue
		var n := r.note(i)
		draw_circle(Vector2(x,80),39,INK,true,-1,true)
		draw_circle(Vector2(x,80),35,TINT[n],true,-1,true)
		label(r.WORD[n],x,92,33)
	poly([554,141,580,141,567,127],GOLD)
	label("到圈出手",center,170,19,PAPER,6,INK)
	var n := r.note(r.index)
	var combo := game.session.combo
	label(str(combo),182,327,76 if combo<5 else 86,GOLD if combo>=5 else PAPER,13,INK)
	plate(73,345,217,46,RED if combo>=5 else PANEL)
	label("连击  ×2 积分" if combo>=5 else "连续命中",182,377,22,PAPER)
	if game.flash>0:
		var c := GOLD if cup.gain>0 else RED
		draw_set_transform(Vector2(1080,320),-0.10,Vector2.ONE)
		label(game.feedback,0,12,53,c,11,INK)
		if cup.gain>0: label("+%d"%cup.gain,0,76,49,PAPER,10,INK)
		draw_set_transform(Vector2.ZERO)
	else:
		label("完美命中",1082,310,26,PAPER,8,INK)
		label(str(r.perfects),1082,379,58,GOLD,10,INK)
	if cup.award>0: label("摘星成功！",1082,225,30,GOLD,8,INK)
	if n>=0:
		var dist := clampf((r.index*r.STEP-r.time)/r.STEP,0.0,1.0)
		for i in 2:
			var x := 640+(i*2-1)*426
			var active := n==3 or n==i+1
			plate(x-90,471,180,59,TINT[i+1] if active else PANEL)
			var msg := ["左手","右手"][i] as String
			if game.keys: msg += "  F" if i==0 else "  J"
			if r.mask & (1<<i): msg="收到"
			label(msg,x,511,26,INK if active else PAPER)
		plate(327,600,626,86,PANEL)
		for s in [-1,1]:
			var d := 103+dist*152
			var x: float = 640+s*d
			poly([x,642,x+s*24,618,x+s*46,618,x+s*22,642,x+s*46,666,x+s*24,666],TINT[n])
		label(ACTIONS[n] if r.time>0.54 else "准备",640,660,49,TINT[n])
	label("Esc  暂停",1172,664,22,PAPER,6,INK)

func _draw() -> void:
	var playing := game.session.state==&"playing"
	var show_rush := playing and game.arcade
	var phase := TAU*(1.0-game.cycle/game.CYCLE)
	var h := maxf(0,1.0-pow((phase-PI)/2.2,2))
	var scale_factor := 1.0
	if show_rush and not game.reduced:
		scale_factor += 0.095*pow(game.impact/0.29,2)+0.037*sin(PI*game.landing/0.24)
	var center := Vector2(640,394)
	world = Transform2D(0.0,Vector2.ONE*scale_factor,0.0,center*(1-scale_factor))
	draw_set_transform_matrix(world)
	beach()
	if show_rush:
		aura()
		var side := h*game.direction if not game.reduced else 0.0
		var pose := Transform2D(0.11*side,Vector2.ZERO)
		pose.origin = center-pose*center+Vector2(88*side,0)
		world = world*pose
		draw_set_transform_matrix(world)
	oval(640,558,92-h*25,14,Color("11113187"))
	if phase >= PI-0.12 or phase<1.27: rope(phase,h)
	bear(h,phase)
	if phase>=1.27 and phase < PI-0.12: rope(phase,h)
	world = Transform2D.IDENTITY
	draw_set_transform_matrix(world)
	if playing:
		sparks()
		if show_rush: rush_hud()
		else: hud()
	else:
		menu()
	if not show_rush:
		for i in 2: hand_hint(i,playing)
