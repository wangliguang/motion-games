## Automated sound and hit feedback preview. Only the preview scene drives input.
extends Node2D

@onready var game: FruitSlicer = $FruitSlicer
@onready var mouse: VirtualInputProvider = $VirtualInputProvider
@onready var hud: GameHud = $GameHud

func _ready() -> void:
	hud.save_scores = false
	hud.set_process_unhandled_input(false)
	mouse.set_process(false)
	mouse.set_process_unhandled_input(false)
	game.start_run()
	await get_tree().create_timer(1.18).timeout
	game._spawn_timer = 60.0
	mouse.simulate_swipe(Vector2.RIGHT, 0.9)
	for interval in [0.62, 0.46, 0.43]:
		await get_tree().create_timer(interval).timeout
		_cut(1)
	await get_tree().create_timer(0.4).timeout
	_cut(2)
	await get_tree().create_timer(1.4).timeout
	_cut(1, true)
	await get_tree().create_timer(1.6).timeout
	if game.is_paused():
		game.resume()
	game._end_run()
	await get_tree().create_timer(2.1).timeout
	get_tree().quit()

func _cut(count: int, bomb: bool = false) -> void:
	if game.is_paused():
		game.resume()
	var center: Vector2 = get_viewport_rect().size / 2.0
	for i in count:
		var pos: Vector2 = center + Vector2((i - (count - 1) * 0.5) * 170.0, 0)
		game._fruits.append(game._make_fruit(pos, Vector2.ZERO, i, bomb, ""))
	mouse.slash_detected.emit(center - Vector2(380, 0), center + Vector2(380, 0), 1.0)
