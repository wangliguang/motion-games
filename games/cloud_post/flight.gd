extends RefCounted
## 星星与兔子云共用世界坐标，绘制、碰撞、辅助接星只读同一个轨迹。
const HEIGHTS := [313, 289, 384, 316, 352, 304, 360]
const PLAYER_X := 480.0
const DURATION := 60.0
const SPEED := 340.0
const RADIUS := 124.0
var time := 0.0
var y := 540.0
var velocity := 0.0
var stars := 0
var direct := 0
var bunnies := 0
var ears := 0.0
var sparkle := 0.0
var helper := 0.0
var burst := Vector2.ZERO
var cue := ""
var catch_time := 0.0
const CATCH_DURATION := 0.9

func star(i: int) -> Vector2:
	return Vector2(PLAYER_X + SPEED * (5.0 + i * 7.6 - time), HEIGHTS[i])

func bunny(i: int) -> Vector2:
	var pos := star(i)
	return Vector2(pos.x + SPEED * 3.5, 752 if i % 2 == 0 else 686)

func advance(dt: float, axis: float) -> void:
	time = minf(time + dt, DURATION)
	if axis * velocity < 0: velocity = 0
	velocity = move_toward(velocity, axis * 620.0, dt * (7200 if axis else 9800))
	y = clampf(y + velocity * dt, 247, 814)
	if y == 247 or y == 814: velocity = 0
	ears = maxf(0, ears - dt)
	sparkle = maxf(0, sparkle - dt)
	helper = maxf(0, helper - dt)
	cue = ""
	var nose := Vector2(PLAYER_X + 68, y)
	if stars < HEIGHTS.size():
		var target := star(stars)
		if target.distance_to(nose) < RADIUS:
			stars += 1
			direct += 1
			hit("star", target)
		elif target.x < PLAYER_X - 194:
			stars += 1
			helper = 1.35
			hit("help", target)
	for i in HEIGHTS.size():
		if not (bunnies & (1 << i)) and bunny(i).distance_to(nose) < 165:
			bunnies |= 1 << i
			ears = 4.2
			hit("bunny", bunny(i))

func hit(kind: String, pos: Vector2) -> void:
	cue = kind
	sparkle = 0.69
	burst = pos
