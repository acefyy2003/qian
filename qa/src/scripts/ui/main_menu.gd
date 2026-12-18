class_name MainMenu
extends CanvasLayer
## 主菜单：标题、继续/新游戏/读取存档、设置、制作说明。

signal start_new
signal continue_game
signal load_slot_requested(slot: int)
signal quit_game

var root: Control
var painter: Control
var buttons: VBoxContainer
var settings: SettingsPanel
var credits: PanelContainer
var slots: SaveSlotsPanel
var _slots_dim: ColorRect
var _t := 0.0
var _save_label: Label
var _continue_btn: Button
var _title: Label
var _subtitle: Label
var _hint: Label
var _lang_btn: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	painter = Control.new()
	painter.set_anchors_preset(Control.PRESET_FULL_RECT)
	painter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(painter)
	painter.draw.connect(_draw_bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	box.offset_left = 150
	box.offset_top = -280
	box.offset_right = 640
	box.offset_bottom = 380
	box.add_theme_constant_override("separation", 12)
	root.add_child(box)
	buttons = box

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 96)
	_title.add_theme_color_override("font_color", Cfg.ACCENT)
	_title.add_theme_constant_override("outline_size", 10)
	_title.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08))
	box.add_child(_title)
	Loc.bind(_title, "game.title")
	_subtitle = Label.new()
	_subtitle.add_theme_font_size_override("font_size", 28)
	_subtitle.add_theme_color_override("font_color", Cfg.CYAN)
	box.add_child(_subtitle)
	Loc.bind(_subtitle, "game.subtitle")
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	box.add_child(spacer)

	_continue_btn = _menu_button("menu.continue", func() -> void:
		Audio.sfx("ui_click", -6.0)
		continue_game.emit())
	box.add_child(_continue_btn)
	_save_label = Label.new()
	_save_label.add_theme_font_size_override("font_size", 16)
	_save_label.add_theme_color_override("font_color", Cfg.TEXT_DIM)
	box.add_child(_save_label)
	box.add_child(_menu_button("menu.new_game", func() -> void:
		Audio.sfx("ui_click", -6.0)
		start_new.emit()))
	box.add_child(_menu_button("menu.load", func() -> void:
		_open_slots()))
	box.add_child(_menu_button("menu.settings", func() -> void: open_settings()))
	box.add_child(_menu_button("menu.credits", func() -> void: _toggle_credits()))
	box.add_child(_menu_button("menu.quit", func() -> void: quit_game.emit()))

	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 150
	_hint.offset_bottom = -50
	_hint.offset_top = -110
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", Cfg.TEXT_DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(760, 0)
	root.add_child(_hint)
	Loc.bind(_hint, "menu.controls_hint")

	_lang_btn = Button.new()
	_lang_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lang_btn.offset_left = -220
	_lang_btn.offset_right = -40
	_lang_btn.offset_top = 30
	_lang_btn.offset_bottom = 76
	_lang_btn.text = "中文 / EN"
	_lang_btn.set_meta("qa_id", "menu.lang")
	_lang_btn.pressed.connect(func() -> void:
		Loc.toggle_language()
		_refresh_save_info())
	root.add_child(_lang_btn)

	_slots_dim = ColorRect.new()
	_slots_dim.color = Color(0.01, 0.015, 0.025, 0.62)
	_slots_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slots_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slots_dim.visible = false
	root.add_child(_slots_dim)

	settings = SettingsPanel.new()
	settings.set_anchors_preset(Control.PRESET_CENTER)
	settings.offset_left = -320
	settings.offset_right = 320
	settings.offset_top = -300
	settings.offset_bottom = 300
	settings.visible = false
	settings.closed.connect(func() -> void: settings.visible = false)
	root.add_child(settings)

	slots = SaveSlotsPanel.new()
	slots.set_anchors_preset(Control.PRESET_CENTER)
	slots.offset_left = -380
	slots.offset_right = 380
	slots.offset_top = -320
	slots.offset_bottom = 320
	slots.visible = false
	slots.closed.connect(func() -> void:
		slots.visible = false
		_slots_dim.visible = false)
	slots.slot_selected.connect(func(slot: int, mode: String) -> void:
		_slots_dim.visible = false
		if mode == "recover":
			if Game.restore_from_backup(slot):
				Game.say(Loc.t("save.recovered"), Cfg.ACCENT)
			slots.visible = false
			load_slot_requested.emit(slot)
		elif mode == "load":
			slots.visible = false
			load_slot_requested.emit(slot))
	root.add_child(slots)

	credits = _build_credits()
	root.add_child(credits)
	_refresh_save_info()
	Loc.language_changed.connect(func(_l):
		_refresh_save_info()
		if slots.visible:
			slots.rebuild())


func _menu_button(key: String, cb: Callable) -> Button:
	var b := Button.new()
	Loc.bind(b, key)
	b.set_meta("qa_id", key)
	b.custom_minimum_size = Vector2(420, 54)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 26)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	return b


func _refresh_save_info() -> void:
	var slot := Game.latest_save_slot()
	if slot < 0:
		_continue_btn.disabled = true
		_save_label.text = Loc.t("menu.no_save")
		return
	var info := Game.save_info(slot)
	var meta: Dictionary = info.get("meta", {})
	var payload: Dictionary = info.get("payload", {})
	var summary: Dictionary = meta.get("summary", {})
	_continue_btn.disabled = false
	var title := Loc.save_mission_title(meta)
	var missions := int((payload.get("stats", {}) as Dictionary).get("missions", 0))
	_save_label.text = "%s · " % title + Loc.t("menu.save_info", {
		"money": Loc.thousands(int(payload.get("money", summary.get("money", 0)))),
		"missions": Loc.mission_count(missions),
		"time": Loc.format_datetime(str(meta.get("updated_at", ""))),
	})


func _open_slots() -> void:
	Audio.sfx("ui_click", -6.0)
	settings.visible = false
	credits.visible = false
	_slots_dim.visible = true
	slots.open("load")


## 供冒烟断言：读档暗底 alpha（面板关闭时为 0）。
func slots_backdrop_alpha() -> float:
	if _slots_dim == null or not _slots_dim.visible:
		return 0.0
	return _slots_dim.color.a


func _build_credits() -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -430
	p.offset_right = 430
	p.offset_top = -280
	p.offset_bottom = 280
	p.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var t := Label.new()
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", Cfg.ACCENT)
	v.add_child(t)
	Loc.bind(t, "credits.title")
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(780, 0)
	body.add_theme_font_size_override("font_size", 19)
	v.add_child(body)
	Loc.bind(body, "credits.body")
	var close := Button.new()
	Loc.bind(close, "menu.close")
	close.pressed.connect(func() -> void: p.visible = false)
	v.add_child(close)
	return p


func _toggle_credits() -> void:
	credits.visible = not credits.visible
	settings.visible = false
	slots.visible = false


func open_settings() -> void:
	Audio.sfx("ui_click", -8.0)
	settings.visible = true
	credits.visible = false
	slots.visible = false


## Esc：槽位先取消二次确认/返回；再关设置/制作说明；主菜单本身不退出。
func handle_esc() -> void:
	if slots.visible:
		if slots.handle_esc():
			return
		slots.visible = false
		_slots_dim.visible = false
		return
	if settings.visible:
		settings.visible = false
		return
	if credits.visible:
		credits.visible = false


func _process(delta: float) -> void:
	_t += delta
	painter.queue_redraw()


func _draw_bg() -> void:
	var vp := painter.size
	if vp.x <= 0:
		return
	var steps := 28
	for i in steps:
		var t := float(i) / steps
		var col := Color(0.03, 0.04, 0.07).lerp(Color(0.16, 0.09, 0.2), t)
		painter.draw_rect(Rect2(0, vp.y * t, vp.x, vp.y / steps + 1), col)
	var sun_pos := Vector2(vp.x * 0.72, vp.y * 0.34)
	for i in 12:
		painter.draw_circle(sun_pos, 150.0 - i * 10.0, Color(0.95, 0.35 - i * 0.02, 0.45, 0.05))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var base_y := vp.y * 0.78
	var x := 0.0
	while x < vp.x:
		var w := rng.randf_range(46, 120)
		var h := rng.randf_range(90, 380)
		var c := Color(0.06, 0.07, 0.11)
		painter.draw_rect(Rect2(x, base_y - h, w, h), c)
		for wy in range(int(base_y - h + 12), int(base_y - 10), 16):
			for wx in range(int(x + 8), int(x + w - 8), 14):
				if rng.randf() < 0.35:
					var lit := Color(0.95, 0.75, 0.35, 0.55) if rng.randf() < 0.7 else Color(0.4, 0.75, 0.95, 0.5)
					painter.draw_rect(Rect2(wx, wy, 5, 7), lit)
		x += w + rng.randf_range(6, 22)
	painter.draw_rect(Rect2(0, base_y, vp.x, vp.y - base_y), Color(0.04, 0.05, 0.07))
	for i in 6:
		var px := vp.x * (0.1 + i * 0.16)
		painter.draw_circle(Vector2(px, base_y + 40), 90.0, Color(0.95, 0.7, 0.3, 0.035))
	for y in range(0, int(vp.y), 4):
		painter.draw_rect(Rect2(0, y, vp.x, 1), Color(0, 0, 0, 0.06))
