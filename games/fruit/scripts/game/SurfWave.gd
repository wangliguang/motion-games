## 一浪只允许一次尝试。时间由物理步累计，位置直接从该浪的相位求出。
class_name SurfWave
extends RefCounted

const SPACING := 255.0
const DURATION := 45.0
const WINDOW := 0.30
const PERFECT := 0.12
const COUNTS := [8, 10, 12]
const OFFSETS := [0, 8, 18]
const LANES := [0, -1, 1, 0, 1, -1, 0, -1]
var index := -1
var stage := 0
var offset := 0.0
var period := 0.0
var center := Vector2.ZERO
var count := 0
var resolved := false
var perfect_hits := 0
var result := ""
var result_left := 0.0

func advance(time: float, viewport: Vector2) -> bool:
	stage = mini(2, int(time / 15.0))
	period = 15.0 / float(COUNTS[stage])
	var local := (time - stage * 15.0) / period
	var number := int(OFFSETS[stage]) + floori(local)
	offset = (local - floorf(local) - 0.55) * period
	if number == index:
		return false
	index = number
	resolved = false
	count = 2 + (index + 1) % 3
	var lane := int(LANES[index % LANES.size()])
	center = viewport * Vector2(0.5 + 0.16 * lane, 0.47 + 0.045 * sin(index * 2.5))
	return true

func position_at(slot: int, height: float) -> Vector2:
	var u := offset / (period * (0.55 if offset < 0.0 else 0.45))
	var x := (slot - (count - 1) * 0.5) * SPACING
	return center + Vector2(x, (height + 140.0 - center.y) * u * u)

func judge() -> int:
	resolved = true
	result_left = 0.50
	if absf(offset) > WINDOW:
		result = "太早了" if offset < 0.0 else "错过了"
		return 0
	if absf(offset) <= PERFECT:
		result = "精准 ×2"
		perfect_hits += 1
		return 2
	result = "好刀！"
	return 1
