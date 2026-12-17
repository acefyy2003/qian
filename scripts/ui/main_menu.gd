class_name MainMenu
extends CanvasLayer
## 主菜单：标题、开始/继续、设置、制作说明。

signal start_new
signal continue_game
signal quit_game

var root: Control
var painter: Control
var buttons: VBoxContainer
var settings: SettingsPanel
var credits: PanelContainer
var _t := 0.0
var _save_label: Label
var _continue_btn: Button
var _title: Label
var _subtitle: Label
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
	box.offset_top = -240
	box.offset_right = 640
	box.offset_bottom = 340
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)
	buttons = box

	_title = Label.new()
	_title.text = Loc.t("game.title")
	_title.add_theme_font_size_override("font_size", 96)
	_title.add_theme_color_override("font_color", Cfg.ACCENT)
	_title.add_theme_constant_override("outline_size", 10)
	_title.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.08))
	box.add_child(_title)
	_subtitle = Label.new()
	_subtitle.text = Loc.t("game.subtitle")
	_subtitle.add_theme_font_size_override("font_size", 28)
	_subtitle.add_theme_color_override("font_color", Cfg.CYAN)
	box.add_child(_subtitle)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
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
	box.add_child(_menu_button("menu.settings", func() -> void: open_settings()))
	box.add_child(_menu_button("menu.credits", func() -> void: _toggle_credits()))
	box.add_child(_menu_button("menu.quit", func() -> void: quit_game.emit()))

	var hint := Label.new()
	hint.text = Loc.t("menu.controls_hint")
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 150
	hint.offset_bottom = -50
	hint.offset_top = -110
	hint.add_theme_font_size_override("font_size", 17)
	hint.add_theme_color_override("font_color", Cfg.TEXT_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(700, 0)
	root.add_child(hint)

	_lang_btn = Button.new()
	_lang_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lang_btn.offset_left = -220
	_lang_btn.offset_right = -40
	_lang_btn.offset_top = 30
	_lang_btn.offset_bottom = 76
	_lang_btn.text = "中文 / EN"
	_lang_btn.pressed.connect(func() -> void:
		Loc.toggle_language()
		_refresh_texts())
	root.add_child(_lang_btn)

	settings = SettingsPanel.new()
	settings.set_anchors_preset(Control.PRESET_CENTER)
	settings.offset_left = -320
	settings.offset_right = 320
	settings.offset_top = -300
	settings.offset_bottom = 300
	settings.visible = false
	settings.closed.connect(func() -> void: settings.visible = false)
	root.add_child(settings)

	credits = _build_credits()
	root.add_child(credits)
	_refresh_save_info()
	Loc.language_changed.connect(func(_l): _refresh_texts())


func _menu_button(key: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = Loc.t(key)
	b.custom_minimum_size = Vector2(420, 58)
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
	_continue_btn.disabled = false
	_save_label.text = Loc.t("menu.save_info", {
		"money": int(info.get("money", 0)),
		"missions": int((info.get("stats", {}) as Dictionary).get("missions", 0)),
		"time": str(info.get("saved_at", "")),
	})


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
	t.text = Loc.t("credits.title")
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", Cfg.ACCENT)
	v.add_child(t)
	var body := Label.new()
	body.text = Loc.t("credits.body")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(780, 0)
	body.add_theme_font_size_override("font_size", 19)
	v.add_child(body)
	var close := Button.new()
	close.text = Loc.t("menu.close")
	close.pressed.connect(func() -> void: p.visible = false)
	v.add_child(close)
	return p


func _toggle_credits() -> void:
	credits.visible = not credits.visible
	settings.visible = false


func open_settings() -> void:
	Audio.sfx("ui_click", -8.0)
	settings.visible = true
	credits.visible = false


func _refresh_texts() -> void:
	if _title:
		_title.text = Loc.t("game.title")
		_subtitle.text = Loc.t("game.subtitle")
	_refresh_save_info()


func _process(delta: float) -> void:
	_t += delta
	painter.queue_redraw()


func _draw_bg() -> void:
	var vp := painter.size
	if vp.x <= 0:
		return
	# 渐变夜空
	var steps := 28
	for i in steps:
		var t := float(i) / steps
		var col := Color(0.03, 0.04, 0.07).lerp(Color(0.16, 0.09, 0.2), t)
		painter.draw_rect(Rect2(0, vp.y * t, vp.x, vp.y / steps + 1), col)
	# 霓虹落日
	var sun_pos := Vector2(vp.x * 0.72, vp.y * 0.34)
	for i in 12:
		painter.draw_circle(sun_pos, 150.0 - i * 10.0, Color(0.95, 0.35 - i * 0.02, 0.45, 0.05))
	# 远景城市剪影
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var base_y := vp.y * 0.78
	var x := 0.0
	while x < vp.x:
		var w := rng.randf_range(46, 120)
		var h := rng.randf_range(90, 380)
		var c := Color(0.06, 0.07, 0.11)
		painter.draw_rect(Rect2(x, base_y - h, w, h), c)
		# 窗户灯光
		for wy in range(int(base_y - h + 12), int(base_y - 10), 16):
			for wx in range(int(x + 8), int(x + w - 8), 14):
				if rng.randf() < 0.35:
					var lit := Color(0.95, 0.75, 0.35, 0.55) if rng.randf() < 0.7 else Color(0.4, 0.75, 0.95, 0.5)
					painter.draw_rect(Rect2(wx, wy, 5, 7), lit)
		x += w + rng.randf_range(6, 22)
	painter.draw_rect(Rect2(0, base_y, vp.x, vp.y - base_y), Color(0.04, 0.05, 0.07))
	# 街道光晕
	for i in 6:
		var px := vp.x * (0.1 + i * 0.16)
		painter.draw_circle(Vector2(px, base_y + 40), 90.0, Color(0.95, 0.7, 0.3, 0.035))
	# 扫描线
	for y in range(0, int(vp.y), 4):
		painter.draw_rect(Rect2(0, y, vp.x, 1), Color(0, 0, 0, 0.06))
	painter.draw_rect(Rect2(0, 0, vp.x, vp.y), Color(0, 0, 0, 0))
