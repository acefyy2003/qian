extends SceneTree
## v0.1.4 P1 美术生成器（AR-01 / AR-02）。
## 只生成并导入资产、索引、规格预览；不修改 data/vehicles.json、不接场景、不做室内。

const VEH_DIR := "res://assets/art/kit/vehicles"
const TILE_DIR := "res://assets/art/kit/tiles"
const DOC_DIR := "res://docs/art"

const OUTLINE := Color("#12141B")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VEH_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TILE_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DOC_DIR))
	_make_van()
	_make_suv()
	_make_gang()
	_make_tow()
	var tiles := _make_interior_tileset()
	_make_interior_preview(tiles)
	_make_rotation_preview()
	quit(0)


# ================================================================== AR-01 车辆
func _rounded(img: Image, x0: int, y0: int, w: int, h: int, col: Color, r: int) -> void:
	for y in h:
		var cut := 0
		if y < r:
			cut = r - y
		elif y >= h - r:
			cut = y - (h - r) + 1
		img.fill_rect(Rect2i(x0 + cut, y0 + y, w - 2 * cut, 1), col)


func _car_base(w: int, body_w: int) -> Image:
	var img := Image.create(w, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# 阴影（底部椭圆近似）
	var cx := w / 2
	for y in 3:
		var half := int(float(body_w) * 0.46) - y * 3
		img.fill_rect(Rect2i(cx - half, 28 + y, half * 2, 1), Color(0, 0, 0, 0.18))
	return img


func _car_body(img: Image, w: int, body_w: int, body: Color, shade: Color, light: Color) -> void:
	var x0 := int((w - body_w) / 2.0)
	var y0 := 4
	var h := 24
	_rounded(img, x0 - 1, y0 - 1, body_w + 2, h + 2, OUTLINE, 4)
	_rounded(img, x0, y0, body_w, h, body, 4)
	# 车顶高光 + 侧面暗部（≤3 级明度）
	_rounded(img, x0 + 1, y0 + 1, body_w - 2, h - 2, light, 3)
	img.fill_rect(Rect2i(x0 + 1, y0 + h - 7, body_w - 2, 6), shade)
	# 轮胎
	for axle in [x0 + 14, x0 + body_w - 22]:
		img.fill_rect(Rect2i(axle, 1, 12, 4), Color("#171A1F"))
		img.fill_rect(Rect2i(axle, 27, 12, 4), Color("#171A1F"))
	# 车灯
	img.fill_rect(Rect2i(x0 + body_w - 4, y0 + 2, 3, 4), Color("#FFF2B0"))
	img.fill_rect(Rect2i(x0 + body_w - 4, y0 + h - 6, 3, 4), Color("#FFF2B0"))
	img.fill_rect(Rect2i(x0 + 1, y0 + 2, 3, 4), Color("#FF5544"))
	img.fill_rect(Rect2i(x0 + 1, y0 + h - 6, 3, 4), Color("#FF5544"))


func _cabin(img: Image, w: int, body_w: int, glass: Color, roof: Color) -> void:
	var x0 := int((w - body_w) / 2.0)
	# 座舱
	img.fill_rect(Rect2i(x0 + 18, 7, body_w - 34, 18), roof)
	# 前挡风 + 后窗 + 侧窗
	img.fill_rect(Rect2i(x0 + body_w - 15, 8, 7, 16), glass)
	img.fill_rect(Rect2i(x0 + 13, 8, 4, 16), glass)
	img.fill_rect(Rect2i(x0 + 22, 9, body_w - 40, 3), Color("#B8D6E8"))
	img.fill_rect(Rect2i(x0 + 22, 20, body_w - 40, 3), Color("#B8D6E8"))


func _make_van() -> void:
	var img := _car_base(80, 72)
	_car_body(img, 80, 72, Color("#D7D9DE"), Color("#9BA1A9"), Color("#E9EBEF"))
	# 方厢：只有前挡风与侧滑门/后门线
	img.fill_rect(Rect2i(56, 7, 11, 18), Color("#B8D6E8"))
	img.fill_rect(Rect2i(52, 8, 3, 16), Color("#6E747C"))
	img.fill_rect(Rect2i(18, 8, 2, 16), Color("#6E747C"))
	img.fill_rect(Rect2i(14, 10, 1, 12), Color("#9BA1A9"))
	img.fill_rect(Rect2i(30, 8, 1, 16), Color("#9BA1A9"))
	img.save_png(ProjectSettings.globalize_path(VEH_DIR + "/car_van_utility.png"))


func _make_suv() -> void:
	var img := _car_base(64, 56)
	_car_body(img, 64, 56, Color("#5E7A5A"), Color("#3D523B"), Color("#728F6D"))
	_cabin(img, 64, 56, Color("#C7E0EC"), Color("#2E3A2C"))
	# 行李架
	img.fill_rect(Rect2i(22, 8, 2, 16), Color("#2E3A2C"))
	img.fill_rect(Rect2i(40, 8, 2, 16), Color("#2E3A2C"))
	img.fill_rect(Rect2i(24, 12, 16, 2), Color("#2E3A2C"))
	img.save_png(ProjectSettings.globalize_path(VEH_DIR + "/car_suv_urban.png"))


func _make_gang() -> void:
	var img := _car_base(64, 56)
	_car_body(img, 64, 56, Color("#6E2B7A"), Color("#4A1C53"), Color("#8A3C97"))
	_cabin(img, 64, 56, Color("#E3C7EC"), Color("#2B1030"))
	# 帮派涂装：红色低腰线 + 白色火焰块
	img.fill_rect(Rect2i(10, 24, 42, 2), Color("#C0392B"))
	img.fill_rect(Rect2i(20, 21, 3, 3), Color("#F2F4F8"))
	img.fill_rect(Rect2i(24, 22, 3, 2), Color("#F2F4F8"))
	img.fill_rect(Rect2i(28, 21, 3, 3), Color("#F2F4F8"))
	img.save_png(ProjectSettings.globalize_path(VEH_DIR + "/car_gang_lowrider.png"))


func _make_tow() -> void:
	var img := _car_base(96, 88)
	_car_body(img, 96, 88, Color("#D98E2B"), Color("#9A5E17"), Color("#EDB04A"))
	# 驾驶室在右，平板在左
	img.fill_rect(Rect2i(66, 7, 13, 18), Color("#BFE0EE"))
	img.fill_rect(Rect2i(62, 8, 3, 16), Color("#8A5314"))
	img.fill_rect(Rect2i(20, 8, 52, 16), Color("#6E747C"))
	img.fill_rect(Rect2i(20, 8, 52, 2), Color("#9BA1A9"))
	img.fill_rect(Rect2i(20, 22, 52, 2), Color("#9BA1A9"))
	# 吊臂与钩（TowHook 约 (10,16)）
	img.fill_rect(Rect2i(14, 13, 8, 2), Color("#2E3138"))
	img.fill_rect(Rect2i(12, 14, 2, 4), Color("#2E3138"))
	img.fill_rect(Rect2i(9, 16, 4, 2), Color("#F2C230"))
	img.fill_rect(Rect2i(9, 18, 2, 2), Color("#F2C230"))
	img.save_png(ProjectSettings.globalize_path(VEH_DIR + "/truck_tow.png"))


# ================================================================== AR-02 室内 tileset
const ROWS := [
	["floor_concrete_a", "floor_concrete_b", "floor_wood_a", "floor_wood_b", "floor_wood_c",
		"floor_tile_a", "floor_tile_b", "floor_carpet_a", "floor_carpet_b", "floor_grating_a",
		"floor_grating_b", "floor_terrazzo_a", "floor_terrazzo_b", "floor_rug_a", "floor_rug_b",
		"floor_wet"],
	["wall_n", "wall_e", "wall_s", "wall_w", "wall_nw", "wall_ne", "wall_se", "wall_sw",
		"wall_base_n", "wall_base_e", "wall_base_s", "wall_base_w", "wall_wainscot_n",
		"wall_wainscot_e", "wall_wainscot_s", "wall_wainscot_w"],
	["door_single", "door_double", "door_glass", "door_roller", "door_security",
		"door_elevator", "window_a", "window_b", "door_frame_n", "door_frame_e",
		"door_frame_s", "door_frame_w", "window_wide", "window_shop", "door_back", "door_office"],
	["counter_n", "counter_e", "counter_s", "counter_w", "counter_corner_ne", "counter_corner_se",
		"counter_corner_sw", "counter_corner_nw", "cash_register", "shelf_a", "shelf_b",
		"shelf_wall", "fridge_a", "freezer_a", "rack_warehouse", "crate_stack"],
	["prop_table", "prop_table_round", "prop_chair", "prop_sofa", "prop_bed", "prop_crate",
		"prop_barrel", "prop_bin", "prop_desk", "prop_stool", "prop_lockers", "prop_toolbox",
		"prop_mattress", "prop_shelf_small", "prop_coffee", "prop_vending"],
	["prop_lamp", "prop_sign", "prop_vent", "prop_ac", "prop_pipe_h", "prop_pipe_v",
		"prop_panel", "prop_ceiling_light", "prop_speaker", "prop_camera", "prop_alarm",
		"prop_extinguisher", "prop_clock", "prop_poster_frame", "prop_radiator", "prop_fan"],
	["decal_poster_a", "decal_poster_b", "decal_graffiti_a", "decal_graffiti_b", "decal_stain_a",
		"decal_stain_b", "decal_mat", "decal_warning", "decal_arrow", "decal_number",
		"decal_oil", "decal_blood", "decal_chalk", "decal_tape", "decal_plate", "decal_grate"],
	["stair_up", "stair_down", "stair_landing", "elevator_door", "elevator_call", "exit_sign",
		"exit_door", "ladder", "ramp", "hatch", "escalator", "fire_exit", "stair_rail",
		"stair_step", "elevator_frame", "exit_arrow"],
	["struct_pillar", "struct_beam_h", "struct_beam_v", "struct_shadow", "struct_eave",
		"struct_column", "struct_cap", "struct_girder", "struct_duct", "struct_vent_big",
		"struct_ceiling", "struct_corner", "struct_support", "struct_trim", "struct_soffit",
		"struct_ledge"],
]


func _make_interior_tileset() -> Image:
	var img := Image.create(512, 320, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for row in 10:
		for col in 16:
			if row < 9:
				_draw_tile(img, col, row, str(ROWS[row][col]))
			else:
				_draw_tile(img, col, row, "reserved_%02d" % (col + 1))
	img.save_png(ProjectSettings.globalize_path(TILE_DIR + "/interior_tileset.png"))
	var lines: Array = ["# interior_tileset.index.txt  (col,row) name"]
	for row in 10:
		for col in 16:
			var nm := str(ROWS[row][col]) if row < 9 else "reserved_%02d" % (col + 1)
			lines.append("(%d,%d) %s" % [col, row, nm])
	var f := FileAccess.open(TILE_DIR + "/interior_tileset.index.txt", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	return img


func _tile_rect(c: int, r: int, x: int, y: int, w: int, h: int) -> Rect2i:
	return Rect2i(c * 32 + x, r * 32 + y, w, h)


func _draw_tile(img: Image, c: int, r: int, name: String) -> void:
	if name.begins_with("floor_"):
		_floor_tile(img, c, r, name)
	elif name.begins_with("wall_"):
		_wall_tile(img, c, r, name)
	elif name.begins_with("door_") or name.begins_with("window_"):
		_door_tile(img, c, r, name)
	elif name.begins_with("counter_") or name in ["cash_register", "shelf_a", "shelf_b", "shelf_wall", "fridge_a", "freezer_a", "rack_warehouse", "crate_stack"]:
		_counter_tile(img, c, r, name)
	elif name.begins_with("prop_"):
		_prop_tile(img, c, r, name)
	elif name.begins_with("decal_"):
		_decal_tile(img, c, r, name)
	elif name.begins_with("stair_") or name.begins_with("elevator_") or name.begins_with("exit_") or name in ["ladder", "ramp", "hatch", "escalator", "fire_exit"]:
		_vertical_tile(img, c, r, name)
	elif name.begins_with("struct_"):
		_struct_tile(img, c, r, name)
	else:
		_reserved_tile(img, c, r, name)


func _floor_tile(img: Image, c: int, r: int, name: String) -> void:
	var base := Color("#8A6242")
	match name:
		"floor_concrete_a", "floor_concrete_b":
			base = Color("#6B6F76") if name.ends_with("a") else Color("#5E6268")
		"floor_tile_a", "floor_tile_b":
			base = Color("#D9DDE4") if name.ends_with("a") else Color("#C6CCD6")
		"floor_carpet_a", "floor_carpet_b":
			base = Color("#3F5A7A") if name.ends_with("a") else Color("#5A4A6E")
		"floor_grating_a", "floor_grating_b":
			base = Color("#4A4E55")
		"floor_terrazzo_a", "floor_terrazzo_b":
			base = Color("#B9B4A8") if name.ends_with("a") else Color("#A8A296")
		"floor_rug_a", "floor_rug_b":
			base = Color("#8E2B2B") if name.ends_with("a") else Color("#2F5A4A")
		"floor_wood_a", "floor_wood_b", "floor_wood_c":
			if name == "floor_wood_a":
				base = Color("#8A6242")
			elif name == "floor_wood_b":
				base = Color("#7A5538")
			else:
				base = Color("#9A7048")
		"floor_wet":
			base = Color("#586A72")
	img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), base)
	# 纹理（地板不画外框，避免拼接出现 1px 缝）
	if name.begins_with("floor_wood"):
		for y in [7, 15, 23, 31]:
			img.fill_rect(_tile_rect(c, r, 0, y, 32, 1), Color(0, 0, 0, 0.20))
		img.fill_rect(_tile_rect(c, r, 11, 0, 1, 32), Color(0, 0, 0, 0.15))
	elif name.begins_with("floor_tile"):
		img.fill_rect(_tile_rect(c, r, 16, 0, 16, 16), Color(0, 0, 0, 0.10))
		img.fill_rect(_tile_rect(c, r, 0, 16, 16, 16), Color(0, 0, 0, 0.10))
	elif name.begins_with("floor_carpet"):
		for i in 20:
			img.fill_rect(_tile_rect(c, r, (i * 7) % 31, (i * 11) % 31, 1, 1), Color(1, 1, 1, 0.10))
	elif name.begins_with("floor_grating"):
		for x in range(2, 32, 5):
			img.fill_rect(_tile_rect(c, r, x, 0, 2, 32), Color(0, 0, 0, 0.35))
	elif name.begins_with("floor_terrazzo"):
		for i in 26:
			img.fill_rect(_tile_rect(c, r, (i * 13) % 31, (i * 17) % 31, 1, 1), Color(0, 0, 0, 0.14))
	elif name.begins_with("floor_rug"):
		img.fill_rect(_tile_rect(c, r, 2, 2, 28, 2), Color("#D9A441"))
		img.fill_rect(_tile_rect(c, r, 2, 28, 28, 2), Color("#D9A441"))
	elif name == "floor_wet":
		for i in 8:
			img.fill_rect(_tile_rect(c, r, 4 + i * 3, 20 - (i % 3) * 4, 3, 1), Color(0.6, 0.85, 0.9, 0.25))


func _wall_tile(img: Image, c: int, r: int, name: String) -> void:
	var wall := Color("#5B6472")
	var light := Color("#707A8A")
	var dark := Color("#3A414C")
	img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), wall)
	img.fill_rect(_tile_rect(c, r, 0, 0, 32, 1), OUTLINE)
	img.fill_rect(_tile_rect(c, r, 0, 31, 32, 1), OUTLINE)
	img.fill_rect(_tile_rect(c, r, 0, 0, 1, 32), OUTLINE)
	img.fill_rect(_tile_rect(c, r, 31, 0, 1, 32), OUTLINE)
	var n := name == "wall_n" or name in ["wall_nw", "wall_ne", "wall_base_n", "wall_wainscot_n"]
	var e := name in ["wall_e", "wall_ne", "wall_se", "wall_base_e", "wall_wainscot_e"]
	var s := name in ["wall_s", "wall_se", "wall_sw", "wall_base_s", "wall_wainscot_s"]
	var w := name in ["wall_w", "wall_nw", "wall_sw", "wall_base_w", "wall_wainscot_w"]
	if n:
		img.fill_rect(_tile_rect(c, r, 1, 1, 30, 6), light)
	if e:
		img.fill_rect(_tile_rect(c, r, 25, 1, 6, 30), light)
	if s:
		img.fill_rect(_tile_rect(c, r, 1, 25, 30, 6), dark)
	if w:
		img.fill_rect(_tile_rect(c, r, 1, 1, 6, 30), dark)
	if name.begins_with("wall_base_"):
		img.fill_rect(_tile_rect(c, r, 1, 23, 30, 8), Color("#2E343D"))
		img.fill_rect(_tile_rect(c, r, 1, 23, 30, 1), Color("#8B95A5"))
	if name.begins_with("wall_wainscot_"):
		img.fill_rect(_tile_rect(c, r, 1, 17, 30, 14), Color("#4A3322"))
		for x in range(3, 30, 6):
			img.fill_rect(_tile_rect(c, r, x, 18, 1, 12), Color("#6B4A2E"))


func _door_tile(img: Image, c: int, r: int, name: String) -> void:
	_wall_tile(img, c, r, "wall_s")
	if name.begins_with("window"):
		img.fill_rect(_tile_rect(c, r, 4, 8, 24, 16), Color("#2F3A48"))
		img.fill_rect(_tile_rect(c, r, 5, 9, 22, 14), Color("#9FD3EF"))
		img.fill_rect(_tile_rect(c, r, 15, 9, 2, 14), Color("#2F3A48"))
	else:
		var glass := name in ["door_glass", "window_shop"]
		img.fill_rect(_tile_rect(c, r, 4, 6, 24, 26), Color("#4A3322"))
		img.fill_rect(_tile_rect(c, r, 6, 8, 20, 22), Color("#7A5538") if not glass else Color("#9FD3EF"))
		img.fill_rect(_tile_rect(c, r, 22, 17, 2, 3), Color("#E0C060"))
	if name.ends_with("_n"):
		img.fill_rect(_tile_rect(c, r, 0, 0, 32, 5), Color("#2E343D"))
	elif name.ends_with("_e"):
		img.fill_rect(_tile_rect(c, r, 27, 0, 5, 32), Color("#2E343D"))
	elif name.ends_with("_w"):
		img.fill_rect(_tile_rect(c, r, 0, 0, 5, 32), Color("#2E343D"))


func _counter_tile(img: Image, c: int, r: int, name: String) -> void:
	var top := Color("#8B95A5")
	var body := Color("#4D5562")
	var dark := Color("#39404B")
	if name.begins_with("shelf") or name == "rack_warehouse":
		img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), Color("#4A3322"))
		for y in [4, 12, 20, 28]:
			img.fill_rect(_tile_rect(c, r, 1, y, 30, 2), Color("#8A6242"))
		for x in [7, 16, 25]:
			img.fill_rect(_tile_rect(c, r, x, 6, 4, 5), Color("#C8B070"))
			img.fill_rect(_tile_rect(c, r, x, 14, 4, 5), Color("#A0C0A0"))
		return
	if name in ["fridge_a", "freezer_a"]:
		img.fill_rect(_tile_rect(c, r, 1, 0, 30, 32), Color("#BCC4CE"))
		img.fill_rect(_tile_rect(c, r, 1, 12, 30, 2), Color("#8F98A6"))
		img.fill_rect(_tile_rect(c, r, 4, 3, 3, 7), Color("#E6E9EE"))
		return
	if name == "cash_register":
		img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), body)
		img.fill_rect(_tile_rect(c, r, 3, 5, 26, 22), Color("#3A4048"))
		img.fill_rect(_tile_rect(c, r, 7, 9, 18, 9), Color("#7AB07A"))
		img.fill_rect(_tile_rect(c, r, 10, 12, 12, 3), Color("#E6E9EE"))
		return
	if name == "crate_stack":
		img.fill_rect(_tile_rect(c, r, 1, 1, 30, 30), Color("#8A6242"))
		img.fill_rect(_tile_rect(c, r, 1, 15, 30, 2), Color("#5A3C24"))
		img.fill_rect(_tile_rect(c, r, 15, 1, 2, 30), Color("#5A3C24"))
		return
	# 柜台：默认南向正面，其余方向翻转
	img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), body)
	img.fill_rect(_tile_rect(c, r, 1, 1, 30, 30), top)
	img.fill_rect(_tile_rect(c, r, 1, 1, 30, 1), Color("#A8B2C0"))
	var front := 25
	var side := 0
	if name.contains("_n"):
		front = 1
	elif name.contains("_e"):
		side = 1
	elif name.contains("_w"):
		side = 2
	elif name.contains("_s"):
		front = 0
	if side == 1:
		img.fill_rect(_tile_rect(c, r, 23, 1, 8, 30), body)
		img.fill_rect(_tile_rect(c, r, 22, 1, 1, 30), dark)
	elif side == 2:
		img.fill_rect(_tile_rect(c, r, 1, 1, 8, 30), body)
		img.fill_rect(_tile_rect(c, r, 9, 1, 1, 30), dark)
	else:
		var fy := 1 if front == 1 else 23
		img.fill_rect(_tile_rect(c, r, 1, fy, 30, 8), body)
		img.fill_rect(_tile_rect(c, r, 1, fy + (0 if front == 1 else 7), 30, 1), dark)


func _prop_tile(img: Image, c: int, r: int, name: String) -> void:
	var wood := Color("#7A5538")
	var wood_l := Color("#9A7048")
	var metal := Color("#6E747C")
	match name:
		"prop_table", "prop_desk":
			img.fill_rect(_tile_rect(c, r, 4, 8, 24, 16), OUTLINE)
			img.fill_rect(_tile_rect(c, r, 5, 9, 22, 14), wood)
			img.fill_rect(_tile_rect(c, r, 5, 9, 22, 1), wood_l)
		"prop_table_round":
			for y in 20:
				var half := int(sqrt(maxf(0.0, 100.0 - pow(float(y - 10), 2.0)))) + 6
				img.fill_rect(_tile_rect(c, r, 16 - half, 6 + y, half * 2, 1), wood)
			img.fill_rect(_tile_rect(c, r, 12, 14, 8, 4), wood_l)
		"prop_chair", "prop_stool":
			img.fill_rect(_tile_rect(c, r, 10, 8, 12, 12), metal)
			img.fill_rect(_tile_rect(c, r, 10, 6, 12, 3), Color("#8B95A5"))
		"prop_sofa":
			img.fill_rect(_tile_rect(c, r, 2, 9, 28, 14), Color("#7A4A4A"))
			img.fill_rect(_tile_rect(c, r, 2, 19, 28, 5), Color("#5A3535"))
		"prop_bed", "prop_mattress":
			img.fill_rect(_tile_rect(c, r, 3, 5, 26, 22), OUTLINE)
			img.fill_rect(_tile_rect(c, r, 4, 6, 24, 16), Color("#D8D2C8"))
			img.fill_rect(_tile_rect(c, r, 4, 18, 24, 8), Color("#7A8FB0"))
		"prop_crate", "prop_toolbox":
			img.fill_rect(_tile_rect(c, r, 5, 9, 22, 16), OUTLINE)
			img.fill_rect(_tile_rect(c, r, 6, 10, 20, 14), wood)
			img.fill_rect(_tile_rect(c, r, 6, 16, 20, 2), Color("#5A3C24"))
		"prop_barrel":
			img.fill_rect(_tile_rect(c, r, 10, 6, 12, 20), Color("#8B5A2B"))
			img.fill_rect(_tile_rect(c, r, 10, 11, 12, 2), Color("#5A3C1C"))
			img.fill_rect(_tile_rect(c, r, 10, 19, 12, 2), Color("#5A3C1C"))
		"prop_bin":
			img.fill_rect(_tile_rect(c, r, 9, 8, 14, 18), Color("#4A4E55"))
			img.fill_rect(_tile_rect(c, r, 8, 6, 16, 3), Color("#2E3138"))
		"prop_lockers":
			img.fill_rect(_tile_rect(c, r, 2, 3, 28, 26), Color("#4D5562"))
			for x in [11, 20]:
				img.fill_rect(_tile_rect(c, r, x, 3, 1, 26), Color("#2E343D"))
			img.fill_rect(_tile_rect(c, r, 6, 14, 2, 3), Color("#C8B070"))
			img.fill_rect(_tile_rect(c, r, 15, 14, 2, 3), Color("#C8B070"))
			img.fill_rect(_tile_rect(c, r, 24, 14, 2, 3), Color("#C8B070"))
		"prop_shelf_small":
			img.fill_rect(_tile_rect(c, r, 5, 6, 22, 20), Color("#4A3322"))
			for y in [11, 17, 23]:
				img.fill_rect(_tile_rect(c, r, 6, y, 20, 2), Color("#8A6242"))
		"prop_coffee":
			img.fill_rect(_tile_rect(c, r, 8, 8, 16, 16), Color("#3A4048"))
			img.fill_rect(_tile_rect(c, r, 10, 10, 12, 6), Color("#8B95A5"))
		"prop_vending":
			img.fill_rect(_tile_rect(c, r, 5, 3, 22, 26), Color("#C0392B"))
			img.fill_rect(_tile_rect(c, r, 8, 6, 16, 12), Color("#E6E9EE"))
			img.fill_rect(_tile_rect(c, r, 8, 21, 16, 3), Color("#2E3138"))
		"prop_lamp":
			img.fill_rect(_tile_rect(c, r, 14, 3, 4, 18), Color("#3A4048"))
			img.fill_rect(_tile_rect(c, r, 9, 20, 14, 8), Color("#F2E0A0"))
		"prop_sign":
			img.fill_rect(_tile_rect(c, r, 3, 6, 26, 18), Color("#2E343D"))
			img.fill_rect(_tile_rect(c, r, 5, 8, 22, 14), Color("#3F7A4A"))
		"prop_vent", "prop_ac":
			img.fill_rect(_tile_rect(c, r, 5, 8, 22, 16), metal)
			for x in range(8, 26, 4):
				img.fill_rect(_tile_rect(c, r, x, 10, 2, 12), Color("#4A4E55"))
		"prop_pipe_h":
			img.fill_rect(_tile_rect(c, r, 0, 13, 32, 6), metal)
			img.fill_rect(_tile_rect(c, r, 0, 13, 32, 1), Color("#8B95A5"))
		"prop_pipe_v":
			img.fill_rect(_tile_rect(c, r, 13, 0, 6, 32), metal)
			img.fill_rect(_tile_rect(c, r, 13, 0, 1, 32), Color("#8B95A5"))
		"prop_panel":
			img.fill_rect(_tile_rect(c, r, 8, 6, 16, 20), Color("#3A4048"))
			img.fill_rect(_tile_rect(c, r, 11, 10, 10, 3), Color("#F2C230"))
			img.fill_rect(_tile_rect(c, r, 11, 16, 10, 2), Color("#8B95A5"))
		"prop_ceiling_light":
			img.fill_rect(_tile_rect(c, r, 4, 12, 24, 8), Color("#2E343D"))
			img.fill_rect(_tile_rect(c, r, 6, 14, 20, 4), Color("#FFF6CC"))
		"prop_speaker":
			img.fill_rect(_tile_rect(c, r, 9, 9, 14, 14), Color("#2E3138"))
			img.fill_rect(_tile_rect(c, r, 12, 12, 8, 8), Color("#5B6472"))
		"prop_camera":
			img.fill_rect(_tile_rect(c, r, 8, 12, 16, 8), Color("#E6E9EE"))
			img.fill_rect(_tile_rect(c, r, 20, 14, 4, 4), Color("#2E3138"))
		"prop_alarm":
			img.fill_rect(_tile_rect(c, r, 10, 10, 12, 10), Color("#C0392B"))
			img.fill_rect(_tile_rect(c, r, 13, 13, 6, 4), Color("#F2C230"))
		"prop_extinguisher":
			img.fill_rect(_tile_rect(c, r, 11, 8, 10, 18), Color("#C0392B"))
			img.fill_rect(_tile_rect(c, r, 13, 5, 6, 4), Color("#2E3138"))
		"prop_clock":
			img.fill_rect(_tile_rect(c, r, 9, 9, 14, 14), Color("#E6E9EE"))
			img.fill_rect(_tile_rect(c, r, 15, 11, 1, 6), Color("#2E3138"))
		"prop_poster_frame":
			img.fill_rect(_tile_rect(c, r, 6, 6, 20, 20), OUTLINE)
			img.fill_rect(_tile_rect(c, r, 7, 7, 18, 18), Color("#D9A441"))
		"prop_radiator":
			img.fill_rect(_tile_rect(c, r, 4, 10, 24, 14), Color("#BCC4CE"))
			for x in range(6, 27, 3):
				img.fill_rect(_tile_rect(c, r, x, 11, 1, 12), Color("#8F98A6"))
		"prop_fan":
			img.fill_rect(_tile_rect(c, r, 6, 6, 20, 20), Color("#4A4E55"))
			img.fill_rect(_tile_rect(c, r, 15, 8, 2, 16), Color("#8B95A5"))


func _decal_tile(img: Image, c: int, r: int, name: String) -> void:
	match name:
		"decal_poster_a", "decal_poster_b":
			img.fill_rect(_tile_rect(c, r, 7, 6, 18, 20), Color("#2E343D"))
			img.fill_rect(_tile_rect(c, r, 9, 8, 14, 16), Color("#D9A441") if name.ends_with("a") else Color("#3F7A8A"))
		"decal_graffiti_a", "decal_graffiti_b":
			img.fill_rect(_tile_rect(c, r, 4, 12, 8, 3), Color(0.9, 0.3, 0.35, 0.7))
			img.fill_rect(_tile_rect(c, r, 12, 16, 10, 2), Color(0.4, 0.7, 0.9, 0.7))
		"decal_stain_a", "decal_stain_b", "decal_oil":
			img.fill_rect(_tile_rect(c, r, 9, 12, 14, 8), Color(0.15, 0.13, 0.1, 0.35))
			img.fill_rect(_tile_rect(c, r, 12, 15, 8, 4), Color(0.1, 0.1, 0.1, 0.35))
		"decal_mat":
			img.fill_rect(_tile_rect(c, r, 4, 10, 24, 14), Color("#6E2B2B"))
			img.fill_rect(_tile_rect(c, r, 5, 11, 22, 12), Color("#8E2B2B"))
		"decal_warning":
			for i in 3:
				img.fill_rect(_tile_rect(c, r, 5 + i * 8, 10, 4, 12), Color("#F2C230"))
		"decal_arrow":
			img.fill_rect(_tile_rect(c, r, 6, 14, 18, 4), Color("#E6E9EE"))
			img.fill_rect(_tile_rect(c, r, 20, 9, 4, 14), Color("#E6E9EE"))
		"decal_number":
			img.fill_rect(_tile_rect(c, r, 8, 8, 16, 16), Color(0.9, 0.9, 0.9, 0.5))
		"decal_blood":
			img.fill_rect(_tile_rect(c, r, 10, 12, 12, 8), Color(0.55, 0.08, 0.08, 0.55))
		"decal_chalk":
			img.fill_rect(_tile_rect(c, r, 6, 14, 20, 2), Color(0.95, 0.95, 0.9, 0.6))
		"decal_tape":
			img.fill_rect(_tile_rect(c, r, 0, 13, 32, 6), Color(0.9, 0.75, 0.2, 0.55))
		"decal_plate":
			img.fill_rect(_tile_rect(c, r, 6, 9, 20, 14), Color("#2E343D"))
			img.fill_rect(_tile_rect(c, r, 8, 11, 16, 10), Color("#8B95A5"))
		"decal_grate":
			for y in range(8, 26, 4):
				img.fill_rect(_tile_rect(c, r, 6, y, 20, 2), Color(0.1, 0.1, 0.1, 0.45))


func _vertical_tile(img: Image, c: int, r: int, name: String) -> void:
	if name.begins_with("stair_"):
		img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), Color("#5A5E64"))
		for y in range(2, 32, 6):
			img.fill_rect(_tile_rect(c, r, 1, y, 30, 3), Color("#8B95A5"))
		return
	if name == "elevator_door" or name == "elevator_frame":
		img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), Color("#4D5562"))
		img.fill_rect(_tile_rect(c, r, 3, 2, 26, 28), Color("#8B95A5"))
		img.fill_rect(_tile_rect(c, r, 15, 2, 2, 28), Color("#2E343D"))
		return
	if name == "exit_door":
		img.fill_rect(_tile_rect(c, r, 4, 2, 24, 28), Color("#3F7A4A"))
		img.fill_rect(_tile_rect(c, r, 7, 5, 18, 20), Color("#6FAF7A"))
		return
	img.fill_rect(_tile_rect(c, r, 2, 2, 28, 28), Color("#2E343D"))
	img.fill_rect(_tile_rect(c, r, 6, 6, 20, 20), Color("#3F7A4A"))


func _struct_tile(img: Image, c: int, r: int, name: String) -> void:
	match name:
		"struct_pillar", "struct_column":
			img.fill_rect(_tile_rect(c, r, 8, 0, 16, 32), Color("#5B6472"))
			img.fill_rect(_tile_rect(c, r, 10, 0, 3, 32), Color("#8B95A5"))
		"struct_beam_h":
			img.fill_rect(_tile_rect(c, r, 0, 10, 32, 12), Color("#4A4E55"))
			img.fill_rect(_tile_rect(c, r, 0, 10, 32, 2), Color("#6E747C"))
		"struct_beam_v":
			img.fill_rect(_tile_rect(c, r, 10, 0, 12, 32), Color("#4A4E55"))
			img.fill_rect(_tile_rect(c, r, 10, 0, 2, 32), Color("#6E747C"))
		"struct_shadow", "struct_ceiling":
			img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), Color(0, 0, 0, 0.35))
		"struct_duct", "struct_vent_big":
			img.fill_rect(_tile_rect(c, r, 2, 8, 28, 16), Color("#6E747C"))
			for x in range(4, 29, 4):
				img.fill_rect(_tile_rect(c, r, x, 10, 1, 12), Color("#4A4E55"))
		"struct_eave", "struct_ledge", "struct_trim":
			img.fill_rect(_tile_rect(c, r, 0, 22, 32, 10), Color("#3A414C"))
			img.fill_rect(_tile_rect(c, r, 0, 22, 32, 2), Color("#707A8A"))
		_:
			img.fill_rect(_tile_rect(c, r, 4, 4, 24, 24), Color("#5B6472"))


func _reserved_tile(img: Image, c: int, r: int, _name: String) -> void:
	var base := Color("#4A4E55") if (c + r) % 2 == 0 else Color("#44484F")
	img.fill_rect(_tile_rect(c, r, 0, 0, 32, 32), base)
	img.fill_rect(_tile_rect(c, r, 0, 0, 32, 1), Color(0, 0, 0, 0.25))
	img.fill_rect(_tile_rect(c, r, 15, 15, 2, 2), Color(0.6, 0.6, 0.6, 0.25))


# ================================================================== 预览
func _blit_tile(dst: Image, tiles: Image, col: int, row: int, dx: int, dy: int) -> void:
	dst.blend_rect(tiles, Rect2i(col * 32, row * 32, 32, 32), Vector2i(dx, dy))


func _make_interior_preview(tiles: Image) -> void:
	var img := Image.create(384, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	# 12×8；地板
	for ry in range(1, 7):
		for rx in range(1, 11):
			_blit_tile(img, tiles, (rx + ry) % 3 + 2, 0, rx * 32, ry * 32)
	# 墙
	for rx in range(0, 12):
		_blit_tile(img, tiles, 0, 1, rx * 32, 0)
		_blit_tile(img, tiles, 2, 1, rx * 32, 7 * 32)
	for ry in range(1, 7):
		_blit_tile(img, tiles, 3, 1, 0, ry * 32)
		_blit_tile(img, tiles, 1, 1, 11 * 32, ry * 32)
	_blit_tile(img, tiles, 4, 1, 0, 0)
	_blit_tile(img, tiles, 5, 1, 11 * 32, 0)
	_blit_tile(img, tiles, 7, 1, 0, 7 * 32)
	_blit_tile(img, tiles, 6, 1, 11 * 32, 7 * 32)
	# 门
	_blit_tile(img, tiles, 0, 2, 5 * 32, 7 * 32)
	# 柜台 + 收银 + 货架（商店）
	for i in 3:
		_blit_tile(img, tiles, 2, 3, (2 + i) * 32, 32)
	_blit_tile(img, tiles, 8, 3, 5 * 32, 32)
	_blit_tile(img, tiles, 11, 3, 10 * 32, 2 * 32)
	_blit_tile(img, tiles, 11, 3, 10 * 32, 3 * 32)
	_blit_tile(img, tiles, 12, 3, 9 * 32, 2 * 32)
	# 安全屋：床 + 桌 + 沙发
	_blit_tile(img, tiles, 4, 4, 2 * 32, 5 * 32)
	_blit_tile(img, tiles, 0, 4, 5 * 32, 4 * 32)
	_blit_tile(img, tiles, 2, 4, 5 * 32, 5 * 32)
	_blit_tile(img, tiles, 3, 4, 7 * 32, 5 * 32)
	_blit_tile(img, tiles, 0, 5, 3 * 32, 2 * 32)
	_blit_tile(img, tiles, 7, 5, 8 * 32, 2 * 32)
	_blit_tile(img, tiles, 6, 6, 5 * 32, 6 * 32)
	img.save_png(ProjectSettings.globalize_path(TILE_DIR + "/interior_preview.png"))


func _make_rotation_preview() -> void:
	var canvas := Image.create(1024, 512, false, Image.FORMAT_RGBA8)
	canvas.fill(Color("#1A1E24"))
	var cars := ["car_van_utility", "car_suv_urban", "car_gang_lowrider", "truck_tow"]
	for row in 4:
		var base := Image.load_from_file(ProjectSettings.globalize_path(
			VEH_DIR + "/%s.png" % cars[row]))
		for rot in 4:
			var cell_x := rot * 256
			var cell_y := row * 128
			# 车道背景 + 中线
			canvas.fill_rect(Rect2i(cell_x + 4, cell_y + 4, 248, 120), Color("#2B2F36"))
			for x in range(cell_x + 8, cell_x + 252, 16):
				canvas.fill_rect(Rect2i(x, cell_y + 63, 8, 2), Color("#4A4F58"))
			var img := base.duplicate()
			for i in rot:
				img.rotate_90(true)
			var px := cell_x + int((256 - img.get_width()) / 2.0)
			var py := cell_y + int((128 - img.get_height()) / 2.0)
			canvas.blend_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(px, py))
	canvas.save_png(ProjectSettings.globalize_path(DOC_DIR + "/ar-01-rotations.png"))
