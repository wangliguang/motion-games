extends RefCounted
const GOALS := [8,8,10]
const NAMES := ["热身赛","连跳赛","节奏赛"]
const BEAT := 0.75
const TOLERANCE := 0.18
var stage := 0
var progress: Array[int] = [0,0,0]
var streak := 0
var points := 0
var gain := 0
var stars := 0
var perfect := false
var award := 0.0
var beat_time := 0.0
var tick_index := 0

func step(remaining: float, delta: float) -> bool:
	award = maxf(0,award-delta)
	var next := 0 if remaining>30.00001 else (1 if remaining>15.00001 else 2)
	if next != stage:
		stage = next
		streak = 0
	if stage != 2: return false
	beat_time = maxf(0,15.0-remaining)
	var n := int(floor((beat_time+0.00001)/BEAT))
	if n > tick_index and n < 20:
		tick_index = n
		return true
	return false

func on_beat() -> bool:
	return absf(beat_time-roundf(beat_time/BEAT)*BEAT) <= TOLERANCE

func hit(combo: int) -> bool:
	streak += 1
	perfect = stage == 2 and on_beat()
	gain = (150 if perfect else 100)*(2 if combo>=5 else 1)
	points += gain
	var before := progress[stage]
	match stage:
		0: progress[0] += 1
		1: progress[1] = maxi(progress[1],streak)
		2:
			if perfect: progress[2] += 1
	if before < GOALS[stage] and progress[stage] >= GOALS[stage]:
		stars += 1
		award = 1.0
		return true
	return false
