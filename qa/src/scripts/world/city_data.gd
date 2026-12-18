class_name CityData
extends RefCounted
## 依据 data/city.json 确定性生成城市：地块、道路、街区、建筑、POI、路灯、行人点。

const TILE_SIZE := 32
const TILE := {
	"grass": 0, "grass2": 1, "grass3": 2, "path": 3, "sidewalk": 4, "sidewalk2": 5,
	"plaza": 6, "plaza2": 7, "asphalt": 8, "asphalt2": 9, "lane_v": 10, "lane_h": 11,
	"crosswalk_v": 12, "crosswalk_h": 13, "parking": 14, "concrete": 15,
	"water": 16, "water2": 17, "sand": 18, "dock": 19, "dirt": 20,
	"road_side_v": 21, "road_side_h": 22, "oil": 23, "manhole": 24, "grass_dark": 25,
	"sidewalk_dark": 26, "plaza_dark": 27,
}

const STYLE_NAMES := {
	"oldtown": "district.oldtown", "downtown": "district.downtown",
	"residential": "district.residential", "neon": "district.neon", "docks": "district.docks",
}

const POI_SIGN := {
	"safehouse": Color(0.32, 0.82, 0.86), "gunshop": Color(0.95, 0.6, 0.25),
	"shop": Color(0.45, 0.83, 0.48), "hospital": Color(0.9, 0.35, 0.35),
	"club": Color(0.9, 0.35, 0.78), "cafe": Color(0.94, 0.73, 0.35),
	"police": Color(0.36, 0.56, 0.93), "warehouse": Color(0.68, 0.7, 0.62),
	"pier": Color(0.4, 0.75, 0.73), "garage": Color(0.93, 0.82, 0.36),
	"gas": Color(0.52, 0.85, 0.5), "pawn": Color(0.68, 0.5, 0.9),
	"construction": Color(0.92, 0.63, 0.28), "food": Color(0.96, 0.58, 0.42),
}

var w := 240
var h := 240
var tile_size := 32
var road_width := 5
var sidewalk_width := 2
var roads_v: Array = []
var roads_h: Array = []
var grid := PackedByteArray()
var blocks: Array = []
var buildings: Array = []
var pois: Dictionary = {}
var parks: Array = []
var lamps: Array = []
var props: Array = []
var ped_points: Array = []
var intersections: Array = []
var parked_spots: Array = []
var water_rects: Array = []
var bounds := Rect2()
var spawn_pos := Vector2.ZERO
var map_texture: ImageTexture
var styles: Array = []
var palettes: Dictionary = {}
var land_h := 240
var grid_xs: Array = []
var grid_ys: Array = []
var lane_offset := 34.0


static func build(json: Dictionary) -> CityData:
	var c := CityData.new()
	c._generate(json)
	return c


func _generate(json: Dictionary) -> void:
	var size_arr: Array = json.get("size", [240, 240])
	w = int(size_arr[0])
	h = int(size_arr[1])
	road_width = int(json.get("road_width", 5))
	sidewalk_width = int(json.get("sidewalk_width", 2))
	roads_v = json.get("roads_v", [])
	roads_h = json.get("roads_h", [])
	styles = json.get("districts", [])
	palettes = json.get("palettes", {})
	land_h = int(json.get("land_height", h))
	bounds = Rect2(0, 0, w * tile_size, h * tile_size)

	grid.resize(w * h)
	for i in grid.size():
		grid[i] = TILE["grass"]

	_fill_base()
	_fill_roads()
	_fill_sidewalks()
	_collect_blocks()
	_fill_block_surfaces(json)
	_generate_parks(json)
	_generate_buildings(json)
	_generate_pois(json)
	_generate_props(json)
	_generate_water(json)
	_generate_spawn_points()
	_build_grid()
	_build_minimap()


# ------------------------------------------------------------------ 基础
func _in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func set_tile(x: int, y: int, id: int) -> void:
	if _in_bounds(x, y):
		grid[y * w + x] = id


func get_tile(x: int, y: int) -> int:
	if not _in_bounds(x, y):
		return -1
	return grid[y * w + x]


func style_at_tile(x: int, y: int) -> String:
	for d in styles:
		var r: Array = d.get("rect", [0, 0, w, h])
		if x >= int(r[0]) and y >= int(r[1]) and x < int(r[0]) + int(r[2]) and y < int(r[1]) + int(r[3]):
			return str(d.get("style", "oldtown"))
	return "oldtown"


func district_name_at(pos: Vector2) -> String:
	var st := style_at_tile(int(pos.x / tile_size), int(pos.y / tile_size))
	return Loc.t(STYLE_NAMES.get(st, "district.oldtown"))


func _hash2(x: int, y: int) -> int:
	var n := x * 374761393 + y * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	return absi(n ^ (n >> 16))


func _fill_base() -> void:
	for y in h:
		for x in w:
			var st := style_at_tile(x, y)
			var hv := _hash2(x, y) % 100
			var id := TILE["grass"]
			if st == "downtown":
				id = TILE["grass_dark"] if hv < 40 else TILE["grass"]
			elif st == "docks":
				id = TILE["dirt"] if hv < 55 else TILE["grass_dark"]
			elif st == "residential":
				id = TILE["grass2"] if hv < 55 else TILE["grass"]
			elif st == "neon":
				id = TILE["grass_dark"] if hv < 70 else TILE["grass"]
			elif hv < 40:
				id = TILE["grass2"]
			elif hv < 60:
				id = TILE["grass3"]
			set_tile(x, y, id)


func _fill_roads() -> void:
	for rx0 in roads_v:
		var rx := int(rx0)
		for y in h:
			for x in range(rx, rx + road_width):
				set_tile(x, y, TILE["asphalt"])
			set_tile(rx + int(road_width / 2.0), y, TILE["lane_v"])
	for ry0 in roads_h:
		var ry := int(ry0)
		for x in w:
			for y in range(ry, ry + road_width):
				set_tile(x, y, TILE["asphalt"])
			set_tile(x, ry + int(road_width / 2.0), TILE["lane_h"])
	# 交叉口与斑马线
	for rx0 in roads_v:
		for ry0 in roads_h:
			var rx := int(rx0)
			var ry := int(ry0)
			for y in range(ry, ry + road_width):
				for x in range(rx, rx + road_width):
					set_tile(x, y, TILE["asphalt2"] if _hash2(x, y) % 7 == 0 else TILE["asphalt"])
			for y in range(ry - 2, ry):
				for x in range(rx, rx + road_width):
					set_tile(x, y, TILE["crosswalk_v"])
			for y in range(ry + road_width, ry + road_width + 2):
				for x in range(rx, rx + road_width):
					set_tile(x, y, TILE["crosswalk_v"])
			for x in range(rx - 2, rx):
				for y in range(ry, ry + road_width):
					set_tile(x, y, TILE["crosswalk_h"])
			for x in range(rx + road_width, rx + road_width + 2):
				for y in range(ry, ry + road_width):
					set_tile(x, y, TILE["crosswalk_h"])
			intersections.append(Vector2((rx + road_width * 0.5) * tile_size, (ry + road_width * 0.5) * tile_size))


func _fill_sidewalks() -> void:
	var road_mask := PackedByteArray()
	road_mask.resize(w * h)
	for rx0 in roads_v:
		var rx := int(rx0)
		for y in h:
			for x in range(rx, rx + road_width):
				if x >= 0 and x < w:
					road_mask[y * w + x] = 1
	for ry0 in roads_h:
		var ry := int(ry0)
		for x in w:
			for y in range(ry, ry + road_width):
				if y >= 0 and y < h:
					road_mask[y * w + x] = 1
	var pad := sidewalk_width
	for y in h:
		for x in w:
			if road_mask[y * w + x] == 1:
				continue
			var near_road := false
			for oy in range(-pad, pad + 1):
				if near_road:
					break
				for ox in range(-pad, pad + 1):
					var nx := x + ox
					var ny := y + oy
					if nx < 0 or ny < 0 or nx >= w or ny >= h:
						continue
					if road_mask[ny * w + nx] == 1:
						near_road = true
						break
			if not near_road:
				continue
			var edge := false
			for oy in range(-pad, pad + 1):
				for ox in range(-pad, pad + 1):
					var nx2 := x + ox
					var ny2 := y + oy
					if nx2 < 0 or ny2 < 0 or nx2 >= w or ny2 >= h:
						continue
					if road_mask[ny2 * w + nx2] == 1 and (absi(ox) == pad or absi(oy) == pad):
						edge = true
			var id := TILE["sidewalk"]
			if edge and _hash2(x, y) % 5 == 0:
				id = TILE["sidewalk_dark"]
			elif _hash2(x, y) % 11 == 0:
				id = TILE["sidewalk2"]
			set_tile(x, y, id)


func _segments(roads: Array, total: int) -> Array:
	var segs: Array = []
	var prev := 0
	for r in roads:
		r = int(r)
		if r - prev >= 6:
			segs.append(Vector2i(prev, r - 1))
		prev = r + road_width
	if total - 1 - prev >= 6:
		segs.append(Vector2i(prev, total - 1))
	return segs


func _collect_blocks() -> void:
	var xs := _segments(roads_v, w)
	var ys := _segments(roads_h, h)
	for j in ys.size():
		for i in xs.size():
			var sx: Vector2i = xs[i]
			var sy: Vector2i = ys[j]
			var seg := Rect2i(sx.x, sy.y, sx.y - sx.x + 1, sy.y - sy.x + 1)
			var inset := sidewalk_width + 1
			var build := Rect2i(seg.position.x + inset, seg.position.y + inset,
				seg.size.x - inset * 2, seg.size.y - inset * 2)
			var max_y := mini(build.end.y, land_h) - build.position.y
			if max_y < 3:
				continue
			build.size.y = max_y
			blocks.append({
				"i": i, "j": j, "seg": seg, "rect": build,
				"style": style_at_tile(seg.get_center().x, seg.get_center().y),
			})


func block_by_index(i: int, j: int) -> Dictionary:
	for b in blocks:
		if int(b["i"]) == i and int(b["j"]) == j:
			return b
	return {}


func _park_at(i: int, j: int) -> Dictionary:
	for p in parks:
		var bi: Array = p.get("block", [-1, -1])
		if int(bi[0]) == i and int(bi[1]) == j:
			return p
	return {}


func _fill_block_surfaces(json: Dictionary) -> void:
	parks = json.get("parks", [])
	var parking_blocks: Array = json.get("parking", [])
	for b in blocks:
		var r: Rect2i = b["rect"]
		if r.size.x < 3 or r.size.y < 3:
			continue
		var st: String = b["style"]
		var is_park := not _park_at(int(b["i"]), int(b["j"])).is_empty()
		if is_park:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					set_tile(x, y, TILE["grass2"] if _hash2(x, y) % 3 else TILE["grass3"])
			continue
		var is_parking := false
		for pb in parking_blocks:
			if int(pb[0]) == int(b["i"]) and int(pb[1]) == int(b["j"]):
				is_parking = true
		if is_parking:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					set_tile(x, y, TILE["parking"])
			b["parking"] = true
			continue
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var hv := _hash2(x, y) % 100
				var id := TILE["concrete"]
				match st:
					"residential":
						id = TILE["grass2"] if hv < 55 else TILE["grass3"]
					"oldtown":
						id = TILE["plaza2"] if hv < 35 else (TILE["sidewalk2"] if hv < 70 else TILE["concrete"])
					"downtown":
						id = TILE["plaza"] if hv < 45 else (TILE["concrete"] if hv < 80 else TILE["plaza2"])
					"neon":
						id = TILE["plaza_dark"] if hv < 40 else (TILE["concrete"] if hv < 70 else TILE["sidewalk_dark"])
					"docks":
						id = TILE["concrete"] if hv < 50 else (TILE["dirt"] if hv < 80 else TILE["asphalt2"])
					_:
						id = TILE["sidewalk2"] if hv < 40 else TILE["concrete"]
				set_tile(x, y, id)


# ------------------------------------------------------------------ 建筑
func _palette(style: String) -> Array:
	var p: Array = palettes.get(style, palettes.get("oldtown", ["#7d5446"]))
	return p


func _add_building(tile_rect: Rect2i, style: String, rng: RandomNumberGenerator, poi: String = "", sign_color: Color = Color(0, 0, 0, 0)) -> Dictionary:
	var pal := _palette(style)
	var col: Color = Color.html(str(pal[rng.randi() % pal.size()]))
	col = col.lightened(rng.randf_range(-0.06, 0.08))
	var rect := Rect2(tile_rect.position.x * tile_size + 4, tile_rect.position.y * tile_size + 4,
		tile_rect.size.x * tile_size - 8, tile_rect.size.y * tile_size - 8)
	var b := {
		"rect": rect, "tile_rect": tile_rect, "color": col, "style": style,
		"poi": poi, "sign": sign_color, "seed": rng.randi(),
		"floors": 1.0 + rng.randf() * 3.0,
	}
	buildings.append(b)
	return b


func _generate_buildings(json: Dictionary) -> void:
	var poi_blocks := {}
	for p in json.get("pois", []):
		var bi: Array = p.get("block", [0, 0])
		poi_blocks[Vector2i(int(bi[0]), int(bi[1]))] = p
	for b in blocks:
		var r: Rect2i = b["rect"]
		if r.size.x < 3 or r.size.y < 3:
			continue
		if b.get("parking", false):
			_generate_parking_spots(r, b)
			continue
		if not _park_at(int(b["i"]), int(b["j"])).is_empty():
			continue
		var key := Vector2i(int(b["i"]), int(b["j"]))
		var rng := RandomNumberGenerator.new()
		rng.seed = _hash2(key.x * 17 + 3, key.y * 31 + 7)
		var style: String = b["style"]
		if poi_blocks.has(key):
			var poi: Dictionary = poi_blocks[key]
			var pr := Rect2i(r.position, Vector2i(r.size.x, maxi(3, r.size.y - 2)))
			var bb := _add_building(pr, style, rng, str(poi.get("id", "")),
				POI_SIGN.get(str(poi.get("type", "")), Color(0.8, 0.8, 0.8)))
			b["poi_building"] = bb
			continue
		var rows := 1
		var cols := 1
		match style:
			"oldtown":
				rows = 2 if r.size.y >= 12 else 1
				cols = 2 if r.size.x >= 12 else 1
			"residential":
				rows = 2
				cols = 2 if r.size.x >= 12 else 1
			"downtown":
				rows = 1 if r.size.y < 16 else 2
				cols = 1 if r.size.x < 16 else 2
			"neon":
				rows = 2
				cols = 2
			"docks":
				rows = 1
				cols = 2 if r.size.x >= 16 else 1
		for ry in rows:
			for rx in cols:
				var lw := int(floor(float(r.size.x) / cols))
				var lh := int(floor(float(r.size.y) / rows))
				var lot := Rect2i(r.position.x + rx * lw, r.position.y + ry * lh, lw, lh)
				if style == "docks":
					lot = lot.grow(-1)
				elif style == "residential":
					lot = Rect2i(lot.position.x + 1, lot.position.y + 2, lot.size.x - 2, lot.size.y - 3)
				else:
					lot = lot.grow(-1)
				if lot.size.x < 3 or lot.size.y < 3:
					continue
				if rng.randf() < 0.07:
					continue
				_add_building(lot, style, rng)


func _generate_parking_spots(r: Rect2i, b: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _hash2(int(b["i"]) * 13 + 1, int(b["j"]) * 7 + 5)
	var cols := maxi(2, int(r.size.x / 4))
	var rows := maxi(1, int(r.size.y / 6))
	for ry in rows:
		for cx in cols:
			if rng.randf() < 0.55:
				continue
			var p := Vector2(
				(r.position.x + 2 + cx * 4) * tile_size + 16,
				(r.position.y + 3 + ry * 6) * tile_size)
			parked_spots.append({
				"pos": p,
				"rot": 0.0 if rng.randf() < 0.5 else PI,
				"type": ["sedan", "sedan2", "suv", "taxi", "van"][rng.randi() % 5],
			})


func _generate_parks(json: Dictionary) -> void:
	_park_rng.seed = 314159
	for p in parks:
		var bi: Array = p.get("block", [0, 0])
		var blk := block_by_index(int(bi[0]), int(bi[1]))
		if blk.is_empty():
			continue
		var r: Rect2i = blk["rect"]
		var cx := r.position.x + int(r.size.x / 2)
		var cy := r.position.y + int(r.size.y / 2)
		# 十字步道
		for x in range(r.position.x, r.end.x):
			for dy in range(-1, 2):
				set_tile(x, cy + dy, TILE["path"])
		for y in range(r.position.y, r.end.y):
			for dx in range(-1, 2):
				set_tile(cx + dx, y, TILE["path"])
		# 中央广场与喷泉
		for y in range(cy - 3, cy + 4):
			for x in range(cx - 3, cx + 4):
				set_tile(x, y, TILE["plaza"])
		props.append({"kind": "fountain", "pos": Vector2(cx * tile_size + 16, cy * tile_size + 16), "rot": 0.0})
		for _i in 18:
			var tx := rng_park(r.position.x + 1, r.end.x - 2)
			var ty := rng_park(r.position.y + 1, r.end.y - 2)
			if absi(tx - cx) < 4 or absi(ty - cy) < 4:
				continue
			props.append({
				"kind": ["tree_1", "tree_2", "tree_pine"][randi() % 3],
				"pos": Vector2(tx * tile_size + 16, ty * tile_size + 16), "rot": 0.0,
			})
		for _b in 4:
			var bx := rng_park(r.position.x + 2, r.end.x - 3)
			var by := rng_park(r.position.y + 2, r.end.y - 3)
			props.append({"kind": "bench", "pos": Vector2(bx * tile_size + 16, by * tile_size + 16), "rot": PI * 0.5})


var _park_rng := RandomNumberGenerator.new()


func rng_park(a: int, b: int) -> int:
	if a >= b:
		return a
	return a + _park_rng.randi() % (b - a)


# ------------------------------------------------------------------ POI
func _generate_pois(json: Dictionary) -> void:
	_park_rng.seed = 424242
	for p in json.get("pois", []):
		var bi: Array = p.get("block", [0, 0])
		var blk := block_by_index(int(bi[0]), int(bi[1]))
		var r: Rect2i = blk.get("rect", Rect2i(0, 0, 6, 6))
		var b: Dictionary = blk.get("poi_building", {})
		var tile_rect: Rect2i = b.get("tile_rect", Rect2i(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 3))
		var marker := Vector2(
			(tile_rect.position.x + tile_rect.size.x * 0.5) * tile_size,
			(tile_rect.end.y + 1.4) * tile_size)
		var pid := str(p.get("id", ""))
		pois[pid] = {
			"id": pid,
			"type": str(p.get("type", "shop")),
			"name": str(p.get("name", pid)),
			"shop": str(p.get("shop", "")),
			"pos": marker,
			"tile_rect": tile_rect,
			"district": district_name_at(marker),
			"sign": POI_SIGN.get(str(p.get("type", "")), Color(0.8, 0.8, 0.8)),
		}
		if str(p.get("type", "")) == "construction":
			for _c in 3:
				props.append({
					"kind": "container",
					"pos": marker + Vector2(randf_range(-180, 180), randf_range(-160, 60)),
					"rot": 0.0,
				})
			for _d in 6:
				props.append({
					"kind": "barrier",
					"pos": marker + Vector2(randf_range(-220, 220), randf_range(-200, 80)),
					"rot": randf_range(-0.4, 0.4),
				})
		elif str(p.get("type", "")) in ["warehouse", "pier", "docks"]:
			for _c in 4:
				props.append({
					"kind": "container",
					"pos": marker + Vector2(randf_range(-260, 260), randf_range(-220, 40)),
					"rot": 0.0,
				})
			for _k in 5:
				props.append({
					"kind": "crate",
					"pos": marker + Vector2(randf_range(-200, 200), randf_range(-160, 60)),
					"rot": 0.0,
				})
	var start_poi := str(json.get("start", {}).get("poi", "poi.safehouse_start"))
	if pois.has(start_poi):
		spawn_pos = pois[start_poi]["pos"] + Vector2(0, 22)
	else:
		spawn_pos = bounds.get_center()


func poi(id: String) -> Dictionary:
	return pois.get(id, {})


func poi_pos(id: String) -> Vector2:
	var p: Dictionary = pois.get(id, {})
	return p.get("pos", bounds.get_center())


# ------------------------------------------------------------------ 道具
func _generate_props(json: Dictionary) -> void:
	var spacing := int(json.get("lamp_spacing", 11))
	for rx0 in roads_v:
		var rx := int(rx0)
		for y in range(4, h - 4, spacing):
			if _near_intersection_tile(rx, y) or _near_intersection_tile(rx + road_width - 1, y):
				continue
			lamps.append(Vector2((rx - 1) * tile_size + 16, y * tile_size + 16))
			lamps.append(Vector2((rx + road_width) * tile_size + 16, (y + spacing / 2) * tile_size + 16))
	for ry0 in roads_h:
		var ry := int(ry0)
		for x in range(4, w - 4, spacing):
			if _near_intersection_tile(x, ry) or _near_intersection_tile(x, ry + road_width - 1):
				continue
			lamps.append(Vector2(x * tile_size + 16, (ry - 1) * tile_size + 16))
			lamps.append(Vector2((x + spacing / 2) * tile_size + 16, (ry + road_width) * tile_size + 16))
	for l in lamps:
		props.append({"kind": "lamp", "pos": l, "rot": 0.0})
	# 十字路口红绿灯
	for it in intersections:
		props.append({"kind": "traffic_light", "pos": it + Vector2(-72, -72), "rot": 0.0})
		props.append({"kind": "traffic_light", "pos": it + Vector2(72, 72), "rot": PI})
	# 街边杂项（确定性随机）
	var rng := RandomNumberGenerator.new()
	rng.seed = 998877
	for b in blocks:
		var r: Rect2i = b["rect"]
		if r.size.x < 4 or r.size.y < 4:
			continue
		var st: String = b["style"]
		for _i in 3:
			var px := rng.randi_range(r.position.x, r.end.x - 1)
			var py := rng.randi_range(r.position.y, r.end.y - 1)
			var kind := "bin"
			var roll := rng.randf()
			if st == "residential":
				kind = "tree_2" if roll < 0.4 else ("hydrant" if roll < 0.55 else "bin")
			elif st == "docks":
				kind = "crate" if roll < 0.4 else ("dumpster" if roll < 0.6 else "cone")
			elif st == "neon":
				kind = "dumpster" if roll < 0.25 else ("bin" if roll < 0.5 else "bench")
			else:
				kind = "tree_2" if roll < 0.25 else ("hydrant" if roll < 0.45 else "bin")
			props.append({"kind": kind, "pos": Vector2(px * tile_size + 16, py * tile_size + 16), "rot": rng.randf() * TAU})


func _near_intersection_tile(x: int, y: int) -> bool:
	for rx in roads_v:
		if absi(x - int(rx)) > road_width + 3:
			continue
		for ry in roads_h:
			if absi(y - int(ry)) <= road_width + 3:
				return true
	return false


func _generate_water(json: Dictionary) -> void:
	for wr in json.get("water", []):
		var r := Rect2i(int(wr[0]), int(wr[1]), int(wr[2]), int(wr[3]))
		water_rects.append(Rect2(r.position.x * tile_size, r.position.y * tile_size,
			r.size.x * tile_size, r.size.y * tile_size))
		for y in range(r.position.y, mini(r.end.y, h)):
			for x in range(r.position.x, mini(r.end.x, w)):
				set_tile(x, y, TILE["water"] if _hash2(x, y) % 5 else TILE["water2"])
	for br in json.get("beach", []):
		var r := Rect2i(int(br[0]), int(br[1]), int(br[2]), int(br[3]))
		for y in range(r.position.y, mini(r.end.y, h)):
			for x in range(r.position.x, mini(r.end.x, w)):
				set_tile(x, y, TILE["sand"])
	# 码头栈桥
	for y in range(h - 5, h):
		for x in range(186, 202):
			set_tile(x, y, TILE["dock"])


func _generate_spawn_points() -> void:
	for rx0 in roads_v:
		var rx := int(rx0)
		for y in range(6, h - 6, 9):
			ped_points.append(Vector2((rx - 1) * tile_size + rng_park(0, 24), y * tile_size + 16))
			ped_points.append(Vector2((rx + road_width) * tile_size + rng_park(0, 24), y * tile_size + 16))
	for ry0 in roads_h:
		var ry := int(ry0)
		for x in range(6, w - 6, 9):
			ped_points.append(Vector2(x * tile_size + 16, (ry - 1) * tile_size + rng_park(0, 24)))
			ped_points.append(Vector2(x * tile_size + 16, (ry + road_width) * tile_size + rng_park(0, 24)))


func _build_grid() -> void:
	for rx0 in roads_v:
		var rx := int(rx0)
		grid_xs.append((rx + road_width * 0.5) * tile_size)
	for ry0 in roads_h:
		var ry := int(ry0)
		grid_ys.append((ry + road_width * 0.5) * tile_size)
	lane_offset = tile_size


func intersection_world(i: int, j: int) -> Vector2:
	var x: float = grid_xs[clampi(i, 0, grid_xs.size() - 1)]
	var y: float = grid_ys[clampi(j, 0, grid_ys.size() - 1)]
	return Vector2(x, y)


func nearest_grid(pos: Vector2) -> Vector2i:
	var best := Vector2i(0, 0)
	var best_d := INF
	for j in grid_ys.size():
		for i in grid_xs.size():
			var p := Vector2(grid_xs[i], grid_ys[j])
			var d := p.distance_squared_to(pos)
			if d < best_d:
				best_d = d
				best = Vector2i(i, j)
	return best


func nearest_road_point(pos: Vector2) -> Vector2:
	var g := nearest_grid(pos)
	return intersection_world(g.x, g.y)


func random_intersection(rng: RandomNumberGenerator) -> Vector2:
	var i := rng.randi_range(0, grid_xs.size() - 1)
	var j := rng.randi_range(0, grid_ys.size() - 1)
	return intersection_world(i, j)


func _build_minimap() -> void:
	var scale := 2
	var img := Image.create(w * scale, h * scale, false, Image.FORMAT_RGBA8)
	var col_road := Color(0.24, 0.25, 0.28)
	var col_side := Color(0.45, 0.45, 0.48)
	var col_grass := Color(0.18, 0.27, 0.18)
	var col_water := Color(0.08, 0.18, 0.3)
	var col_sand := Color(0.5, 0.44, 0.3)
	var col_build := Color(0.16, 0.17, 0.2)
	var col_plaza := Color(0.3, 0.3, 0.33)
	for y in h:
		for x in w:
			var t := get_tile(x, y)
			var c := col_grass
			match t:
				TILE["water"], TILE["water2"]:
					c = col_water
				TILE["sand"]:
					c = col_sand
				TILE["asphalt"], TILE["asphalt2"], TILE["lane_v"], TILE["lane_h"], TILE["crosswalk_v"], TILE["crosswalk_h"], TILE["parking"], TILE["oil"], TILE["manhole"], TILE["dock"], TILE["road_side_v"], TILE["road_side_h"]:
					c = col_road
				TILE["sidewalk"], TILE["sidewalk2"], TILE["sidewalk_dark"]:
					c = col_side
				TILE["plaza"], TILE["plaza2"], TILE["plaza_dark"], TILE["concrete"]:
					c = col_plaza
				TILE["path"], TILE["dirt"]:
					c = Color(0.34, 0.3, 0.23)
			for sy in scale:
				for sx in scale:
					img.set_pixel(x * scale + sx, y * scale + sy, c)
	for b in buildings:
		var r: Rect2 = b["rect"]
		var x0 := int(r.position.x / tile_size) * scale
		var y0 := int(r.position.y / tile_size) * scale
		var x1 := int(r.end.x / tile_size) * scale
		var y1 := int(r.end.y / tile_size) * scale
		var bc: Color = (b["color"] as Color).darkened(0.25)
		for y in range(y0, mini(y1, img.get_height())):
			for x in range(x0, mini(x1, img.get_width())):
				img.set_pixel(x, y, bc)
	map_texture = ImageTexture.create_from_image(img)


func minimap_uv(pos: Vector2) -> Vector2:
	return Vector2(pos.x / (w * tile_size), pos.y / (h * tile_size))
