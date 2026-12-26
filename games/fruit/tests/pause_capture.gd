## Visual verification: capture the pause overlay with resume / main-menu buttons.
## Run: Godot --path . --script res://games/fruit/tests/pause_capture.gd
extends SceneTree

var _main: Node = null
var _hud: GameHud = null
var _slicer: FruitSlicer = null
var _frames: int = 0
var _stage: int = 0

func _process(_delta: float) -> bool:
	if _main == null:
		_main = load("res://games/fruit/scenes/Main.tscn").instantiate()
		_main.set_meta("simulation", true)
		root.add_child(_main)
		(_main.get_node("GameHud") as GameHud).save_scores = false
		_hud = _main.get_node("GameHud") as GameHud
		_slicer = _main.get_node("FruitSlicer") as FruitSlicer
		return false
	_frames += 1
	if _stage == 0 and _frames >= 15:
		_slicer.start_run()
		_stage = 1
		_frames = 0
		return false
	if _stage == 1 and _frames >= 45:
		var esc: InputEventKey = InputEventKey.new()
		esc.pressed = true
		esc.keycode = KEY_ESCAPE
		_hud._unhandled_input(esc)
		_stage = 2
		_frames = 0
		return false
	if _stage == 2 and _frames >= 12:
		var img: Image = root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://games/fruit/预览图/预览-暂停菜单.png"))
		print("PAUSE CAPTURED  paused=", _hud._paused)
		quit(0)
	return false
