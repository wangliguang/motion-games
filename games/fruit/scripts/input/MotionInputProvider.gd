## Unified motion input contract for JoyFruit.
## Virtual and real Joy-Con providers emit the same typed signal so gameplay
## never depends on a specific device.
class_name MotionInputProvider
extends Node

## Emitted when the blade sweeps from [param from] to [param to] in viewport
## coordinates. [param strength] is normalized intensity in [0.0, 1.0].
signal slash_detected(from: Vector2, to: Vector2, strength: float)
