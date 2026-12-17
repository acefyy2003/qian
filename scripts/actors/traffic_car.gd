class_name TrafficCar
extends Vehicle
## 交通车辆：沿道路网格行驶，遇障碍刹车，偏离过远自动回收。

var city: CityData
var gx := 0
var gy := 0
var dx := 0
var dy := 1
var target := Vector2.ZERO
var _stuck := 0.0
var _avoid := 0.0


func setup_traffic(c: CityData, start_pos: Vector2, direction: Vector2) -> void:
	city = c
	global_position = start_pos
	dx = int(signf(direction.x))
	dy = int(signf(direction.y))
	if dx == 0 and dy == 0:
		dy = 1
	var grid := c.nearest_grid(start_pos)
	gx = grid.x
	gy = grid.y
	rotation = direction.angle() + PI * 0.5
	auto_drive = true
	is_traffic = true
	paper_driver = true
	engine_on = true
	_pick_next_target(true)


func _pick_next_target(initial: bool = false) -> void:
	var dirs: Array = []
	if not initial:
		dirs = [Vector2(dx, dy), Vector2(-dy, dx), Vector2(dy, -dx)]
	else:
		dirs = [Vector2(dx, dy)]
	var pick: Vector2 = dirs[randi() % dirs.size()]
	# 避免出界
	var ngx := gx + int(pick.x)
	var ngy := gy + int(pick.y)
	if ngx < 0 or ngy < 0 or ngx >= city.grid_xs.size() or ngy >= city.grid_ys.size():
		pick = Vector2(dx, dy)
		ngx = gx + int(pick.x)
		ngy = gy + int(pick.y)
		if ngx < 0 or ngy < 0 or ngx >= city.grid_xs.size() or ngy >= city.grid_ys.size():
			pick = Vector2(-dx, -dy)
			ngx = gx + int(pick.x)
			ngy = gy + int(pick.y)
	dx = int(pick.x)
	dy = int(pick.y)
	var right := Vector2(dx, dy).rotated(PI * 0.5)
	target = city.intersection_world(clampi(ngx, 0, city.grid_xs.size() - 1),
		clampi(ngy, 0, city.grid_ys.size() - 1)) + right * city.lane_offset


func _ai_controls(delta: float) -> void:
	if target == Vector2.ZERO:
		brake_in = true
		return
	if global_position.distance_to(target) < 70.0:
		gx += dx
		gy += dy
		_pick_next_target()
		return
	var forward := Vector2.UP.rotated(rotation)
	var to_target := (target - global_position).normalized()
	var diff := forward.angle_to(to_target)
	steer_in = clampf(diff * 1.8 + _avoid, -1.0, 1.0)
	throttle_in = 0.55 if absf(diff) < 0.9 else 0.3
	brake_in = absf(diff) > 1.4

	# 前方障碍
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + forward * 130.0, 1 | 2 | 4 | 8)
	q.exclude = [get_rid()]
	var res := space.intersect_ray(q)
	if not res.is_empty():
		var other = res.get("collider")
		if other is Vehicle:
			var ov := other as Vehicle
			if ov.global_position.distance_to(global_position) < 130.0 and absf(ov.speed) < absf(speed) + 20.0:
				brake_in = true
				throttle_in = 0.0
		else:
			brake_in = true
			throttle_in = 0.2
			_avoid = 0.35 if (_hash_side() > 0) else -0.35
	else:
		_avoid = move_toward(_avoid, 0.0, delta * 1.5)

	if absf(speed) < 24.0:
		_stuck += delta
		if _stuck > 2.5:
			_stuck = 0.0
			_pick_next_target()
	else:
		_stuck = 0.0


func _hash_side() -> int:
	return 1 if int(global_position.x * 0.13 + global_position.y * 0.07) % 2 == 0 else -1
