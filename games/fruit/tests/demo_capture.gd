## Visual verification driver: injects real slash events at fruit positions in GUI mode.
## Run: Godot --path . --script res://games/fruit/tests/demo_capture.gd
extends SceneTree

var _main: Node = null
var _slicer: FruitSlicer = null
var _provider: VirtualInputProvider = null
var _initialized: bool = false
var _elapsed: float = 0.0
var _cooldown: float = 0.0
var _shot_taken: bool = false

func _process(delta: float) -> bool:
	if not _initialized:
		_initialized = true
		_main = load("res://games/fruit/scenes/Main.tscn").instantiate()
		root.add_child(_main)
		(_main.get_node("GameHud") as GameHud).save_scores = false
		_slicer = _main.get_node("FruitSlicer") as FruitSlicer
		_provider = _main.get_node("VirtualInputProvider") as VirtualInputProvider
		_slicer.start_run()
		return false
	if _slicer == null or _elapsed > 4.5:
		return false
	_elapsed += delta
	if not _shot_taken and _elapsed >= 2.1:
		_shot_taken = true
		var img: Image = root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://games/fruit/预览图/实机预览-游戏中.png"))
	_cooldown = maxf(0.0, _cooldown - delta)
	if _cooldown > 0.0:
		return false
	for fruit in _slicer._fruits:
		if fruit["bomb"] as bool:
			continue
		var p: Vector2 = fruit["pos"] as Vector2
		if p.y < 180.0 or p.y > 780.0:
			continue
		var ang: float = randf_range(-0.6, 0.6)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		_provider.slash_detected.emit(p - dir * 170.0, p + dir * 170.0, 1.0)
		_cooldown = 0.14
		break
	return false
