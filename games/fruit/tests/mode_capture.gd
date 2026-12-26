## Visual verification driver: captures the title screen with gamepad guidance.
## Run: Godot --path . --script res://games/fruit/tests/mode_capture.gd
extends SceneTree

var _main: Node = null
var _frames: int = 0

func _process(_delta: float) -> bool:
	if _main == null:
		_main = load("res://games/fruit/scenes/Main.tscn").instantiate()
		root.add_child(_main)
		(_main.get_node("GameHud") as GameHud).save_scores = false
		var hud: GameHud = _main.get_node("GameHud") as GameHud
		hud._set_input_mode(GameHud.INPUT_GAMEPAD)
		return false
	_frames += 1
	if _frames == 20:
		var img: Image = root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://games/fruit/预览图/预览-手柄引导.png"))
		print("MODE CAPTURED")
		quit(0)
	return false
