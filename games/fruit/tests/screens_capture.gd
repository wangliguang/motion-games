## Capture the remaining Design System screens: settings, how-to-play, game over.
## Run: Godot --path . --script res://games/fruit/tests/screens_capture.gd
extends SceneTree

var _main: Node = null
var _hud: GameHud = null
var _slicer: FruitSlicer = null
var _frames: int = 0
var _stage: int = 0

func _process(_delta: float) -> bool:
	if _main == null:
		_main = load("res://games/fruit/scenes/Main.tscn").instantiate()
		root.add_child(_main)
		(_main.get_node("GameHud") as GameHud).save_scores = false
		_hud = _main.get_node("GameHud") as GameHud
		_slicer = _main.get_node("FruitSlicer") as FruitSlicer
		_hud._open_overlay(GameHud.OVERLAY_SETTINGS)
		return false
	_frames += 1
	if _stage == 0 and _frames >= 12:
		_capture("预览-游戏设置.png")
		_hud._close_overlay()
		_hud._open_overlay(GameHud.OVERLAY_GUIDE)
		_stage = 1
		_frames = 0
		return false
	if _stage == 1 and _frames >= 12:
		_capture("预览-玩法介绍.png")
		_hud._close_overlay()
		_slicer.start_run()
		_slicer._round.record(true, 128)
		_hud._score = 128
		_slicer._end_run()
		_stage = 2
		_frames = 0
		return false
	if _stage == 2 and _frames >= 12:
		_capture("预览-游戏结束.png")
		print("ALL SCREENS CAPTURED")
		quit(0)
	return false

func _capture(filename: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://games/fruit/预览图/" + filename))
	print("CAPTURED: " + filename)
