extends Node2D

signal preview_restart_requested

# 位于内容节点之后，先消费组合键和弹窗期间的输入。
@onready var lobby := $"../.."
const INK := Color("103451")
const MINT := Color("abf4e4")
const GOLD := Color("ffdc45")

# 每一列由标题和按键表组成。大厅高亮卡片时仍显示游戏列表操作。
const PAGES := {
	&"lobby": {
		"left": ["键盘选游戏", [
			["←  /  ↑", "选择上一款游戏"],
			["→  /  ↓", "选择下一款游戏"],
			["A  /  回车", "进入选中的游戏"],
		]],
		"right": ["鼠标选游戏", [
			["移动鼠标", "悬停在卡片上选中游戏"],
			["单击左键", "点击卡片进入游戏"],
		]],
		"hint": "也可以按 ＋、＝ 或 − 进入选中的游戏。",
	},
	&"rope": {
		"left": ["海边与设置", [
			["←  /  →", "调整每日目标"],
			["X  /  Y", "查看记录  /  打开设置"],
			["↑  /  ↓", "选择设置项，按 A 切换"],
			["L", "查看连接指引"],
			["R", "重置转腕动作"],
			["B", "返回上一级，首页回大厅"],
		]],
		"right": ["开始跳绳", [
			["A  /  回车", "开始、继续或再跳一组"],
			["F  /  J", "左手转腕  /  右手转腕"],
			["空格 / 单击", "双手一起转腕，跳一次"],
			["＋ / − / Esc", "暂停或继续"],
			["B", "暂停时结束本组"],
			["B", "结算时回到海边"],
		]],
		"hint": "空格点一次跳一次，连点跟随节奏，按住不会连跳。F 和 J 在 0.2 秒内按下算一次转腕。",
	},
	&"fruit": {
		"left": ["首页与模式", [
			["方向键", "选择模式，回车或空格进入"],
			["A", "追浪挑战"],
			["L  /  R", "海岛冒险"],
			["X", "自由畅切"],
			["Y  /  Shift", "玩法说明  /  连接帮助"],
			["＋  /  −", "打开设置，↑ ↓ 选择，A 切换"],
		]],
		"right": ["挥刀与暂停", [
			["空格 / 单击", "追浪时挥刀"],
			["移动鼠标", "冒险和畅切无需按键"],
			["方向键 / Y", "瞄准  /  准星回中"],
			["W A S D", "向四个方向快速挥刀"],
			["长按空格", "蓄力，松开挥刀"],
			["＋ / − / Esc", "暂停或继续"],
		]],
		"hint": "首页可单击模式，B 回大厅。暂停时 A 继续，B 或 X 回首页。结算时 A 重试，B 回首页。",
	},
	&"cloud_post": {
		"left": ["邮局和小屋", [
			["A  /  回车", "开始、继续或确认"],
			["B", "返回，首页回大厅"],
			["X  /  Y", "家长回信  /  通关后重玩"],
			["＋  /  −", "首页设置，局内暂停或继续"],
			["↑  /  ↓", "选择设置项，A 切换"],
			["B", "暂停时保存进度回邮局"],
		]],
		"right": ["第一封信", [
			["←  /  →", "左右走，给泡泡选抱枕"],
			["A  /  回车", "抱抱、取信、拿气球或拆信"],
			["↑  /  ↓", "上下滑翔，追星或钻兔子云"],
			["X", "重听英语"],
			["Y", "晚安时再看生日卡"],
			["Esc", "暂停或返回"],
		]],
		"hint": "靠近目标时按 A。到达小屋后，两种颜色都可以选。模拟进度仅在本次游戏中有效。",
	},
	&"monster": {
		"left": ["冒险与防御", [
			["A  /  回车", "开始、继续、下一关或重试"],
			["B", "返回，首页回大厅"],
			["Y  /  Shift", "玩法  /  连接帮助"],
			["＋  /  −", "首页设置，局内暂停或继续"],
			["↑  /  ↓", "选择设置项，按 A 切换"],
			["L  /  R", "左盾  /  右盾，首页 R 重校"],
		]],
		"right": ["双人出招", [
			["F  /  J", "火球  /  冰箭，连发三次暴雪"],
			["G  /  H", "烈焰横扫  /  冰封"],
			["V", "地震"],
			["D  /  K", "按住蓄力，再按 F  /  J"],
			["空格", "两人同时挥击"],
			["鼠标单击", "点左半边发火球，右半边冰箭"],
		]],
		"hint": "两人相隔 0.3 秒内挥击可合击，第三次召唤神龙。伙伴倒下后，另一人挥三次救援。Esc 暂停或返回。",
	},
}

const CONFIRM := Rect2(164,588,475,62)
const CANCEL := Rect2(681,588,435,62)

func _confirm() -> void:
	hide()
	lobby.set_simulation(true)

func _input(event: InputEvent) -> void:
	var key_down: bool = event is InputEventKey and event.pressed and not event.echo
	# 云端试玩的应用快捷键先于键鼠开关和各游戏的 R 动作。
	if event is InputEventKey and event.keycode == KEY_R and event.meta_pressed and preview_restart_requested.has_connections():
		get_viewport().set_input_as_handled()
		if key_down and not (event.shift_pressed or event.alt_pressed or event.ctrl_pressed):
			preview_restart_requested.emit()
		return
	if key_down and event.keycode == KEY_K and event.shift_pressed and event.is_command_or_control_pressed():
		get_viewport().set_input_as_handled()
		visible = not visible
		if visible:
			queue_redraw()
		return
	if visible:
		get_viewport().set_input_as_handled()
		if key_down:
			match event.keycode:
				KEY_ESCAPE, KEY_B: hide()
				KEY_A, KEY_ENTER, KEY_KP_ENTER: _confirm()
				KEY_BACKSPACE:
					hide()
					lobby.set_simulation(false)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var point: Vector2 = event.position * (1280.0 / get_viewport_rect().size.x)
			if CONFIRM.has_point(point):
				_confirm()
			elif CANCEL.has_point(point):
				hide()
				lobby.set_simulation(false)
		return
	if not lobby.simulation:
		if event is InputEventKey or event is InputEventMouse:
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var mac_fullscreen: bool = OS.has_feature("macos") and event.keycode == KEY_F and event.ctrl_pressed and event.meta_pressed
		if key_down and (event.keycode == KEY_F11 or mac_fullscreen):
			get_viewport().set_input_as_handled()
			_toggle_fullscreen()
		elif event.meta_pressed or event.ctrl_pressed or event.alt_pressed:
			get_viewport().set_input_as_handled()
		elif key_down and event.keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
			lobby.show_lobby.call_deferred()

func _toggle_fullscreen() -> void:
	var window := get_window()
	if window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
		window.mode = Window.MODE_WINDOWED
	else:
		var screen := ScreenCursor.screen_under_cursor()
		if screen >= 0:
			DisplayServer.window_set_current_screen(screen)
		window.mode = Window.MODE_FULLSCREEN

func line_of_text(value: String, x: int, y: int, size: int, color := Color.WHITE) -> void:
	draw_string(lobby.font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func page_id() -> StringName:
	return lobby.GAMES[lobby.selected].guide if lobby.active else &"lobby"

func _column(section: Array, x: int, compact: bool) -> void:
	line_of_text(section[0], x, 175, 24, MINT)
	var rows: Array = section[1]
	var keycap := StyleBoxFlat.new()
	keycap.bg_color = Color("235574")
	keycap.set_corner_radius_all(10)
	var pitch := 45 if compact else 76
	for i in rows.size():
		var row: Array = rows[i]
		var y := (195 if compact else 210) + pitch * i
		var height := 36 if compact else 51
		var size := 20 if compact else 23
		draw_style_box(keycap, Rect2(x,y,146,height))
		var width: float = lobby.font.get_string_size(row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var baseline := y + (26 if compact else 34)
		line_of_text(row[0], roundi(x + 73 - width * 0.5), baseline, size, GOLD)
		line_of_text(row[1], x + 162, baseline, size + 1)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE * get_viewport_rect().size.x / 1280.0)
	draw_rect(Rect2(0,0,1280,720), Color("03172dcc"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = INK
	panel.set_corner_radius_all(32)
	draw_style_box(panel,Rect2(106,42,1068,636))
	var id := page_id()
	var page: Dictionary = PAGES[id]
	var title: String = lobby.GAMES[lobby.selected].name if lobby.active else "游戏列表"
	line_of_text(title + " · 键鼠操作",154,113,39,GOLD)
	var modifier := "Command" if OS.has_feature("macos") else "Ctrl"
	line_of_text(modifier + " + Shift + K   收起说明",736,108,22,MINT)
	draw_line(Vector2(154,133),Vector2(1126,133),Color("44708d"),2)
	_column(page.left, 154, id != &"lobby")
	_column(page.right, 663, id != &"lobby")
	line_of_text(page.hint,154,496,20,MINT)
	draw_line(Vector2(154,515),Vector2(1126,515),Color("44708d"),2)
	var shortcuts := ["F11 或 Ctrl + Command + F 切换全屏" if OS.has_feature("macos") else "F11 切换全屏"]
	if lobby.active:
		shortcuts.append("Tab 回大厅")
	if preview_restart_requested.has_connections():
		shortcuts.append("Command + R 检查更新")
	shortcuts.append("模拟不写入正式存档")
	line_of_text("    ·    ".join(shortcuts),164,559,19)
	_action(CONFIRM, "关闭说明   A / B" if lobby.simulation else "启用模拟   A / 回车", GOLD)
	_action(CANCEL, "退出模拟并回大厅   退格" if lobby.simulation else "取消   B / Esc", MINT)

func _action(rect: Rect2, text: String, color: Color) -> void:
	var button := StyleBoxFlat.new()
	button.bg_color = color
	button.set_corner_radius_all(20)
	draw_style_box(button, rect)
	var width: float = lobby.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	line_of_text(text, roundi(rect.get_center().x - width/2), roundi(rect.get_center().y + 9), 25, INK)
