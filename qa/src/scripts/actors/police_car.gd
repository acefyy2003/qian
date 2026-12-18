class_name PoliceCar
extends Vehicle
## 警车：追向玩家，接近后放下警员；卡住时呼叫步行支援。

signal deploy_cops(pos: Vector2)

var target_player: Player = null
var deployed := false
var _stuck := 0.0
var _deploy_timer := 1.0


func setup_police(city_target: Player) -> void:
	target_player = city_target
	is_police = true
	auto_drive = true
	engine_on = true


func _ai_controls(delta: float) -> void:
	if target_player == null or not is_instance_valid(target_player) or target_player.dead:
		brake_in = true
		throttle_in = 0.0
		return
	var tp := target_player.global_position
	if target_player.vehicle != null:
		tp = target_player.vehicle.global_position
	var dist := global_position.distance_to(tp)
	if dist < 300.0:
		throttle_in = 0.0
		brake_in = true
		steer_in = 0.0
		_deploy_timer -= delta
		if _deploy_timer <= 0.0 and not deployed:
			deployed = true
			deploy_cops.emit(global_position)
		return
	var forward := Vector2.UP.rotated(rotation)
	var to_target := (tp - global_position).normalized()
	var diff := forward.angle_to(to_target)
	steer_in = clampf(diff * 1.9, -1.0, 1.0)
	throttle_in = 0.85 if absf(diff) < 0.55 else 0.45
	brake_in = absf(diff) > 1.5

	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + forward * 150.0, 1 | 2 | 4)
	q.exclude = [get_rid()]
	var res := space.intersect_ray(q)
	if not res.is_empty():
		var other = res.get("collider")
		if not (other is Vehicle):
			steer_in = clampf(steer_in + (0.9 if fposmod(global_position.x, 2.0) < 1.0 else -0.9), -1.0, 1.0)
			throttle_in = 0.35
	if absf(speed) < 26.0:
		_stuck += delta
		if _stuck > 2.0:
			_stuck = 0.0
			if dist > 420.0:
				deploy_cops.emit(global_position)
				queue_free()
	else:
		_stuck = 0.0
