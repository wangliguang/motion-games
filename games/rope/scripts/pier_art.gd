extends Node2D
const NAVY := Color("163954")
const INK := Color("163349")
const TEAL := Color("007f86")
const WHITE := Color("fffef6")
const CORAL := Color("fa604d")
const HONEY := Color("ffb635")
const CREAM := Color("fff4d9")

# 共享带 mipmap 的白色圆片，用缩放和着色绘制角色与控件。
static var disk: ImageTexture

func oval(x: float,y: float,w: float,h: float,c: Color,rot:=0.0) -> void:
	if disk==null:
		var raster:=Image.new()
		raster.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256"><circle cx="128" cy="128" r="127" fill="white"/></svg>')
		# 透明区也保持白色，防止小尺寸纹理插值混入黑边。
		var pixels := raster.get_data()
		for i in range(0,pixels.size(),4):
			pixels[i]=255
			pixels[i+1]=255
			pixels[i+2]=255
		raster.set_data(256,256,false,Image.FORMAT_RGBA8,pixels)
		raster.generate_mipmaps()
		disk=ImageTexture.create_from_image(raster)
	if texture_filter!=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if rot==0.0:
		draw_texture_rect(disk,Rect2(x-w,y-h,w*2,h*2),false,c)
	else:
		draw_set_transform(Vector2(x,y),rot)
		draw_texture_rect(disk,Rect2(-w,-h,w*2,h*2),false,c)
		draw_set_transform(Vector2.ZERO)

func pill(x: float,y: float,w: float,h: float,c: Color,r:=0.0) -> void:
	if r==0: r=h/2
	r=minf(r,w/2)
	draw_rect(Rect2(x+r,y,w-r*2,h),c)
	draw_rect(Rect2(x,y+r,w,h-r*2),c)
	for a in [x+r,x+w-r]:
		for b in [y+r,y+h-r]:
			oval(a,b,r,r,c)

func line(x: float,y: float,u: float,v: float,w: float,c: Color) -> void:
	draw_line(Vector2(x,y),Vector2(u,v),c,w,true)
	oval(x,y,w/2,w/2,c)
	oval(u,v,w/2,w/2,c)

func poly(a: Array,c: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0,a.size(),2): pts.append(Vector2(a[i],a[i+1]))
	draw_colored_polygon(pts,c)

func sparkle(x: float,y: float,r: float,c: Color) -> void:
	poly([x,y-r,x+r*0.23,y-r*0.23,x+r*0.77,y,x+r*0.23,y+r*0.23,x,y+r,x-r*0.23,y+r*0.23,x-r*0.77,y,x-r*0.23,y-r*0.23],c)

func cloud(x: float,y: float,k: float) -> void:
	var c := Color("fafff9")
	oval(x,y,116*k,12*k,c)
	oval(x-35*k,y-13*k,40*k,22*k,c)
	oval(x+18*k,y-23*k,42*k,32*k,c)
	oval(x+66*k,y-9*k,29*k,17*k,c)

func tower() -> void:
	oval(1125,477,182,57,Color("4ab79b"))
	oval(1040,478,106,43,Color("80d39a"))
	oval(1219,468,103,79,Color("38a685"))
	for i in 6:
		oval(1143+23*i,417+sin(i*2)*10,22,29,Color("68c880"))
	poly([1043,433,1057,309,1103,309,1119,433],WHITE)
	poly([1092,314,1103,313,1119,433,1098,433],Color("c6e1e1"))
	poly([1053,348,1108,348,1112,377,1050,377],Color("fa765a"))
	pill(1059,277,42,34,NAVY,4)
	pill(1066,283,28,23,Color("ffe69b"),3)
	line(1080,280,1080,308,4,NAVY)
	line(1080,253,1080,269,4,NAVY)
	poly([1050,280,1080,256,1110,280],CORAL)
	line(1049,313,1111,313,8,NAVY)
	for i in 2:
		pill(1073,323+70*i,14,18,NAVY,6)
	for i in 6:
		oval(1010+i*38,444+6*cos(i),35,15,Color("468a80"))

func seaside() -> void:
	var t := 0.0
	for j in 110:
		draw_rect(Rect2(0,j*4,1280,4),Color("8ad9ef").lerp(Color("e4faf2"),j/109.0))
	draw_circle(Vector2(963,184),70,Color("fff4c4"))
	draw_circle(Vector2(963,184),60,Color("ffdc78"))
	cloud(36+sin(t*0.2)*27,147,1.17)
	cloud(394+sin(t*0.12)*25,98,0.65)
	cloud(1133+cos(t*0.18)*20,220,1.22)
	cloud(841+cos(t*0.1)*12,303,0.55)
	for i in 13:
		oval(i*111,454,123,32+cos(i*1.55)*19,Color("8dd6d6"))
	tower()
	for i in 34:
		draw_rect(Rect2(0,441+4*i,1280,4),Color("26aec2").lerp(Color("7de1cf"),i/33.0))
	for i in 67:
		var x := fmod(i*137.7+sin(t+i)*7,1280)
		var y := 448+(i*29)%114
		oval(x,y,4+i%18,1.4,Color("a1f5e9"))
	for side in [-1,1]:
		var x: float = 640+side*535
		for i in 2:
			var y := 522+i*18
			draw_arc(Vector2(x,y-280),308,1.05,2.08,48,Color("b88753"),6,true)
		for i in 2:
			var px: float = 640+side*(371+234*i)
			pill(px-17,501,34,88,Color("b87a4d"),7)
			pill(px-14,502,22,84,Color("dc9e61"),6)
			oval(px,502,17,6,Color("ffe3a0"))
			for n in 3: line(px-18,518+n*6,px+18,518+n*6,5,CREAM)
	draw_rect(Rect2(0,564,1280,156),Color("f8d49d"))
	for j in 4:
		var y := 566+j*42
		draw_rect(Rect2(0,y,1280,4),Color("eeb77d"))
		draw_rect(Rect2(0,y+4,1280,3),Color("ffeabd"))
		for i in 6:
			var x := (i-1)*276+(j%2)*134
			line(x,y+2,x+0.035*(x-640),y+42,3,Color("eeb77d"))
			oval(x+65,y+18,35,2,Color("efc28d"))
			oval(x+174,y+34,19,2,Color("f3bf80"))

func _draw() -> void:
	seaside()
