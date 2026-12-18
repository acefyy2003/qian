class_name Interior
extends Node2D
## 室内样板（v0.1.5）：interior_tileset 导入 + 12×8 安全屋、碰撞、门/床数据。
## 只做 1 个安全屋样板，不生成商店/医院/仓库/夜店室内。

const TILESET_PNG := "res://assets/art/kit/tiles/interior_tileset.png"
const INDEX_TXT := "res://assets/art/kit/tiles/interior_tileset.index.txt"

## 需要物理碰撞的 tile 名（墙、家具）；地板/地毯/贴花可走。
const SOLID_PREFIX := ["wall_", "counter_", "door_frame", "struct_"]
const SOLID_NAMES := ["prop_bed", "prop_table", "prop_table_round", "prop_chair", "prop_sofa",
	"prop_desk", "prop_lockers", "prop_shelf_small", "prop_fridge_a", "prop_freezer_a",
	"rack_warehouse", "crate_stack", "prop_crate", "prop_barrel", "shelf_a", "shelf_b", "shelf_wall"]

var id := ""
var style: Dictionary = {}
var room_rect := Rect2()
var spawn_pos := Vector2.ZERO
var door_pos := Vector2.ZERO
var bed_pos := Vector2.ZERO
var width := 12
var height := 8
var tile_px := 32

var _index: Dictionary = {}
var _floor: TileMapLayer
var _props: TileMapLayer
var _tileset: TileSet
var _source: TileSetAtlasSource


func setup(st: Dictionary) -> void:
	style = st
	id = str(st.get("name_key", "")).get_file()
	width = int(st.get("width", 12))
	height = int(st.get("height", 8))
	tile_px = int(st.get("tile", 32))
	var origin: Array = st.get("origin", [12000, 12000])
	position = Vector2(float(origin[0]), float(origin[1]))
	room_rect = Rect2(position, Vector2(width, height) * float(tile_px))
	_load_index()
	_build_tileset()
	_paint()
	_calc_points()
	_add_backdrop()


func _load_index() -> void:
	_index.clear()
	if not FileAccess.file_exists(INDEX_TXT):
		push_warning("室内 tileset 索引缺失: " + INDEX_TXT + "（使用内置回退）")
		_index = _fallback_tiles()
		return
	var f := FileAccess.open(INDEX_TXT, FileAccess.READ)
	if f == null:
		_index = _fallback_tiles()
		return
	var re := RegEx.new()
	re.compile("\\((\\d+),(\\d+)\\)\\s+(\\S+)")
	while not f.eof_reached():
		var line := f.get_line()
		var m := re.search(line)
		if m:
			_index[m.get_string(3)] = Vector2i(int(m.get_string(1)), int(m.get_string(2)))
	f.close()
	if _index.is_empty():
		push_warning("室内 tileset 索引为空: " + INDEX_TXT + "（使用内置回退）")
		_index = _fallback_tiles()


## 兜底：导出包若漏带索引 txt，仍能绘制安全屋所需 19 格，避免空黑无碰撞（复验 P1）。
func _fallback_tiles() -> Dictionary:
	return {
		"floor_wood_b": Vector2i(3, 0),
		"floor_carpet_a": Vector2i(7, 0),
		"wall_wainscot_n": Vector2i(12, 1),
		"wall_wainscot_e": Vector2i(13, 1),
		"wall_wainscot_s": Vector2i(14, 1),
		"wall_wainscot_w": Vector2i(15, 1),
		"wall_nw": Vector2i(4, 1),
		"wall_ne": Vector2i(5, 1),
		"wall_se": Vector2i(6, 1),
		"wall_sw": Vector2i(7, 1),
		"door_double": Vector2i(1, 2),
		"decal_mat": Vector2i(6, 6),
		"prop_bed": Vector2i(4, 4),
		"prop_table": Vector2i(0, 4),
		"prop_chair": Vector2i(2, 4),
		"prop_sofa": Vector2i(3, 4),
		"prop_fridge_a": Vector2i(12, 3),
		"prop_lockers": Vector2i(10, 4),
		"prop_shelf_small": Vector2i(13, 4),
	}


func _build_tileset() -> void:
	_tileset = TileSet.new()
	_tileset.tile_size = Vector2i(tile_px, tile_px)
	_tileset.add_physics_layer()
	_tileset.set_physics_layer_collision_layer(0, 1)
	_tileset.set_physics_layer_collision_mask(0, 0)
	_source = TileSetAtlasSource.new()
	_source.texture = load(TILESET_PNG)
	_source.texture_region_size = Vector2i(tile_px, tile_px)
	for coord in _index.values():
		var c: Vector2i = coord
		if not _source.has_tile(c):
			_source.create_tile(c)
	_tileset.add_source(_source, 0)
	_floor = TileMapLayer.new()
	_floor.name = "Floor"
	_floor.tile_set = _tileset
	_floor.z_index = 0
	add_child(_floor)
	_props = TileMapLayer.new()
	_props.name = "Props"
	_props.tile_set = _tileset
	_props.z_index = 2
	add_child(_props)


func _solid(tile_name: String) -> bool:
	if tile_name in SOLID_NAMES:
		return true
	for p in SOLID_PREFIX:
		if tile_name.begins_with(str(p)):
			return true
	return false


func _cell(tile_name: String, cx: int, cy: int, solid: bool) -> void:
	var coord: Vector2i = _index.get(tile_name, Vector2i(-1, -1))
	if coord.x < 0:
		return
	var layer := _props if solid else _floor
	layer.set_cell(Vector2i(cx, cy), 0, coord)
	if solid:
		var td := _source.get_tile_data(coord, 0)
		if td.get_collision_polygons_count(0) == 0:
			td.add_collision_polygon(0)
			var h := float(tile_px) * 0.5
			td.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]))


func _paint() -> void:
	var floor_name := str(style.get("floor", "floor_wood_b"))
	for y in height:
		for x in width:
			_cell(floor_name, x, y, false)
	# 地毯（可走）
	for y in range(3, 5):
		for x in range(4, 8):
			_cell(str(style.get("floor_alt", "floor_carpet_a")), x, y, false)
	# 四周墙：角/边
	for x in width:
		_cell(str(style.get("wall_n", "wall_n")), x, 0, true)
		_cell(str(style.get("wall_s", "wall_s")), x, height - 1, true)
	for y in range(1, height - 1):
		_cell(str(style.get("wall_w", "wall_w")), 0, y, true)
		_cell(str(style.get("wall_e", "wall_e")), width - 1, y, true)
	_cell(str(style.get("corner_nw", "wall_nw")), 0, 0, true)
	_cell(str(style.get("corner_ne", "wall_ne")), width - 1, 0, true)
	_cell(str(style.get("corner_se", "wall_se")), width - 1, height - 1, true)
	_cell(str(style.get("corner_sw", "wall_sw")), 0, height - 1, true)
	# 南侧双开门（可走，不加碰撞）
	var door_cells: Array = style.get("door_cells", [5, 6])
	for dx in door_cells:
		var col := int(dx)
		_props.set_cell(Vector2i(col, height - 1), 0,
			_index.get(str(style.get("door", "door_double")), Vector2i(5, 2)))
		_cell(str(style.get("mat", "decal_mat")), col, height - 2, false)
	# 床（2×2）+ 家具
	var bed_cell: Array = style.get("bed_cell", [1, 1])
	var bed_size: Array = style.get("bed_size", [2, 2])
	var bed_tile := str(style.get("bed", "prop_bed"))
	for y in int(bed_size[1]):
		for x in int(bed_size[0]):
			_cell(bed_tile, int(bed_cell[0]) + x, int(bed_cell[1]) + y, true)
	for cell in (style.get("table", []) as Array):
		_cell("prop_table", int(cell[0]), int(cell[1]), true)
	var chair: Array = style.get("chair", [6, 4])
	_cell("prop_chair", int(chair[0]), int(chair[1]), true)
	var fridge: Array = style.get("fridge", [10, 1])
	_cell("prop_fridge_a", int(fridge[0]), int(fridge[1]), true)
	for cell2 in (style.get("sofa", []) as Array):
		_cell("prop_sofa", int(cell2[0]), int(cell2[1]), true)
	var lockers: Array = style.get("lockers", [4, 1])
	_cell("prop_lockers", int(lockers[0]), int(lockers[1]), true)
	var shelf: Array = style.get("shelf", [3, 1])
	_cell("prop_shelf_small", int(shelf[0]), int(shelf[1]), true)


func _calc_points() -> void:
	var tp := float(tile_px)
	var door_cells: Array = style.get("door_cells", [5, 6])
	var dc := float(int(door_cells[0]))
	door_pos = position + Vector2((dc + float(door_cells.size()) * 0.5) * tp, (float(height) - 0.5) * tp)
	spawn_pos = position + Vector2((dc + 0.5) * tp, (float(height) - 1.5) * tp)
	var bed_cell: Array = style.get("bed_cell", [1, 1])
	var bed_size: Array = style.get("bed_size", [2, 2])
	bed_pos = position + Vector2(
		(float(bed_cell[0]) + float(bed_size[0]) * 0.5) * tp,
		(float(bed_cell[1]) + float(bed_size[1]) * 0.5) * tp)


## 房间外深色底：避免相机夹取时看到城市远景。
func _add_backdrop() -> void:
	var poly := Polygon2D.new()
	var pad := 720.0
	var w := float(width) * float(tile_px)
	var h := float(height) * float(tile_px)
	poly.polygon = PackedVector2Array([
		Vector2(-pad, -pad), Vector2(w + pad, -pad), Vector2(w + pad, h + pad), Vector2(-pad, h + pad)])
	poly.color = Color(0.035, 0.04, 0.05, 1.0)
	poly.z_index = -2
	add_child(poly)


func is_inside(pos: Vector2) -> bool:
	return room_rect.grow(4.0).has_point(pos)


func minimap_data() -> Dictionary:
	return {"rect": room_rect, "door": door_pos, "bed": bed_pos}
