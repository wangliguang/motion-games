extends "res://games/rope/scripts/pier_art.gd"
const Daily = preload("res://games/rope/scripts/daily.gd")
@onready var g: Daily = $"../Game"
var last_state := []
var font := SystemFont.new()
var bold := SystemFont.new()

func _ready() -> void:
	font.font_names=PackedStringArray(["PingFang SC","Heiti SC","Arial"])
	font.font_weight=650
	bold.font_names=PackedStringArray(["Avenir Next","Helvetica Neue","Arial"])
	bold.font_weight=900

func _process(_delta: float) -> void:
	var state := [g.panel,g.session.state,g.session.score,g.session.best_combo,g.today,g.goal,
		g.day,g.setting_row,g.pairing_help,g.pair_confirmed,g.connection_issue,g.hint_time>0,g.hint,g.celebrate,g.pop,g.outfit,g.reduced,g.easy,g.vibration,
		g.muted,g.music_enabled,g.save_failed]
	for h in g.hands:
		state.append(h.device)
		state.append(h.calibrated)
	if state!=last_state:
		last_state=state
		queue_redraw()

func txt(s: String,x: float,y: float,size: int,c:=NAVY,number:=false,thick:=0) -> void:
	var f := bold if number else font
	var pos := Vector2(roundf(x-f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x/2),roundf(y))
	if thick>0: draw_string_outline(f,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,thick,c)
	draw_string(f,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func button(rect: Rect2,title: String,primary:=false,size:=23) -> void:
	var p := rect.position
	var s := rect.size
	var y := p.y
	pill(p.x,p.y+5,s.x,s.y,Color("c94837") if primary else (Color("d4ded9") if g.panel!="" else Color("76b6c7") if p.y<90 else Color("c89e71")))
	pill(p.x,y,s.x,s.y,CORAL if primary else (Color("e7f4ef") if g.panel!="" else WHITE))
	txt(title,rect.get_center().x,y+s.y/2+0.35*size,size,WHITE if primary else NAVY,false,1)

func counter() -> void:
	var x := 228
	var bump := 0 if g.reduced else int(12*sin(PI*g.pop/0.23))
	var digits := len(str(g.today))
	txt("今日跳绳",x,219,29,NAVY,false,1)
	var size := mini(139,roundi(410.0/digits))+bump
	txt(str(g.today),x,345-(139-size)*0.3,size,NAVY,true,3)
	pill(93,367,270,15,WHITE)
	var q := clampf(float(g.today)/g.goal,0,1)
	if q>0: pill(93,367,maxf(15,270*q),15,CORAL if q<1 else TEAL)
	pill(88,400,280,51,Color("eefdfb"))
	pill(94,403,45,45,WHITE)
	pill(317,403,45,45,WHITE)
	txt("◀",116,433,20)
	txt("▶",339,433,20)
	txt("目标  %d"%g.goal,x,435,24,NAVY,false,1)
	if q>=1:
		pill(154,144,148,43,TEAL)
		txt("今日达标",x,174,22,WHITE)

func header() -> void:
	oval(67,58,29,29,NAVY)
	oval(67,64,23,20,WHITE)
	oval(58,60,3,4,INK)
	oval(76,60,3,4,INK)
	oval(67,68,6,4,HONEY)
	pill(39,35,56,12,CORAL)
	oval(67,34,21,11,CORAL)
	oval(67,20,8,8,WHITE)
	txt("海风跳绳",186,68,32,NAVY,false,2)
	if g.connecting(): return
	button(Rect2(956,27,180,64),"X   七天记录",false,21)
	button(Rect2(1148,27,112,64),"Y   设置",false,20)

func footer() -> void:
	var active := g.session.state==&"playing"
	if active:
		txt("本组  %d 次      最长连跳  %d 次"%[g.session.score,g.session.best_combo],640,646,31,NAVY,false,1)
		button(Rect2(1060,613,174,64),"＋ / −   暂停",false,21)
	else:
		button(Rect2(458,596,364,78),"A    开始跳绳",true,30)
	var msg := "左摇杆调整目标    ·    L 连接说明    ·    R 重校    ·    B 回大厅"
	if active: msg="双手一起转腕    ·    暂停后按 B 结束本组"
	if g.hint_time>0: msg=g.hint
	if g.save_failed: msg="进度写入失败，请检查存储空间"
	txt(msg,640,706,20)
	for i in 2:
		var x := 69+i*123
		oval(x,643,18,18,TEAL if i==0 else CORAL)
		txt("L" if i==0 else "R",x,650,18,WHITE,true)
		txt("就绪",x+48,650,18)

func confetti() -> void:
	if g.celebrate<=0 or g.panel!="": return
	if not g.reduced:
		var elapsed := 2.4-g.celebrate
		for i in 48:
			var t := clampf(elapsed-0.04*(i%8),0,2)
			var x := 640+(1 if i%2 else -1)*(70+t*(90+i*6))
			var y := 497-t*(560+float(i%7)*46)+410*t*t
			if y>590: continue
			var c: Color=[CORAL,HONEY,TEAL,WHITE][i%4]
			if i%3==0: sparkle(x,y,13,c)
			else: oval(x,y,5,11,c,i+t*6)
	pill(467,39,346,66,TEAL)
	txt("今天的目标完成啦！",640,83,29,WHITE,false,1)

func overlay() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("12345278"))
	pill(300,103,680,530,Color("133f5729"),42)
	pill(300,94,680,530,WHITE,42)
	var titles := {"settings":"跳绳设置","history":"最近七天","pause":"休息一下","summary":"本组完成"}
	txt(titles[g.panel],640,165,37,NAVY,false,1)
	if g.panel in ["history","settings"]: txt("B 返回",899,151,19,TEAL)
	if g.panel=="history":
		var peak:=g.goal
		var sum:=0
		for i in 7:
			var count: int=g.config.get_value("jumps",g.date_back(i),0)
			peak=maxi(peak,count)
			sum+=count
		txt("合计  %d 次"%sum,640,219,23,TEAL)
		for i in 7:
			var day := g.date_back(6-i)
			var n: int=g.config.get_value("jumps",day,0)
			var target: int=g.config.get_value("targets",day,g.goal)
			var x:=388+i*84
			var h:=maxf(8,194.0*n/peak)
			pill(x-22,274,44,218,Color("e1f1ee"))
			pill(x-22,492-h,44,h,TEAL if n>=target else (CORAL if n>0 else Color("c9ddda")))
			txt(str(n),x,475-h,20,NAVY,true)
			txt("今天" if i==6 else day.substr(5).replace("-","/"),x,528,19)
		txt("绿色代表达成当日目标",640,585,19,TEAL)
	elif g.panel=="settings":
		var names:=["转腕灵敏度","音效","背景音乐","双手震动","减少动效","毛线帽配色"]
		var values:=["轻柔" if g.easy else "标准","关" if g.muted else "开","开" if g.music_enabled else "关",
			"开" if g.vibration else "关","开" if g.reduced else "关",["珊瑚红","薄荷绿","葡萄紫"][g.outfit]]
		for i in names.size():
			var y:=195+i*61
			var selected:=i==g.setting_row
			pill(358,y,564,54,TEAL if selected else Color("e5f4f0"),18)
			txt(names[i],476,y+35,23,WHITE if selected else NAVY)
			txt(values[i],824,y+35,22,WHITE if selected else TEAL,false,1)
		txt("左摇杆上下选择    ·    A 切换    ·    B 返回",640,595,19,TEAL)
	else:
		txt(str(g.session.score),640,321,112,NAVY,true)
		txt("本组次数",640,363,22,TEAL)
		txt("最长连跳  %d 次      今天累计  %d 次"%[g.session.best_combo,g.today],640,418,23)
		var pause:=g.panel=="pause"
		button(Rect2(393,462,233,73),"B   结束本组" if pause else "B   回到海边")
		button(Rect2(654,462,233,73),"A   继续跳绳" if pause else "A   再跳一组",true)
		txt("X   七天记录     ·     Y   设置",640,587,19,TEAL)

func controller(i: int,x: float,y: float) -> void:
	var side:=1 if i==0 else -1
	var color:=Color("25bfc4") if i==0 else Color("ff735c")
	pill(x-45,y-88,90,176,INK,34)
	pill(x-41,y-84,82,168,color,31)
	pill(x+side*38-6,y-78,12,156,INK,4)
	for j in [-1,1]:
		pill(x+side*38-4,y+42*j-14,8,28,WHITE,3)
	oval(x+side*38,y,10,10,HONEY)
	oval(x+side*38,y,5,5,INK)
	var cx:=x-side*5
	var sy:=y-side*30
	oval(cx,sy,22,22,INK)
	oval(cx,sy-2,16,16,Color("35516a"))
	for j in 4:
		var at:=Vector2(cx,y+side*29)+Vector2.from_angle(j*PI/2)*18
		oval(at.x,at.y,8,8,INK)
		if i==1: txt(["A","B","Y","X"][j],at.x,at.y+4,10,WHITE,true)
	line(cx+side*15,y-63,cx+side*26,y-63,4,INK)
	if i==1: line(cx-20,y-69,cx-20,y-57,4,INK)

func connect_guide() -> void:
	draw_rect(Rect2(0,0,1280,720),Color("16334949"))
	pill(142,102,996,548,Color("16334935"),42)
	pill(142,92,996,548,WHITE,42)
	var ready:=g.ready_pair()
	var paused:=g.session.state==&"paused"
	var title:="连接左右 Joy-Con"
	if paused and not ready and not g.pairing_help: title="本组已暂停，请重新连接"
	elif ready and not g.pairing_help: title="两只手柄已就绪"
	txt(title,640,165,37,NAVY,false,1)
	pill(182,202,391,308,Color("e5f5f3"),30)
	for i in 2:
		var x:=271+i*213
		controller(i,x,336)
		var hand:=g.hands[i]
		var status:="待连接" if hand.device<0 else ("已就绪" if hand.calibrated else "静置校准")
		txt(("左手  " if i==0 else "右手  ")+status,x,477,20,TEAL if hand.calibrated else NAVY,false,1)
	line(320,336,435,336,2,HONEY)
	pill(337,316,80,40,CREAM)
	txt("SYNC",377,344,19,INK,true)
	for i in 3:
		var y:=235+i*105
		oval(632,y,18,18,TEAL)
		txt(str(i+1),632,y+7,19,WHITE,true)
		txt(["打开 Mac 蓝牙","让手柄进入配对模式","分别连接，再静置"][i],851,y+8,24,NAVY,false,1)
		txt(["苹果菜单 → 系统设置 → 蓝牙","长按侧轨 SYNC 键，直到指示灯滚动","连接 Joy-Con (L) 和 (R)，静置约 1 秒"][i],851,y+49,19,TEAL)
	var msg:="等待手柄连接，配对后自动识别    ·    B 回大厅"
	if g.connection_issue!="": msg=g.connection_issue
	if g.hands[0].device>=0 and g.hands[1].device>=0:
		msg="请将两只手柄平放，保持静止约 1 秒"
	if ready:
		msg="按右手柄 A 键"+("继续本组" if paused else "确认连接")
		if g.pairing_help: msg="B 返回    ·    R 重新校准"
	if g.simulation: msg="B 返回    ·    R 重置动作"
	pill(248,537,784,69,CORAL if ready else NAVY)
	txt(msg,640,581,24,WHITE,false,1)

func _draw() -> void:
	header()
	if g.connecting():
		connect_guide()
		return
	counter()
	footer()
	confetti()
	if g.panel!="": overlay()
