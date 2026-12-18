class_name Weather
extends Node2D
## 天气系统：晴 / 雨 / 暴雨 / 雾，含雨幕、闪电与雷声。

signal weather_changed(id: String)

const TYPES := ["clear", "clear", "rain", "fog", "storm", "clear"]

var current := "clear"
var timer := 150.0
var rain: CPUParticles2D
var overlay: ColorRect
var flash: ColorRect
var _flash_t := 0.0
var _thunder_t := 0.0
var _rain_level := 0.0
var _target_rain := 0.0
var _overlay_layer: CanvasLayer


func setup(start_weather: String = "clear") -> void:
	current = start_weather
	_build()


func _build() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 2
	add_child(_overlay_layer)
	overlay = ColorRect.new()
	overlay.color = Color(0.6, 0.7, 0.8, 0.0)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(overlay)
	flash = ColorRect.new()
	flash.color = Color(1, 1, 1, 0.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(flash)

	rain = CPUParticles2D.new()
	rain.amount = 420
	rain.lifetime = 1.1
	rain.texture = preload("res://assets/art/rain.png")
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(1200, 40)
	rain.direction = Vector2(0.16, 1)
	rain.spread = 6.0
	rain.gravity = Vector2(20, 900)
	rain.initial_velocity_min = 420.0
	rain.initial_velocity_max = 620.0
	rain.scale_amount_min = 0.7
	rain.scale_amount_max = 1.4
	rain.color = Color(0.75, 0.85, 1.0, 0.55)
	rain.local_coords = false
	rain.z_index = 20
	rain.emitting = false
	add_child(rain)
	apply(current)


func apply(id: String) -> void:
	current = id
	match id:
		"rain":
			_target_rain = 0.65
			overlay.color = Color(0.42, 0.5, 0.62, 0.12)
		"storm":
			_target_rain = 1.0
			overlay.color = Color(0.18, 0.22, 0.33, 0.24)
		"fog":
			_target_rain = 0.0
			overlay.color = Color(0.78, 0.8, 0.84, 0.30)
		_:
			_target_rain = 0.0
			overlay.color = Color(0.6, 0.7, 0.8, 0.0)
	rain.emitting = _target_rain > 0.0
	rain.amount = int(240 + 320 * _target_rain)
	weather_changed.emit(id)


func _process(delta: float) -> void:
	timer -= delta
	if timer <= 0.0:
		timer = randf_range(150.0, 320.0)
		var next: String = TYPES[randi() % TYPES.size()]
		if next != current:
			apply(next)
			Game.weather = next
			Game.say(Loc.t("weather." + next), Color(0.8, 0.85, 0.9))
	_rain_level = move_toward(_rain_level, _target_rain, delta * 0.4)
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		rain.global_position = cam.get_screen_center_position() + Vector2(0, -420)
	if current == "storm":
		_flash_t -= delta
		if _flash_t <= 0.0:
			_flash_t = randf_range(5.0, 13.0)
			flash.color = Color(0.85, 0.9, 1.0, 0.5)
			var tw := create_tween()
			tw.tween_property(flash, "color:a", 0.0, 0.35)
			_thunder_t = randf_range(0.3, 1.2)
		if _thunder_t > 0.0:
			_thunder_t -= delta
			if _thunder_t <= 0.0:
				Audio.sfx("thunder", -6.0, randf_range(0.85, 1.05))
