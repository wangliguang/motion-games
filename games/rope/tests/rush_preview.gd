extends SceneTree
const Game = preload("res://games/rope/scripts/game.gd")

func _initialize() -> void:
	run.call_deferred()

func shot(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://games/rope/预览/"+title+".png")

func run() -> void:
	var scene := preload("res://games/rope/scenes/arcade.tscn").instantiate()
	root.add_child(scene)
	var g: Game = scene.get_node("Game")
	g.set_physics_process(false)
	g.fx.muted=true
	g.reduced=false
	await shot("节奏首页")
	g.begin(true)
	for frame in 2700:
		if frame%45==0 and frame>=90:
			var n := g.rush.note(frame/45)
			for i in 2:
				if n & (1<<i):
					g.handle({"action":&"swing","source":&"keyboard"},i)
		g._physics_process(1.0/60)
		match frame:
			182: await shot("换手")
			378: await shot("侧跳")
			462: await shot("闪电暴击")
			482: await shot("停拍")
			2679: await shot("最后一击")
	await shot("节奏结算")
	quit()
