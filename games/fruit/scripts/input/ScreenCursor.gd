## Maps the desktop cursor onto the game canvas for any display layout.
## Inside the window the blade tracks the cursor 1:1; outside the window the
## screen under the cursor is mapped to the canvas, so global slashing keeps
## working on an HDMI TV or a secondary display in fullscreen.
class_name ScreenCursor
extends RefCounted

## Returns cursor position in viewport coordinates.
static func to_canvas(viewport: Viewport) -> Vector2:
	var view_size: Vector2 = viewport.get_visible_rect().size
	var raw: Vector2 = viewport.get_mouse_position()
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return raw
	# Window-local cursor: exact 1:1 mapping, no scaling jitter.
	if raw.x >= 0.0 and raw.y >= 0.0 and raw.x < view_size.x and raw.y < view_size.y:
		return raw
	var mapped: Vector2 = _screen_mapped_cursor(view_size)
	if mapped.x < 0.0:
		# Single display outside the window: wrap continuously (legacy behaviour).
		return Vector2(fposmod(raw.x, view_size.x), fposmod(raw.y, view_size.y))
	return mapped

## Screen-relative mapping for multi-display setups; (-1,-1) when unavailable.
static func _screen_mapped_cursor(view_size: Vector2) -> Vector2:
	var screens: int = DisplayServer.get_screen_count()
	if screens <= 1:
		return Vector2(-1.0, -1.0)
	var screen: int = DisplayServer.window_get_current_screen()
	if screen < 0 or screen >= screens:
		screen = 0
	var origin: Vector2 = Vector2(DisplayServer.screen_get_position(screen))
	var screen_size: Vector2 = Vector2(DisplayServer.screen_get_size(screen))
	if screen_size.x <= 0.0 or screen_size.y <= 0.0:
		return Vector2(-1.0, -1.0)
	var local: Vector2 = Vector2(DisplayServer.mouse_get_position()) - origin
	return Vector2(
		clampf(local.x / screen_size.x * view_size.x, 0.0, view_size.x),
		clampf(local.y / screen_size.y * view_size.y, 0.0, view_size.y)
	)

## Index of the display containing the desktop cursor, or -1 when unavailable.
static func screen_under_cursor() -> int:
	var screens: int = DisplayServer.get_screen_count()
	if screens <= 1:
		return -1
	var global: Vector2 = Vector2(DisplayServer.mouse_get_position())
	for i in screens:
		var origin: Vector2 = Vector2(DisplayServer.screen_get_position(i))
		var size: Vector2 = Vector2(DisplayServer.screen_get_size(i))
		if Rect2(origin, size).has_point(global):
			return i
	return -1
