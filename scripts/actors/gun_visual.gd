class_name GunVisual
extends Node2D
## 玩家/警察手中的武器俯视简化造型。

var weapon_id := "pistol"
var color := Color(0.16, 0.17, 0.19)
var barrel_len := 22.0


func set_weapon(id: String) -> void:
	weapon_id = id
	match id:
		"smg":
			barrel_len = 26.0
			color = Color(0.13, 0.14, 0.16)
		"shotgun":
			barrel_len = 30.0
			color = Color(0.24, 0.16, 0.12)
		"rifle":
			barrel_len = 32.0
			color = Color(0.19, 0.2, 0.18)
		_:
			barrel_len = 20.0
			color = Color(0.16, 0.17, 0.19)
	queue_redraw()


func _draw() -> void:
	# 枪身
	draw_rect(Rect2(-3, -barrel_len, 6, barrel_len), color)
	draw_rect(Rect2(-4, -barrel_len * 0.35, 8, 8), color.darkened(0.2))
	draw_rect(Rect2(-1.5, -barrel_len - 2, 3, 3), color.lightened(0.3))
	if weapon_id == "smg" or weapon_id == "rifle":
		draw_rect(Rect2(-2, -barrel_len * 0.2, 4, 9), color.darkened(0.35))
