class_name Pedestrian
extends CharacterBody2D
## 行人 / 帮派 / 警察：闲逛、惊慌逃跑、被抢劫、敌对交火、低星逮捕。

signal died(ped: Pedestrian)

const DIR_ROW := {"down": 0, "left": 1, "right": 2, "up": 3}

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
var sprite: AnimatedSprite2D
var _rim: Sprite2D
var _night_cfg: Dictionary = {}
var collision: CollisionShape2D

var _think := 0.0
var _idle := 0.0
var _walk_t := 0.0
var _despawn_t := 0.0
var _shoot_flash := 0.0
var _shoot_anim := 0.0
var _last_shot_ok := false
var _stuck := 0.0
var _surrender_t := 0.0
var _surrender_cash := 0
var _face := "down"
var _shoot_dir := "down"
var in_vehicle := false
var variant := 0
var killed_by_player := false
var robbable := true
var mission_npc := false
## 延迟清理标记：已退出活跃列表，等待物理帧结束后释放（QA-1402）。
var retiring := false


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
	collision.position = Vector2(0, -5)
	add_child(collision)

	sprite = AnimatedSprite2D.new()
	var look := _pick_look()
	sprite.sprite_frames = ActorFrames.get_frames(str(look["path"]))
	sprite.animation = "idle_down"
	sprite.position = Vector2(0, -13)
	sprite.modulate = look["mod"]
	sprite.z_index = 1
	add_child(sprite)
	sprite.play("idle_down")

	_rim = Sprite2D.new()
	_rim.z_index = 0
	_rim.visible = false
	add_child(_rim)
	_night_cfg = Data.building_style.get("night", {})

	anchor = global_position
	target = global_position
	_think = randf_range(0.2, 1.5)


func _pick_look() -> Dictionary:
	match faction:
		"cop":
			return {"path": "res://assets/art/kit/characters/chr_cop.png", "mod": Color.WHITE}
		"swat":
			return {"path": "res://assets/art/kit/characters/chr_cop.png", "mod": Color(0.55, 0.62, 0.82)}
		"gang":
			return {"path": "res://assets/art/kit/characters/chr_thug.png", "mod": Color.WHITE}
		"robber":
			return {"path": "res://assets/art/kit/characters/chr_thug.png", "mod": Color(0.95, 0.75, 0.70)}
		"paramedic":
			return {"path": "res://assets/art/kit/characters/chr_paramedic.png", "mod": Color.WHITE}
		_:
			var variants := [
				["res://assets/art/kit/characters/chr_civilian_a.png", Color(1, 1, 1)],
				["res://assets/art/kit/characters/chr_civilian_b.png", Color(1, 1, 1)],
				["res://assets/art/kit/characters/chr_civilian_a.png", Color(0.90, 0.90, 0.95)],
				["res://assets/art/kit/characters/chr_civilian_b.png", Color(0.95, 0.90, 0.85)],
				["res://assets/art/kit/characters/chr_civilian_a.png", Color(1.00, 0.92, 0.85)],
				["res://assets/art/kit/characters/chr_civilian_b.png", Color(0.90, 0.95, 0.90)],
			]
			variant = randi() % variants.size()
			return {"path": variants[variant][0], "mod": variants[variant][1]}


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
	if dead or retiring:
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	scared = maxf(0.0, scared - delta)
	_shoot_flash = maxf(0.0, _shoot_flash - delta)
	_shoot_anim = maxf(0.0, _shoot_anim - delta)
	if _surrender_t > 0.0:
		_surrender_t -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
		if _surrender_t <= 0.0:
			_finish_surrender()
		move_and_slide()
		_animate(delta)
		return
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


func _dir_from_vec(v: Vector2, fallback: String = "down") -> String:
	if v.length() < 0.01:
		return fallback
	if absf(v.x) > absf(v.y):
		return "right" if v.x > 0.0 else "left"
	return "down" if v.y > 0.0 else "up"


func _animate(_delta: float) -> void:
	var spd := velocity.length()
	var dir := _face
	if _shoot_anim > 0.0:
		dir = _shoot_dir
	elif spd > 12.0:
		dir = _dir_from_vec(velocity, _face)
		_face = dir
	elif _surrender_t > 0.0:
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			dir = _dir_from_vec(players[0].global_position - global_position, _face)
			_face = dir
	var anim := "shoot_" + dir if _shoot_anim > 0.0 else (("walk_" if spd > 12.0 else "idle_") + dir)
	sprite.speed_scale = 1.3 if spd > 120.0 else 1.0
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)
	_update_rim()


func _update_rim() -> void:
	if _rim == null or sprite == null:
		return
	if dead:
		_rim.visible = false
		return
	# 只给玩家附近的角色加轮廓光，远处角色省一次绘制。
	if global_position.distance_squared_to(Game.player_pos) > 640000.0:
		_rim.visible = false
		return
	var on := clampf((Game.night_factor - 0.45) / 0.10, 0.0, 1.0)
	var lift := float(_night_cfg.get("actor_lift", 1.16))
	var base: Color = sprite.modulate
	sprite.self_modulate = Color(lift, lift, lift, 1.0) if on > 0.01 and base.a > 0.0 else Color.WHITE
	if on <= 0.01:
		_rim.visible = false
		return
	var sf := sprite.sprite_frames
	if sf == null or not sf.has_animation(sprite.animation):
		_rim.visible = false
		return
	var frame := clampi(sprite.frame, 0, sf.get_frame_count(sprite.animation) - 1)
	_rim.texture = sf.get_frame_texture(sprite.animation, frame)
	_rim.position = sprite.position
	_rim.scale = Vector2(1.12, 1.12)
	_rim.visible = true
	var col: Array = _night_cfg.get("actor_rim_color", [0.55, 0.70, 0.95])
	_rim.modulate = Color(float(col[0]), float(col[1]), float(col[2]),
		float(_night_cfg.get("actor_rim_alpha", 0.34)) * on)


func _move_toward_point(p: Vector2, speed_mul: float, delta: float) -> void:
	var dir := (p - global_position)
	if dir.length() < 12.0:
		velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
		return
	dir = dir.normalized()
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


## 被玩家抢劫：举手 0.6 秒 → 丢弃现金 → 逃跑。
func on_robbed(cash: int) -> void:
	if dead:
		return
	_surrender_t = 0.6
	_surrender_cash = cash
	velocity = Vector2.ZERO
	state = "surrender"


func _finish_surrender() -> void:
	if _surrender_cash > 0:
		_drop_cash(_surrender_cash)
		_surrender_cash = 0
	scared = float(Data.crime_val("robbery", "flee_seconds", 8.0))
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		threat = players[0].global_position
	state = "flee"


func _drop_cash(amount: int = -1) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var value := amount if amount >= 0 else randi_range(
		int(Data.crime_val("robbery", "cash_min", 30)),
		int(Data.crime_val("robbery", "cash_max", 120)))
	var pickup := Pickup.new()
	parent.add_child(pickup)
	pickup.setup("cash", global_position + Vector2(0, 2), value)
	Effects.instance.cash_burst(global_position)


func is_robbable() -> bool:
	return not dead and not retiring and not in_vehicle and robbable and not mission_npc \
		and faction == "civilian" and state != "surrender"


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
	var arrest_stars := int(Data.crime_val("arrest", "max_stars", 2))
	var arrest_range := float(Data.crime_val("arrest", "range_px", 110.0))
	if Game.wanted <= arrest_stars and p.vehicle == null and d <= arrest_range and not Game.arresting:
		state = "arrest"
		velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
		_face = _dir_from_vec(target_pos - global_position, _face)
		_animate(delta)
		return
	if d > 1.0:
		var face_dir := (target_pos - global_position).normalized()
		if velocity.length() < 20.0:
			_face = _dir_from_vec(face_dir, _face)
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
	_last_shot_ok = false
	if Game.arresting or Game.player_dead:
		return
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
	_last_shot_ok = true
	var spread := deg_to_rad(randf_range(3.5, 7.5))
	dir = dir.rotated(randf_range(-spread, spread))
	_shoot_dir = _dir_from_vec(dir, _face)
	_face = _shoot_dir
	_shoot_anim = 0.18
	var res := Combat.hitscan(get_world_2d(), origin, dir, float(wd.get("range", 800.0)) * 0.8,
		float(wd.get("damage", 18.0)) * 0.85, 1 | 2, [get_rid()])
	Effects.instance.tracer(origin, res["point"], Color(1.0, 0.75, 0.5))
	Effects.instance.muzzle(origin, dir, 0.8)
	Audio.sfx_at(str(wd.get("sfx", "pistol")), global_position, -4.0, randf_range(0.95, 1.1))
	_shoot_flash = 0.12


## 冒烟/QA 专用：强制走一次开火判断，返回是否真的开火（被捕/死亡/无视线均返回 false）。
func debug_try_shoot() -> bool:
	var smoke := "--smoke" in OS.get_cmdline_args() or "--smoke" in OS.get_cmdline_user_args() \
		or "--qa-input" in OS.get_cmdline_args() or "--qa-input" in OS.get_cmdline_user_args()
	if not smoke:
		return false
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return false
	fire_cd = 0.0
	can_shoot = true
	_try_shoot(p, 0.0, 1.0)
	return _last_shot_ok


func on_gunfire(pos: Vector2) -> void:
	if faction == "civilian":
		scared = maxf(scared, 7.0)
		threat = pos
	elif faction == "gang" and not hostile:
		hostile = true
	elif faction == "cop" and Game.wanted == 0:
		Game.add_wanted(1)


func take_damage(amount: float, dir: Vector2 = Vector2.ZERO, source = null) -> void:
	if dead or retiring:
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
	if _rim:
		_rim.visible = false
	sprite.play("idle_down")
	sprite.pause()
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
