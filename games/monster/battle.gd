extends RefCounted
## 所有输入共用这一套结算。攻击按时间戳配对，飞弹按固定步长结算。
signal effect(kind: StringName, player: int, value: int)
const Pair = preload("res://addons/motion_game_core/runtime/gestures.gd").Pair
const NAMES := ["星帽蘑菇", "紫晶蜘蛛", "暴躁霸王龙", "深海船长", "烈焰魔龙"]
const TIPS := ["轻挥出招，一起挥打出冰火合击！", "蛛网飞来时，被点名的人挥击破网！",
	"冲撞会打到两人，红牌出现时一起举盾！", "左右各有一条触手，各自挥击打掉它！", "魔龙最后一击，必须两人同时挥！"]
const HP := [260, 410, 520, 640, 800]
const PERIOD := [5.6, 5.0, 4.9, 5.0, 4.2]
const WARNING := [2.0, 2.25, 2.0, 2.5, 1.8]
const FLIGHT := 0.32
const HEARTS := 5
const SYNC_MS := 300
enum Spell { BOLT, SWEEP, QUAKE, STORM, POWER }
const SPELLS := [["火球", "烈焰横扫", "地震", "", "超级火球"], ["冰箭", "冰封", "", "暴风雪", "极寒冰枪"]]
const DAMAGE := [6, 8, 9, 10, 19]
var level := 0
var hp := 0
var hearts: Array[int] = []
var guard: Array[float] = []
var cooldown: Array[float] = []
var last_swing: Array[int] = []
var streak: Array[int] = []
var rescue := 0
var shots: Array[Dictionary] = []
var elapsed := 0.0
var until_strike := 0.0
var frozen := 0.0
var freeze_used := false
var targets := 0
var strike_no := 0
var links := 0
var attacks := [0, 0]
var finished := false
var pair := Pair.new()
var shields := Pair.new()

func start(index: int) -> void:
	level = index
	hp = HP[index]
	hearts = [HEARTS, HEARTS]
	guard = [0.0, 0.0]
	cooldown = [0.0, 0.0]
	attacks = [0, 0]
	rescue = 0
	shots.clear()
	elapsed = 0
	until_strike = PERIOD[index]
	frozen = 0
	freeze_used = false
	targets = 0
	strike_no = 0
	links = 0
	finished = false
	for matcher in [pair, shields]:
		matcher.window_ms = SYNC_MS
		matcher.cooldown_ms = 0
	cancel()

func cancel() -> void:
	pair.reset()
	shields.reset()
	last_swing = [-1000, -1000]
	streak = [0, 0]

func protect(p: int, ms: int) -> void:
	if finished or hearts[p] == 0 or cooldown[p] > 0: return
	guard[p] = 2.1
	cooldown[p] = 3.2
	var both := shields.feed(p, ms)
	if both: guard = [3.1, 3.1]
	effect.emit(&"barrier" if both else &"guard", p, 0)

func swing(p: int, ms: int, spell := Spell.BOLT) -> void:
	if finished or hearts[p] == 0: return
	var gap := ms - last_swing[p]
	last_swing[p] = ms
	streak[p] = streak[p] + 1 if gap <= 550 else 1
	if p == 1 and streak[p] % 3 == 0 and spell != Spell.POWER:
		spell = Spell.STORM
	attacks[p] += 1
	effect.emit(&"cast", p, spell)
	if hearts[1-p] == 0:
		rescue += 1
		if rescue == 3:
			hearts[1-p] = 3
			rescue = 0
			effect.emit(&"revive", 1-p, 0)
		else:
			effect.emit(&"rescue", p, rescue)
		return
	# 被点名的玩家用自己的挥击拦截。搭档的普通攻击仍能命中本体。
	if level in [1, 3] and targets & (1 << p):
		targets &= ~(1 << p)
		effect.emit(&"break", p, 0)
	var sync := pair.feed(p, ms)
	if sync:
		links += 1
		effect.emit(&"pair", p, links)
	shots.append({"p":p, "age":0.0, "spell":spell, "combo":(2 if links % 3 == 0 else 1) if sync else 0})

func _impact(shot: Dictionary) -> void:
	var p: int = shot.p
	var damage: int = DAMAGE[shot.spell]
	if shot.combo == 2: damage += 40
	elif shot.combo == 1: damage += 14
	if p == 1 and shot.spell in [Spell.SWEEP, Spell.STORM] and not freeze_used and until_strike > WARNING[level]:
		# 每轮只短暂冻住一次，避免连续挥动让怪兽永远无法行动。
		frozen = 0.55
		freeze_used = true
	if level == 4 and shot.combo == 0:
		damage = mini(damage, hp - 1)
	if damage == 0:
		effect.emit(&"armor", p, 0)
		return
	damage = mini(damage, hp)
	hp -= damage
	effect.emit(&"dragon" if shot.combo == 2 else (&"fusion" if shot.combo else &"hit"), p, damage)
	if hp == 0:
		finished = true
		effect.emit(&"win", p, 0)

func _warn() -> void:
	targets = 3 if level in [2, 3] or (level == 4 and strike_no % 3 == 2) else 1 << (strike_no % 2)
	if hearts[0] == 0: targets = 2
	if hearts[1] == 0: targets = 1
	effect.emit(&"warn", -1, 0)

func _strike() -> void:
	for p in 2:
		if (targets & (1 << p)) == 0 or hearts[p] == 0: continue
		if guard[p] > 0:
			effect.emit(&"block", p, 0)
		else:
			hearts[p] = maxi(0, hearts[p] - (2 if level in [2, 4] else 1))
			effect.emit(&"hurt", p, hearts[p])
			if hearts[p] == 0: cancel()
	targets = 0
	strike_no += 1
	until_strike = PERIOD[level]
	frozen = 0
	freeze_used = false
	if hearts[0] + hearts[1] == 0:
		finished = true
		effect.emit(&"lose", -1, 0)

func tick(delta: float) -> void:
	if finished: return
	elapsed += delta
	for p in 2:
		guard[p] = maxf(0, guard[p] - delta)
		cooldown[p] = maxf(0, cooldown[p] - delta)
	for shot in shots: shot.age += delta
	while not shots.is_empty() and shots[0].age >= FLIGHT:
		_impact(shots.pop_front())
		if finished: return
	if frozen > 0:
		frozen = maxf(0,frozen-delta)
		return
	var before := until_strike
	until_strike -= delta
	if before > WARNING[level] and until_strike <= WARNING[level]: _warn()
	if until_strike <= 0: _strike()
