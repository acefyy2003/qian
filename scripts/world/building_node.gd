class_name BuildingNode
extends Node2D
## 单栋建筑：绘制阴影、招牌与（未 tile 化时的）程序屋顶；tile 化建筑只保留招牌与阴影。

var data: Dictionary = {}
var _font: Font
var _last_night := -1.0


func setup(d: Dictionary) -> void:
	data = d
	position = (d["rect"] as Rect2).position
	_font = Cfg.font_bold
	_last_night = Game.night_factor
	queue_redraw()


## 由 CityBuilder 在夜色变化时统一调用，避免每栋建筑每帧轮询。
func set_night_factor(f: float) -> void:
	if absf(f - _last_night) > 0.02:
		_last_night = f
		queue_redraw()


func _draw() -> void:
	if data.is_empty():
		return
	var r: Rect2 = data["rect"]
	var size := r.size
	var local := Rect2(Vector2.ZERO, size)
	var col: Color = data["color"]
	var style := str(data.get("style", "oldtown"))
	var seed_v := int(data.get("seed", 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var detail := col.lightened(0.1)
	var dark := col.darkened(0.4)
	var tile_art := bool(data.get("tile_art", false))

	_draw_shadow(size)

	if tile_art:
		_draw_sign(size, col)
		return

	draw_rect(local, col)
	draw_rect(local, dark, false, 5.0)
	draw_rect(local.grow(-9), col.lightened(0.08), false, 2.0)

	var inner := local.grow(-14)
	if inner.size.x > 24 and inner.size.y > 24:
		match style:
			"downtown":
				draw_rect(inner, col.lightened(0.05))
				draw_rect(inner, dark, false, 2.0)
				for i in 3:
					var w := inner.size.x * 0.66
					var h := inner.size.y * 0.14
					var p := inner.position + Vector2((inner.size.x - w) * 0.5, inner.size.y * (0.18 + i * 0.22))
					draw_rect(Rect2(p, Vector2(w, h)), Color(0.16, 0.2, 0.25, 0.85))
					draw_rect(Rect2(p, Vector2(w, h)), Color(0.28, 0.36, 0.45), false, 1.0)
			"residential":
				var ridge := inner.position.y + inner.size.y * 0.5
				draw_line(Vector2(inner.position.x, ridge), Vector2(inner.end.x, ridge), dark, 2.0)
				draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.2, inner.size.y * 0.15),
					Vector2(inner.size.x * 0.6, inner.size.y * 0.24)), Color(0.3, 0.24, 0.2, 0.55))
			"neon":
				draw_rect(inner, col.darkened(0.12))
				var neon_col: Color = [Color(0.95, 0.25, 0.75), Color(0.25, 0.9, 0.95), Color(0.95, 0.7, 0.25)][rng.randi() % 3]
				draw_rect(Rect2(inner.position, Vector2(inner.size.x, 3)), neon_col)
				draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 3), Vector2(inner.size.x, 3)), neon_col.darkened(0.2))
			"docks":
				for i in range(4):
					var y := inner.position.y + inner.size.y * (0.15 + i * 0.22)
					draw_line(Vector2(inner.position.x + 6, y), Vector2(inner.end.x - 6, y), dark, 2.0)
				draw_rect(Rect2(inner.position + Vector2(8, 8), Vector2(inner.size.x * 0.3, inner.size.y * 0.28)),
					Color(0.5, 0.56, 0.6, 0.6))
			_:
				draw_rect(inner, col.darkened(0.05))
				draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.1, inner.size.y * 0.12),
					Vector2(inner.size.x * 0.35, inner.size.y * 0.3)), col.darkened(0.16))
				draw_rect(Rect2(inner.position + Vector2(inner.size.x * 0.6, inner.size.y * 0.55),
					Vector2(inner.size.x * 0.25, inner.size.y * 0.2)), col.darkened(0.2))

	# 空调外机 / 通风口
	var count := 2 + int(size.x * size.y / 90000.0)
	for i in count:
		var w := rng.randf_range(18, 34)
		var h := rng.randf_range(16, 28)
		var p := inner.position + Vector2(
			rng.randf_range(6, maxf(8, inner.size.x - w - 6)),
			rng.randf_range(6, maxf(8, inner.size.y - h - 6)))
		draw_rect(Rect2(p + Vector2(3, 3), Vector2(w, h)), Color(0, 0, 0, 0.22))
		draw_rect(Rect2(p, Vector2(w, h)), detail)
		draw_rect(Rect2(p, Vector2(w, h)), dark, false, 1.0)
		draw_line(p + Vector2(4, h * 0.5), p + Vector2(w - 4, h * 0.5), dark, 1.0)

	_draw_sign(size, col)


## 阴影：右下 (6,6)，alpha 随夜色从 0.26 降到 0.08，3 层柔化。
func _draw_shadow(size: Vector2) -> void:
	var bs: Dictionary = Data.building_style
	var sh: Dictionary = bs.get("shadow", {})
	var day_a := float(sh.get("day_alpha", 0.26))
	var night_a := float(sh.get("night_alpha", 0.08))
	var layers := maxi(1, int(sh.get("soft_layers", 3)))
	var off_arr: Array = sh.get("offset", [6, 6])
	var off := Vector2(float(off_arr[0]), float(off_arr[1]))
	var nf := clampf(Game.night_factor, 0.0, 1.0)
	var total := lerpf(day_a, night_a, nf)
	for i in layers:
		var grow := float(i) * 5.0
		var a := total / float(layers)
		draw_rect(Rect2(off + Vector2(-grow * 0.5, -grow * 0.5), size + Vector2(grow, grow)),
			Color(0, 0, 0, a))


func _draw_sign(size: Vector2, col: Color) -> void:
	if str(data.get("poi", "")) == "":
		return
	var sign_col: Color = data.get("sign", Color(0.9, 0.8, 0.4))
	var band := Rect2(Vector2(6, size.y - 26), Vector2(size.x - 12, 18))
	draw_rect(band, Color(0.06, 0.07, 0.09, 0.95))
	draw_rect(band, sign_col, false, 2.0)
	draw_rect(Rect2(Vector2(0, size.y - 7), Vector2(size.x, 5)), sign_col.darkened(0.3))
	if not bool(data.get("tile_art", false)):
		var door_w := minf(64.0, size.x * 0.3)
		draw_rect(Rect2(Vector2((size.x - door_w) * 0.5, size.y - 9), Vector2(door_w, 9)),
			Color(0.05, 0.05, 0.06))
	if _font:
		var label := _poi_label()
		if label != "":
			draw_string(_font, Vector2(6, size.y - 11), label, HORIZONTAL_ALIGNMENT_CENTER,
				size.x - 12, 15, sign_col.lightened(0.15))


func _poi_label() -> String:
	var key := str(data.get("label_key", ""))
	if key != "":
		return Loc.t(key)
	return str(data.get("label", ""))
