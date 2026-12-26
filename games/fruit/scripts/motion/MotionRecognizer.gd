## Maps relative six-axis swipe direction/intensity into a screen-space blade
## segment. Joy-Con IMU provides relative motion, never absolute position.
class_name MotionRecognizer
extends Node

## Emitted after a relative swipe is mapped into a viewport-space slash.
signal slash_recognized(from: Vector2, to: Vector2, strength: float)

@export var blade_length: float = 460.0
@export var min_strength: float = 0.15

## Translates a relative swipe into a slash segment across the viewport.
func process_swipe(direction: Vector2, strength: float, aim: Vector2 = Vector2.INF) -> void:
	var dir: Vector2 = direction.normalized()
	var power: float = clampf(strength, 0.0, 1.0)
	if dir == Vector2.ZERO or power < min_strength:
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var size: Vector2 = viewport.get_visible_rect().size
	var half: Vector2 = dir * blade_length * power * 0.5
	var center: Vector2 = aim if aim.is_finite() else size * 0.5
	center = center.clamp(half.abs(), size - half.abs())
	slash_recognized.emit(center - half, center + half, power)
