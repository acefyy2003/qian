class_name CityBuilder
extends Node2D
## 构建城市实体：地面 TileMapLayer、建筑、碰撞、分块道具。

const TILES_PATH := "res://assets/art/kit/tiles/city_tileset.png"
const BUILDING_SCRIPT := preload("res://scripts/world/building_node.gd")
const ATLAS_COLS := 16
## 旧 28 个 tile id → 新图集坐标（16 列 × 10 行）。
const TILE_ATLAS := [
	Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(8, 3),
	Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3),
	Vector2i(0, 0), Vector2i(1, 0), Vector2i(4, 0), Vector2i(6, 0),
	Vector2i(11, 0), Vector2i(10, 0), Vector2i(13, 1), Vector2i(2, 2),
	Vector2i(0, 4), Vector2i(1, 4), Vector2i(12, 3), Vector2i(14, 4),
	Vector2i(10, 3), Vector2i(8, 0), Vector2i(9, 0), Vector2i(1, 1),
	Vector2i(14, 0), Vector2i(7, 3), Vector2i(3, 2), Vector2i(3, 3),
]

var city: CityData
var ground: TileMapLayer
var building_root: Node2D
var collision: StaticBody2D
var chunks: ChunkManager
var _buildings: Array = []


func build(c: CityData, follow: Node2D, ysort_parent: Node2D) -> void:
	city = c
	name = "City"
	add_to_group("city")
	_build_ground()
	_build_buildings()
	_build_collision()
	chunks = ChunkManager.new()
	chunks.name = "Props"
	ysort_parent.add_child(chunks)
	chunks.setup(c, follow)
	Loc.language_changed.connect(_on_language_changed)


func _build_ground() -> void:
	ground = TileMapLayer.new()
	ground.name = "Ground"
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	var src := TileSetAtlasSource.new()
	src.texture = load(TILES_PATH)
	src.texture_region_size = Vector2i(32, 32)
	var cols := src.texture.get_width() / 32
	var rows := src.texture.get_height() / 32
	for row in rows:
		for col in cols:
			src.create_tile(Vector2i(col, row))
	ts.add_source(src, 0)
	ground.tile_set = ts
	ground.z_index = -10
	add_child(ground)
	for y in city.h:
		for x in city.w:
			var id := city.get_tile(x, y)
			if id < 0 or id >= TILE_ATLAS.size():
				continue
			ground.set_cell(Vector2i(x, y), 0, TILE_ATLAS[id])


func _build_buildings() -> void:
	building_root = Node2D.new()
	building_root.name = "Buildings"
	building_root.z_index = -2
	add_child(building_root)
	for b in city.buildings:
		var node = BUILDING_SCRIPT.new()
		var data: Dictionary = b.duplicate()
		if str(b.get("poi", "")) != "":
			var pid := str(b["poi"])
			if city.pois.has(pid):
				data["label"] = Loc.t(str(city.pois[pid]["name"]))
		node.setup(data)
		building_root.add_child(node)
		_buildings.append(node)


func _build_collision() -> void:
	collision = StaticBody2D.new()
	collision.name = "Collision"
	collision.collision_layer = 1
	collision.collision_mask = 0
	add_child(collision)
	for b in city.buildings:
		var r: Rect2 = b["rect"]
		_add_rect_shape(r.grow(-3.0))
	for wr in city.water_rects:
		_add_rect_shape(wr)
	# 世界边界
	var b := city.bounds
	_add_rect_shape(Rect2(-64, -64, b.size.x + 128, 64))
	_add_rect_shape(Rect2(-64, b.size.y - 32, b.size.x + 128, 64))
	_add_rect_shape(Rect2(-64, 0, 64, b.size.y))
	_add_rect_shape(Rect2(b.size.x - 32, 0, 64, b.size.y))


func _add_rect_shape(r: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = r.position + r.size * 0.5
	collision.add_child(cs)


func _on_language_changed(_lang: String) -> void:
	for node in _buildings:
		if not is_instance_valid(node):
			continue
		var pid := str(node.data.get("poi", ""))
		if pid != "" and city.pois.has(pid):
			node.data["label"] = Loc.t(str(city.pois[pid]["name"]))
			node.queue_redraw()


func is_blocked(world_pos: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var params := PhysicsPointQueryParameters2D.new()
	params.position = world_pos
	params.collision_mask = 1
	var hits := space.intersect_point(params, 1)
	return not hits.is_empty()
