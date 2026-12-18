class_name TrafficCar
extends Vehicle
## 交通车辆：沿道路网格行驶，遇障碍刹车，偏离过远自动回收；长车（巴士）优先直行、卡住快速回收。

var city: CityData
var gx := 0
var gy := 0
var dx := 0
var dy := 1
var target := Vector2.ZERO
var _stuck := 0.0
var _avoid := 0.0
var arterial_only := false
var straight_bias := 0.0
var min_segment_tiles := 0
var stuck_despawn := 0.0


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
	arterial_only = bool(spec.get("arterial_only", false))
	straight_bias = float(spec.get("straight_bias", 0.0))
	min_segment_tiles = int(spec.get("min_segment_tiles", 0))
	stuck_despawn = float(spec.get("stuck_despawn", 0.0))
	speed_scale = float(spec.get("traffic_speed_scale", 1.0))
	_pick_next_target(true)


func _pick_next_target(initial: bool = false) -> void:
	var cur := Vector2(dx, dy)
	var options: Array = []
	if arterial_only:
		# 长车：仅在主干道上转弯；非主干道交叉口只能直行。
		var next_v := gx + int(cur.x)
		var next_h := gy + int(cur.y)
		var on_v := gx % 3 == 0
		var on_h := gy % 3 == 0
		options.append(cur)
		if on_v and on_h:
			options.append(Vector2(cur.y, cur.x))
			options.append(Vector2(-cur.y, -cur.x))
		elif on_v and cur.y != 0:
			# 正在横穿非主干道：保持直行（纵向）
			options = [cur]
		elif on_v and cur.x == 0:
			options = [cur]
		elif on_h and cur.x != 0:
			options = [cur]
		if options.size() > 1 and rng_pick() < straight_bias:
			options = [cur]
		if min_segment_tiles > 0 and options.size() > 1:
			var filtered: Array = [cur]
			for o in options:
				if o == cur:
					continue
				var seg := _segment_tiles(gx, gy, Vector2(o))
				if seg >= min_segment_tiles:
					filtered.append(o)
			options = filtered
		if options.size() > 1:
			# 避免直行撞出界
			options = options.filter(func(o): return _in_grid(gx + int(o.x), gy + int(o.y)))
			if options.is_empty():
				options = [cur]
	else:
		if initial:
			options = [cur]
		else:
			options = [cur, Vector2(-cur.y, cur.x), Vector2(cur.y, -cur.x)]
		var valid: Array = []
		for o in options:
			if _in_grid(gx + int(o.x), gy + int(o.y)):
				valid.append(o)
		if valid.is_empty():
			valid = [Vector2(-dx, -dy)]
		options = valid
		if not initial and straight_bias > 0.0 and options.size() > 1 and rng_pick() < straight_bias:
			options = [cur]
	var pick: Vector2 = options[rng_pick_int() % options.size()]
	var ngx := gx + int(pick.x)
	var ngy := gy + int(pick.y)
	if not _in_grid(ngx, ngy):
		pick = Vector2(-dx, -dy)
		ngx = gx + int(pick.x)
		ngy = gy + int(pick.y)
	dx = int(pick.x)
	dy = int(pick.y)
	var right := Vector2(dx, dy).rotated(PI * 0.5)
	target = city.intersection_world(clampi(ngx, 0, city.grid_xs.size() - 1),
		clampi(ngy, 0, city.grid_ys.size() - 1)) + right * city.lane_offset


func _in_grid(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < city.grid_xs.size() and y < city.grid_ys.size()


func _segment_tiles(x: int, y: int, dir: Vector2) -> int:
	if dir.x != 0:
		var nx := x + int(dir.x)
		if nx < 0 or nx >= city.grid_xs.size():
			return 0
		return absi(int(city.grid_xs[nx]) - int(city.grid_xs[x]))
	if dir.y != 0:
		var ny := y + int(dir.y)
		if ny < 0 or ny >= city.grid_ys.size():
			return 0
		return absi(int(city.grid_ys[ny]) - int(city.grid_ys[y]))
	return 0


func rng_pick() -> float:
	return randf()


func rng_pick_int() -> int:
	return randi()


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

	if absf(speed) < 26.0:
		_stuck += delta
		if stuck_despawn > 0.0 and _stuck > stuck_despawn:
			queue_free()
			return
		if _stuck > 2.5:
			_stuck = 0.0
			_pick_next_target()
	else:
		_stuck = 0.0


func _hash_side() -> int:
	return 1 if int(global_position.x * 0.13 + global_position.y * 0.07) % 2 == 0 else -1
