## 冒险和畅切时移动鼠标即可出刀。追浪每次按下只送出一次挥刀。
class_name VirtualInputProvider
extends MotionInputProvider

const QUICK_CUTS: Dictionary = {
	"mg_up": Vector2.UP, "mg_down": Vector2.DOWN,
	"mg_left": Vector2.LEFT, "mg_right": Vector2.RIGHT,
}

var surf := false
@export var key_swipe_strength: float = 0.9
## 由隐藏模拟面板启用。
@export var enabled: bool = false
## Freezes mouse swipes while the game is paused.
var paused: bool = false

@export var controls_path: NodePath
@onready var _controls: SwitchGamepadProvider = get_node(controls_path) as SwitchGamepadProvider
@onready var _recognizer: MotionRecognizer = $MotionRecognizer

var _last_mouse_pos: Vector2 = Vector2.ZERO
var _has_mouse_pos: bool = false

func _ready() -> void:
	_recognizer.slash_recognized.connect(_on_slash_recognized)

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or paused:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_has_mouse_pos = not surf
		_last_mouse_pos = event.position
		_controls.keyboard_aiming = false
		if surf and event.pressed:
			simulate_swipe(Vector2.RIGHT, 0.9)
		return
	if event is InputEventMouseMotion and not surf:
		_controls.keyboard_aiming = false
		if not _has_mouse_pos:
			_last_mouse_pos = event.position
			_has_mouse_pos = true
		elif event.position.distance_to(_last_mouse_pos) >= 3.0:
			slash_detected.emit(_last_mouse_pos, event.position, 0.85)
			_last_mouse_pos = event.position
		return
	if not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if Input.is_action_pressed("mg_swing"):
		return
	for action in QUICK_CUTS:
		if event.is_action_pressed(action):
			_controls.keyboard_aiming = true
			simulate_swipe(QUICK_CUTS[action], key_swipe_strength)
			return

## Forget the previous cursor sample so re-enabling never emits a stale slash.
func reset_tracking() -> void:
	_has_mouse_pos = false

## Six-axis simulator entry point: feed a relative swipe direction and strength.
func simulate_swipe(direction: Vector2, strength: float) -> void:
	_recognizer.process_swipe(direction, strength, _controls.get_cursor_position())

func _on_slash_recognized(from: Vector2, to: Vector2, strength: float) -> void:
	slash_detected.emit(from, to, strength)
