extends RefCounted
## 只映射逻辑按钮。设备身份、握持方向与校准由真实手柄路径处理。

static func button(code: Key) -> JoyButton:
	match code:
		KEY_A, KEY_ENTER, KEY_KP_ENTER: return JOY_BUTTON_A
		KEY_B: return JOY_BUTTON_B
		KEY_X: return JOY_BUTTON_X
		KEY_Y: return JOY_BUTTON_Y
		KEY_L: return JOY_BUTTON_LEFT_SHOULDER
		KEY_R: return JOY_BUTTON_RIGHT_SHOULDER
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: return JOY_BUTTON_START
		KEY_MINUS, KEY_KP_SUBTRACT: return JOY_BUTTON_BACK
		KEY_LEFT: return JOY_BUTTON_DPAD_LEFT
		KEY_RIGHT: return JOY_BUTTON_DPAD_RIGHT
		KEY_UP: return JOY_BUTTON_DPAD_UP
		KEY_DOWN: return JOY_BUTTON_DPAD_DOWN
		KEY_SHIFT: return JOY_BUTTON_LEFT_STICK
	return JOY_BUTTON_INVALID
