extends "res://games/rope/scripts/pier_art.gd"
const Daily = preload("res://games/rope/scripts/daily.gd")
@onready var g: Daily = $Game
var backdrop := SubViewport.new()
const COLORS := [CORAL,Color("00ad95"),Color("9577d8")]
var time := 0.6

func _ready() -> void:
	# 海岸和木栈道是静态图层。仅首帧绘制为纹理，之后单独绘制动态部分。
	backdrop.size=Vector2i(1280,720)
	backdrop.disable_3d=true
	backdrop.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(backdrop)
	backdrop.add_child(preload("res://games/rope/scripts/pier_art.gd").new())

func _process(delta: float) -> void:
	if g.panel=="":
		time+=delta
		queue_redraw()

func ocean() -> void:
	draw_texture(backdrop.get_texture(),Vector2.ZERO)
	var t := time if not g.reduced else 0.0
	for i in range(0,67,7):
		sparkle(fmod(i*137.7+sin(t+i)*7,1280),448+(i*29)%114,5+2*sin(i+t*2),WHITE)
	for i in 3:
		var x := 834+i*40+sin(t*0.25)*14
		var y := 191-i*18+sin(i*1.8+t*1.1)*12
		for side in [-1,1]:
			draw_arc(Vector2(x+side*9,y),9,PI+0.12,TAU-0.12,16,Color("39829a"),3,true)
	var bx := 92+sin(t*0.23)*18
	var by := 502+sin(t*2)*3
	poly([bx-35,by,bx+42,by,bx+26,by+12,bx-23,by+12],NAVY)
	poly([bx-29,by-4,bx,by-47,bx,by-4],CORAL)
	poly([bx+4,by-4,bx+4,by-60,bx+39,by-4],WHITE)

func rope(phase: float,hand_y: float,spin: float,back: bool) -> void:
	var path := PackedVector2Array()
	var depth := cos(phase)
	for i in 97:
		var a := PI*i/96
		var s := sin(a)
		var x := 640-(154+spin)*cos(a)-sin(2*a)*(81+43*depth)
		var y := hand_y+s*(-222*depth+30*sin(phase)-49)
		path.append(Vector2(x,y))
	draw_polyline(path,Color("d6443e") if not back else Color("d5604b"),11,true)
	draw_polyline(path,Color("ff8060") if not back else Color("ff8963"),6,true)
	for j in range(7,94,12):
		draw_line(path[j],path[j+1],CREAM,7,true)

func penguin() -> void:
	var t := time if not g.reduced else 0.6
	var progress := g.rope_phase()
	var phase := TAU*progress
	var leap := maxf(0,1-pow((progress-0.5)/(Daily.LAND_PHASE-0.5),2))
	var land := sin(PI*g.landing)
	var y := 403-91*leap+sin(t*3)*3+10*land
	var spin := sin(phase)*11
	var hand := y+31+13*sin(phase)
	var color: Color=COLORS[g.outfit]
	oval(640,568,119-leap*27,15-leap*5,Color("9c593b51"))
	var back := phase>=PI or phase<1.28
	if back: rope(phase,hand,spin,true)
	# 蹬地、收脚、落地。绳子穿过脚下时切换遮挡层。
	for side in [-1,1]:
		var x: float=640+side*(48+leap*18)
		var shoe: float=548-leap*(95+side*8)
		oval(x,shoe,43,21,INK,side*0.16)
		oval(x,shoe-2,38,16,Color("ffa638"),side*0.16)
		oval(x+side*9,shoe-6,21,7,HONEY,side*0.16)
		var palm: float=640+(131+spin)*side
		line(640+side*77,y+23,palm,hand+12,52,INK)
		line(640+side*77,y+20,palm,hand+10,40,NAVY)
		line(palm-side*10,hand+20,palm+side*22,hand,23,INK)
		line(palm-side*10,hand+20,palm+side*22,hand,14,HONEY)
		oval(palm-side*3,hand+15,19,19,INK)
		oval(palm-side*3,hand+12,15,14,NAVY)
	oval(640,y+38,107+land*3,114-land*8,INK)
	oval(640,y+37,101+land*3,107-land*8,NAVY)
	oval(640,y+61,83,82-land*8,WHITE)
	oval(640,y+110,59,23,Color("ffefd2"))
	# 领巾随跳跃扬起。
	var flap := sin(t*5)*4-leap*29
	poly([708,y+18,789,y+36+flap,766,y+50+flap,778,y+66+flap,706,y+49],color.darkened(0.10))
	oval(640,y+36,99,39,color.darkened(0.12))
	oval(640,y+32,100,37,color)
	oval(713,y+42,23,22,color.lightened(0.09))
	oval(640,y-40,120,105,INK)
	oval(640,y-43,115,98,NAVY)
	oval(595,y-23,61,66,WHITE)
	oval(685,y-23,61,66,WHITE)
	oval(640,y+4,97,49,WHITE)
	for side in [-1,1]:
		var x: float=640+side*48
		if g.celebrate>0 or fmod(t+1,4.1)<0.13 or land>0.9:
			draw_arc(Vector2(x,y-16),11,PI+0.12,TAU-0.12,20,INK,7,true)
		else:
			oval(x,y-21,11,15,INK)
			oval(x-3,y-27,4,5,WHITE)
		oval(x+side*21,y+4,19,10,Color("ffa38a"))
	oval(640,y-1,25,15,Color("ce672a"))
	oval(640,y-6,25,13,HONEY)
	oval(633,y-10,9,3,Color("ffe594"))
	# 罗纹毛线帽和绒球。
	oval(638,y-127,89,39,color.darkened(0.1))
	oval(637,y-131,84,34,color)
	for i in range(-3,4):
		line(636+13*i,y-156+abs(i)*4,637+22*i,y-117,5,color.lightened(0.16))
	pill(540,y-125,200,39,color.darkened(0.16))
	pill(540,y-129,200,35,color.lightened(0.09))
	pill(662,y-125,40,27,CREAM,7)
	line(672,y-111,691,y-111,4,color)
	oval(634+spin*0.6,y-177,26,23,CREAM)
	oval(630+spin*0.6,y-184,21,18,WHITE)
	if not back: rope(phase,hand,spin,false)
	if g.landing>0 and not g.reduced:
		for side in [-1,1]:
			for j in 3:
				var x: float=640+side*(115+j*19+land*6)
				oval(x,556-land*(23-j*8),5+land*3,4+land*3,WHITE)

func _draw() -> void:
	ocean()
	penguin()
