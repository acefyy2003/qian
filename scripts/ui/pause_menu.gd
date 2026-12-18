class_name PauseMenu
extends CanvasLayer
## 暂停菜单：继续、保存/读取存档槽、设置、放弃任务、返回主菜单。

signal resume_requested
signal save_requested
signal load_requested
signal load_slot_requested(slot: int)
signal abandon_requested
signal menu_requested

var root: Control
var main_panel: VBoxContainer
var panel: PanelContainer
var settings: SettingsPanel
var slots: SaveSlotsPanel
var _slots_dim: ColorRect
var _title: Label
var _abandon_btn: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -240
	panel.offset_right = 240
	panel.offset_top = -330
	panel.offset_bottom = 330
	root.add_child(panel)
	main_panel = VBoxContainer.new()
	main_panel.add_theme_constant_override("separation", 10)
	panel.add_child(main_panel)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_color_override("font_color", Cfg.ACCENT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_panel.add_child(_title)
	Loc.bind(_title, "menu.pause")

	var btn_resume := _button("menu.resume", func() -> void: resume_requested.emit())
	var btn_save := _button("menu.save", func() -> void: _open_slots("save"))
	var btn_load := _button("menu.load", func() -> void: _open_slots("load"))
	var btn_quick := _button("menu.load_quick", func() -> void:
		Audio.sfx("ui_click", -8.0)
		load_requested.emit())
	_abandon_btn = _button("menu.abandon", func() -> void: abandon_requested.emit())
	var btn_settings := _button("menu.settings", func() -> void: open_settings())
	var btn_menu := _button("menu.main_menu", func() -> void: menu_requested.emit())
	for b in [btn_resume, btn_save, btn_load, btn_quick, _abandon_btn, btn_settings, btn_menu]:
		main_panel.add_child(b)
	var hint := Label.new()
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Cfg.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(420, 0)
	main_panel.add_child(hint)
	Loc.bind(hint, "menu.pause_hint")

	settings = SettingsPanel.new()
	settings.set_anchors_preset(Control.PRESET_CENTER)
	settings.offset_left = -320
	settings.offset_right = 320
	settings.offset_top = -300
	settings.offset_bottom = 300
	settings.visible = false
	settings.closed.connect(func() -> void:
		settings.visible = false
		panel.visible = true)
	root.add_child(settings)

	_slots_dim = ColorRect.new()
	_slots_dim.color = Color(0.01, 0.015, 0.025, 0.62)
	_slots_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slots_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slots_dim.visible = false
	root.add_child(_slots_dim)

	slots = SaveSlotsPanel.new()
	slots.set_anchors_preset(Control.PRESET_CENTER)
	slots.offset_left = -380
	slots.offset_right = 380
	slots.offset_top = -320
	slots.offset_bottom = 320
	slots.visible = false
	slots.closed.connect(func() -> void:
		slots.visible = false
		_slots_dim.visible = false
		panel.visible = true)
	slots.slot_selected.connect(_on_slot_selected)
	root.add_child(slots)


func _button(key: String, cb: Callable) -> Button:
	var b := Button.new()
	Loc.bind(b, key)
	b.set_meta("qa_id", key)
	b.custom_minimum_size = Vector2(380, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(func() -> void:
		Audio.sfx("ui_click", -8.0)
		cb.call())
	return b


func open() -> void:
	visible = true
	settings.visible = false
	slots.visible = false
	_slots_dim.visible = false
	panel.visible = true
	Game.push_ui("pause")


func close() -> void:
	if visible:
		visible = false
		Game.pop_ui("pause")


## Esc 子视图：槽位/设置先回主面板（pause 仍在栈中），主面板返回 false 由调用方关闭暂停。
func handle_esc() -> bool:
	if slots.visible:
		if slots.handle_esc():
			return true
		slots.visible = false
		_slots_dim.visible = false
		panel.visible = true
		return true
	if settings.visible:
		settings.visible = false
		panel.visible = true
		return true
	return false


func open_settings() -> void:
	panel.visible = false
	slots.visible = false
	settings.visible = true


func _open_slots(mode: String) -> void:
	panel.visible = false
	settings.visible = false
	_slots_dim.visible = true
	slots.open(mode)


func open_slots(mode: String) -> void:
	_open_slots(mode)


## 供冒烟断言：读档暗底 alpha（面板关闭时为 0）。
func slots_backdrop_alpha() -> float:
	if _slots_dim == null or not _slots_dim.visible:
		return 0.0
	return _slots_dim.color.a


func _on_slot_selected(slot: int, mode: String) -> void:
	_slots_dim.visible = false
	if mode == "save":
		if Game.save_game(slot):
			Game.say(Loc.t("save.saved_slot", {"slot": Loc.slot_name(slot)}), Cfg.ACCENT)
		slots.visible = false
		panel.visible = true
	elif mode == "recover":
		if Game.restore_from_backup(slot):
			Game.say(Loc.t("save.recovered"), Cfg.ACCENT)
		slots.visible = false
		load_slot_requested.emit(slot)
	else:
		slots.visible = false
		load_slot_requested.emit(slot)


func set_abandon_enabled(on: bool) -> void:
	if _abandon_btn:
		_abandon_btn.disabled = not on
