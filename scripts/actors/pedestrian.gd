class_name Pedestrian
extends CharacterBody2D
## 行人 / 帮派 / 警察：闲逛、惊慌逃跑、被抢劫、敌对交火。

signal died(ped: Pedestrian)

var faction := "civilian"
var health := 60.0
var max_health := 60.0
var walk_speed := 74.0
var run_speed := 156.0
var state := "wander"
var dead := false
var target := Vector2.ZERO
var anchor := Vector2.ZERO
var threat := Vector2.ZERO
var scared := 0.0
var hostile := false
var can_shoot := false
var weapon_id := "pistol"
var attack_range := 560.0
var fire_cd := 0.0
var sprite: Sprite2D
var collision: CollisionShape2D

var _think := 0.0
var _idle := 0.0
var _rob_t := 0.0
var _walk_t := 0.0
var _despawn_t := 0.0
var _shoot_flash := 0.0
var _stuck := 0.0
var in_vehicle := false
var variant := 0
var killed_by_player := false


func _ready() -> void:
	add_to_group("peds")
	add_to_group("faction_" + faction)
	collision_layer = 8
	collision_mask = 1
	z_index = 4
	collision = CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 10.0
	collision.shape = shape
	collision.position = Vector2(0, 6)
	add_child(collision)

	sprite = Sprite2D.new()
	sprite.texture = _pick_texture()
	sprite.hframes = 2
	sprite.frame = 0
	sprite.position = Vector2(0, -2)
	add_child(sprite)

	anchor = global_position
	target = global_position
	_think = randf_range(0.2, 1.5)


func _pick_texture() -> Texture2D:
	match faction:
		"cop":
			return preload("res://assets/art/cop.png")
		"swat":
			return preload("res://assets/art/swat.png")
		"gang":
			return preload("res://assets/art/gang.png")
		"robber":
			return preload("res://assets/art/worker.png")
		_:
			var paths := [
				"res://assets/art/ped_1.png", "res://assets/art/ped_2.png",
				"res://assets/art/ped_3.png", "res://assets/art/ped_4.png",
				"res://assets/art/ped_5.png",
			]
			variant = randi() % paths.size()
			return load(paths[variant])


func setup(f: String, pos: Vector2, atk: Vector2 = Vector2.ZERO) -> void:
	faction = f
	global_position = pos
	anchor = pos
	threat = atk
	match faction:
		"cop":
			health = 95.0
			can_shoot = true
			run_speed = 150.0
			walk_speed = 92.0
			weapon_id = "pistol"
			attack_range = 580.0
		"swat":
			health = 150.0
			can_shoot = true
			run_speed = 145.0
			walk_speed = 85.0
			weapon_id = "smg"
			attack_range = 620.0
		"gang":
			health = 75.0
			can_shoot = true
			hostile = true
			run_speed = 140.0
			walk_speed = 80.0
			weapon_id = "pistol"
		"robber":
			health = 65.0
			can_shoot = true
			hostile = true
			run_speed = 150.0
			walk_speed = 82.0
			weapon_id = "pistol"
		_:
			health = 55.0
			can_shoot = false
			run_speed = 165.0
			walk_speed = 72.0
	max_health = health
	if faction == "cop" and Game.wanted > 0:
		state = "chase"


func _physics_process(delta: float) -> void:
	if dead:
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	scared = maxf(0.0, scared - delta)
	_shoot_flash = maxf(0.0, _shoot_flash - delta)
	if in_vehicle:
		velocity = Vector2.ZERO
		return

	_think -= delta
	match faction:
		"cop", "swat":
			_cop_ai(delta)
		"gang", "robber":
			_gang_ai(delta)
		_:
			_civilian_ai(delta)

	move_and_slide()
	_animate(delta)
	_despawn_t += delta
	if _despawn_t > 6.0:
		_despawn_t = 0.0
		_cleanup_far()


func _animate(delta: float) -> void:
	var spd := velocity.length()
	if spd > 12.0:
		_walk_t += delta * (12.0 if spd > 120.0 else 7.5)
		sprite.frame = int(_walk_t) % 2
		sprite.rotation = velocity.angle() + PI * 0.5
	else:
		sprite.frame = 0


func _move_toward_point(p: Vector2, speed_mul: float, delta: float) -> void:
	var dir := (p - global_position)
	if dir.length() < 12.0:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		return
	dir = dir.normalized()
	# 简易避障
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * 46.0, 1)
	var res := space.intersect_ray(q)
	if not res.is_empty():
		dir = dir.rotated(PI * 0.5 * (1.0 if _hash_side() > 0 else -1.0))
	velocity = velocity.move_toward(dir * run_speed * speed_mul, 900.0 * delta)


func _hash_side() -> int:
	return 1 if int(global_position.x + global_position.y) % 2 == 0 else -1


func _civilian_ai(delta: float) -> void:
	if scared > 0.0:
		var away := (global_position - threat)
		if away.length() < 1.0:
			away = Vector2.RIGHT
		_move_toward_point(global_position + away.normalized() * 260.0, 1.0, delta)
		state = "flee"
		return
	state = "wander"
	# 被持枪瞄准 → 抢劫
	_check_robbery(delta)
	if _idle > 0.0:
		_idle -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 700.0 * delta)
		return
	if global_position.distance_to(target) < 24.0:
		_think -= delta
		if _think <= 0.0:
			_think = randf_range(1.0, 3.2)
			_idle = randf_range(0.6, 2.2)
			var ang := randf() * TAU
			target = anchor + Vector2(cos(ang), sin(ang)) * randf_range(80.0, 320.0)
		return
	_move_toward_point(target, 0.55, delta)


func _check_robbery(delta: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p = players[0]
	if p.vehicle != null or p.dead:
		_rob_t = 0.0
		return
	var d: float = p.global_position.distance_to(global_position)
	if d < 320.0:
		var to_me: Vector2 = (global_position - p.global_position).normalized()
		if to_me.dot(p.aim_dir) > 0.93:
			_rob_t += delta
			if _rob_t > 1.1:
				_rob_t = 0.0
				_drop_cash()
				scared = 9.0
				threat = p.global_position
				Game.add_wanted(1)
				Game.stats["robbed"] = int(Game.stats.get("robbed", 0)) + 1
				Game.say(Loc.t("notify.robbed"), Cfg.ACCENT)
				Audio.sfx("pickup", -6.0, 1.2)
			return
	_rob_t = maxf(0.0, _rob_t - delta * 2.0)


func _drop_cash() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var pickup := Pickup.new()
	parent.add_child(pickup)
	pickup.setup("cash", global_position + Vector2(0, 12), randi_range(30, 120))
	Effects.instance.cash_burst(global_position)


func _cop_ai(delta: float) -> void:
	if Game.wanted <= 0:
		state = "wander"
		if _idle > 0.0:
			_idle -= delta
			velocity = velocity.move_toward(Vector2.ZERO, 700.0 * delta)
			return
		if global_position.distance_to(anchor) > 140.0:
			_move_toward_point(anchor, 0.5, delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
		return
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p = players[0]
	var target_pos: Vector2 = p.global_position
	if p.vehicle != null:
		target_pos = p.vehicle.global_position
	var d := global_position.distance_to(target_pos)
	state = "chase"
	if d > 1.0:
		var face_dir := (target_pos - global_position).normalized()
		if velocity.length() < 20.0:
			sprite.rotation = face_dir.angle() + PI * 0.5
	if d > 380.0:
		_move_toward_point(target_pos, 0.95, delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		_try_shoot(p, delta, 0.9)


func _gang_ai(delta: float) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p = players[0]
	var target_pos: Vector2 = p.global_position
	if p.vehicle != null:
		target_pos = p.vehicle.global_position
	var d := global_position.distance_to(target_pos)
	var alerted := hostile or d < 460.0 or scared > 0.0
	if p.dead:
		alerted = false
	if not alerted:
		state = "idle"
		if global_position.distance_to(anchor) > 90.0:
			_move_toward_point(anchor, 0.5, delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
		return
	state = "attack"
	hostile = true
	if d > 340.0:
		_move_toward_point(target_pos, 0.9, delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
	if d < attack_range:
		_try_shoot(p, delta, 0.75)


func _try_shoot(target_player, delta: float, chance: float) -> void:
	if not can_shoot or fire_cd > 0.0 or target_player.dead:
		return
	var wd := Data.weapon(weapon_id)
	fire_cd = randf_range(0.55, 1.15) / maxf(0.5, chance + 0.5)
	var origin := global_position + Vector2(0, -4)
	var target_pos: Vector2 = target_player.global_position
	if target_player.vehicle != null:
		target_pos = target_player.vehicle.global_position
	var dir := (target_pos - origin).normalized()
	if not Combat.has_line_of_sight(get_world_2d(), origin, target_pos, 1):
		return
	var spread := deg_to_rad(randf_range(3.5, 7.5))
	dir = dir.rotated(randf_range(-spread, spread))
	var res := Combat.hitscan(get_world_2d(), origin, dir, float(wd.get("range", 800.0)) * 0.8,
		float(wd.get("damage", 18.0)) * 0.85, 1 | 2, [get_rid()])
	Effects.instance.tracer(origin, res["point"], Color(1.0, 0.75, 0.5))
	Effects.instance.muzzle(origin, dir, 0.8)
	Audio.sfx_at(str(wd.get("sfx", "pistol")), global_position, -4.0, randf_range(0.95, 1.1))
	_shoot_flash = 0.12


func on_gunfire(pos: Vector2) -> void:
	if faction == "civilian":
		scared = maxf(scared, 7.0)
		threat = pos
	elif faction == "gang" and not hostile:
		hostile = true
	elif faction == "cop" and Game.wanted == 0:
		Game.add_wanted(1)


func take_damage(amount: float, dir: Vector2 = Vector2.ZERO, source = null) -> void:
	if dead:
		return
	if source is Player:
		killed_by_player = true
	health -= amount
	Effects.instance.blood(global_position, dir)
	Audio.sfx_at("hit", global_position, -6.0, 1.1)
	if source is Player or source == null:
		if faction == "civilian":
			scared = 12.0
			threat = source.global_position if source is Player else global_position
		elif faction == "gang" or faction == "robber":
			hostile = true
	if health <= 0.0:
		_die(source)


func _die(source = null) -> void:
	if dead:
		return
	dead = true
	collision.set_deferred("disabled", true)
	remove_from_group("peds")
	sprite.rotation += PI * 0.5
	sprite.modulate = Color(0.65, 0.55, 0.55)
	Effects.instance.blood(global_position, Vector2.ZERO)
	if killed_by_player:
		Game.stats["kills"] = int(Game.stats.get("kills", 0)) + 1
		match faction:
			"cop", "swat":
				Game.add_wanted(2)
				Game.say(Loc.t("notify.cop_killed"), Cfg.RED)
			"civilian":
				Game.add_wanted(1)
	if faction == "gang" or faction == "robber":
		if randf() < 0.5:
			_drop_cash()
	died.emit(self)
	var tw := create_tween()
	tw.tween_interval(10.0)
	tw.tween_property(self, "modulate:a", 0.0, 1.5)
	tw.tween_callback(queue_free)


func exit_vehicle_forced() -> void:
	in_vehicle = false
	collision.set_deferred("disabled", false)
	sprite.visible = true
	scared = 8.0
	threat = global_position
	hostile = false
	var parent := get_parent()
	if parent is Vehicle:
		global_position = (parent as Vehicle).get_exit_position()
	velocity = Vector2.ZERO


func _cleanup_far() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var p = players[0]
	var d: float = p.global_position.distance_to(global_position)
	var limit := 2600.0 if faction == "civilian" else 4000.0
	if d > limit:
		queue_free()


func is_alive() -> bool:
	return not dead
