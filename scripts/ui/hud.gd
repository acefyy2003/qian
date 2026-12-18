class_name HUD
extends CanvasLayer
## 抬头显示：生命/护甲、金钱、通缉、武器弹药、小地图、目标、通知、对话、商店、地图、被捕/教学/重试。

const MINIMAP_SIZE := 300.0
const WORLD_PER_TEX := 16.0

var player: Player
var city: CityData
var missions: MissionManager
var root: Control
var painter: Control

var _clock := 0.0
var _redraw_t := 0.0
var _notifs: Array = []
var _damage_flash := 0.0
var _prompt := ""
var _objective := ""
var _objective_title := ""
var _wanted_pulse := 0.0

var dialog_panel: PanelContainer
var dialog_name: Label
var dialog_text: Label
var dialog_hint: Label
var _dialog_lines: Array = []
var _dialog_idx := 0
var _dialog_cb: Callable = Callable()
var _dialog_raw := ""

var list_panel: PanelContainer
var list_box: VBoxContainer
var shop_panel: PanelContainer
var shop_box: VBoxContainer
var shop_money: Label
var shop_close: Button
var result_panel: PanelContainer
var result_title: Label
var result_sub: Label
var result_close: Button
var result_t := 0.0
var _result_persistent := false
var _result_success := true
var _result_title_key := ""
var _result_reason := ""
var _result_retry := false
var _result_giver := ""
var _shop_poi := ""
var _list_poi := ""
var _list_data: Array = []

var map_open := false
var _show_help := false
var _death := false
var _arrest := false
var _arrest_fine := 0
var _arrest_t := 0.0
var _retry_hint := false

var _tutorial_key := ""
var _tutorial_t := 0.0
var _rob_state: Dictionary = {}
var _mission_prompt: Dictionary = {}
var _pending_failure: Dictionary = {}
var _fade_t := 0.0
var _fade_dur := 0.0

var star_tex: Texture2D = preload("res://assets/art/kit/ui/ui_star_full.png")
var star_empty_tex: Texture2D = preload("res://assets/art/kit/ui/ui_star_empty.png")
var cross_tex: Texture2D = preload("res://assets/art/kit/ui/ui_crosshair.png")
var minimap_frame_tex: Texture2D = preload("res://assets/art/kit/ui/ui_minimap_frame.png")
var minimap_tex: Texture2D
## 室内小地图（v0.1.5）：房间矩形 / 门 / 床；室外时 rect 为空。
var indoor_rect := Rect2()
var indoor_door := Vector2.ZERO
var indoor_bed := Vector2.ZERO


func setup(p: Player, c: CityData, m: MissionManager) -> void:
	player = p
	city = c
	missions = m
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	minimap_tex = c.map_texture
	_build()
	Game.notify.connect(_on_notify)
	Game.wanted_changed.connect(_on_wanted)
	Game.money_changed.connect(func(_v): _refresh_shop())
	player.damaged.connect(_on_damaged)
	Loc.language_changed.connect(func(_l): _apply_language())
	Game.flush_notify_queue()


func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	painter = Control.new()
	painter.set_anchors_preset(Control.PRESET_FULL_RECT)
	painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(painter)
	painter.draw.connect(_on_paint)

	dialog_panel = PanelContainer.new()
	dialog_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialog_panel.offset_left = -520
	dialog_panel.offset_right = 520
	dialog_panel.offset_top = -260
	dialog_panel.offset_bottom = -150
	dialog_panel.visible = false
	root.add_child(dialog_panel)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	dialog_panel.add_child(dv)
	dialog_name = _label("", 22, Cfg.ACCENT)
	dv.add_child(dialog_name)
	dialog_text = _label("", 24, Cfg.TEXT)
	dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text.custom_minimum_size = Vector2(980, 0)
	dv.add_child(dialog_text)
	dialog_hint = _label("", 16, Cfg.TEXT_DIM)
	dv.add_child(dialog_hint)
	Loc.bind(dialog_hint, "dialog.hint")

	list_panel = _center_panel(560, 620)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 10)
	list_panel.get_child(0).add_child(list_box)

	shop_panel = _center_panel(680, 720)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	shop_panel.get_child(0).add_child(sv)
	shop_money = _label("", 22, Cfg.ACCENT)
	sv.add_child(shop_money)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.add_child(scroll)
	shop_box = VBoxContainer.new()
	shop_box.custom_minimum_size = Vector2(620, 0)
	shop_box.add_theme_constant_override("separation", 6)
	scroll.add_child(shop_box)
	shop_close = Button.new()
	Loc.bind(shop_close, "menu.close")
	shop_close.set_meta("qa_id", "shop.close")
	shop_close.pressed.connect(close_shop)
	sv.add_child(shop_close)

	result_panel = _center_panel(640, 300)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	result_panel.get_child(0).add_child(rv)
	result_title = _label("", 40, Cfg.ACCENT)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(result_title)
	result_sub = _label("", 24, Cfg.TEXT)
	result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_sub.custom_minimum_size = Vector2(560, 0)
	rv.add_child(result_sub)
	result_close = Button.new()
	Loc.bind(result_close, "menu.close")
	result_close.set_meta("qa_id", "result.close")
	result_close.pressed.connect(hide_mission_failed)
	result_close.visible = false
	rv.add_child(result_close)
	result_panel.visible = false

	_apply_language()


func _center_panel(w: float, h: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -w * 0.5
	p.offset_right = w * 0.5
	p.offset_top = -h * 0.5
	p.offset_bottom = h * 0.5
	p.visible = false
	root.add_child(p)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	p.add_child(margin)
	return p


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ------------------------------------------------------------------ 外部状态
func set_robbery(state: Dictionary) -> void:
	_rob_state = state


func show_tutorial(key: String) -> void:
	_tutorial_key = key
	_tutorial_t = 4.0


func show_arrest(fine: int) -> void:
	_arrest = true
	_arrest_fine = fine
	_arrest_t = 0.0
	_death = false
	map_open = false
	Game.pop_ui("map")
	if result_panel and result_panel.visible:
		_stash_result()
		result_panel.visible = false
		Game.pop_ui("result")


func hide_arrest() -> void:
	_arrest = false
	_arrest_t = 0.0


func show_retry_hint() -> void:
	_retry_hint = true


func hide_retry_hint() -> void:
	_retry_hint = false


# ------------------------------------------------------------------ 绘制
func _on_paint() -> void:
	var vp := painter.size
	if vp.x <= 0:
		return
	var modal := is_ui_open()
	if not modal:
		_draw_status(vp)
		_draw_minimap(vp)
		_draw_weapon(vp)
		_draw_objective(vp)
		_draw_notifications(vp)
		_draw_prompt(vp)
		if _tutorial_t > 0.0:
			_draw_tutorial(vp)
		if _damage_flash > 0.01:
			painter.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.7, 0.05, 0.05, _damage_flash * 0.35))
		var hp := Game.health
		if hp < 35.0 and hp > 0.0:
			var a := (1.0 - hp / 35.0) * 0.22
			painter.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.5, 0.02, 0.02, a))
	if map_open:
		_draw_full_map(vp)
	if _show_help:
		_draw_help(vp)
	if _retry_hint and not modal:
		painter.draw_string(Cfg.font_bold, Vector2(0, vp.y - 268), Loc.t("mission.retry_hint"),
			HORIZONTAL_ALIGNMENT_CENTER, vp.x, 22, Cfg.ACCENT)
	if not modal and not player.dead and not _arrest:
		var mp := painter.get_local_mouse_position()
		painter.draw_texture_rect(cross_tex, Rect2(mp - Vector2(17, 17), Vector2(34, 34)), false,
			Color(1, 1, 1, 0.9))
	if _death:
		painter.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.35, 0.02, 0.02, 0.45))
		painter.draw_string(Cfg.font_bold, Vector2(0, vp.y * 0.44), Loc.t("death.title"),
			HORIZONTAL_ALIGNMENT_CENTER, vp.x, 64, Color(0.95, 0.9, 0.9))
		var death_sub := "death.sub"
		if missions and missions.has_active() and missions.has_retry():
			death_sub = "death.sub_mission"
		painter.draw_string(Cfg.font_regular, Vector2(0, vp.y * 0.44 + 52), Loc.t(death_sub),
			HORIZONTAL_ALIGNMENT_CENTER, vp.x, 24, Color(0.85, 0.8, 0.8))
	if _arrest:
		painter.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.08, 0.72))
		painter.draw_string(Cfg.font_bold, Vector2(0, vp.y * 0.42), Loc.t("arrest.title"),
			HORIZONTAL_ALIGNMENT_CENTER, vp.x, 58, Color(0.9, 0.92, 1.0))
		painter.draw_string(Cfg.font_regular, Vector2(0, vp.y * 0.42 + 46),
			Loc.t("arrest.sub", {"fine": _arrest_fine}),
			HORIZONTAL_ALIGNMENT_CENTER, vp.x, 26, Cfg.TEXT)
		if _arrest_t >= 0.3:
			painter.draw_string(Cfg.font_regular, Vector2(0, vp.y * 0.42 + 92), Loc.t("arrest.busted_hint"),
				HORIZONTAL_ALIGNMENT_CENTER, vp.x, 20, Cfg.ACCENT)
	if bool(Cfg.settings.get("show_fps", false)):
		painter.draw_string(Cfg.font_regular, Vector2(vp.x - 120, 24), "%d FPS" % Engine.get_frames_per_second(),
			HORIZONTAL_ALIGNMENT_RIGHT, 100, 16, Cfg.TEXT_DIM)
	if map_open:
		painter.draw_string(Cfg.font_bold, Vector2(0, 40), Loc.t("map.title") + "  [M]",
			HORIZONTAL_ALIGNMENT_CENTER, vp.x, 26, Cfg.ACCENT)
	if _fade_t > 0.0:
		var t := 1.0 - _fade_t / maxf(0.01, _fade_dur)
		var a := sin(clampf(t, 0.0, 1.0) * PI)
		painter.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.01, 0.02, a * 0.92))


func show_death() -> void:
	_death = true
	map_open = false
	Game.pop_ui("map")
	_arrest = false
	# 死亡优先级最高：先收起已显示的结果面板，失败参数挂起。
	if result_panel and result_panel.visible:
		_stash_result()
		result_panel.visible = false
		Game.pop_ui("result")


func hide_death(flush: bool = true) -> void:
	_death = false
	if flush:
		_flush_pending_failure()


func has_pending_failure() -> bool:
	return not _pending_failure.is_empty()


func clear_pending_failure() -> void:
	_pending_failure = {}


## 喷漆/黑屏过场：alpha 0→1→0 的淡出淡入。
func flash_fade(duration: float) -> void:
	_fade_dur = maxf(0.2, duration)
	_fade_t = _fade_dur


func _draw_status(vp: Vector2) -> void:
	var font: Font = Cfg.font_bold
	var x := 356.0
	var y := vp.y - 104.0
	var w := 320.0
	_bar(Rect2(x, y, w, 30), Game.health / Game.max_health, Color(0.28, 0.78, 0.42), Color(0.36, 0.9, 0.52))
	_bar(Rect2(x, y + 38, w, 22), Game.armor / Game.max_armor, Color(0.25, 0.47, 0.72), Color(0.4, 0.68, 0.95))
	painter.draw_string(font, Vector2(x + 8, y + 22), "%d" % int(ceil(Game.health)), HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
		Color(1, 1, 1, 0.95))
	if Game.armor > 0.5:
		painter.draw_string(font, Vector2(x + 8, y + 56), "%d" % int(ceil(Game.armor)), HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			Color(0.9, 0.95, 1, 0.9))
	var money_text := "$%s" % Loc.thousands(Game.money)
	painter.draw_string(font, Vector2(vp.x - 420, 58), money_text, HORIZONTAL_ALIGNMENT_RIGHT, 380, 38,
		Color(0.55, 0.92, 0.6))
	# 通缉星底板：空星在草地/红立面/夜景上也能读出（QA-1205）。
	var panel := star_panel_rect()
	painter.draw_rect(panel, Color(0.03, 0.04, 0.06, 0.55))
	painter.draw_rect(panel, Color(1, 1, 1, 0.10), false, 1.0)
	for i in 5:
		var star_pos := Vector2(panel.position.x + 12 + i * 58, 104)
		var filled := i < Game.wanted
		var alpha := 1.0 if filled else 0.65
		if filled and _wanted_pulse > 0.01:
			alpha = 0.75 + 0.25 * sin(_clock * 10.0)
		if not filled:
			painter.draw_circle(star_pos + Vector2(24, 24), 20.0, Color(0.02, 0.03, 0.05, 0.40))
		var tex := star_tex if filled else star_empty_tex
		var tint := Color(1.0, 0.86, 0.35, alpha) if filled else Color(1.0, 0.92, 0.65, alpha)
		painter.draw_texture_rect(tex, Rect2(star_pos, Vector2(48, 48)), false, tint)
	var dn := get_tree().get_first_node_in_group("daynight")
	var weather := get_tree().get_first_node_in_group("weather")
	var clock_text := "--:--"
	if dn and dn.has_method("clock_text"):
		clock_text = dn.clock_text()
	var wtxt := ""
	if weather:
		wtxt = Loc.t("weather." + str(weather.current))
	var dz := ""
	if city:
		dz = city.district_name_at(player.global_position)
	painter.draw_string(font, Vector2(vp.x - 420, 168), clock_text, HORIZONTAL_ALIGNMENT_RIGHT, 380, 24, Cfg.TEXT)
	painter.draw_string(Cfg.font_regular, Vector2(vp.x - 420, 198), wtxt + "  ·  " + dz,
		HORIZONTAL_ALIGNMENT_RIGHT, 380, 18, Cfg.TEXT_DIM)


func _bar(r: Rect2, ratio: float, fill: Color, light: Color) -> void:
	painter.draw_rect(r, Color(0.04, 0.05, 0.06, 0.75))
	painter.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), fill)
	painter.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), 4)), light)
	painter.draw_rect(r, Color(0.6, 0.65, 0.7, 0.5), false, 1.0)


func _draw_minimap(vp: Vector2) -> void:
	if not bool(Cfg.settings.get("minimap", true)):
		return
	var size := MINIMAP_SIZE
	var pos := Vector2(30, vp.y - size - 34)
	var frame := Rect2(pos, Vector2(size, size))
	if minimap_frame_tex:
		painter.draw_texture_rect(minimap_frame_tex, frame.grow(8), false, Color(0.8, 0.85, 0.95, 0.9))
	painter.draw_rect(frame, Color(0.1, 0.12, 0.15, 1.0))
	if not Game.indoor.is_empty() and indoor_rect.size.x > 0.0:
		_draw_indoor_minimap(frame, pos, size)
		return
	if minimap_tex:
		var view_world := 2100.0
		var tex_per_world := 1.0 / WORLD_PER_TEX
		var src_size := view_world * tex_per_world
		var center := player.global_position * tex_per_world
		var src := Rect2(center - Vector2(src_size, src_size) * 0.5, Vector2(src_size, src_size))
		var tex_size := Vector2(minimap_tex.get_width(), minimap_tex.get_height())
		src.position.x = clampf(src.position.x, 0.0, maxf(0.0, tex_size.x - src.size.x))
		src.position.y = clampf(src.position.y, 0.0, maxf(0.0, tex_size.y - src.size.y))
		painter.draw_texture_rect_region(minimap_tex, frame, src, Color(1, 1, 1, 1))
	var map_scale := size / 2100.0
	for p in get_tree().get_nodes_in_group("faction_cop"):
		if not is_instance_valid(p) or p.dead:
			continue
		var rel: Vector2 = (p.global_position - player.global_position) * map_scale
		if absf(rel.x) < size * 0.5 - 6 and absf(rel.y) < size * 0.5 - 6:
			painter.draw_circle(pos + Vector2(size, size) * 0.5 + rel, 4.0, Color(0.95, 0.35, 0.35))
	if missions:
		var mp := missions.marker_position()
		if mp != Vector2.ZERO:
			var rel2: Vector2 = (mp - player.global_position) * map_scale
			var limit := size * 0.5 - 12
			rel2 = rel2.clamp(Vector2(-limit, -limit), Vector2(limit, limit))
			painter.draw_circle(pos + Vector2(size, size) * 0.5 + rel2, 6.0, Cfg.ACCENT)
	var center2 := pos + Vector2(size, size) * 0.5
	painter.draw_circle(center2, 7.0, Color(0.15, 0.16, 0.2))
	var facing := player.aim_dir if player.vehicle == null else Vector2.UP.rotated(player.vehicle.rotation)
	var tip := center2 + facing * 12.0
	var back_l := center2 - facing * 7.0 + facing.orthogonal() * 6.0
	var back_r := center2 - facing * 7.0 - facing.orthogonal() * 6.0
	painter.draw_colored_polygon(PackedVector2Array([tip, back_l, back_r]), Color(0.4, 0.9, 0.95))
	painter.draw_rect(frame, Color(0.55, 0.6, 0.68, 0.9), false, 2.0)
	painter.draw_string(Cfg.font_bold, frame.position + Vector2(size * 0.5 - 8, 22), "N",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.9, 0.9, 0.9, 0.7))


func _draw_indoor_minimap(frame: Rect2, pos: Vector2, size: float) -> void:
	var r := indoor_rect.grow(36.0)
	var sc := minf((size - 26.0) / maxf(1.0, r.size.x), (size - 26.0) / maxf(1.0, r.size.y))
	var origin := pos + Vector2(size, size) * 0.5 - r.size * sc * 0.5
	painter.draw_rect(Rect2(origin, r.size * sc), Color(0.19, 0.16, 0.13))
	painter.draw_rect(Rect2(origin, r.size * sc), Color(0.68, 0.62, 0.5), false, 3.0)
	var door_rel := (indoor_door - r.position) * sc
	painter.draw_rect(Rect2(origin + door_rel - Vector2(9, 5), Vector2(18, 10)), Color(0.4, 0.85, 0.7))
	var bed_rel := (indoor_bed - r.position) * sc
	painter.draw_rect(Rect2(origin + bed_rel - Vector2(8, 8), Vector2(16, 16)), Color(0.55, 0.7, 0.95))
	var prel := (player.global_position - r.position) * sc
	painter.draw_circle(origin + prel, 6.0, Color(0.4, 0.9, 0.95))
	painter.draw_rect(frame, Color(0.55, 0.6, 0.68, 0.9), false, 2.0)


func _draw_indoor_full_map(vp: Vector2) -> void:
	var size := minf(vp.x, vp.y) - 260.0
	var r := indoor_rect.grow(40.0)
	var sc := minf(size / maxf(1.0, r.size.x), size / maxf(1.0, r.size.y))
	var origin := vp * 0.5 - r.size * sc * 0.5
	var room := Rect2(origin, r.size * sc)
	painter.draw_rect(room, Color(0.19, 0.16, 0.13))
	painter.draw_rect(room, Color(0.7, 0.64, 0.52), false, 4.0)
	var door_rel := (indoor_door - r.position) * sc
	painter.draw_rect(Rect2(origin + door_rel - Vector2(24, 10), Vector2(48, 20)), Color(0.4, 0.85, 0.7))
	var bed_rel := (indoor_bed - r.position) * sc
	painter.draw_rect(Rect2(origin + bed_rel - Vector2(20, 20), Vector2(40, 40)), Color(0.55, 0.7, 0.95))
	var prel := (player.global_position - r.position) * sc
	painter.draw_circle(origin + prel, 10.0, Color(0.4, 0.95, 1.0))
	painter.draw_string(Cfg.font_bold, Vector2(0, vp.y - 70), Loc.t("poi.safehouse_start"),
		HORIZONTAL_ALIGNMENT_CENTER, vp.x, 26, Cfg.ACCENT)


func _draw_weapon(vp: Vector2) -> void:
	var wd := Game.weapon_data()
	if wd.is_empty():
		return
	var font: Font = Cfg.font_bold
	var name := Loc.t(str(wd.get("name_key", "")))
	painter.draw_string(font, Vector2(vp.x - 420, vp.y - 104), name, HORIZONTAL_ALIGNMENT_RIGHT, 380, 22, Cfg.TEXT)
	var kind := str(wd.get("kind", "gun"))
	var ammo := "%d / %d" % [Game.mag(), Game.reserve()]
	var col := Cfg.TEXT
	if kind == "melee":
		ammo = Loc.t("hud.melee")
		col = Cfg.TEXT_DIM
	elif kind == "throwable":
		ammo = "× %d" % Game.reserve()
		if Game.reserve() <= 0:
			col = Cfg.RED
	else:
		if Game.mag() <= 0:
			col = Cfg.RED
		elif Game.mag() <= int(wd.get("mag", 12)) / 3:
			col = Cfg.ACCENT
	painter.draw_string(font, Vector2(vp.x - 420, vp.y - 60), ammo, HORIZONTAL_ALIGNMENT_RIGHT, 380, 34, col)
	if player.is_reloading:
		painter.draw_string(Cfg.font_regular, Vector2(vp.x - 420, vp.y - 32),
			Loc.t("hud.reloading"), HORIZONTAL_ALIGNMENT_RIGHT, 380, 16, Cfg.ACCENT_DIM)


func _draw_objective(vp: Vector2) -> void:
	if _objective == "":
		return
	var font: Font = Cfg.font_bold
	var box := Rect2(30, 28, 660, 96)
	painter.draw_rect(box, Color(0.05, 0.06, 0.08, 0.55))
	painter.draw_rect(Rect2(box.position, Vector2(5, box.size.y)), Cfg.ACCENT)
	var title := _objective_title
	if title == "":
		title = Loc.t("hud.objective")
	painter.draw_string(font, box.position + Vector2(18, 30), title, HORIZONTAL_ALIGNMENT_LEFT, 620, 20, Cfg.ACCENT)
	painter.draw_string(Cfg.font_regular, box.position + Vector2(18, 62), _objective,
		HORIZONTAL_ALIGNMENT_LEFT, 620, 22, Cfg.TEXT)
	if missions and missions.has_active():
		var t := int(ceil(missions.current_time_left()))
		if t > 0:
			painter.draw_string(font, box.position + Vector2(18, 88), "%02d:%02d" % [t / 60, t % 60],
				HORIZONTAL_ALIGNMENT_LEFT, 620, 18, Cfg.RED if t < 20 else Cfg.TEXT_DIM)


func _draw_notifications(vp: Vector2) -> void:
	var y := 230.0
	for n in _notifs:
		var a: float = clampf(n["t"], 0.0, 1.0)
		var col: Color = n["color"]
		var text: String = n["text"]
		var font: Font = Cfg.font_bold
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var box := Rect2(vp.x * 0.5 - w * 0.5 - 18, y - 26, w + 36, 38)
		painter.draw_rect(box, Color(0.05, 0.06, 0.08, 0.62 * a))
		painter.draw_rect(Rect2(box.position, Vector2(3, box.size.y)), Color(col.r, col.g, col.b, a))
		painter.draw_string(font, Vector2(box.position.x + 18, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
			Color(col.r, col.g, col.b, a))
		y += 44


func _draw_prompt(vp: Vector2) -> void:
	if _rob_state.get("active", false):
		var rt := str(_rob_state.get("name", ""))
		var text := Loc.t("prompt.rob_hold") + "  " + rt
		_draw_prompt_box(vp, text, 24, Cfg.ACCENT)
		var prog := clampf(float(_rob_state.get("progress", 0.0)) / maxf(0.01, float(_rob_state.get("required", 0.9))), 0.0, 1.0)
		var bar := Rect2(vp.x * 0.5 - 200, vp.y - 154, 400, 10)
		painter.draw_rect(bar, Color(0.05, 0.06, 0.08, 0.9))
		painter.draw_rect(Rect2(bar.position, Vector2(bar.size.x * prog, bar.size.y)), Cfg.ACCENT)
		painter.draw_rect(bar, Cfg.ACCENT_DIM, false, 1.0)
		return
	if not _mission_prompt.is_empty():
		var prog2 := clampf(float(_mission_prompt.get("progress", 0.0)) / maxf(0.01, float(_mission_prompt.get("required", 1.5))), 0.0, 1.0)
		_draw_prompt_box(vp, "[E] " + str(_mission_prompt.get("text", "")), 22, Cfg.CYAN)
		var bar2 := Rect2(vp.x * 0.5 - 200, vp.y - 154, 400, 10)
		painter.draw_rect(bar2, Color(0.05, 0.06, 0.08, 0.9))
		painter.draw_rect(Rect2(bar2.position, Vector2(bar2.size.x * prog2, bar2.size.y)), Cfg.CYAN)
		painter.draw_rect(bar2, Cfg.ACCENT_DIM, false, 1.0)
		return
	if _prompt == "":
		return
	_draw_prompt_box(vp, _prompt, 24, Cfg.TEXT)


func _draw_prompt_box(vp: Vector2, text: String, size: int, col: Color) -> void:
	var font: Font = Cfg.font_bold
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box := Rect2(vp.x * 0.5 - w * 0.5 - 26, vp.y - 210, w + 52, 46)
	painter.draw_rect(box, Color(0.04, 0.05, 0.07, 0.86))
	painter.draw_rect(box, Cfg.ACCENT_DIM, false, 2.0)
	painter.draw_string(font, Vector2(box.position.x + 26, box.position.y + 32), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_tutorial(vp: Vector2) -> void:
	var text := Loc.t(_tutorial_key)
	if text == _tutorial_key:
		return
	var font: Font = Cfg.font_bold
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var box := Rect2(vp.x * 0.5 - w * 0.5 - 24, 150, w + 48, 46)
	painter.draw_rect(box, Color(0.04, 0.06, 0.09, 0.82))
	painter.draw_rect(Rect2(box.position, Vector2(4, box.size.y)), Cfg.CYAN)
	painter.draw_string(font, Vector2(box.position.x + 22, box.position.y + 31), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Cfg.TEXT)


func _draw_full_map(vp: Vector2) -> void:
	painter.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.04, 0.88))
	if not Game.indoor.is_empty() and indoor_rect.size.x > 0.0:
		_draw_indoor_full_map(vp)
		return
	var size := minf(vp.x, vp.y) - 120.0
	var origin := Vector2((vp.x - size) * 0.5, (vp.y - size) * 0.5 + 20)
	var r := Rect2(origin, Vector2(size, size))
	painter.draw_rect(r, Color(0.06, 0.07, 0.09))
	if minimap_tex:
		painter.draw_texture_rect(minimap_tex, r, false, Color(1, 1, 1, 1))
	for pid in city.pois.keys():
		var poi: Dictionary = city.pois[pid]
		var rel: Vector2 = (poi["pos"] - Vector2.ZERO) / (city.w * 32.0)
		var p := r.position + rel * size
		painter.draw_circle(p, 5.0, poi.get("sign", Cfg.ACCENT))
		if bool(Cfg.settings.get("minimap", true)):
			painter.draw_string(Cfg.font_regular, p + Vector2(8, 6), Loc.t(str(poi["name"])),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.92, 0.95, 0.9))
	var ppos := player.global_position / (city.w * 32.0) * size
	painter.draw_circle(r.position + ppos, 7.0, Color(0.4, 0.95, 1.0))
	if missions:
		var mp := missions.marker_position()
		if mp != Vector2.ZERO:
			var mrel := mp / (city.w * 32.0) * size
			painter.draw_circle(r.position + mrel, 7.0, Cfg.ACCENT)
	painter.draw_rect(r, Color(0.5, 0.55, 0.62, 0.8), false, 2.0)


func _draw_help(vp: Vector2) -> void:
	var lines := [
		"WASD 移动 / Move    Shift 疾跑 / Sprint",
		"鼠标瞄准 左键射击/挥击 右键精确瞄准",
		"R 换弹  1-7 武器（5 拳 6 球棒 7 手雷）  F 上下车",
		"E 互动 / 商店 / 接任务 / 长按抢劫   G 投降",
		"M 地图   Esc 暂停   F1 帮助   H 喇叭   Space 手刹",
	]
	var box := Rect2(vp.x - 680, vp.y - 320, 640, 200)
	painter.draw_rect(box, Color(0.04, 0.05, 0.07, 0.9))
	painter.draw_rect(box, Cfg.ACCENT_DIM, false, 2.0)
	var y := box.position.y + 34
	for i in lines.size():
		painter.draw_string(Cfg.font_regular, Vector2(box.position.x + 18, y), lines[i],
			HORIZONTAL_ALIGNMENT_LEFT, 600, 17, Cfg.TEXT if i < 4 else Cfg.TEXT_DIM)
		y += 32


# ------------------------------------------------------------------ 逻辑
func _process(delta: float) -> void:
	_clock += delta
	_damage_flash = maxf(0.0, _damage_flash - delta * 2.2)
	_wanted_pulse = maxf(0.0, _wanted_pulse - delta * 0.5)
	_tutorial_t = maxf(0.0, _tutorial_t - delta)
	_fade_t = maxf(0.0, _fade_t - delta)
	if _arrest:
		_arrest_t += delta
	if result_panel and result_panel.visible and not _result_persistent:
		result_t -= delta
		if result_t <= 0.0:
			result_panel.visible = false
			Game.pop_ui("result")
	for n in _notifs:
		n["t"] -= delta * 0.7
	_notifs = _notifs.filter(func(n): return n["t"] > 0.0)
	_update_prompt()
	if player:
		if _death:
			_objective = ""
			_objective_title = ""
			_mission_prompt = {}
		else:
			_objective = missions.current_objective() if missions else ""
			_objective_title = missions.current_title() if missions else ""
			_mission_prompt = missions.mission_interact_state() if missions else {}
	# HUD 绘制限流到 45 Hz，降低软件渲染下的每帧开销。
	_redraw_t += delta
	if _redraw_t >= 1.0 / 45.0:
		_redraw_t = 0.0
		painter.queue_redraw()


func _update_prompt() -> void:
	_prompt = ""
	if is_ui_open() or player == null or player.dead or player.vehicle != null:
		return
	if not Game.indoor.is_empty():
		if indoor_rect.size.x <= 0.0:
			return
		if player.global_position.distance_to(indoor_bed) <= 72.0:
			_prompt = "[E] " + Loc.t("menu.save")
		elif player.global_position.distance_to(indoor_door) <= 96.0:
			_prompt = "[E] " + Loc.t("menu.quit")
		return
	if _rob_state.get("active", false):
		return
	if not _mission_prompt.is_empty():
		return
	if missions:
		var cj := missions.carjack_prompt()
		if cj != "":
			_prompt = "[F] " + cj
			return
	var best := ""
	var best_d := 130.0
	for pid in city.pois.keys():
		var poi: Dictionary = city.pois[pid]
		var d: float = player.global_position.distance_to(poi["pos"])
		if d < best_d:
			best_d = d
			best = pid
	if best != "":
		var poi2: Dictionary = city.pois[best]
		var verb := Loc.t("prompt.enter")
		if str(poi2.get("type", "")) == "safehouse":
			verb = Loc.t("prompt.safehouse")
		elif missions and not missions.available_for(best).is_empty():
			verb = Loc.t("prompt.mission")
		_prompt = "[E] %s %s" % [verb, Loc.t(str(poi2["name"]))]


func _on_notify(text: String, color: Color) -> void:
	_notifs.append({"text": text, "color": color, "t": 3.6})
	if _notifs.size() > 5:
		_notifs.pop_front()


func _on_wanted(stars: int) -> void:
	if stars > 0:
		_wanted_pulse = 1.0


func _on_damaged(_amount: float) -> void:
	_damage_flash = 1.0


func set_objective(text: String) -> void:
	_objective = text


func is_ui_open() -> bool:
	return Game.any_modal_open()


# ------------------------------------------------------------------ 对话
func show_dialog(lines: Array, on_done: Callable) -> void:
	_dialog_lines = lines
	_dialog_idx = 0
	_dialog_cb = on_done
	dialog_panel.visible = true
	Game.push_ui("dialog")
	_show_dialog_line()


func _show_dialog_line() -> void:
	if _dialog_idx >= _dialog_lines.size():
		var cb := _dialog_cb
		hide_dialog()
		if cb.is_valid():
			cb.call()
		return
	var raw := str(_dialog_lines[_dialog_idx])
	_dialog_raw = raw
	var parts := raw.split("|", false, 1)
	var speaker := parts[0] if parts.size() > 1 else ""
	var key := parts[1] if parts.size() > 1 else raw
	dialog_name.text = Loc.t(speaker) if speaker != "" else ""
	dialog_text.text = Loc.t(key)
	_dialog_idx += 1


func hide_dialog() -> void:
	if dialog_panel and dialog_panel.visible:
		dialog_panel.visible = false
		Game.pop_ui("dialog")
	_dialog_lines = []
	_dialog_cb = Callable()


func advance_dialog() -> void:
	if dialog_panel.visible:
		Audio.sfx("ui_click", -14.0, 1.2)
		_show_dialog_line()


# ------------------------------------------------------------------ 任务列表
func show_mission_list(poi_id: String, list: Array) -> void:
	_list_poi = poi_id
	_list_data = list
	for c in list_box.get_children():
		c.queue_free()
	var title := _label(Loc.t("mission.available"), 30, Cfg.ACCENT)
	list_box.add_child(title)
	if list.is_empty():
		var empty := _label(Loc.t("mission.none"), 22, Cfg.TEXT_DIM)
		list_box.add_child(empty)
	for mi in list.size():
		var m: Dictionary = list[mi]
		var card := PanelContainer.new()
		list_box.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		card.add_child(v)
		var t := _label(Loc.t(str(m.get("title", ""))), 24, Cfg.TEXT)
		v.add_child(t)
		var b := _label(Loc.t(str(m.get("brief", ""))), 18, Cfg.TEXT_DIM)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(500, 0)
		v.add_child(b)
		var reward: Dictionary = m.get("reward", {})
		var rtxt := Loc.t("mission.reward") + " "
		if int(reward.get("money", 0)) > 0:
			rtxt += "$%d " % int(reward["money"])
		if reward.has("weapon"):
			rtxt += Loc.t("weapon." + str(reward["weapon"])) + " "
		if reward.has("armor"):
			rtxt += Loc.t("hud.armor") + "+%d" % int(reward["armor"])
		var r := _label(rtxt, 17, Cfg.ACCENT_DIM)
		v.add_child(r)
		var btn := Button.new()
		btn.text = Loc.t("mission.accept")
		btn.set_meta("qa_id", "mission.accept.%d" % mi)
		btn.pressed.connect(func() -> void:
			close_mission_list()
			if missions:
				missions.offer(m))
		v.add_child(btn)
	var leave := Button.new()
	leave.text = Loc.t("menu.close")
	leave.set_meta("qa_id", "mission.list.close")
	leave.pressed.connect(close_mission_list)
	list_box.add_child(leave)
	var was_open := list_panel.visible
	list_panel.visible = true
	if not was_open:
		Game.push_ui("mission_list")


func close_mission_list() -> void:
	if list_panel.visible:
		list_panel.visible = false
		Game.pop_ui("mission_list")


# ------------------------------------------------------------------ 商店
func open_shop(poi_id: String) -> void:
	_shop_poi = poi_id
	var was_open := shop_panel.visible
	var poi: Dictionary = city.pois.get(poi_id, {})
	var shop_id := str(poi.get("shop", "convenience"))
	var shop: Dictionary = Data.shop(shop_id)
	if shop.is_empty():
		shop = Data.shop("convenience")
	for c in shop_box.get_children():
		c.queue_free()
	var title := _label(Loc.t(str(poi.get("name", shop.get("title", "")))), 32, Cfg.ACCENT)
	shop_box.add_child(title)
	var sub := _label(Loc.t(str(shop.get("subtitle", ""))), 18, Cfg.TEXT_DIM)
	shop_box.add_child(sub)
	shop_money.text = "$%s" % Loc.thousands(Game.money)
	for item in shop.get("items", []):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		shop_box.add_child(row)
		var name := _item_name(item)
		var lbl := _label(name, 21, Cfg.TEXT)
		lbl.custom_minimum_size = Vector2(360, 0)
		row.add_child(lbl)
		var price := int(item.get("price", 0))
		var price_lbl := _label(("$%d" % price) if price > 0 else Loc.t("shop.free"), 20,
			Cfg.ACCENT if Game.can_afford(price) else Cfg.RED)
		price_lbl.custom_minimum_size = Vector2(110, 0)
		row.add_child(price_lbl)
		var btn := Button.new()
		var kind := str(item.get("kind", ""))
		btn.text = Loc.t("shop.buy")
		btn.set_meta("qa_id", "shop.buy." + kind)
		btn.disabled = (not Game.can_afford(price)) or (kind == "weapon" and Game.has_weapon(str(item.get("id", ""))))
		if kind == "weapon" and Game.has_weapon(str(item.get("id", ""))):
			btn.text = Loc.t("shop.owned")
		if kind == "save":
			btn.text = Loc.t("shop.save")
		btn.pressed.connect(_buy.bind(item))
		row.add_child(btn)
	shop_panel.visible = true
	if not was_open:
		Game.push_ui("shop")


func _item_name(item: Dictionary) -> String:
	var kind := str(item.get("kind", ""))
	match kind:
		"weapon":
			var wid := str(item.get("id", ""))
			var wd := Data.weapon(wid)
			var k := str(wd.get("name_key", "weapon." + wid))
			return Loc.t(k)
		"ammo":
			var wid2 := str(item.get("id", "pistol"))
			if wid2 == "grenade":
				return Loc.t("shop.grenade_pack", {"n": int(item.get("amount", 2))})
			return Loc.t("shop.ammo", {"n": int(item.get("amount", 30)),
				"w": Loc.t(str(Data.weapon(wid2).get("name_key", "weapon.pistol")))})
		"armor":
			return Loc.t("shop.armor", {"n": int(item.get("amount", 25))})
		"health":
			return Loc.t("shop.health", {"n": int(item.get("amount", 50))})
		"save":
			return Loc.t("shop.saveitem")
	return kind


func _buy(item: Dictionary) -> void:
	var price := int(item.get("price", 0))
	if not Game.can_afford(price):
		return
	var kind := str(item.get("kind", ""))
	match kind:
		"weapon":
			if Game.has_weapon(str(item.get("id", ""))):
				return
			Game.add_money(-price, false)
			Game.give_weapon(str(item.get("id", "")))
		"ammo":
			Game.add_money(-price, false)
			Game.add_ammo(str(item.get("id", "pistol")), int(item.get("amount", 30)))
		"armor":
			Game.add_money(-price, false)
			Game.add_armor(float(item.get("amount", 25)))
		"health":
			Game.add_money(-price, false)
			Game.heal(float(item.get("amount", 50)))
		"save":
			Game.player_pos = player.global_position
			if Game.save_game(Game.last_slot_used if Game.last_slot_used > 0 else 1):
				Game.rest()
				Game.say(Loc.t("save.rest"), Cfg.ACCENT)
	Audio.sfx("cash", -3.0)
	Game.autosave()
	open_shop(_shop_poi)


func _refresh_shop() -> void:
	if shop_panel and shop_panel.visible:
		open_shop(_shop_poi)


func close_shop() -> void:
	if shop_panel.visible:
		shop_panel.visible = false
		Game.pop_ui("shop")


# ------------------------------------------------------------------ 结果
func show_mission_result(mission: Dictionary, success: bool, text: String) -> void:
	_result_success = success
	_result_title_key = str(mission.get("title", ""))
	_result_reason = ""
	_result_retry = false
	_result_giver = ""
	_result_persistent = false
	_render_result(text)
	result_panel.visible = true
	result_t = 5.0
	result_close.visible = false
	# 结果面板入栈但不暂停世界（QA-1301 / 模态栈契约）。
	Game.push_ui("result")


## 失败面板：持久显示，关闭后 HUD 仍保留回发布点/检查点指引。
## 死亡/被捕优先级更高时只挂起参数，等遮罩结束后再显示（QA-1201）。
func show_mission_failed(title_key: String, reason: String, retry: bool, giver_poi: String) -> void:
	_result_success = false
	_result_title_key = title_key
	_result_reason = reason
	_result_retry = retry
	_result_giver = giver_poi
	_result_persistent = true
	if _death or _arrest:
		_pending_failure = {"title_key": title_key, "reason": reason, "retry": retry, "giver": giver_poi}
		return
	_render_result("")
	result_panel.visible = true
	result_close.visible = true
	Game.push_ui("result")


func _stash_result() -> void:
	if _result_success or not _result_persistent:
		return
	_pending_failure = {"title_key": _result_title_key, "reason": _result_reason,
		"retry": _result_retry, "giver": _result_giver}


func _flush_pending_failure() -> void:
	if _pending_failure.is_empty():
		return
	var p := _pending_failure
	_pending_failure = {}
	show_mission_failed(str(p["title_key"]), str(p["reason"]), bool(p["retry"]), str(p["giver"]))


func hide_mission_failed() -> void:
	if result_panel and result_panel.visible:
		result_panel.visible = false
	Game.pop_ui("result")


## Esc/关闭按钮/成功自动关闭的统一出口：只隐藏可见面板并弹一次 result。
func close_result() -> void:
	if result_panel == null:
		return
	if result_panel.visible:
		result_panel.visible = false
	Game.pop_ui("result")


func _poi_name(pid: String) -> String:
	if pid == "" or city == null or not city.pois.has(pid):
		return ""
	return Loc.t(str(city.pois[pid].get("name", pid)))


func _render_result(text: String) -> void:
	result_title.text = Loc.t("mission.success") if _result_success else Loc.t("mission.failed_title")
	result_title.add_theme_color_override("font_color", Cfg.ACCENT if _result_success else Cfg.RED)
	if _result_success:
		result_sub.text = "%s\n%s" % [Loc.t(_result_title_key), text]
		return
	var lines: Array = [Loc.t(_result_title_key), Loc.t("mission.failed." + _result_reason)]
	if _result_retry:
		lines.append(Loc.t("mission.retry_hint"))
	else:
		lines.append(Loc.t("mission.retry_none"))
		var giver := _poi_name(_result_giver)
		lines.append(Loc.t("mission.return_giver") + ("  ·  " + giver if giver != "" else ""))
	result_sub.text = "\n".join(lines)


# ------------------------------------------------------------------ 输入
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("confirm"):
		if dialog_panel.visible and Game.top_modal() == "dialog":
			advance_dialog()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("map"):
		if map_allowed():
			if map_open:
				close_map()
			else:
				open_map()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("help"):
		if help_allowed():
			if _show_help:
				close_help()
			else:
				open_help()
			get_viewport().set_input_as_handled()


func star_panel_rect() -> Rect2:
	var vp := painter.size if painter else Vector2.ZERO
	return Rect2(vp.x - 342.0, 98.0, 300.0, 56.0)


func star_states() -> Array:
	var out: Array = []
	for i in 5:
		out.append("filled" if i < Game.wanted else "empty-with-base")
	return out


func money_rect() -> Rect2:
	var vp := painter.size if painter else Vector2.ZERO
	return Rect2(vp.x - 420.0, 26.0, 380.0, 36.0)


func clock_rect() -> Rect2:
	var vp := painter.size if painter else Vector2.ZERO
	return Rect2(vp.x - 420.0, 154.0, 380.0, 52.0)


func minimap_rect() -> Rect2:
	var vp := painter.size if painter else Vector2.ZERO
	return Rect2(30.0, vp.y - MINIMAP_SIZE - 34.0, MINIMAP_SIZE, MINIMAP_SIZE)


func menu_allowed() -> bool:
	return not Game.player_dead and not Game.arresting and not Game.loading \
		and not Game.any_modal_open()


func map_allowed() -> bool:
	return Game.top_modal() == "map" or menu_allowed()


func help_allowed() -> bool:
	return Game.top_modal() == "help" or menu_allowed()


func open_map() -> void:
	if map_open:
		return
	map_open = true
	Game.push_ui("map")


func close_map() -> void:
	map_open = false
	Game.pop_ui("map")


func _toggle_map() -> void:
	if map_open:
		close_map()
	elif map_allowed():
		open_map()


func open_help() -> void:
	_show_help = true
	Game.push_ui("help")


func close_help() -> void:
	_show_help = false
	Game.pop_ui("help")


func _open_help() -> void:
	open_help()


func _close_help() -> void:
	close_help()


func _apply_language() -> void:
	if dialog_hint:
		dialog_hint.text = Loc.t("dialog.hint")
	if dialog_panel and dialog_panel.visible:
		var parts := _dialog_raw.split("|", false, 1)
		var speaker := parts[0] if parts.size() > 1 else ""
		var key := parts[1] if parts.size() > 1 else _dialog_raw
		dialog_name.text = Loc.t(speaker) if speaker != "" else ""
		dialog_text.text = Loc.t(key)
	if shop_panel and shop_panel.visible:
		open_shop(_shop_poi)
	if list_panel and list_panel.visible:
		show_mission_list(_list_poi, _list_data)
	if result_panel and result_panel.visible:
		_render_result("")
