class_name SettingsPanel
extends PanelContainer
## 通用设置面板：语言、音量、全屏、屏幕震动、小地图、帧率。

signal closed

var _lang_btn: Button
var _master: HSlider
var _music: HSlider
var _sfx: HSlider
var _master_val: Label
var _music_val: Label
var _sfx_val: Label


func _ready() -> void:
	custom_minimum_size = Vector2(620, 560)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)
	var title := Label.new()
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Cfg.ACCENT)
	v.add_child(title)
	Loc.bind(title, "settings.title")

	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 12)
	v.add_child(lang_row)
	var lang_lbl := Label.new()
	lang_lbl.custom_minimum_size = Vector2(220, 0)
	lang_row.add_child(lang_lbl)
	Loc.bind(lang_lbl, "settings.language")
	_lang_btn = Button.new()
	_lang_btn.text = "中文 / English"
	_lang_btn.set_meta("qa_id", "settings.lang")
	_lang_btn.pressed.connect(func() -> void:
		Loc.toggle_language()
		Loc.refresh_bindings())
	lang_row.add_child(_lang_btn)

	var vols := [
		["master", "settings.master"], ["music", "settings.music"], ["sfx", "settings.sfx"],
	]
	for item in vols:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		v.add_child(row)
		var lbl := Label.new()
		lbl.custom_minimum_size = Vector2(220, 0)
		row.add_child(lbl)
		Loc.bind(lbl, str(item[1]))
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(280, 28)
		slider.value = float(Cfg.settings.get(str(item[0]) + "_volume", 0.8))
		row.add_child(slider)
		var val := Label.new()
		val.custom_minimum_size = Vector2(60, 0)
		val.text = "%d%%" % int(slider.value * 100)
		row.add_child(val)
		match str(item[0]):
			"master":
				_master = slider
				_master_val = val
			"music":
				_music = slider
				_music_val = val
			_:
				_sfx = slider
				_sfx_val = val
		slider.value_changed.connect(func(v2: float) -> void:
			val.text = "%d%%" % int(v2 * 100)
			Cfg.set_setting(str(item[0]) + "_volume", v2))

	_add_check(v, "settings.fullscreen", "fullscreen")
	_add_check(v, "settings.shake", "screen_shake")
	_add_check(v, "settings.minimap", "minimap")
	_add_check(v, "settings.fps", "show_fps")

	var close := Button.new()
	Loc.bind(close, "menu.close")
	close.set_meta("qa_id", "settings.close")
	close.pressed.connect(func() -> void:
		Audio.sfx("ui_click", -8.0)
		closed.emit())
	v.add_child(close)


func _add_check(parent: VBoxContainer, key: String, setting: String) -> void:
	var cb := CheckButton.new()
	Loc.bind(cb, key)
	cb.button_pressed = bool(Cfg.settings.get(setting, false))
	cb.toggled.connect(func(on: bool) -> void:
		Cfg.set_setting(setting, on)
		Audio.sfx("ui_click", -10.0))
	parent.add_child(cb)


func _refresh_labels() -> void:
	Loc.refresh_bindings()


func _on_language_changed() -> void:
	Loc.refresh_bindings()
