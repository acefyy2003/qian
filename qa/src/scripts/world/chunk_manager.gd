class_name ChunkManager
extends Node2D
## 世界道具分块加载：只实例化玩家附近区块的路灯、树木、杂物。

const CHUNK := 640.0
const VIEW_RADIUS := 2
const KEEP_RADIUS := 3

const TEXTURES := {
	"tree_1": "res://assets/art/tree_1.png",
	"tree_2": "res://assets/art/tree_2.png",
	"tree_pine": "res://assets/art/tree_pine.png",
	"tree_palm": "res://assets/art/tree_palm.png",
	"lamp": "res://assets/art/lamp.png",
	"bench": "res://assets/art/bench.png",
	"bin": "res://assets/art/bin.png",
	"crate": "res://assets/art/crate.png",
	"container": "res://assets/art/container.png",
	"dumpster": "res://assets/art/dumpster.png",
	"hydrant": "res://assets/art/hydrant.png",
	"cone": "res://assets/art/cone.png",
	"traffic_light": "res://assets/art/traffic_light.png",
	"bus_stop": "res://assets/art/bus_stop.png",
	"fountain": "res://assets/art/fountain.png",
	"statue": "res://assets/art/statue.png",
	"barrier": "res://assets/art/barrier.png",
}

var city: CityData
var player: Node2D
var night_factor := 0.0
var _buckets: Dictionary = {}
var _active: Dictionary = {}
var _tex_cache: Dictionary = {}
var _glows: Array = []
var _timer := 0.0
var _last_chunk := Vector2i(999999, 999999)


func setup(c: CityData, follow: Node2D) -> void:
	city = c
	player = follow
	add_to_group("chunk_manager")
	y_sort_enabled = true
	for key in TEXTURES.keys():
		_tex_cache[key] = load(TEXTURES[key])
	for p in c.props:
		var pos: Vector2 = p["pos"]
		var key := _chunk_of(pos)
		if not _buckets.has(key):
			_buckets[key] = []
		_buckets[key].append(p)
	_refresh(true)


func _chunk_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CHUNK), floori(pos.y / CHUNK))


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or player == null:
		return
	_timer = 0.3
	var key := _chunk_of(player.global_position)
	if key != _last_chunk:
		_last_chunk = key
		_refresh()


func _refresh(initial: bool = false) -> void:
	if player == null:
		return
	var center := _chunk_of(player.global_position)
	for dy in range(-KEEP_RADIUS, KEEP_RADIUS + 1):
		for dx in range(-KEEP_RADIUS, KEEP_RADIUS + 1):
			var key := center + Vector2i(dx, dy)
			var dist := maxi(absi(dx), absi(dy))
			if dist <= VIEW_RADIUS:
				if not _active.has(key):
					_spawn_chunk(key)
			elif _active.has(key) and dist > KEEP_RADIUS:
				_despawn_chunk(key)
	for key in _active.keys():
		var d := maxi(absi(key.x - center.x), absi(key.y - center.y))
		if d > KEEP_RADIUS:
			_despawn_chunk(key)


func _spawn_chunk(key: Vector2i) -> void:
	var node := Node2D.new()
	node.name = "chunk_%d_%d" % [key.x, key.y]
	add_child(node)
	for p in _buckets.get(key, []):
		_add_prop(node, p)
	_active[key] = node


func _despawn_chunk(key: Vector2i) -> void:
	var node: Node2D = _active.get(key)
	if node != null:
		node.queue_free()
	_active.erase(key)


func _add_prop(parent: Node2D, p: Dictionary) -> void:
	var kind := str(p["kind"])
	var pos: Vector2 = p["pos"]
	if kind == "lamp":
		var s := Sprite2D.new()
		s.texture = _tex_cache["lamp"]
		s.position = pos
		s.rotation = 0.0
		parent.add_child(s)
		var glow := Sprite2D.new()
		glow.texture = preload("res://assets/art/glow.png")
		glow.position = pos + Vector2(0, -26)
		glow.scale = Vector2(1.6, 1.6)
		glow.modulate = Color(1.0, 0.86, 0.55, 0.0)
		Effects.make_additive(glow)
		glow.z_index = 1
		parent.add_child(glow)
		_glows.append(glow)
		return
	var tex: Texture2D = _tex_cache.get(kind)
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.position = pos
	sp.rotation = float(p.get("rot", 0.0))
	parent.add_child(sp)


func set_night(factor: float) -> void:
	var v := clampf(factor, 0.0, 1.0)
	if absf(v - night_factor) < 0.01:
		return
	night_factor = v
	var alpha := 0.0
	if night_factor > 0.45:
		alpha = (night_factor - 0.45) / 0.55 * 0.68
	for g in _glows:
		if is_instance_valid(g):
			g.modulate.a = alpha
			g.scale = Vector2(1.8, 1.8) if alpha > 0.01 else Vector2(1.6, 1.6)


func total_props() -> int:
	return city.props.size() if city else 0
