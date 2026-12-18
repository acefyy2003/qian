extends Node
## 全局配置：设置项持久化、UI 主题、输入映射。

var settings_path := "user://settings.json"
const FONT_REGULAR := "res://assets/fonts/NotoSansSC-Regular.otf"
const FONT_BOLD := "res://assets/fonts/NotoSansSC-Bold.otf"

const ACCENT := Color(0.96, 0.78, 0.33)
const ACCENT_DIM := Color(0.66, 0.53, 0.24)
const CYAN := Color(0.35, 0.85, 0.88)
const RED := Color(0.86, 0.34, 0.31)
const TEXT := Color(0.92, 0.93, 0.95)
const TEXT_DIM := Color(0.66, 0.69, 0.74)
const PANEL_BG := Color(0.06, 0.07, 0.09, 0.92)
const PANEL_BG_SOFT := Color(0.08, 0.09, 0.12, 0.86)

var settings := {
	"language": "zh",
	"master_volume": 0.85,
	"music_volume": 0.7,
	"sfx_volume": 0.85,
	"fullscreen": false,
	"screen_shake": true,
	"show_fps": false,
	"minimap": true,
	"blood": true,
}

var font_regular: FontFile
var font_bold: FontFile
var ui_theme: Theme


func _ready() -> void:
	settings_path = Qa.settings_path()
	_load_settings()
	font_regular = load(FONT_REGULAR)
	font_bold = load(FONT_BOLD)
	_build_theme()
	_setup_input()
	apply_settings()
	if get_tree() and get_tree().root:
		get_tree().root.theme = ui_theme


func _load_settings() -> void:
	if not FileAccess.file_exists(settings_path):
		return
	var f := FileAccess.open(settings_path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		for k in parsed.keys():
			if settings.has(k):
				settings[k] = parsed[k]


func save_settings() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(settings_path.get_base_dir()))
	var f := FileAccess.open(settings_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(settings, "\t"))
	f.close()


func set_setting(key: String, value) -> void:
	settings[key] = value
	save_settings()
	apply_settings()


func apply_settings() -> void:
	_set_bus_volume("Master", float(settings.master_volume))
	_set_bus_volume("Music", float(settings.music_volume))
	_set_bus_volume("SFX", float(settings.sfx_volume))
	_set_bus_volume("Ambient", float(settings.sfx_volume) * 0.7)
	var fs: bool = bool(settings.fullscreen)
	var mode := DisplayServer.window_get_mode()
	if fs and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fs and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if Audio:
		Audio.refresh_volume()


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var db := -80.0
	if linear > 0.001:
		db = linear_to_db(clampf(linear, 0.0, 1.0))
	AudioServer.set_bus_volume_db(idx, db)
	AudioServer.set_bus_mute(idx, linear <= 0.001)


func _build_theme() -> void:
	ui_theme = Theme.new()
	ui_theme.default_font = font_regular
	ui_theme.default_font_size = 22

	var panel: StyleBox = _tex_style("res://assets/art/kit/ui/ui_panel.png", 12, Color(0.72, 0.78, 0.86))
	if panel == null:
		panel = _stylebox(PANEL_BG, Color(0.22, 0.25, 0.3, 0.9), 2, 10)
	ui_theme.set_stylebox("panel", "Panel", panel)
	ui_theme.set_stylebox("panel", "PanelContainer", panel)

	var btn_normal: StyleBox = _tex_style("res://assets/art/kit/ui/ui_button_normal.png", 12, Color(1.75, 1.8, 1.95))
	var btn_hover: StyleBox = _tex_style("res://assets/art/kit/ui/ui_button_hover.png", 12, Color(2.1, 1.9, 1.2))
	var btn_pressed: StyleBox = _tex_style("res://assets/art/kit/ui/ui_button_pressed.png", 12, Color(2.0, 1.6, 1.0))
	ui_theme.set_stylebox("normal", "Button", btn_normal if btn_normal != null else _stylebox(Color(0.1, 0.12, 0.16, 1.0), Color(0.32, 0.37, 0.44), 2, 6))
	ui_theme.set_stylebox("hover", "Button", btn_hover if btn_hover != null else _stylebox(Color(0.16, 0.19, 0.24, 0.98), ACCENT, 2, 6))
	ui_theme.set_stylebox("pressed", "Button", btn_pressed if btn_pressed != null else _stylebox(Color(0.22, 0.18, 0.08, 1.0), ACCENT, 2, 6))
	ui_theme.set_stylebox("focus", "Button", _stylebox(Color(0, 0, 0, 0), ACCENT_DIM, 2, 6))
	ui_theme.set_stylebox("disabled", "Button", _stylebox(Color(0.1, 0.1, 0.12, 0.6), Color(0.2, 0.2, 0.24), 2, 6))
	ui_theme.set_color("font_color", "Button", TEXT)
	ui_theme.set_color("font_hover_color", "Button", ACCENT)
	ui_theme.set_color("font_pressed_color", "Button", Color(1, 1, 1))
	ui_theme.set_color("font_disabled_color", "Button", Color(0.45, 0.46, 0.5))
	for c in ["Button"]:
		ui_theme.set_font_size("font_size", c, 22)
		ui_theme.set_constant("outline_size", c, 0)

	ui_theme.set_color("font_color", "Label", TEXT)
	ui_theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.7))
	ui_theme.set_constant("shadow_offset_x", "Label", 1)
	ui_theme.set_constant("shadow_offset_y", "Label", 2)
	ui_theme.set_font_size("font_size", "Label", 22)

	ui_theme.set_stylebox("background", "ProgressBar", _stylebox(Color(0.1, 0.11, 0.14, 0.9), Color(0.25, 0.27, 0.3), 1, 3))
	ui_theme.set_stylebox("fill", "ProgressBar", _stylebox(ACCENT, Color(0, 0, 0, 0), 0, 3))
	ui_theme.set_color("font_color", "ProgressBar", TEXT)

	ui_theme.set_stylebox("panel", "PopupPanel", panel)
	ui_theme.set_font_size("font_size", "CheckButton", 22)
	ui_theme.set_color("font_color", "CheckButton", TEXT)
	ui_theme.set_color("font_hover_color", "CheckButton", ACCENT)
	ui_theme.set_stylebox("normal", "CheckButton", _stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4))
	ui_theme.set_stylebox("hover", "CheckButton", _stylebox(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, 4))
	ui_theme.set_stylebox("pressed", "CheckButton", _stylebox(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, 4))

	ui_theme.set_stylebox("slider", "HSlider", _stylebox(Color(0.12, 0.14, 0.17, 1), Color(0.28, 0.31, 0.36), 1, 4))
	ui_theme.set_stylebox("grabber_area", "HSlider", _stylebox(ACCENT_DIM, Color(0, 0, 0, 0), 0, 4))
	ui_theme.set_stylebox("grabber_area_highlight", "HSlider", _stylebox(ACCENT, Color(0, 0, 0, 0), 0, 4))


func _tex_style(path: String, margin: int, tint: Color) -> StyleBoxTexture:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.set_texture_margin_all(float(margin))
	sb.modulate_color = tint
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


func _stylebox(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	return sb


func _setup_input() -> void:
	_add_keys("move_up", [KEY_W, KEY_UP])
	_add_keys("move_down", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("sprint", [KEY_SHIFT])
	_add_keys("reload", [KEY_R])
	_add_keys("interact", [KEY_E])
	_add_keys("enter_vehicle", [KEY_F])
	_add_keys("pause", [KEY_ESCAPE])
	_add_keys("map", [KEY_M])
	_add_keys("horn", [KEY_H])
	_add_keys("handbrake", [KEY_SPACE])
	_add_keys("help", [KEY_F1])
	_add_keys("fullscreen", [KEY_F11])
	_add_keys("weapon_next", [KEY_Q])
	_add_keys("weapon_prev", [KEY_TAB])
	_add_keys("weapon_1", [KEY_1])
	_add_keys("weapon_2", [KEY_2])
	_add_keys("weapon_3", [KEY_3])
	_add_keys("weapon_4", [KEY_4])
	_add_keys("weapon_5", [KEY_5])
	_add_keys("weapon_6", [KEY_6])
	_add_keys("weapon_7", [KEY_7])
	_add_keys("surrender", [KEY_G])
	_add_keys("confirm", [KEY_ENTER, KEY_KP_ENTER])
	_add_mouse("fire", MOUSE_BUTTON_LEFT)
	_add_mouse("aim", MOUSE_BUTTON_RIGHT)
	_add_mouse("weapon_next", MOUSE_BUTTON_WHEEL_DOWN)
	_add_mouse("weapon_prev", MOUSE_BUTTON_WHEEL_UP)


func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
