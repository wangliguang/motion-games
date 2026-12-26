extends SceneTree
const Game = preload("res://games/rope/scripts/game.gd")
func _initialize() -> void:
	run.call_deferred()

func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://games/rope/预览/"+name+".png")

func run() -> void:
	var scene := preload("res://games/rope/scenes/arcade.tscn").instantiate()
	root.add_child(scene)
	var game: Game = scene.get_node("Game")
	game.arcade = false
	game.set_physics_process(false)
	await shot("首页")
	game.begin(true)
	game.session.score = 17
	game.session.combo = 10
	game.session.best_combo = 10
	game.clock = 20
	game.cup.step(20,0)
	game.cup.progress = [9,8,0]
	game.cup.points = 2750
	game.cup.gain = 200
	game.cycle = 0.23
	game.burst = 0.42
	game.flash = 0.4
	game.feedback = "漂亮！"
	await shot("跳绳")
	game.cup.step(8.4,0)
	game.clock = 8.4
	game.landing = 0.15
	game.cycle = 0
	game.burst = 0
	game.flash = 0
	await shot("节拍")
	game.best = game.session.score
	game.best_points = game.cup.points
	game.session.apply(&"finish")
	await shot("结算")
	quit()
