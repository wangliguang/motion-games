extends SceneTree
const Daily = preload("res://games/rope/scripts/daily.gd")
func _initialize() -> void:
	run.call_deferred()

func shot(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://games/rope/预览/"+title+".png")

func run() -> void:
	var scene := preload("res://games/rope/scenes/main.tscn").instantiate()
	root.add_child(scene)
	var g: Daily=scene.get_node("Game")
	g.set_physics_process(false)
	g.fx.muted=true
	for h in g.hands:
		h.set_physics_process(false)
		h.unbind()
	await shot("手柄连接")
	for i in 2:
		g.hands[i].device=820+i
		g.hands[i].calibrated=true
		if i==0: await shot("等待右手柄")
	await shot("手柄确认")
	g.pair_confirmed=true
	await shot("每日首页")
	g.begin()
	for i in 7:
		g.config.set_value("jumps",g.date_back(i),[0,50,120,82,104,25,66][i])
	for i in 64:
		g.jump(500*i)
		g._physics_process(0.25 if i==63 else 0.5)
	await shot("每日跳绳")
	g._physics_process(0.25)
	for i in range(64,100):
		g.jump(500*i)
		g._physics_process(0.5)
	await shot("达成目标")
	g.open_page("history")
	await shot("七天记录")
	g.close_page()
	await shot("每日暂停")
	g.finish()
	await shot("本组完成")
	g.close_page()
	g.open_page("settings")
	await shot("跳绳设置")
	quit()
