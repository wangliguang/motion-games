## High-fidelity rendering helpers for textured fruit, blade trail and juice effects.
class_name FruitVisuals
extends RefCounted

## Draw a centered, rotated, optionally mirrored texture scaled so its diameter is 2*radius.
static func draw_sprite(
	canvas: CanvasItem,
	texture: Texture2D,
	pos: Vector2,
	radius: float,
	angle: float = 0.0,
	flip_x: bool = false,
	modulate: Color = Color.WHITE
) -> void:
	if texture == null:
		return
	var size: Vector2 = texture.get_size()
	var scale: float = (radius * 2.0) / maxf(size.x, size.y)
	var dir: float = -1.0 if flip_x else 1.0
	canvas.draw_set_transform(pos, angle, Vector2(scale * dir, scale))
	canvas.draw_texture_rect(texture, Rect2(-size.x * 0.5, -size.y * 0.5, size.x, size.y), false, modulate)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Continuous tapered blade: soft cyan outer glow, white hot core, bright tip.
static func draw_blade(canvas: CanvasItem, points: Array[Dictionary], gold: bool) -> void:
	if points.is_empty():
		return
	var tint: Color = ArcadeTheme.GOLD if gold else ArcadeTheme.CYAN
	var count: int = points.size()
	for i in count:
		var b: Dictionary = points[i]
		var pa: Vector2 = b["from"] as Vector2
		var pb: Vector2 = b["pos"] as Vector2
		var t: float = float(i + 1) / float(count)
		var life: float = clampf(b["life"] as float / (b["max_life"] as float), 0.0, 1.0)
		var fade: float = life * (0.25 + 0.75 * t)
		var w: float = 4.0 + 30.0 * t * fade
		var d := pb - pa
		if d.length() > 165.0:
			var normal := d.normalized().orthogonal()
			var mid := pa + d * 0.52
			var h := w * 0.8
			var blade := PackedVector2Array([pa, mid + normal * h, pb, mid - normal * h])
			canvas.draw_colored_polygon(blade, Color(tint, fade))
			for side in [-1.0, 1.0]:
				var start: Vector2 = pa + d * (0.08 if side < 0.0 else 0.42) + normal * side * (h + 12)
				canvas.draw_line(start, start + d * 0.45, Color(1, 1, 1, fade), 4.5, true)
		else:
			canvas.draw_line(pa, pb, Color(tint, 0.4 * fade), w + 20.0, true)
		canvas.draw_line(pa, pb, Color(1.0, 1.0, 1.0, fade), maxf(1.5, w * 0.43), true)
	var tip: Dictionary = points[count - 1]
	var tip_pos: Vector2 = tip["pos"] as Vector2
	var intensity: float = tip.life / tip.max_life
	canvas.draw_circle(tip_pos, 9.0 * intensity, Color(ArcadeTheme.TEXT, intensity))

## Juice droplet with a small glossy highlight.
static func draw_droplet(canvas: CanvasItem, particle: Dictionary) -> void:
	var life: float = clampf(particle["life"] as float / (particle["max_life"] as float), 0.0, 1.0)
	var color: Color = particle["color"] as Color
	var size: float = particle["size"] as float * (0.35 + 0.65 * life)
	var pos: Vector2 = particle["pos"] as Vector2
	canvas.draw_circle(pos, size, Color(color.r, color.g, color.b, 0.92 * life))
	canvas.draw_circle(pos - Vector2(size * 0.3, size * 0.3), size * 0.32, Color(1.0, 1.0, 1.0, 0.45 * life))

## Radial fracture lines drawn over the screen when a bomb explodes.
static func draw_cracks(canvas: CanvasItem, center: Vector2, viewport: Vector2, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7712
	for i in 16:
		var ang: float = float(i) / 16.0 * TAU + rng.randf_range(-0.14, 0.14)
		var length: float = maxf(viewport.x, viewport.y) * rng.randf_range(0.45, 0.95)
		var p: Vector2 = center
		var steps: int = 5
		for s in steps:
			var seg: float = length / float(steps)
			var bend: float = rng.randf_range(-0.22, 0.22)
			var next: Vector2 = p + Vector2(cos(ang + bend), sin(ang + bend)) * seg
			canvas.draw_line(p, next, Color(0.02, 0.02, 0.03, 0.7 * alpha), 4.0, true)
			canvas.draw_line(p, next, Color(1.0, 0.96, 0.86, 0.55 * alpha), 1.4, true)
			p = next
	canvas.draw_circle(center, 70.0, Color(1.0, 0.72, 0.25, 0.28 * alpha))
