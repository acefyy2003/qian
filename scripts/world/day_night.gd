class_name DayNight
extends Node2D
## 昼夜循环：CanvasModulate 色温变化 + 路灯亮度。

signal clock_changed(hour: float)

const DAY_LENGTH := 900.0
const KEYS := [
	{"h": 0.0, "c": Color(0.24, 0.27, 0.42)},
	{"h": 5.0, "c": Color(0.3, 0.33, 0.48)},
	{"h": 6.3, "c": Color(0.78, 0.63, 0.58)},
	{"h": 7.6, "c": Color(0.98, 0.96, 0.9)},
	{"h": 12.0, "c": Color(1.0, 1.0, 1.0)},
	{"h": 17.4, "c": Color(1.0, 0.95, 0.86)},
	{"h": 18.8, "c": Color(0.9, 0.62, 0.5)},
	{"h": 20.2, "c": Color(0.5, 0.46, 0.62)},
	{"h": 22.0, "c": Color(0.28, 0.3, 0.46)},
	{"h": 24.0, "c": Color(0.24, 0.27, 0.42)},
]

var tint: CanvasModulate
var hour := 19.5
var time_scale := 1.0
var paused := false
var _last_emit := -1.0


func setup(start_hour: float) -> void:
	hour = start_hour
	tint = CanvasModulate.new()
	tint.name = "Tint"
	add_child(tint)
	Game.night_factor = night_amount()
	_apply()


func _process(delta: float) -> void:
	if not paused:
		hour += delta / DAY_LENGTH * 24.0 * time_scale
		if hour >= 24.0:
			hour -= 24.0
		_apply()
		if absf(hour - _last_emit) > 0.08:
			_last_emit = hour
			clock_changed.emit(hour)


func _apply() -> void:
	var c := _color_at(hour)
	tint.color = c
	Game.time_of_day = hour
	Game.night_factor = night_amount()
	var chunk := get_tree().get_first_node_in_group("chunk_manager")
	if chunk and chunk.has_method("set_night"):
		chunk.set_night(Game.night_factor)
	var city_node := get_tree().get_first_node_in_group("city")
	if city_node and city_node.has_method("set_night"):
		city_node.set_night(Game.night_factor)


func _color_at(h: float) -> Color:
	for i in range(KEYS.size() - 1):
		var a: Dictionary = KEYS[i]
		var b: Dictionary = KEYS[i + 1]
		if h >= float(a["h"]) and h <= float(b["h"]):
			var t := (h - float(a["h"])) / maxf(0.001, float(b["h"]) - float(a["h"]))
			return (a["c"] as Color).lerp(b["c"], t)
	return Color(1, 1, 1)


func night_amount() -> float:
	var h := hour
	if h < 5.5 or h > 21.0:
		return 1.0
	if h > 18.8:
		return clampf((h - 18.8) / 2.2, 0.0, 1.0)
	if h < 7.0:
		return clampf(1.0 - (h - 5.5) / 1.5, 0.0, 1.0)
	return 0.0


func clock_text() -> String:
	var hh := int(hour) % 24
	var mm := int((hour - floorf(hour)) * 60.0)
	return "%02d:%02d" % [hh, mm]
