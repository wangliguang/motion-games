extends Node2D

signal preview_restart_requested

# 位于内容节点之后，先消费组合键和弹窗期间的输入。
@onready var lobby := $"../.."
const INK := Color("103451")
const MINT := Color("abf4e4")
const GOLD := Color("ffdc45")

const CONFIRM := Rect2(164,588,475,62)
const CANCEL := Rect2(681,588,435,62)

func _confirm() -> void:
	hide()
	lobby.set_simulation(true)

func _input(event: InputEvent) -> void:
	var key_down: bool = event is InputEventKey and event.pressed and not event.echo
	# 云端试玩的应用快捷键先于键鼠开关和两款游戏的 R 动作。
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

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE * get_viewport_rect().size.x / 1280.0)
	draw_rect(Rect2(0,0,1280,720), Color("03172dcc"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = INK
	panel.set_corner_radius_all(32)
	draw_style_box(panel,Rect2(106,42,1068,636))
	line_of_text("键鼠模拟说明",164,115,40,GOLD)
	var modifier := "Command" if OS.has_feature("macos") else "Ctrl"
	line_of_text(modifier + " + Shift + K   再次查看",720,110,23,MINT)
	var fullscreen := "F11 或 Control + Command + F" if OS.has_feature("macos") else "F11"
	var rows := [
		["通用","A 确认 / 继续 / 重试，B 返回。方向键选择，回车确认，Esc 暂停或返回"],
		["","＋（也可按 =）或 − 暂停 / 继续。Tab 回大厅，" + fullscreen + " 全屏"],
		["游戏大厅","左右选游戏，A 或 ＋ / − 进入，也可单击卡片"],
		["海风跳绳","A 开始，左右调目标，X 记录，Y 设置，L 连接指引，R 重置动作"],
		["","F / J 分别转动左右手，空格或单击跳一次。暂停后 B 结束本组"],
		["JoyFruit","A 追浪，L / R 冒险，X 畅切。也可用方向键选模式后回车进入"],
		["","Y 玩法，轻按 Shift 查看连接帮助，＋ / − 设置。局内 Y 回中"],
		["","追浪点按空格或单击。其他模式鼠标拖切，或方向键瞄准、WASD 快切"],
		["","按住空格蓄力，松开挥刀。暂停时 B / X 回首页，结算时 B 回首页"],
		["游戏设置","上下选择，A 切换，B 返回"],
	]
	for i in rows.size():
		var y := 166 + 36*i
		line_of_text(rows[i][0],164,y,22,MINT)
		line_of_text(rows[i][1],325,y,21)
	draw_line(Vector2(164,515),Vector2(1116,515),Color("44708d"),2)
	line_of_text("模拟成绩与设置不写入正式存档。重启后恢复手柄操作。",164,566,23,MINT)
	if preview_restart_requested.has_connections():
		line_of_text("Command + R  重启并更新",803,566,21,GOLD)
	_action(CONFIRM, "关闭说明   A / B" if lobby.simulation else "启用模拟   A / 回车", GOLD)
	_action(CANCEL, "退出模拟并回大厅   退格" if lobby.simulation else "取消   B / Esc", MINT)

func _action(rect: Rect2, text: String, color: Color) -> void:
	var button := StyleBoxFlat.new()
	button.bg_color = color
	button.set_corner_radius_all(20)
	draw_style_box(button, rect)
	var width: float = lobby.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	line_of_text(text, roundi(rect.get_center().x - width/2), roundi(rect.get_center().y + 9), 25, INK)
