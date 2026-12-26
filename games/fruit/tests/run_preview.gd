## Visual verification driver: captures mouse title, gamepad guidance, and in-game screens.
## Run: Godot --path . --script res://games/fruit/tests/run_preview.gd
extends SceneTree

var _main: Node = null
var _slicer: FruitSlicer = null
var _provider: VirtualInputProvider = null
var _hud: GameHud = null
var _stage: int = 0
var _frames: int = 0
var _elapsed: float = 0.0
var _cooldown: float = 0.0
var _shots: int = 0
var _post_frames: int = 0

func _process(delta: float) -> bool:
	if _main == null:
		_main = load("res://games/fruit/scenes/Main.tscn").instantiate()
		root.add_child(_main)
		(_main.get_node("GameHud") as GameHud).save_scores = false
		_slicer = _main.get_node("FruitSlicer") as FruitSlicer
		_provider = _main.get_node("VirtualInputProvider") as VirtualInputProvider
		_hud = _main.get_node("GameHud") as GameHud
		_frames = 0
		return false
	_frames += 1
	if _stage == 0:
		if _frames >= 20:
			_capture("预览-标题页.png")
			_hud._set_input_mode(GameHud.INPUT_GAMEPAD)
			_stage = 1
			_frames = 0
		return false
	if _stage == 1:
		if _frames >= 20:
			_capture("预览-手柄引导.png")
			_hud._set_input_mode(GameHud.INPUT_MOUSE)
			_slicer.start_run()
			_stage = 2
			_frames = 0
		return false
	if _stage == 2:
		_elapsed += delta
		# Let a couple of waves fill the screen before slicing.
		if _elapsed < 1.5:
			return false
		if _shots < 3:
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
				_cooldown = 0.45
				_shots += 1
				break
			return false
		# Hold a few frames so the fresh cut effect is visible, then capture.
		_post_frames += 1
		if _post_frames >= 6:
			_capture("实机预览-游戏中.png")
			quit(0)
	return false

func _capture(filename: String) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://games/fruit/预览图/" + filename))
	print("CAPTURED: " + filename)
