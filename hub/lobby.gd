extends Node2D

const PreviewUpdate = preload("res://hub/preview_update.gd")
const SwitchKeys = preload("res://hub/switch_keys.gd")

const GAMES := [
	{"name": "海风跳绳", "guide": &"rope", "controls": "Game", "scene": "res://games/rope/scenes/main.tscn", "size": Vector2i(1280,720),
	"cover": preload("res://hub/rope.png"), "crop": Rect2(340,75,748,421),
	"gear": "双手柄", "description": "双手转腕，挑战每日目标"},
	{"name": "JoyFruit", "guide": &"fruit", "controls": "GameHud", "scene": "res://games/fruit/scenes/Main.tscn", "size": Vector2i(1920,1080),
	"cover": preload("res://games/fruit/assets/textures/poster.png"), "crop": Rect2(0,0,1672,941),
	"gear": "单手柄", "description": "挥动切水果，挑战三种玩法"},
	{"name": "双人怪兽大作战", "guide": &"monster", "controls": "Game", "scene": "res://games/monster/main.tscn", "size": Vector2i(1280,720),
	"cover": preload("res://games/monster/assets/cover.png"), "crop": Rect2(0,0,704,396),
	"gear": "双手柄", "description": "两人各持一只手柄，冰火合击闯五关"},
	{"name": "七号云朵邮局", "guide": &"cloud_post", "controls": "Game", "scene": "res://games/cloud_post/main.tscn", "size": Vector2i(1920,1080),
	"cover": preload("res://games/cloud_post/art/cover.png"), "crop": Rect2(0,0,1672,941),
	"gear": "单手柄", "description": "听英语，坐纸飞机和泡泡一起送信"}
]
const SEA := preload("res://games/fruit/assets/textures/sea.png")
const INK := Color("0c3152")
const GOLD := Color("ffdc45")
const PAPER := Color("fffdf2")
var app_name: String = ProjectSettings.get_setting("application/config/name")
var selected := 0
var active: Node
var controls: Node
var simulation := false
var stick_held := false
var font := SystemFont.new()
@onready var guide: Node2D = $Overlay/Guide
@onready var selection_sound: AudioStreamPlayer = $Selection

func _ready() -> void:
	font.font_names = PackedStringArray(["PingFang SC", "Heiti SC", "Arial"])
	font.font_weight = 800
	guide.visibility_changed.connect(_on_guide_visibility_changed)
	Input.joy_connection_changed.connect(func(_id: int, _online: bool) -> void:
		stick_held = false
		queue_redraw())
	simulation = OS.get_cmdline_user_args().has("--playtest")
	if not OS.get_cmdline_args().has("--script"):
		import_saves(OS.get_user_data_dir())
	show_lobby()
	PreviewUpdate.attach(self, guide.preview_restart_requested)
	if DisplayServer.get_name() == "X11" and get_window().mode == Window.MODE_FULLSCREEN:
		RenderingServer.frame_post_draw.connect(_sync_fullscreen, CONNECT_ONE_SHOT | CONNECT_DEFERRED)

func _sync_fullscreen() -> void:
	# X11 窗口管理器有时先分配普通窗口的尺寸，首帧后按所在屏幕校正。
	var window := get_window()
	var screen := DisplayServer.screen_get_size(window.current_screen)
	if window.mode == Window.MODE_FULLSCREEN and window.size != screen:
		window.size = screen

# 只读取旧工程的白名单文件，已有存档永远优先。
func import_saves(folder: String) -> void:
	var sources := {"daily.cfg":"海风跳绳", "joyfruit_best.cfg":"JoyFruit", "joyfruit_settings.cfg":"JoyFruit"}
	for file: String in sources:
		var source := folder.get_base_dir().path_join(sources[file]).path_join(file)
		var target := folder.path_join(file)
		if FileAccess.file_exists(source) and not FileAccess.file_exists(target):
			if DirAccess.copy_absolute(source, target) != OK:
				push_warning("无法导入原有存档 " + file)

func show_lobby() -> void:
	if active:
		active.free()
		controls = null
		active = null
	get_window().content_scale_size = Vector2i(1280,720)
	get_window().title = app_name + (" · 试玩" if simulation else "")
	_sync_pointer()
	stick_held = false
	queue_redraw()

func launch(controller := -1) -> void:
	var entry: Dictionary = GAMES[selected]
	get_window().content_scale_size = entry.size
	active = load(entry.scene).instantiate()
	active.set_meta("simulation", simulation)
	active.set_meta("controller", controller)
	controls = active.get_node(entry.controls)
	controls.return_requested.connect(show_lobby, CONNECT_DEFERRED)
	$Content.add_child(active)
	queue_redraw()

func set_simulation(value: bool) -> void:
	if simulation == value: return
	var restart := active != null and value
	simulation = value
	show_lobby()
	if restart: launch()

func _sync_pointer() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if simulation or guide.visible else Input.MOUSE_MODE_HIDDEN

func _on_guide_visibility_changed() -> void:
	_sync_pointer()
	if controls:
		controls.set_guide_open(guide.visible)

func visible_games() -> Array:
	var first := selected - selected % 4
	return range(first, mini(GAMES.size(), first + 4))

func card_rect(index: int) -> Rect2:
	return Rect2(45 + 306 * (index % 4), 230 - (12 if selected == index else 0), 272, 273)

func _select_game(index: int) -> void:
	if index == selected: return
	selection_sound.pitch_scale = 1.20 if index > selected else 1.02
	selected = index
	selection_sound.play()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if active or guide.visible: return
	var step := 0
	var start := false
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X]:
		if absf(event.axis_value) < 0.35: stick_held = false
		if not stick_held and absf(event.axis_value) > 0.7:
			step = 1 if event.axis_value > 0 else -1
			stick_held = true
	elif event is InputEventJoypadButton or (simulation and event is InputEventKey):
		if not event.pressed or event.is_echo(): return
		var button: int
		if event is InputEventKey:
			button = SwitchKeys.button(event.keycode)
			if button == JOY_BUTTON_DPAD_UP: button = JOY_BUTTON_DPAD_LEFT
			if button == JOY_BUTTON_DPAD_DOWN: button = JOY_BUTTON_DPAD_RIGHT
		else:
			button = event.button_index
			var device_name := Input.get_joy_name(event.device).to_lower()
			if button == JOY_BUTTON_DPAD_RIGHT and ("(l)" in device_name or "left" in device_name):
				button = JOY_BUTTON_A
		match button:
			JOY_BUTTON_DPAD_LEFT: step = -1
			JOY_BUTTON_DPAD_RIGHT: step = 1
			JOY_BUTTON_A, JOY_BUTTON_START, JOY_BUTTON_BACK: start = true
	elif simulation and event is InputEventMouse:
		var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if clicked or (event is InputEventMouseMotion and not event.relative.is_zero_approx()):
			for i in visible_games():
				if card_rect(i).has_point(event.position):
					_select_game(i)
					start = clicked
					break
	if step != 0:
		_select_game(posmod(selected + step, GAMES.size()))
	if start: launch(event.device if event is InputEventJoypadButton else -1)
	get_viewport().set_input_as_handled()

func box(rect: Rect2, color: Color, radius: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)

func label(value: String, x: float, y: float, size: int, color: Color, outline := 0) -> void:
	var pos := Vector2(x - font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2,
		y + (font.get_ascent(size) - font.get_descent(size)) / 2)
	if outline: draw_string_outline(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, INK)
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	if active: return
	draw_texture_rect(SEA, Rect2(0,0,1280,720), false)
	draw_rect(Rect2(0,0,1280,720),Color("06406c40"))
	label(app_name, 640, 94, 68, PAPER, 12)
	for i in visible_games():
		var game: Dictionary = GAMES[i]
		var r := card_rect(i)
		var p := r.position
		box(Rect2(p + Vector2(0,9),r.size).grow(9), INK, 32)
		box(r.grow(10), INK, 32)
		box(r.grow(5), GOLD if i == selected else Color("bbebf5"), 27)
		box(r, PAPER, 24)
		draw_texture_rect_region(game.cover,Rect2(p + Vector2(8,10),Vector2(256,144)),game.crop)
		label(game.name,p.x+136,p.y+188,26,INK)
		box(Rect2(p+Vector2(82,220),Vector2(108,36)),INK,18)
		label(game.gear,p.x+136,p.y+238,19,PAPER)
		if i == selected:
			box(Rect2(p+Vector2(39,-23),Vector2(194,51)),INK,25)
			label("▶   进入游戏",p.x+136,p.y+2,23,GOLD)
	label(GAMES[selected].description,640,586,27,PAPER,6)
	box(Rect2(128,636,1024,60),INK,30)
	var hint := "左右拨动摇杆选择     ·     A 或 ＋ / − 进入     ·     游戏首页按 B 返回"
	if not simulation and Input.get_connected_joypads().is_empty():
		hint = "请打开系统蓝牙，长按手柄侧面 SYNC 至指示灯滚动，选择 Joy-Con 连接"
	label(hint,640,666,22,PAPER)
