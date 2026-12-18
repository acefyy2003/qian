class_name CityBuilder
extends Node2D
## 构建城市实体：地面 TileMapLayer、建筑（屋顶/南立面 tile 化 + 程序绘制回退）、碰撞、分块道具。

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

## 建筑 2A 用到的 tile 名称 → 图集坐标（与 city_tileset.index.txt 一致）。
const TILE_COORDS := {
	"awning_stripe_a": Vector2i(13, 8), "column": Vector2i(15, 8),
	"door_double_glass": Vector2i(6, 9), "roof_billboard": Vector2i(11, 6),
	"roof_conc_a": Vector2i(0, 5), "roof_conc_b": Vector2i(1, 5), "roof_corner_ne": Vector2i(13, 5),
	"roof_corner_nw": Vector2i(12, 5), "roof_corner_se": Vector2i(15, 5),
	"roof_corner_sw": Vector2i(14, 5), "roof_drain": Vector2i(15, 6), "roof_edge_e": Vector2i(11, 5),
	"roof_edge_n": Vector2i(8, 5), "roof_edge_s": Vector2i(9, 5), "roof_edge_w": Vector2i(10, 5),
	"roof_gravel_a": Vector2i(7, 5), "roof_hatch": Vector2i(1, 6), "roof_metal_a": Vector2i(3, 5),
	"roof_metal_b": Vector2i(4, 5), "roof_patch": Vector2i(14, 6), "roof_pipe_h": Vector2i(6, 6),
	"roof_pipe_v": Vector2i(7, 6), "roof_stain_a": Vector2i(4, 6), "roof_stain_b": Vector2i(5, 6),
	"roof_tank": Vector2i(3, 6), "roof_tar_a": Vector2i(5, 5), "roof_tar_b": Vector2i(6, 5),
	"roof_vent": Vector2i(2, 6), "shop_neon_cyan": Vector2i(5, 9), "shop_neon_red": Vector2i(4, 9),
	"skylight": Vector2i(0, 6), "solar_a": Vector2i(8, 6), "solar_b": Vector2i(9, 6),
	"wall_awning_cyan": Vector2i(13, 7), "wall_awning_red": Vector2i(12, 7),
	"wall_balcony": Vector2i(3, 8), "wall_brick_door": Vector2i(3, 7),
	"wall_brick_plain": Vector2i(0, 7), "wall_brick_window": Vector2i(1, 7),
	"wall_brick_window_lit": Vector2i(2, 7), "wall_conc_plain": Vector2i(4, 7),
	"wall_conc_window": Vector2i(5, 7), "wall_conc_window_lit": Vector2i(6, 7),
	"wall_door_garage": Vector2i(10, 8), "wall_door_metal": Vector2i(9, 8),
	"wall_graffiti_a": Vector2i(1, 8), "wall_graffiti_b": Vector2i(2, 8),
	"wall_light": Vector2i(8, 8), "wall_marquee": Vector2i(10, 9), "wall_meter": Vector2i(7, 8),
	"wall_office_door": Vector2i(10, 7), "wall_office_glass": Vector2i(8, 7),
	"wall_office_glass_lit": Vector2i(9, 7), "wall_pipe_v": Vector2i(6, 8),
	"wall_shop_glass": Vector2i(11, 7), "wall_shop_shutter": Vector2i(9, 9),
	"wall_shop_sign": Vector2i(11, 8), "wall_sign_blank": Vector2i(14, 7),
	"wall_trim": Vector2i(15, 7), "wall_vent": Vector2i(0, 8), "wall_window_shut": Vector2i(4, 8),
}

const LIT_MAP := {
	"wall_brick_window": "wall_brick_window_lit",
	"wall_conc_window": "wall_conc_window_lit",
	"wall_office_glass": "wall_office_glass_lit",
}

var city: CityData
var ground: TileMapLayer
var roof_layer: TileMapLayer
var facade_layer: TileMapLayer
var building_root: Node2D
var collision: StaticBody2D
var chunks: ChunkManager
var _buildings: Array = []
var _facade_night_cells: Array = []
var _night_on := false
var _shadow_night := -1.0


func _process(_delta: float) -> void:
	var nf := Game.night_factor
	if absf(nf - _shadow_night) > 0.02:
		_shadow_night = nf
		for node in _buildings:
			if is_instance_valid(node):
				node.set_night_factor(nf)
		_apply_ground_lift(nf)


## 夜间地面分层提亮：路面/人行道/植被统一按加权值轻微提亮，屋顶与立面不参与。
func _apply_ground_lift(nf: float) -> void:
	if ground == null:
		return
	var night_cfg: Dictionary = Data.building_style.get("night", {})
	var road := float(night_cfg.get("ground_lift_road", 1.08))
	var sidewalk := float(night_cfg.get("ground_lift_sidewalk", 1.05))
	var veg := float(night_cfg.get("ground_lift_vegetation", 1.04))
	var lift := lerpf(1.0, (road * 2.0 + sidewalk * 2.0 + veg) / 5.0, clampf(nf, 0.0, 1.0))
	ground.modulate = Color(lift, lift, lift, 1.0)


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


func _make_tileset() -> TileSet:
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
	return ts


func _build_ground() -> void:
	ground = TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = _make_tileset()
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
	building_root.z_index = -1
	add_child(building_root)
	var style_data: Dictionary = Data.building_style
	var styled := not style_data.is_empty() and not (style_data.get("styles", {}) as Dictionary).is_empty()
	if styled:
		roof_layer = TileMapLayer.new()
		roof_layer.name = "Roof"
		roof_layer.tile_set = ground.tile_set
		roof_layer.z_index = -3
		add_child(roof_layer)
		facade_layer = TileMapLayer.new()
		facade_layer.name = "Facade"
		facade_layer.tile_set = ground.tile_set
		facade_layer.z_index = -2
		add_child(facade_layer)
	for b in city.buildings:
		var data: Dictionary = b.duplicate()
		var pid := str(b.get("poi", ""))
		if pid != "" and city.pois.has(pid):
			data["label_key"] = str(city.pois[pid]["name"])
			data["poi_type"] = str(city.pois[pid].get("type", ""))
		if styled and _try_build_art(b, data):
			data["tile_art"] = true
		var node = BUILDING_SCRIPT.new()
		node.setup(data)
		building_root.add_child(node)
		_buildings.append(node)
	set_night(Game.night_factor)


func _try_build_art(b: Dictionary, data: Dictionary) -> bool:
	var bs: Dictionary = Data.building_style
	var styles: Dictionary = bs.get("styles", {})
	var style := str(b.get("style", "oldtown"))
	var pid := str(b.get("poi", ""))
	var enabled := false
	if pid != "" and bool(bs.get("apply_to_poi", false)):
		enabled = true
	elif (bs.get("enabled_districts", []) as Array).has(style):
		enabled = true
	if not enabled or not styles.has(style):
		return false
	var r: Rect2i = b.get("tile_rect", Rect2i())
	if r.size.x < 2 or r.size.y < 2:
		return false
	var spec: Dictionary = styles[style]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b.get("seed", 1))
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x - 1
	var fy := r.end.y - 1
	var roof_bottom := fy - 1
	var roof_fill: Array = spec.get("roof_fill", ["roof_tar_a"])
	var edges: Array = spec.get("roof_edge", [])
	var corners: Array = spec.get("roof_corner", [])

	# 屋顶包边与四角
	if corners.size() >= 4:
		_cell(roof_layer, x0, y0, str(corners[0]))
		_cell(roof_layer, x1, y0, str(corners[1]))
		_cell(roof_layer, x0, roof_bottom, str(corners[2]))
		_cell(roof_layer, x1, roof_bottom, str(corners[3]))
	if edges.size() >= 4:
		for x in range(x0 + 1, x1):
			_cell(roof_layer, x, y0, str(edges[0]))
			if roof_bottom != y0:
				_cell(roof_layer, x, roof_bottom, str(edges[1]))
		for y in range(y0 + 1, roof_bottom):
			_cell(roof_layer, x0, y, str(edges[2]))
			_cell(roof_layer, x1, y, str(edges[3]))

	# 屋顶填充
	for y in range(y0 + 1, roof_bottom):
		for x in range(x0 + 1, x1):
			_cell(roof_layer, x, y, str(roof_fill[rng.randi() % roof_fill.size()]))

	# 屋顶细节
	var details: Array = bs.get("roof_details", [])
	var max_details := int(bs.get("max_roof_details", 6))
	var density := float(bs.get("roof_detail_density", 0.12))
	var used := 0
	var counts := {}
	if not details.is_empty() and x1 - x0 > 2 and roof_bottom - y0 > 1:
		for y in range(y0 + 1, roof_bottom):
			for x in range(x0 + 1, x1):
				if used >= max_details:
					break
				if rng.randf() >= density:
					continue
				var pick := str(details[rng.randi() % details.size()])
				if int(counts.get(pick, 0)) >= 2:
					continue
				counts[pick] = int(counts.get(pick, 0)) + 1
				_cell(roof_layer, x, y, pick)
				used += 1

	# 南立面
	var facade: Array = spec.get("facade", [])
	if pid != "":
		var poi_type := str(data.get("poi_type", ""))
		var pf: Array = (bs.get("poi_facade", {}) as Dictionary).get(poi_type, [])
		if not pf.is_empty():
			facade = pf
	if facade.is_empty():
		facade = ["wall_conc_plain"]
	var door_tile := ""
	for name in facade:
		if str(name).contains("door") or str(name).contains("glass"):
			door_tile = str(name)
			break
	var center_x := x0 + int(r.size.x / 2)
	for x in range(x0, x1 + 1):
		var pick_name := str(facade[rng.randi() % facade.size()])
		if x == center_x and door_tile != "":
			pick_name = door_tile
		_cell(facade_layer, x, fy, pick_name)
		if LIT_MAP.has(pick_name):
			_facade_night_cells.append({"cell": Vector2i(x, fy), "day": pick_name,
				"night": str(LIT_MAP[pick_name])})

	# 立面细节（不遮挡门与招牌带）
	var fd: Array = spec.get("facade_details", [])
	if not fd.is_empty() and x1 - x0 >= 4:
		for i in 2:
			var dx := x0 + 1 + rng.randi() % maxi(1, x1 - x0 - 1)
			if dx == center_x:
				continue
			_cell(facade_layer, dx, fy, str(fd[rng.randi() % fd.size()]))
	return true


func _cell(layer: TileMapLayer, x: int, y: int, name: String) -> void:
	if layer == null or not TILE_COORDS.has(name):
		return
	layer.set_cell(Vector2i(x, y), 0, TILE_COORDS[name])


## 夜间亮窗：只跨越阈值时替换立面 cell，不重建整座城市。
func set_night(factor: float) -> void:
	var threshold := float(Data.building_style.get("night_window_threshold", 0.45))
	var on := factor >= threshold
	if on == _night_on:
		return
	_night_on = on
	for e in _facade_night_cells:
		var cell: Vector2i = e["cell"]
		_cell(facade_layer, cell.x, cell.y, str(e["night"] if on else e["day"]))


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
		var node_data: Dictionary = node.data
		var pid := str(node_data.get("poi", ""))
		if pid != "" and city.pois.has(pid):
			node_data["label_key"] = str(city.pois[pid]["name"])
			node.queue_redraw()


func is_blocked(world_pos: Vector2) -> bool:
	var space := get_world_2d().direct_space_state
	var params := PhysicsPointQueryParameters2D.new()
	params.position = world_pos
	params.collision_mask = 1
	var hits := space.intersect_point(params, 1)
	return not hits.is_empty()
