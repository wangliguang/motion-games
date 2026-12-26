## 海面和短暂的果汁印迹。保留场景的原始节点接口。
class_name WoodBackground
extends Node2D

@export var slicer_path: NodePath

const TEXTURE_DIR: String = "res://games/fruit/assets/textures/"

var _splatters: Array[Dictionary] = []
var _splatter_textures: Array[Texture2D] = []
const SEA := preload("res://games/fruit/assets/textures/sea.png")
@onready var game: FruitSlicer = get_node(slicer_path)
var clock := 0.0

func _ready() -> void:
	for i in 6:
		_splatter_textures.append(load(TEXTURE_DIR + "splatter_%d.png" % i) as Texture2D)
	var slicer: FruitSlicer = get_node_or_null(slicer_path) as FruitSlicer
	if slicer != null:
		slicer.splatter_created.connect(_on_splatter_created)
		slicer.run_started.connect(_on_run_started)
		slicer.run_aborted.connect(_on_run_started)

func _process(delta: float) -> void:
	if game.is_paused():
		return
	clock += delta
	for i in range(_splatters.size() - 1, -1, -1):
		var decal: Dictionary = _splatters[i]
		decal["life"] = (decal["life"] as float) - delta
		if (decal["life"] as float) <= 0.0:
			_splatters.remove_at(i)
	queue_redraw()

func _on_run_started() -> void:
	_splatters.clear()
	queue_redraw()

func _on_splatter_created(pos: Vector2, color: Color, scale: float) -> void:
	if _splatters.size() > 26:
		_splatters.remove_at(0)
	_splatters.append({
		"pos": pos,
		"color": color,
		"scale": scale,
		"angle": randf_range(0.0, TAU),
		"tex": randi_range(0, _splatter_textures.size() - 1),
		"life": 0.65,
		"max_life": 0.65,
	})
	queue_redraw()

func _draw() -> void:
	var viewport: Vector2 = get_viewport_rect().size
	draw_texture_rect(SEA, Rect2(Vector2.ZERO, viewport), false)
	if not game.reduced_motion:
		for i in 24:
			var x := fmod(i * 239.0 + clock * 18.0, viewport.x)
			var y := viewport.y * (0.83 + 0.14 * fmod(0.381 * i, 1.0))
			var glint := maxf(0.0, sin(i + clock * 2.6))
			draw_line(Vector2(x, y), Vector2(x + 44 * glint, y), Color(1, 1, 1, glint * 0.8), 3, true)
	for decal in _splatters:
		var tex: Texture2D = _splatter_textures[decal["tex"] as int]
		if tex == null:
			continue
		var life: float = clampf((decal["life"] as float) / (decal["max_life"] as float), 0.0, 1.0)
		var alpha: float = minf(1.0, life * 1.6) * 0.35
		var col: Color = decal["color"] as Color
		var modulate: Color = Color(col.r, col.g, col.b, alpha)
		FruitVisuals.draw_sprite(self, tex, decal["pos"] as Vector2, 135.0 * (decal["scale"] as float), decal["angle"] as float, false, modulate)
