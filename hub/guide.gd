extends Node2D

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
				KEY_ESCAPE: hide()
				KEY_ENTER, KEY_KP_ENTER: _confirm()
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
	elif key_down and event.keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		lobby.show_lobby.call_deferred()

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
	var rows := [
		["游戏大厅","方向键选择，回车进入，或单击卡片。Tab 随时回大厅"],
		["海风跳绳","回车开始，空格或单击跳一次，F / J 分别模拟左右手"],
		["","左右调目标，X 记录，Y 设置，上下选择，回车切换"],
		["","Esc 暂停或返回，暂停时 Q 结束本组，回车继续或重试"],
		["JoyFruit","方向键选模式，回车确认。追浪时点按空格或单击"],
		["","鼠标拖切，或方向键瞄准，WASD 快切，空格蓄力松开"],
		["","R 回中，Esc 暂停或继续，暂停或结算时 Q 回首页，回车重试"],
	]
	for i in rows.size():
		var y := 188 + 48*i
		line_of_text(rows[i][0],164,y,25,MINT)
		line_of_text(rows[i][1],360,y,23)
	draw_line(Vector2(164,515),Vector2(1116,515),Color("44708d"),2)
	line_of_text("模拟成绩与设置不写入正式存档。重启后恢复手柄操作。",164,566,23,MINT)
	_action(CONFIRM, "关闭说明   回车 / Esc" if lobby.simulation else "启用模拟   回车", GOLD)
	_action(CANCEL, "退出模拟并回大厅   退格" if lobby.simulation else "取消   Esc", MINT)

func _action(rect: Rect2, text: String, color: Color) -> void:
	var button := StyleBoxFlat.new()
	button.bg_color = color
	button.set_corner_radius_all(20)
	draw_style_box(button, rect)
	var width: float = lobby.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	line_of_text(text, roundi(rect.get_center().x - width/2), roundi(rect.get_center().y + 9), 25, INK)
