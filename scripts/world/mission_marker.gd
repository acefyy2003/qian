class_name MissionMarker
extends Node2D
## 任务目标点：地面光环 + 光柱。

var color := Color(0.98, 0.78, 0.3)
var active := true
var _t := 0.0
var label_key := ""
var _lang := "zh"


func _ready() -> void:
	z_index = 5
	set_process(true)
	_lang = Loc.lang
	Loc.language_changed.connect(_on_language_changed)


## 暂停/商店中切语言也立即重绘文本（QA-1204）；脉冲动画仍随暂停停止。
func _on_language_changed(lang: String) -> void:
	_lang = lang
	queue_redraw()


func debug_label() -> String:
	return Loc.t(label_key) if label_key != "" else ""


func set_target(pos: Vector2, key: String = "") -> void:
	global_position = pos
	label_key = key
	visible = true
	active = true


func clear() -> void:
	visible = false
	active = false
	label_key = ""


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 3.2)
	var r := 44.0 + pulse * 8.0
	draw_circle(Vector2.ZERO, r + 26.0, Color(color.r, color.g, color.b, 0.06))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.85), 3.0, true)
	draw_arc(Vector2.ZERO, r + 16.0, _t * 1.2, _t * 1.2 + PI * 1.3, 24, Color(color.r, color.g, color.b, 0.35), 2.0, true)
	for i in 4:
		var a := _t * 0.9 + i * TAU / 4.0
		draw_circle(Vector2(cos(a), sin(a)) * r, 3.0, color)
	var h := 240.0
	draw_rect(Rect2(-14, -h, 28, h), Color(color.r, color.g, color.b, 0.05))
	draw_line(Vector2(0, -h), Vector2(0, 0), Color(color.r, color.g, color.b, 0.25), 2.0)
	var bob := sin(_t * 2.4) * 6.0
	var top := Vector2(0, -h - 26.0 + bob)
	draw_colored_polygon(PackedVector2Array([
		top + Vector2(0, -14), top + Vector2(14, 0), top + Vector2(0, 14), top + Vector2(-14, 0)
	]), color)
	if label_key != "" and Cfg.font_bold:
		draw_string(Cfg.font_bold, top + Vector2(-120, -22), Loc.t(label_key), HORIZONTAL_ALIGNMENT_CENTER, 240, 18,
			Color(1, 1, 1, 0.92))
