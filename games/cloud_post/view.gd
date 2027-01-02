extends Node2D

const Story = preload("story.gd")
const Flight = preload("flight.gd")
const COVER := preload("art/cover.png")
const YARD := preload("art/yard.png")
const SKY := preload("art/sky.png")
const PLANE := preload("art/plane.png")
const ROOM := preload("art/room.png")
const NIGHT := preload("art/night.png")
const CARD := preload("art/card.png")
const PROPS := preload("art/props.png")
const PANDA := preload("art/panda.png")
const WHALE := preload("art/whale.png")
const SCREEN := Rect2(0,0,1920,1080)
const INK := Color("114454")
const TEAL := Color("007573")
const PAPER := Color("fff8e4")
const GOLD := Color("ffce52")
const SHADOW := Color("42281458")
const WHITE := Color("fffff5")
const MAJOR := [Vector2(694,204), Vector2(947,204), Vector2(1200,204),
	Vector2(1105,363), Vector2(1010,522), Vector2(915,681), Vector2(820,840)]
const PARTS := [
	Rect2(102,11,316,366),Rect2(560,10,319,367),Rect2(990,60,372,263),
	Rect2(89,397,349,310),Rect2(548,397,347,310),Rect2(1003,379,349,338),
	Rect2(70,721,403,355),Rect2(497,764,435,290),Rect2(971,723,406,351)]
const LABELS := {"A":"→","B":"←","X":"↑","Y":"↓","±":"−"}
var font := SystemFont.new()
var english := SystemFont.new()
var styles := {}
var room_material := ShaderMaterial.new()
var room_blue := false
var t := 0.0
@onready var g: Story = get_parent()
@onready var room: Sprite2D = $"../Room"

func _ready() -> void:
	font.font_names = PackedStringArray(["PingFang SC","Noto Sans CJK SC","Heiti SC","Arial"])
	font.font_weight = 800
	english.font_names = PackedStringArray(["Arial Rounded MT Bold","DejaVu Sans","Arial"])
	english.font_weight = 800
	# 只在床上的红色绒布区域换色，保留缝线、绒毛、阴影和鲸鱼的前鳍。
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
	uniform bool blue;
	void fragment() {
		vec4 p = texture(TEXTURE,UV);
		if (blue && UV.y > 0.476 && UV.y < 0.609 && UV.x > 0.64 && UV.x < 0.78) {
			float mask = smoothstep(0.10,0.30,p.r-max(p.g,p.b));
			vec3 ocean = vec3(p.g*0.9, p.b*0.5+p.r*0.55, p.r);
			p.rgb = mix(p.rgb, ocean, mask);
		}
		COLOR = p;
	}"""
	room_material.shader = shader
	room.material = room_material
	room.scale = SCREEN.size / ROOM.get_size()

func _process(_delta: float) -> void:
	var inside := g.page in ["open","pillow","stars","night"]
	if room.visible != inside: room.visible = inside
	if not inside: return
	var target := NIGHT if g.page == "night" else ROOM
	if room.texture != target:
		room.texture = target
		room.scale = SCREEN.size / target.get_size()
	if room_blue != g.blue:
		room_blue = g.blue
		room_material.set_shader_parameter("blue",g.blue)

func box(r: Rect2, color: Color, radius: int) -> void:
	var key := Vector2i(color.to_rgba32(),radius)
	if not styles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(radius)
		styles[key] = style
	draw_style_box(styles[key],r)

func paper(r: Rect2, radius: int, color := PAPER) -> void:
	box(Rect2(r.position + Vector2(0,10),r.size),SHADOW,radius)
	box(Rect2(r.position + Vector2(0,5),r.size),color.darkened(0.18),radius)
	box(r,color,radius)

func text(s: String, pos: Vector2, size: int, color := INK, outline := 0, edge := INK, en := false) -> void:
	var face := english if en else font
	var p := pos - Vector2(face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x * 0.5,
		(face.get_descent(size) - face.get_ascent(size)) * 0.5)
	if outline: draw_string_outline(face,p.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,outline,edge)
	draw_string(face,p.round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func stamp(key: String, at: Vector2, r := 32.0, color := TEAL) -> void:
	draw_circle(at + Vector2(0,3),r,color.darkened(0.24),true,-1,true)
	draw_circle(at,r,color,true,-1,true)
	var symbol: String = LABELS.get(key,key) if g.pad.left_only else key
	text(symbol,at,r*1.14,WHITE,0,INK,true)

func hint(key: String, title: String, x: float, y: float, primary := false) -> void:
	var size := 48 if primary else 36
	var width := font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x + 126
	var height := 98 if primary else 78
	var r := Rect2(x-width/2,y-height/2,width,height)
	paper(r,height/2,GOLD if primary else PAPER)
	stamp(key,Vector2(r.position.x + 50,y-2),34 if primary else 27,INK)
	text(title,Vector2(x+35,y),size)

func prop(i: int, at: Vector2, width: float, angle := 0.0, opacity := 1.0) -> void:
	var src: Rect2 = PARTS[i]
	var size := src.size * (width/src.size.x)
	draw_set_transform(at,angle)
	draw_texture_rect_region(PROPS,Rect2(size * -0.5,size),src,Color(1,1,1,opacity))
	draw_set_transform(Vector2.ZERO)

func actor(texture: Texture2D, frame: int, at: Vector2, size: float, facing := 1.0, angle := 0.0) -> void:
	var start := Vector2(frame % 3,frame / 3) * 512
	draw_set_transform(at,angle,Vector2(facing,1))
	draw_texture_rect_region(texture,Rect2(-size/2,-size/2,size,size),Rect2(start,Vector2(512,512)))
	draw_set_transform(Vector2.ZERO)

func specks(amount: int, y: float) -> void:
	for i in amount:
		var at := Vector2(fposmod(283.0*i + 16*t,1970)-25, fposmod(137*i - 31*t,y))
		var pulse := (sin(2*t + i)+1)*0.5
		draw_circle(at,2+3*pulse,Color(1,0.97,0.72,0.65*pulse),true,-1,true)
		if i%5==0: sparkle(at,4+8*pulse)

func sparkle(at: Vector2, size: float, color := Color("fff5b2")) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(at + Vector2.from_angle(i * TAU / 8) * size * (1.0 if i%2 == 0 else 0.29))
	draw_colored_polygon(pts,color)

func burst(at: Vector2, progress: float) -> void:
	if progress < 0 or progress >= 1 or g.settings.reduced_motion: return
	for i in 14:
		var ray := Vector2.from_angle(i * 2.4)
		var dst := at + ray * (60+210*progress) * (0.85 + 0.15*sin(i*5)) + Vector2(0,60*progress*progress)
		sparkle(dst,25*(1-progress),GOLD if i%2 else WHITE)

func speech(s: String, at: Vector2, pointer := false) -> void:
	var size := 66
	var w := english.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x + 116
	var r := Rect2(at.x-w*0.5,at.y-68,w,136)
	paper(r,63)
	if pointer:
		var p := Vector2(r.position.x + 125,r.end.y-8)
		draw_colored_polygon(PackedVector2Array([p,p+Vector2(-31,47),p+Vector2(64,-3)]),PAPER)
	text(s,at,size,INK,0,INK,true)

func _draw() -> void:
	t = 0.0 if g.settings.reduced_motion else g.clock
	match g.page:
		"title": _title()
		"hello","mail","find","wind": _yard()
		"flight": _sky()
		"open","pillow","stars","night": _bedroom()
		"card": _card()
	if g.transition > 0:
		draw_rect(SCREEN,Color(1,0.98,0.87,g.transition * 2.2))
	if g.panel or g.lost or g.connecting() or not g.focused: _overlay()
	if g.journal.error or g.settings.error:
		text("存档失败，请检查磁盘空间",Vector2(960,50),33,WHITE,8,INK)

func _title() -> void:
	draw_texture_rect(COVER,SCREEN,false)
	specks(37,820)
	text("七号云朵邮局",Vector2(960,132),103,PAPER,24,INK)
	text("CLOUD POST  No. 7",Vector2(960,236),39,WHITE,11,INK,true)
	var action := "开启生日信" if g.journal.birthday else "打开第一封信"
	if g.journal.checkpoint != "hello": action = "回到小屋" if g.journal.checkpoint == "night" else "继续送信"
	hint("A",action,960,876+sin(t*2)*4,true)
	hint("B","大厅",206,973)
	hint("±","设置",1713,973)
	hint("X","家长回信",715 if g.journal.done else 960,992)
	if g.journal.done: hint("Y","重玩这封信",1205,992)

func _yard() -> void:
	draw_texture_rect(YARD,SCREEN,false)
	specks(20,760)
	var near := g.nearby()
	var finding := g.page == "find"
	var wind := g.page == "wind"
	var pet_pos := Vector2(g.pet_x,427+sin(t*2.9)*14)
	if g.page == "mail":
		pet_pos.y = lerpf(615,pet_pos.y,smoothstep(0,0.53,g.elapsed))
	var pet_frame := 1 if g.sound.voice.playing else 0
	if g.page == "mail":
		prop(2,Vector2(254,482+11*sin(t*3)),146,-0.15)
	if finding or wind:
		for i in 2:
			var red := i == g.ball_red
			var help := red and g.journal.retries >= 2
			var start := Vector2(Story.BALLOONS[i],770)
			var center := start + Vector2(12*sin(t*1.5+i),-271+sin(t*2.2+i)*10)
			var flying := wind and red
			if flying:
				var u := smoothstep(0.3,2.75,g.elapsed)
				center += Vector2((1740-center.x)*u,-720*u)
				start = center + Vector2(-52,230)
			if not red and g.sneeze > 0: center.y -= absf(sin(g.sneeze*6))*g.sneeze*27
			draw_line(start,center,Color("a56940"),7,true)
			draw_line(start+Vector2(2,0),center+Vector2(2,0),PAPER,4,true)
			if flying: prop(2,start,158,-0.17)
			else: _peg(start)
			if finding and (near == i or help):
				draw_arc(center,135 + sin(t*4)*5,0,TAU,80,WHITE,9,true)
				if help or g.journal.retries < 2:
					draw_arc(center,145 + sin(t*4)*5,0,TAU,80,GOLD,6,true)
			prop(int(red),center,216,sin(t*2+i)*0.045)
			if g.journal.patterns:
				text("★" if red else "●",center,61,WHITE)
			if help and finding:
				pet_pos.y = center.y - 111
				sparkle(center+Vector2(86,-115),32)
		if g.sneeze > 0.7: pet_frame = 4
	var panda := Vector2(g.x - 38*g.facing,647)
	var walk := absf(g.velocity)>1
	var frame := 1 + int(g.stride)%4 if walk else 0
	if walk: panda.y -= 12*absf(sin(g.stride*PI*0.5))
	else: panda.y += 2*sin(t*3.1)
	if g.hug > 0:
		frame = 5
		pet_frame = 3
		pet_pos = pet_pos.lerp(Vector2(g.x+g.facing*112,615),smoothstep(0,0.28,1.35-g.hug))
		burst(Vector2(g.x,515),(1.35-g.hug)/1.35)
	if wind: frame = 5
	for i in 4:
		draw_set_transform(Vector2(g.x,776),0,Vector2(1,0.14))
		draw_circle(Vector2.ZERO,114-i*16,Color("50321322"),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	actor(PANDA,frame,panda,357,g.facing)
	actor(WHALE,pet_frame,pet_pos,268,1.0 if pet_pos.x < g.x else -1.0,0.035*sin(t*3))
	if wind:
		speech("Red! Thank you!",Vector2(850,159))
		text("风把信吹走啦！",Vector2(960,938),55,WHITE,13,INK)
		return
	if finding:
		speech("Blue!   Red, please!" if g.sneeze > 0 else "Red, please!",Vector2(805,159),true)
		if g.journal.chinese and (g.journal.retries or g.journal.replays):
			text("请给我红色的气球",Vector2(837,282),41,PAPER,10,INK)
	else:
		speech("Hello!" if g.page=="hello" else "A letter!",Vector2(780,159),true)
	if finding: hint("X","再听",1708,107)
	if g.hug > 0:
		text("泡泡，今天一起送信吧！",Vector2(960,938),50,WHITE,12,INK)
	elif near >= 0:
		hint("A",{"hello":"抱抱泡泡","mail":"取信","find":"拿气球"}[g.page],960,941,true)
	else:
		var move := "←   去邮筒取信" if g.page == "mail" else "左右移动，走到气球旁"
		if g.page == "hello": move = "去找小云鲸泡泡"
		paper(Rect2(664,893,592,94),47)
		text(move,Vector2(960,940),48)

func _peg(at: Vector2) -> void:
	box(Rect2(at.x-22,at.y-42,44,48),Color("99531f"),9)
	box(Rect2(at.x-17,at.y-39,27,39),Color("cf803e"),7)
	for i in 3: box(Rect2(at.x-28,at.y-22+i*8,56,7),Color("ffda8e"),3)

func _sky() -> void:
	var f := g.flight
	var move := 0.0 if g.settings.reduced_motion else f.time
	var offset := fposmod(move*46,3840)
	draw_texture_rect(SKY,Rect2(-offset,0,1921,1080),false)
	draw_texture_rect(SKY,Rect2(1920-offset,0,-1921,1080),false)
	if offset > 1920: draw_texture_rect(SKY,Rect2(3840-offset,0,1921,1080),false)
	for i in 5:
		var cloud := Vector2(2450 - fposmod(i*625 + move*117,3100),933 - (i%3)*34)
		prop(7,cloud,353+110*(i%2),0,0.82)
	specks(26,1000)
	var at := Vector2(Flight.PLAYER_X,f.y)
	var reach := smoothstep(0,0.63,f.catch_time)
	var arrive := smoothstep(55.4,Flight.DURATION,f.time)
	var balloon := Vector2(1650 + sin(t*1.1)*93,336+67*sin(t*0.93)).lerp(Vector2(965,359),arrive)
	var letter := balloon + Vector2(-45+35*sin(t*2.1)*(1-reach),244-78*reach)
	at = at.lerp(Vector2(781,551),reach)
	draw_line(balloon,letter,Color("a26840"),7,true)
	draw_line(balloon,letter,PAPER,4,true)
	prop(1,balloon,211,sin(t)*0.08)
	prop(2,letter,192,0.1*sin(t*2)-0.12)
	for i in 7:
		var target := f.star(i)
		if i >= f.stars and target.x < 2120:
			for j in 5:
				var p := target + Vector2(-95-j*65,11*sin(t*4+j)+j*j*6)
				sparkle(p,20-j*2+3*sin(t*3+j))
			draw_circle(target,82+5*sin(t*4),Color("fff89c50"),true,-1,true)
			prop(5,target,121+12*sin(t*4),sin(t*2)*0.13)
		var bunny := f.bunny(i)
		if bunny.x > -205 and bunny.x < 2120 and not (f.bunnies & (1 << i)):
			prop(6,bunny,295,-0.08+0.05*sin(t*3))
	var tilt := f.velocity*0.00021 - sin(reach*PI)*0.21
	if g.settings.reduced_motion: tilt = 0
	for i in 12:
		var point := at+Vector2(-145-i*29,55+8*sin(t*6+i*0.56)-i*tilt*33)
		sparkle(point,16-i, GOLD if f.sparkle>0 else WHITE)
	draw_set_transform(at,tilt)
	draw_texture_rect(PLANE,Rect2(-247,-143,495,279),false)
	draw_set_transform(Vector2.ZERO)
	if f.ears > 0:
		prop(8,at+Vector2(27,-144),123,tilt-0.15)
	var whale := at+Vector2(-243,-105+sin(t*3)*21)
	if f.stars < 7:
		var next := f.star(f.stars)
		var assist := smoothstep(410,180,next.x)*smoothstep(100,184,absf(f.y-next.y))
		whale = whale.lerp(next,assist)
	if f.helper > 0:
		whale = whale.lerp(f.burst,smoothstep(0.0,1.1,f.helper))
		prop(5,whale+Vector2(62,36),68)
	actor(WHALE,2 if f.velocity < -80 else 1,whale,200,1,tilt)
	burst(f.burst,1-f.sparkle/0.69)
	if reach > 0.8: burst(letter,(f.catch_time-0.46)/0.55)
	paper(Rect2(79,62,448,84),42)
	for i in 7:
		var at_star := Vector2(124+i*60,104)
		if i < f.stars: prop(5,at_star,49)
		else: sparkle(at_star,22,Color("cbbda1"))
	if f.catch_time > 0: return
	hint("X","再听",1708,107)
	if f.time >= Flight.DURATION:
		hint("A","接住信",960,943,true)
	elif f.time < 10:
		var line := "Let's fly!" if f.time < 2.6 else ("Up!" if f.time < 6.2 else "Down!")
		speech(line,Vector2(959,149))
		var tip := "推摇杆上下飞" if f.time < 2.6 else ("↑  追星星" if f.time < 6.2 else "↓  钻兔子云")
		text(tip,Vector2(960,954),48,WHITE,11,INK)
	elif f.helper > 0: text("泡泡接住啦！",Vector2(960,947),42,WHITE,11,INK)
	elif f.ears > 0: text("长出兔耳朵啦！",Vector2(960,947),42,WHITE,11,INK)

func _bedroom() -> void:
	specks(24,760)
	match g.page:
		"open":
			speech("We did it!",Vector2(950,151))
			prop(2,Vector2(960,560+sin(t*2)*13),425,0.09*sin(t*1.5))
			text("这封信，原来是寄给你的！",Vector2(960,777),50,WHITE,13,INK)
			hint("A","拆开信",960,935,true)
		"pillow":
			var title := "Blue" if g.blue else "Red"
			if g.sample_delay > 0.1: title = "For you!"
			speech(title,Vector2(960,147))
			hint("X","再听",1708,107)
			for i in 2:
				var center := Vector2(837+i*246,891)
				var selected := int(g.blue) == i
				var r := Rect2(center-Vector2(100,95),Vector2(200,190))
				if selected:
					box(r.grow(14+sin(t*3)*2),GOLD,47)
					box(r.grow(6),Color("ce7924"),41)
				paper(r,38)
				prop(3+i,center,166 if selected else 142)
				if g.journal.patterns:
					text("★" if i == 0 else "●",center,53,WHITE)
			text("←   选抱枕   →",Vector2(447,892),48,WHITE,10,INK)
			hint("A","给泡泡",1459,890,true)
		"stars":
			draw_rect(SCREEN,Color("122246c9"))
			for i in g.lit:
				var pos: Vector2 = MAJOR[i]
				if i > 0: draw_line(MAJOR[i-1],pos,Color("ffde76cb"),8,true)
			for i in 7:
				var pos: Vector2 = MAJOR[i]
				if i < g.lit:
					draw_circle(pos,85+6*sin(t*3+i),Color("fff2a04a"),true,-1,true)
					prop(5,pos,115+10*sin(t*3+i),0.12*sin(t*2+i))
				else: sparkle(pos,29)
			if g.lit > 0:
				burst(MAJOR[g.lit-1],g.light_age/0.68)
			if g.lit < 7 and not g.settings.reduced_motion:
				var origin: Vector2 = MAJOR[g.lit-1] if g.lit else Vector2(403,391)
				var progress := smoothstep(0,0.59,g.light_age)
				var next: Vector2 = MAJOR[g.lit]
				var whale := origin.lerp(next,progress) + Vector2(128,12-28*sin(progress*PI))
				actor(WHALE,3,whale,236,1,0.15*sin(t*8))
			if g.lit == 7: text("七颗星，全亮啦！",Vector2(960,962),51,WHITE,12,INK)
			else: hint("A","点亮星星",960,958,true)
		"night":
			speech("Good night!",Vector2(949,146))
			text("z",Vector2(1454,379+sin(t*2)*8),42,PAPER,7,INK,true)
			text("Z",Vector2(1489,324+sin(t*2+1)*10),52,PAPER,7,INK,true)
			hint("B","回邮局",255,956)
			hint("A","换个抱枕",960,933,true)
			if g.journal.birthday: hint("Y","看贺卡",1655,956)

func _card() -> void:
	draw_texture_rect(NIGHT,SCREEN,false)
	draw_rect(SCREEN,Color("092f45bd"))
	paper(Rect2(248,28,1424,954),22)
	draw_texture_rect(CARD,Rect2(262,41,1396,928),false)
	if not g.settings.reduced_motion:
		for i in 68:
			var p := Vector2(fposmod(i*871+40*sin(t*1.3+i),1920),fposmod(i*243+(68+i%5*45)*t,1170)-45)
			if p.x > 290 and p.x < 1630 and p.y < 875: continue
			draw_set_transform(p,t*3+i)
			draw_rect(Rect2(-7,-13,14,26),[PAPER,GOLD,Color("ff8384"),Color("58dcca")][i%4])
		draw_set_transform(Vector2.ZERO)
	hint("X","再听",208,959)
	hint("A","晚安",1708,959,true)

func _overlay() -> void:
	draw_rect(SCREEN,Color("072f47aa"))
	var settings := g.panel=="settings"
	var r := Rect2(495,83,930,899) if settings else Rect2(433,235,1054,598)
	paper(r,62)
	prop(2,Vector2(960,r.position.y+16),128,-0.09)
	if g.lost or g.connecting():
		text("等一等手柄",Vector2(960,365),60)
		if g.connecting():
			text("打开系统蓝牙，按住手柄的配对键",Vector2(960,493),44)
			text("指示灯滚动后，选择手柄连接",Vector2(960,570),44)
		else: text("手柄已连接，准备好了就继续吧",Vector2(960,522),43)
		hint("A","继续",960,701,true)
		return
	match g.panel:
		"settings":
			text("邮局设置",Vector2(960,190),54)
			var values := g.option_values()
			for i in Story.OPTIONS.size():
				var y := 303+i*74
				if i == g.row: box(Rect2(555,y-34,810,68),GOLD,33)
				text(Story.OPTIONS[i],Vector2(848,y),37)
				var value := "开" if values[i] else "关"
				if i == 0: value = "灵敏" if values[i] else "标准"
				text(value,Vector2(1230,y),36,TEAL)
			hint("A","切换",781,912)
			hint("B","返回",1139,912)
		"report":
			text("给家长的回信",Vector2(960,373),56)
			var notes := {"":"下一封信里，听听泡泡想要哪种颜色。","alone":"她第一次就独立找到了红气球。","retry":"她换了一次选择，找到了红气球。","replay":"她重听了提示，找到了红气球。","example":"她跟着泡泡的示范找到了红气球。"}
			text(notes[g.journal.result],Vector2(960,489),44,TEAL)
			text("一起找两件玩具，轮流说 “Red, please!”",Vector2(960,580),38)
			hint("B","返回",960,706,true)
		_:
			text("歇一会儿",Vector2(960,393),66)
			text("泡泡会在这里等你。",Vector2(960,525),42)
			hint("A","继续",755,680,true)
			hint("B","存好回邮局",1158,680)
