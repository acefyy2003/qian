class_name PauseMenu
extends CanvasLayer
## 暂停菜单：继续、保存、读取、设置、返回主菜单。

signal resume_requested
signal save_requested
signal load_requested
signal menu_requested

var root: Control
var main_panel: VBoxContainer
var settings: SettingsPanel
var _title: Label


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

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -230
	panel.offset_right = 230
	panel.offset_top = -270
	panel.offset_bottom = 270
	root.add_child(panel)
	main_panel = VBoxContainer.new()
	main_panel.add_theme_constant_override("separation", 14)
	panel.add_child(main_panel)
	_title = Label.new()
	_title.text = Loc.t("menu.pause")
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_color_override("font_color", Cfg.ACCENT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_panel.add_child(_title)

	var btn_resume := _button("menu.resume", func() -> void: resume_requested.emit())
	var btn_save := _button("menu.save_quick", func() -> void:
		Audio.sfx("ui_click", -8.0)
		save_requested.emit())
	var btn_load := _button("menu.load_quick", func() -> void:
		Audio.sfx("ui_click", -8.0)
		load_requested.emit())
	var btn_settings := _button("menu.settings", func() -> void: open_settings())
	var btn_menu := _button("menu.main_menu", func() -> void: menu_requested.emit())
	for b in [btn_resume, btn_save, btn_load, btn_settings, btn_menu]:
		main_panel.add_child(b)
	var hint := Label.new()
	hint.text = Loc.t("menu.pause_hint")
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Cfg.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_panel.add_child(hint)

	settings = SettingsPanel.new()
	settings.set_anchors_preset(Control.PRESET_CENTER)
	settings.offset_left = -320
	settings.offset_right = 320
	settings.offset_top = -300
	settings.offset_bottom = 300
	settings.visible = false
	settings.closed.connect(func() -> void:
		settings.visible = false
		main_panel.get_parent().visible = true)
	root.add_child(settings)


func _button(key: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = Loc.t(key)
	b.custom_minimum_size = Vector2(380, 54)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(func() -> void:
		Audio.sfx("ui_click", -8.0)
		cb.call())
	return b


func open() -> void:
	visible = true
	settings.visible = false
	main_panel.get_parent().visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	if get_tree().paused:
		get_tree().paused = false


func open_settings() -> void:
	main_panel.get_parent().visible = false
	settings.visible = true
