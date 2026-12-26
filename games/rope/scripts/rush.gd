extends RefCounted
## 每个拍位最多结算一次。-1 表示间隔，0 表示停拍。
const STEP := 0.75
const WINDOW := 0.21
const PERFECT := 0.085
const CHART := [
	-1,-1,3,3,1,2,3,3,1,2,3,0,2,1,3,0,1,2,3,3,
	1,2,1,2,3,0,3,3,2,1,2,1,3,0,3,3,1,2,1,2,
	3,1,3,2,0,3,3,0,1,2,3,0,2,1,3,0,1,2,3,3
]
const GOALS := [10,12,13]
const NAMES := ["左右热身","交替连段","闪电决胜"]
const WORD := ["停","左","右","双"]
var index := 2
var time := 0.0
var mask := 0
var first := -1.0
var last := -1.0
var last_action := 0
var perfects := 0
var last_tick := -1
var misses := 0
var beat := false

func note(i: int) -> int:
	return CHART[i] if i>=0 and i<CHART.size() else -1

func input(side: int) -> void:
	if absf(time-index*STEP)>WINDOW+0.00001 or index>=CHART.size(): return
	if mask & (1<<side): return
	if mask==0: first = time
	last = time
	mask |= 1<<side

func clear() -> void:
	first = -1
	last = -1
	mask = 0

func advance(seconds: float) -> String:
	time = seconds
	var tick := floori((time+0.00001)/STEP)
	beat = tick!=last_tick and tick<CHART.size()
	last_tick = tick
	var action := note(index)
	if action<0: return ""
	var offset := time-index*STEP
	# 单侧在短暂的双手合并期后结算，避免双按蒙过左右提示。
	var timeout := offset>=WINDOW-0.00001
	if not timeout and mask!=3 and not (action in [1,2] and mask!=0 and time-first>=0.10):
		return ""
	var result := ""
	last_action = action
	if action==0:
		result = "停稳" if mask==0 else "该停拍"
	elif mask!=action:
		result = "漏拍" if mask==0 else ("要双手" if action==3 else "换手")
	elif last-first>0.18001:
		result = "不同步"
	elif maxf(absf(first-index*STEP),absf(last-index*STEP))<=PERFECT+0.00001:
		result = "完美"
		perfects += 1
	else:
		result = "命中"
	if result not in ["完美","命中","停稳"]: misses += 1
	index += 1
	clear()
	return result
