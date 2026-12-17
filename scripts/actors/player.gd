class_name Player
extends CharacterBody2D
## 玩家角色：步行、瞄准射击、上车/抢车、驾驶时射击。

signal interact_pressed
signal vehicle_entered(v: Vehicle)
signal vehicle_exited(v: Vehicle)
signal damaged(amount: float)
signal died
signal reload_started(duration: float)

const WALK_SPEED := 235.0
const SPRINT_SPEED := 360.0
const ACCEL := 1900.0
const DECEL := 2400.0
const ENTER_RANGE := 110.0

var camera: Camera2D
var sprite: Sprite2D
var gun: GunVisual
var collision: CollisionShape2D
var aim_dir := Vector2.UP
var vehicle: Vehicle = null
var dead := false
var fire_cd := 0.0
var reload_t := 0.0
var is_reloading := false
var walk_t := 0.0
var step_t := 0.0
var shake := 0.0
var _fire_was_down := false
var _sprint := false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	y_sort_enabled = false
	z_index = 4
	collision = CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 11.0
	collision.shape = shape
	collision.position = Vector2(0, 6)
	add_child(collision)

	sprite = Sprite2D.new()
	sprite.texture = preload("res://assets/art/player.png")
	sprite.hframes = 2
	sprite.frame = 0
	sprite.position = Vector2(0, -2)
	add_child(sprite)

	gun = GunVisual.new()
	gun.position = Vector2(0, 0)
	gun.z_index = 2
	add_child(gun)
	gun.set_weapon(Game.current_weapon)

	camera = Camera2D.new()
	camera.zoom = Vector2(1.0, 1.0)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 240 * 32
	camera.limit_bottom = 240 * 32
	add_child(camera)
	camera.make_current()

	Game.weapon_changed.connect(_on_weapon_changed)
	Game.player_died.connect(_on_game_death)
	Game.health_changed.connect(_on_health_changed)
	_update_gun()


func _on_weapon_changed(_id: String) -> void:
	_update_gun()
	is_reloading = false
	reload_t = 0.0


func _update_gun() -> void:
	if gun:
		gun.set_weapon(Game.current_weapon)


func _on_game_death() -> void:
	if dead:
		return
	_die()


func _on_health_changed(health: float, _armor: float) -> void:
	if health <= 0.0 and not dead:
		_die()


func _process(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 30.0)
	if camera:
		if shake > 0.2:
			camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
		else:
			camera.offset = Vector2.ZERO
		var target_zoom := 0.9 if vehicle != null else 1.0
		camera.zoom = camera.zoom.lerp(Vector2(target_zoom, target_zoom), delta * 3.0)


func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector2.ZERO
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	if is_reloading:
		reload_t -= delta
		if reload_t <= 0.0:
			is_reloading = false
			if Game.do_reload():
				Audio.sfx("reload", -16.0, 1.25)

	if vehicle != null:
		global_position = vehicle.global_position
		_aim_at_mouse()
		_handle_common_input()
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_sprint = Input.is_action_pressed("sprint")
	var spd := SPRINT_SPEED if _sprint else WALK_SPEED
	if input_dir.length() > 0.05:
		velocity = velocity.move_toward(input_dir.normalized() * spd, ACCEL * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, DECEL * delta)
	move_and_slide()

	# 走路动画与脚步
	if velocity.length() > 24.0:
		walk_t += delta * (13.0 if _sprint else 9.0)
		sprite.frame = int(walk_t) % 2
		sprite.position.y = -2.0 + absf(sin(walk_t * 1.7)) * 1.5
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.26 if _sprint else 0.36
			Audio.sfx("footstep_%d" % (randi() % 2), -20.0, randf_range(0.85, 1.15))
	else:
		walk_t = 0.0
		sprite.frame = 0
		sprite.position.y = -2.0

	_aim_at_mouse()
	_handle_common_input()


func _aim_at_mouse() -> void:
	var mouse := get_global_mouse_position()
	var origin := global_position if vehicle == null else vehicle.global_position
	var d := mouse - origin
	if d.length() > 8.0:
		aim_dir = d.normalized()
	var rot := aim_dir.angle() + PI * 0.5
	if vehicle == null:
		sprite.rotation = rot
	gun.rotation = rot
	gun.position = aim_dir * 8.0


func _handle_common_input() -> void:
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	if Input.is_action_just_pressed("interact") and vehicle == null:
		interact_pressed.emit()
	if Input.is_action_just_pressed("enter_vehicle"):
		if vehicle != null:
			vehicle.request_exit()
		else:
			_try_enter_vehicle()
	if Input.is_action_just_pressed("weapon_1"):
		Game.switch_weapon("pistol")
	elif Input.is_action_just_pressed("weapon_2"):
		Game.switch_weapon("smg")
	elif Input.is_action_just_pressed("weapon_3"):
		Game.switch_weapon("shotgun")
	elif Input.is_action_just_pressed("weapon_4"):
		Game.switch_weapon("rifle")
	elif Input.is_action_just_pressed("weapon_next"):
		Game.cycle_weapon(1)
	elif Input.is_action_just_pressed("weapon_prev"):
		Game.cycle_weapon(-1)

	var fire_down := Input.is_action_pressed("fire")
	var wd := Game.weapon_data()
	var auto := bool(wd.get("auto", false))
	var triggered := fire_down and (auto or not _fire_was_down)
	_fire_was_down = fire_down
	if triggered and fire_cd <= 0.0 and not is_reloading:
		_shoot()


func _shoot() -> void:
	if Game.mag() <= 0:
		_start_reload()
		return
	var wd := Game.weapon_data()
	if wd.is_empty():
		return
	if not Game.consume_round():
		return
	fire_cd = 60.0 / maxf(30.0, float(wd.get("rpm", 300)))
	var origin := global_position + aim_dir * 22.0
	if vehicle != null:
		origin = vehicle.global_position + aim_dir * 34.0
	var pellet_count := int(wd.get("pellets", 1))
	var spread := deg_to_rad(float(wd.get("spread", 2.0)))
	var dmg := float(wd.get("damage", 20.0))
	var rng := float(wd.get("range", 900.0))
	var tracer_col := Color.html(str(wd.get("tracer_color", "#f4d98a")))
	var mask := 1 | 4 | 8
	for i in pellet_count:
		var dir := aim_dir.rotated(randf_range(-spread, spread))
		var res := Combat.hitscan(get_world_2d(), origin, dir, rng, dmg, mask, [get_rid()])
		Effects.instance.tracer(origin, res["point"], tracer_col)
		if res["hit"]:
			Effects.instance.impact(res["point"], res["normal"])
			Audio.sfx("hit_wall", -14.0, randf_range(0.9, 1.2))
	var sfx := str(wd.get("sfx", "pistol"))
	Audio.sfx(sfx, -2.0, randf_range(0.95, 1.06))
	Effects.instance.muzzle(origin, aim_dir, 0.9)
	add_shake(float(wd.get("recoil", 2.0)))
	if Game.wanted == 0:
		Game.add_wanted(1)
	_spook_nearby(float(wd.get("noise", 900.0)))


func _spook_nearby(radius: float) -> void:
	for ped in get_tree().get_nodes_in_group("peds"):
		if ped is Pedestrian and is_instance_valid(ped):
			var dist: float = ped.global_position.distance_to(global_position)
			if dist < radius:
				ped.on_gunfire(global_position)
	var spawner := get_tree().get_first_node_in_group("spawner")
	if spawner and spawner.has_method("alert"):
		spawner.alert(global_position, radius)


func _start_reload() -> void:
	if is_reloading or dead:
		return
	var wd := Game.weapon_data()
	if wd.is_empty():
		return
	if Game.mag() >= int(wd.get("mag", 12)) or Game.reserve() <= 0:
		return
	is_reloading = true
	reload_t = float(wd.get("reload", 1.0))
	reload_started.emit(reload_t)
	Audio.sfx("reload", -10.0, 1.0)


func _try_enter_vehicle() -> void:
	var best: Vehicle = null
	var best_dist := ENTER_RANGE
	for v in get_tree().get_nodes_in_group("vehicles"):
		if not (v is Vehicle) or not is_instance_valid(v) or v.destroyed_flag:
			continue
		var d := global_position.distance_to(v.global_position)
		var score := d - (60.0 if v.driver == null else 0.0)
		if score < best_dist:
			best_dist = score
			best = v
	if best != null:
		best.request_enter(self)


func enter_vehicle(v: Vehicle) -> void:
	vehicle = v
	global_position = v.global_position
	collision.set_deferred("disabled", true)
	sprite.visible = false
	gun.visible = false
	velocity = Vector2.ZERO
	is_reloading = false
	vehicle_entered.emit(v)


func exit_vehicle(v: Vehicle, exit_pos: Vector2) -> void:
	vehicle = null
	global_position = exit_pos
	collision.set_deferred("disabled", false)
	sprite.visible = true
	gun.visible = true
	is_reloading = false
	vehicle_exited.emit(v)


func take_damage(amount: float, dir: Vector2 = Vector2.ZERO, _source = null) -> void:
	if dead or amount <= 0.0:
		return
	if OS.is_debug_build():
		print("[DMG] ", amount, " from ", _source, " at ", global_position)
	Game.damage_player(amount)
	damaged.emit(amount)
	Effects.instance.blood(global_position, dir)
	add_shake(minf(9.0, 3.0 + amount * 0.2))
	Audio.sfx("hit", -6.0, randf_range(0.9, 1.1))


func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)


func _die() -> void:
	if dead:
		return
	dead = true
	velocity = Vector2.ZERO
	collision.set_deferred("disabled", true)
	sprite.rotation += PI * 0.5
	sprite.modulate = Color(0.7, 0.6, 0.6)
	gun.visible = false
	Effects.instance.blood(global_position, Vector2.ZERO)
	Audio.sfx("death", -2.0)
	died.emit()


func respawn_at(pos: Vector2) -> void:
	dead = false
	global_position = pos
	velocity = Vector2.ZERO
	collision.set_deferred("disabled", false)
	sprite.rotation = 0.0
	sprite.modulate = Color.WHITE
	gun.visible = true
	if vehicle != null:
		vehicle = null
	is_reloading = false
	reload_t = 0.0


func respawn_node() -> void:
	pass
