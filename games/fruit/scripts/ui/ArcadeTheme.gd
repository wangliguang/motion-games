## Shared drawing primitives for JoyFruit's unified Design System
## (3D Cartoon Casual Game UI + light Arcade UI). See DESIGN_SYSTEM.md.
## Every screen draws through this module: palette, rounded gradient cards,
## glossy gold buttons, number badges, chevrons and bold outlined typography.
class_name ArcadeTheme
extends RefCounted

const BG_DEEP: Color = Color(0.063, 0.078, 0.231)
const BG_TOP: Color = Color(0.106, 0.118, 0.322)
const BG_BOTTOM: Color = Color(0.165, 0.114, 0.361)
const CARD: Color = Color("082855")
const CARD_LIGHT: Color = Color("104677")
const CARD_BORDER: Color = Color(0.290, 0.310, 0.560)
const GOLD: Color = Color(1.000, 0.827, 0.302)
const GOLD_DEEP: Color = Color(1.000, 0.604, 0.071)
const ORANGE: Color = Color(1.000, 0.478, 0.094)
const CYAN: Color = Color(0.098, 0.784, 0.910)
const JC_RED: Color = Color("ff5043")
const TEXT: Color = Color(1.0, 1.0, 1.0)
const TEXT_SUB: Color = Color(0.780, 0.804, 0.961)
const MUTED: Color = Color(0.541, 0.565, 0.753)
const GREEN: Color = Color(0.235, 0.937, 0.573)
const RED: Color = Color(1.000, 0.420, 0.420)
const OUTLINE: Color = Color(0.055, 0.063, 0.200)
const SHADOW: Color = Color(0.020, 0.020, 0.090, 0.55)

const RADIUS_CARD: float = 22.0
const RADIUS_BUTTON: float = 34.0
## Uniform internal padding for every button / pill / chip (see DESIGN_SYSTEM.md).
const BUTTON_PAD_X: float = 24.0
const BUTTON_PAD_Y: float = 16.0

## Cached StyleBoxFlat / gradient textures shared by all CanvasItems.
static var _style_cache: Dictionary = {}
static var _gradient_cache: Dictionary = {}

## Polygon of a rounded rectangle, clockwise. High corner density keeps the
## fill silhouette smooth; borders are drawn with antialiased StyleBoxFlat.
static func round_points(rect: Rect2, radius: float, steps: int = 20) -> PackedVector2Array:
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var pts: PackedVector2Array = PackedVector2Array()
	var corners: Array[Vector2] = [
		Vector2(rect.end.x - r, rect.position.y + r),
		Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.position.y + r),
	]
	for c in range(4):
		var center: Vector2 = corners[c]
		var start: float = -PI * 0.5 + float(c) * PI * 0.5
		for i in range(steps + 1):
			var a: float = start + float(i) / float(steps) * PI * 0.5
			pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts

## Antialiased rounded outline via StyleBoxFlat: unlike segmented draw_line,
## corner arcs are hardware-antialiased with no visible facets on large radii.
static func stroke_round(ci: CanvasItem, rect: Rect2, radius: float, color: Color, width: float) -> void:
	if width <= 0.0 or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var key: String = "s|%d|%d|%s" % [roundi(radius * 2.0), roundi(width * 2.0), color.to_html(true)]
	var sb: StyleBoxFlat = _style_cache.get(key) as StyleBoxFlat
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_border_width_all(maxi(1, roundi(width * 2.0)))
		sb.border_color = color
		sb.anti_aliasing = true
		sb.anti_aliasing_size = 0.9
		sb.corner_detail = 16
		_style_cache[key] = sb
	var rr: int = roundi(clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5))
	sb.set_corner_radius_all(rr)
	ci.draw_style_box(sb, rect)

## Horizontal inset imposed by the rounded corners at a given y.
static func corner_inset(rect: Rect2, radius: float, y: float) -> float:
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var d: float = minf(y - rect.position.y, rect.end.y - y)
	if d >= r:
		return 0.0
	var dy: float = r - d
	return r - sqrt(maxf(0.0, r * r - dy * dy))

## 1 x N vertical gradient texture, generated once per colour pair.
static func _gradient_texture(top: Color, bottom: Color) -> ImageTexture:
	var key: String = "g|%s|%s" % [top.to_html(true), bottom.to_html(true)]
	var tex: ImageTexture = _gradient_cache.get(key) as ImageTexture
	if tex != null:
		return tex
	var h: int = 128
	var img: Image = Image.create(1, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		img.set_pixel(0, y, top.lerp(bottom, float(y) / float(h - 1)))
	tex = ImageTexture.create_from_image(img)
	_gradient_cache[key] = tex
	return tex

## Vertical two-stop gradient clipped to a rounded rect, plus an optional border.
## A textured rounded polygon replaces the old stepped horizontal strips that
## produced visible staircases on corners.
static func gradient_round(ci: CanvasItem, rect: Rect2, radius: float, top: Color, bottom: Color, border: Color = Color(0, 0, 0, 0), border_w: float = 0.0) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	if top.is_equal_approx(bottom):
		var solid: String = "b|%s|%s|%d" % [top.to_html(true), border.to_html(true), roundi(border_w * 2.0)]
		var sb: StyleBoxFlat = _style_cache.get(solid) as StyleBoxFlat
		if sb == null:
			sb = StyleBoxFlat.new()
			sb.anti_aliasing = true
			sb.anti_aliasing_size = 0.9
			sb.corner_detail = 16
			sb.bg_color = top
			sb.border_color = border
			sb.set_border_width_all(maxi(0, roundi(border_w * 2.0)))
			_style_cache[solid] = sb
		sb.set_corner_radius_all(roundi(r))
		ci.draw_style_box(sb, rect)
		return
	var pts: PackedVector2Array = round_points(rect, r, 20)
	var uvs: PackedVector2Array = PackedVector2Array()
	for p in pts:
		uvs.append(Vector2(0.5, clampf((p.y - rect.position.y) / rect.size.y, 0.0, 1.0)))
	ci.draw_colored_polygon(pts, Color.WHITE, uvs, _gradient_texture(top, bottom))
	if border_w > 0.0:
		stroke_round(ci, rect, r, border, border_w)

## Soft outer glow / drop shadow built from concentric rounded polygons.
static func glow(ci: CanvasItem, rect: Rect2, radius: float, color: Color, spread: float = 14.0, layers: int = 4) -> void:
	for i in range(layers, 0, -1):
		var grow: float = spread * float(i) / float(layers)
		var a: float = color.a * (1.0 - float(i) / float(layers + 1)) / float(layers) * 2.2
		var c: Color = Color(color.r, color.g, color.b, clampf(a, 0.0, 1.0))
		stroke_round(ci, rect.grow(grow), radius + grow, c, spread / float(layers) + 1.0)

static func drop_shadow(ci: CanvasItem, rect: Rect2, radius: float, offset: float = 10.0) -> void:
	gradient_round(ci, Rect2(rect.position + Vector2(0.0, offset), rect.size), radius, SHADOW, SHADOW)

## Standard dark card: gradient + border + top highlight + subtle shadow.
static func card(ci: CanvasItem, rect: Rect2, radius: float = RADIUS_CARD, border: Color = CARD_BORDER) -> void:
	drop_shadow(ci, rect, radius)
	gradient_round(ci, rect, radius, CARD, CARD_LIGHT, border, 2.0)
	stroke_round(ci, rect.grow(-3.0), radius - 3.0, Color(1.0, 1.0, 1.0, 0.07), 2.0)

## Pill / tag with a solid or gradient fill.
static func pill(ci: CanvasItem, rect: Rect2, fill: Color, border: Color = CARD_BORDER, border_w: float = 2.0) -> void:
	gradient_round(ci, rect, rect.size.y * 0.5, fill.lightened(0.06), fill, border, border_w)

## The hero button: gold gradient, glow, shadow, bevel and gloss.
static func gold_button(ci: CanvasItem, rect: Rect2, hover: bool = false, active: bool = true) -> void:
	var r: float = minf(RADIUS_BUTTON, rect.size.y * 0.5)
	var top: Color = GOLD.lightened(0.08) if hover else GOLD
	var bottom: Color = GOLD_DEEP if hover else Color(0.965, 0.478, 0.055)
	if not active:
		top = top.darkened(0.24)
		bottom = bottom.darkened(0.24)
	var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.003)
	glow(ci, rect, r, Color(1.0, 0.75, 0.18, 0.16 + 0.10 * pulse) if active else Color(0, 0, 0, 0), 16.0)
	gradient_round(ci, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), r, Color(0.45, 0.20, 0.02, 0.9), Color(0.35, 0.14, 0.01, 0.9))
	gradient_round(ci, rect, r, top, bottom, Color(1.0, 0.92, 0.60, 0.95), 3.0)
	# glossy upper half
	var gloss: Rect2 = Rect2(rect.position.x + 10.0, rect.position.y + 7.0, rect.size.x - 20.0, rect.size.y * 0.42)
	stroke_round(ci, gloss, gloss.size.y * 0.45, Color(1.0, 1.0, 1.0, 0.20), 3.0)
	ci.draw_line(Vector2(rect.position.x + 24.0, rect.position.y + 12.0), Vector2(rect.end.x - 24.0, rect.position.y + 12.0), Color(1.0, 1.0, 1.0, 0.55), 3.0, true)

## Secondary button: dark blue-purple with a golden rim.
static func ghost_button(ci: CanvasItem, rect: Rect2, hover: bool = false, accent: Color = CARD_BORDER) -> void:
	var r: float = minf(RADIUS_BUTTON, rect.size.y * 0.5)
	drop_shadow(ci, rect, r, 7.0)
	var top: Color = CARD_LIGHT.lightened(0.10) if hover else CARD_LIGHT
	gradient_round(ci, rect, r, top, CARD, accent, 2.5)
	ci.draw_line(Vector2(rect.position.x + 20.0, rect.position.y + 8.0), Vector2(rect.end.x - 20.0, rect.position.y + 8.0), Color(1.0, 1.0, 1.0, 0.16), 2.0, true)

## Orange numbered badge used by the step cards.
static func number_badge(ci: CanvasItem, center: Vector2, radius: float, number: int, font: Font) -> void:
	var rect: Rect2 = Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	gradient_round(ci, rect, radius, GOLD.lightened(0.10), ORANGE, Color(1.0, 0.90, 0.55, 0.9), 2.0)
	label(ci, font, str(number), center.x - 12.0, center.y - radius * 0.72, radius * 1.45, TEXT, Color(0.55, 0.22, 0.02), 3.0)

## Round ">" connector between step cards.
static func chevron(ci: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	ci.draw_line(center + Vector2(-size * 0.35, -size * 0.55), center + Vector2(size * 0.35, 0.0), color, 7.0, true)
	ci.draw_line(center + Vector2(size * 0.35, 0.0), center + Vector2(-size * 0.35, size * 0.55), color, 7.0, true)

## Bold rounded-feel typography with a dark outline; y is the visual top.
static func label(ci: CanvasItem, font: Font, text: String, x: float, y: float, size: float, fill: Color, outline: Color = OUTLINE, width: float = 4.0) -> void:
	var base: Vector2 = Vector2(x, y + size * 0.82)
	var offsets: Array[Vector2] = [
		Vector2(-width, 0), Vector2(width, 0), Vector2(0, -width), Vector2(0, width),
		Vector2(-width * 0.7, -width * 0.7), Vector2(width * 0.7, -width * 0.7),
		Vector2(-width * 0.7, width * 0.7), Vector2(width * 0.7, width * 0.7),
	]
	for o in offsets:
		ci.draw_string(font, base + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, outline)
	ci.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, fill)

static func label_centered(ci: CanvasItem, font: Font, text: String, rect: Rect2, y: float, size: float, fill: Color, outline: Color = OUTLINE, width: float = 4.0) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	label(ci, font, text, rect.position.x + (rect.size.x - w) * 0.5, y, size, fill, outline, width)

static func label_centered_x(ci: CanvasItem, font: Font, text: String, center_x: float, y: float, size: float, fill: Color, outline: Color = OUTLINE, width: float = 4.0) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
	label(ci, font, text, center_x - w * 0.5, y, size, fill, outline, width)

## Center a single line both horizontally and vertically inside rect, shrinking
## only if needed. Uses the shared BUTTON_PAD_X so every button has equal side padding.
static func label_in(ci: CanvasItem, font: Font, text: String, rect: Rect2, size: float, fill: Color, outline: Color = OUTLINE, width: float = 4.0, inset_x: float = BUTTON_PAD_X) -> void:
	var s: float = fit_text(font, text, maxf(8.0, rect.size.x - inset_x * 2.0), size)
	label_centered(ci, font, text, rect, rect.position.y + (rect.size.y - s) * 0.5, s, fill, outline, width)

## Center a stack of lines inside a button/card with the shared BUTTON_PAD_X/Y.
## Each line is centered horizontally and the whole block is centered vertically.
static func label_stack_in(
	ci: CanvasItem, font: Font, lines: Array[String], rect: Rect2,
	sizes: Array[float], fills: Array[Color], outlines: Array[Color],
	widths: Array[float], gap: float = 6.0
) -> void:
	var count: int = mini(lines.size(), mini(sizes.size(), mini(fills.size(), mini(outlines.size(), widths.size()))))
	if count <= 0:
		return
	var fitted: Array[float] = []
	var total_h: float = 0.0
	for i in range(count):
		var s: float = fit_text(font, lines[i], maxf(8.0, rect.size.x - BUTTON_PAD_X * 2.0), sizes[i])
		fitted.append(s)
		total_h += s
	total_h += gap * float(count - 1)
	# Always respect BUTTON_PAD_Y; if the block is taller, shrink the gap first.
	var avail_h: float = rect.size.y - BUTTON_PAD_Y * 2.0
	if total_h > avail_h and count > 1:
		gap = maxf(0.0, gap - (total_h - avail_h) / float(count - 1))
		total_h = avail_h
	var y: float = rect.position.y + maxf(BUTTON_PAD_Y, (rect.size.y - total_h) * 0.5)
	for i in range(count):
		label_centered(ci, font, lines[i], rect, y, fitted[i], fills[i], outlines[i], widths[i])
		y += fitted[i] + gap

## Deep blue-purple cartoon scene: gradient, mountain silhouettes, vignette.
static func scene_background(ci: CanvasItem, viewport: Vector2) -> void:
	var strips: int = 48
	var h: float = viewport.y / float(strips)
	for i in range(strips):
		var t: float = float(i) / float(strips - 1)
		ci.draw_rect(Rect2(0.0, float(i) * h, viewport.x, h + 1.0), BG_TOP.lerp(BG_BOTTOM, t), true)
	# Distant mountain bands (two layers) for depth.
	var seed_a: Array[float] = [0.0, 0.07, 0.14, 0.09, 0.17, 0.08, 0.02, 0.10, 0.05]
	for layer in range(2):
		var base_y: float = viewport.y * (0.70 + float(layer) * 0.10)
		var col: Color = Color(0.10, 0.09, 0.28, 0.75) if layer == 0 else Color(0.055, 0.055, 0.19, 0.92)
		var pts: PackedVector2Array = PackedVector2Array()
		var n: int = seed_a.size()
		for i in range(n):
			var x: float = viewport.x * float(i) / float(n - 1)
			var peak: float = base_y - viewport.y * seed_a[i] * (1.0 - float(layer) * 0.25)
			pts.append(Vector2(x, peak))
		pts.append(Vector2(viewport.x, viewport.y))
		pts.append(Vector2(0.0, viewport.y))
		ci.draw_colored_polygon(pts, col)
	# Corner vignette bands.
	for i in range(5):
		var a: float = 0.035 * float(5 - i)
		var band: float = 130.0 * float(i + 1) / 5.0
		ci.draw_rect(Rect2(0.0, 0.0, viewport.x, band), Color(0.0, 0.0, 0.06, a), true)
		ci.draw_rect(Rect2(0.0, viewport.y - band, viewport.x, band), Color(0.0, 0.0, 0.06, a), true)

## Shrink a font size until the text fits max_width (minimum 16px).
static func fit_text(font: Font, text: String, max_width: float, size: float) -> float:
	var s: float = size
	while s > 16.0 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, s).x > max_width:
		s -= 1.0
	return s

## Rounded keycap chip used by structured settings / shortcut rows.
static func keycap(ci: CanvasItem, rect: Rect2, text: String, font: Font) -> void:
	gradient_round(ci, rect, minf(14.0, rect.size.y * 0.5), Color(0.22, 0.24, 0.54), Color(0.15, 0.16, 0.40), CARD_BORDER, 2.0)
	var s: float = fit_text(font, text, rect.size.x - 16.0, 23.0)
	label_centered(ci, font, text, rect, rect.position.y + (rect.size.y - s) * 0.5, s, GOLD, OUTLINE, 2.0)

## iOS-style toggle used by the Bluetooth status panel.
static func toggle(ci: CanvasItem, rect: Rect2, on: bool) -> void:
	var r: float = rect.size.y * 0.5
	gradient_round(ci, rect, r, Color(0.20, 0.62, 0.98), Color(0.12, 0.44, 0.90), Color(0.0, 0.0, 0.0, 0.0))
	if not on:
		gradient_round(ci, rect, r, Color(0.72, 0.74, 0.82), Color(0.62, 0.64, 0.74))
	var knob: Vector2 = Vector2(rect.end.x - r - 3.0, rect.position.y + r) if on else Vector2(rect.position.x + r + 3.0, rect.position.y + r)
	ci.draw_circle(knob, r - 4.0, Color(1.0, 1.0, 1.0))
