class_name PoiMarker
extends Node2D
## 街区兴趣点地面标记：类型色光环 + 可接任务感叹号。

var poi: Dictionary = {}
var color := Color(0.9, 0.8, 0.4)
var has_mission := false
var _t := 0.0


func setup(p: Dictionary) -> void:
	poi = p
	color = p.get("sign", Color(0.9, 0.8, 0.4))
	global_position = p.get("pos", Vector2.ZERO)
	z_index = 2


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 2.4)
	var r := 26.0 + pulse * 4.0
	draw_circle(Vector2.ZERO, r + 10.0, Color(color.r, color.g, color.b, 0.10))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.8), 2.5, true)
	var ty := str(poi.get("type", ""))
	var icon := Vector2(0, 0)
	match ty:
		"hospital":
			draw_rect(Rect2(icon - Vector2(8, 3), Vector2(16, 6)), color)
			draw_rect(Rect2(icon - Vector2(3, 8), Vector2(6, 16)), color)
		"gunshop":
			draw_rect(Rect2(icon - Vector2(9, 3), Vector2(18, 6)), color)
			draw_rect(Rect2(icon + Vector2(-2, 3), Vector2(5, 6)), color)
		"safehouse":
			draw_colored_polygon(PackedVector2Array([
				icon + Vector2(0, -10), icon + Vector2(9, -2), icon + Vector2(5, -2),
				icon + Vector2(5, 9), icon + Vector2(-5, 9), icon + Vector2(-5, -2),
				icon + Vector2(-9, -2)]), color)
		"police":
			draw_circle(icon, 8.0, color)
			draw_rect(Rect2(icon - Vector2(2, 5), Vector2(4, 10)), Color(0.08, 0.1, 0.16))
		"club", "cafe", "food":
			draw_circle(icon, 8.0, color)
			draw_circle(icon, 4.0, Color(0.06, 0.06, 0.08))
		"pier":
			draw_line(icon + Vector2(-9, 6), icon + Vector2(9, -6), color, 3.0)
		_:
			draw_rect(Rect2(icon - Vector2(7, 7), Vector2(14, 14)), color)
	if has_mission:
		var bob := sin(_t * 3.0) * 4.0
		var top := Vector2(0, -56 + bob)
		draw_circle(top, 13.0, Color(0.99, 0.83, 0.3))
		draw_line(top + Vector2(0, -8), top + Vector2(0, 3), Color(0.1, 0.08, 0.03), 4.0)
		draw_circle(top + Vector2(0, 8), 2.2, Color(0.1, 0.08, 0.03))
