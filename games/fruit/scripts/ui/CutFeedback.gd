## Short-lived visual feedback in viewport coordinates, independent of HUD scaling.
class_name CutFeedback
extends Node2D

@export var slicer: FruitSlicer
@export var hud: GameHud
const LIFETIME: float = 0.62
var _hits: Array[Dictionary] = []

func _ready() -> void:
	slicer.cut_landed.connect(_on_cut)
	slicer.run_started.connect(_clear)
	slicer.run_aborted.connect(_clear)
	slicer.run_ended.connect(_end)
	slicer.run_paused.connect(queue_redraw)
	slicer.run_resumed.connect(queue_redraw)

func _end(_score: int) -> void:
	_clear()

func _clear() -> void:
	_hits.clear()
	queue_redraw()

func _on_cut(count: int, points: int, center: Vector2, streak: int) -> void:
	# Retire nearby labels before the next score pops up on the same arc.
	for i in range(_hits.size() - 1, -1, -1):
		var offset: Vector2 = center - _hits[i].center
		if absf(offset.x) < 210.0 and absf(offset.y) < 100.0:
			_hits.remove_at(i)
	if _hits.size() >= 6:
		_hits.pop_front()
	_hits.append({"center": center, "points": points, "count": count, "age": 0.0,
		"gold": count > 1 or streak >= 3})
	queue_redraw()

func _process(delta: float) -> void:
	if _hits.is_empty() or slicer.is_paused():
		return
	for hit in _hits:
		hit.age += delta
	while not _hits.is_empty() and _hits.front().age >= LIFETIME:
		_hits.pop_front()
	queue_redraw()

func _draw() -> void:
	if slicer.is_paused():
		return
	for hit in _hits:
		var age: float = hit.age
		var pos: Vector2 = hit.center
		var accent: Color = ArcadeTheme.GOLD if hit.gold else ArcadeTheme.CYAN.lightened(0.42)
		if age < 0.24 and not slicer.reduced_motion:
			if slicer._mode == FruitSlicer.Mode.SURF:
				for slot in hit.count:
					var x_offset: float = (slot - (hit.count - 1) * 0.5) * SurfWave.SPACING
					_burst(pos + Vector2.RIGHT * x_offset, age / 0.24, accent, 1)
			else:
				_burst(pos, age / 0.24, accent, hit.count)
		var multiple: bool = hit.count > 1
		var text: String = "+%d" % hit.points
		if multiple:
			text = ("%d 连斩  " if hud._zh else "%d CUT  ") % hit.count + text
		var fade: float = clampf((LIFETIME - age) / 0.22, 0.0, 1.0)
		var size: float = 62.0 if multiple else 45.0
		var lift: float = 0.0
		if not slicer.reduced_motion:
			size *= 1.0 + 0.22 * sin(PI * minf(1.0, age / 0.16))
			lift = 72.0 * sqrt(age / LIFETIME)
		var x: float = clampf(pos.x, 218.0, get_viewport_rect().size.x - 218.0)
		var y: float = maxf(192.0, pos.y - (165.0 if multiple else 135.0) - lift)
		ArcadeTheme.label_centered_x(self, hud._font, text, x, y, size,
			Color(accent, fade), Color(ArcadeTheme.OUTLINE, fade), 6.0)

func _burst(pos: Vector2, t: float, accent: Color, count: int) -> void:
	var radius: float = (100.0 + 15.0 * mini(count, 4)) * (1.0 - (1.0 - t) * (1.0 - t))
	var tint: Color = Color(accent, 1.0 - t)
	draw_arc(pos, radius, 0.0, TAU, 48, tint, 5.0 - 3.0 * t, true)
	for i in 10:
		var ray: Vector2 = Vector2.from_angle(TAU * i / 10.0 + 0.18)
		var length: float = (35.0 if i % 2 else 58.0) * (1.0 - t)
		draw_line(pos + ray * radius, pos + ray * (radius + length), tint, 5.0, true)
