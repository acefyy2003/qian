class_name Player
extends CharacterBody2D
## 玩家角色：步行、四方向动画、瞄准射击/近战/投掷、上车与驾驶。

signal interact_pressed
signal surrender_pressed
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
const PLAYER_FRAMES := "res://assets/art/kit/characters/chr_player.png"

var camera: Camera2D
## 室内相机缩放覆盖（0 = 不覆盖，按步行/驾驶常规缩放）。
var camera_zoom_override := 0.0
var sprite: AnimatedSprite2D
var _rim: Sprite2D
var _night_cfg: Dictionary = {}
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
var facing := "down"
var _fire_was_down := false
var _sprint := false
var _shoot_t := 0.0
var _shoot_dir := "down"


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
	collision.position = Vector2(0, -5)
	add_child(collision)

	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = ActorFrames.get_frames(PLAYER_FRAMES)
	sprite.animation = "idle_down"
	sprite.position = Vector2(0, -13)
	sprite.z_index = 1
	add_child(sprite)
	sprite.play("idle_down")

	# 夜间轮廓光：略放大的同帧剪影，只露出 1~2 px 冷色边缘。
	_rim = Sprite2D.new()
	_rim.z_index = 0
	_rim.visible = false
	add_child(_rim)
	_night_cfg = Data.building_style.get("night", {})

	gun = GunVisual.new()
	gun.position = Vector2(0, 0)
	gun.z_index = 2
	gun.visible = false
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


func _on_weapon_changed(_id: String) -> void:
	_update_gun()
	is_reloading = false
	reload_t = 0.0


func _update_gun() -> void:
	if gun:
		gun.set_weapon(Game.current_weapon)
		gun.visible = false


func _on_game_death() -> void:
	if dead:
		return
	_die()


func _on_health_changed(health: float, _armor: float) -> void:
	if health <= 0.0 and not dead:
		_die()


func _process(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 30.0)
	_update_rim()
	if camera:
		if shake > 0.2:
			camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
		else:
			camera.offset = Vector2.ZERO
		var target_zoom := 0.9 if vehicle != null else 1.0
		if camera_zoom_override > 0.0:
			target_zoom = camera_zoom_override
		camera.zoom = camera.zoom.lerp(Vector2(target_zoom, target_zoom), delta * 3.0)


func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector2.ZERO
		return
	if Game.arresting or Game.loading:
		velocity = velocity.move_toward(Vector2.ZERO, 2400.0 * delta)
		move_and_slide()
		return
	fire_cd = maxf(0.0, fire_cd - delta)
	_shoot_t = maxf(0.0, _shoot_t - delta)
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

	if velocity.length() > 24.0:
		walk_t += delta * (13.0 if _sprint else 9.0)
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.26 if _sprint else 0.36
			Audio.sfx("footstep_%d" % (randi() % 2), -20.0, randf_range(0.85, 1.15))
	else:
		walk_t = 0.0

	_aim_at_mouse()
	_update_anim(delta)
	_handle_common_input()


func _update_rim() -> void:
	if _rim == null or sprite == null:
		return
	if dead or not sprite.visible:
		_rim.visible = false
		return
	var nf := Game.night_factor
	var on := clampf((nf - 0.45) / 0.10, 0.0, 1.0)
	var lift := float(_night_cfg.get("actor_lift", 1.16))
	sprite.self_modulate = Color(lift, lift, lift, 1.0) if on > 0.01 else Color.WHITE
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


func _dir_from_vec(v: Vector2, fallback: String = "down") -> String:
	if v.length() < 0.01:
		return fallback
	if absf(v.x) > absf(v.y):
		return "right" if v.x > 0.0 else "left"
	return "down" if v.y > 0.0 else "up"


func _update_anim(_delta: float) -> void:
	var moving := velocity.length() > 24.0
	var dir := facing
	if _shoot_t > 0.0:
		dir = _shoot_dir
	elif moving:
		dir = _dir_from_vec(velocity, facing)
		facing = dir
	var anim := ("walk_" if moving else "idle_") + dir
	if _shoot_t > 0.0:
		anim = "shoot_" + dir
	sprite.speed_scale = 1.4 if (_sprint and moving) else 1.0
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


func _aim_at_mouse() -> void:
	var mouse := get_global_mouse_position()
	var origin := global_position if vehicle == null else vehicle.global_position
	var d := mouse - origin
	if d.length() > 8.0:
		aim_dir = d.normalized()
	if vehicle == null:
		sprite.visible = true


func _handle_common_input() -> void:
	if Game.input_blocked:
		return
	if Input.is_action_just_pressed("surrender") and vehicle == null:
		surrender_pressed.emit()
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
		Game.switch_weapon(Game.weapon_for_slot(1))
	elif Input.is_action_just_pressed("weapon_2"):
		Game.switch_weapon(Game.weapon_for_slot(2))
	elif Input.is_action_just_pressed("weapon_3"):
		Game.switch_weapon(Game.weapon_for_slot(3))
	elif Input.is_action_just_pressed("weapon_4"):
		Game.switch_weapon(Game.weapon_for_slot(4))
	elif Input.is_action_just_pressed("weapon_5"):
		Game.switch_weapon(Game.weapon_for_slot(5))
	elif Input.is_action_just_pressed("weapon_6"):
		Game.switch_weapon(Game.weapon_for_slot(6))
	elif Input.is_action_just_pressed("weapon_7"):
		Game.switch_weapon(Game.weapon_for_slot(7))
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


func _play_shoot_anim() -> void:
	var dir := _dir_from_vec(aim_dir, facing)
	_shoot_dir = dir
	facing = dir
	_shoot_t = 0.3
	sprite.play("shoot_" + dir)
	sprite.frame = 0


func _muzzle_pos() -> Vector2:
	var dir := _shoot_dir
	var base := Vector2(0, -4)
	match dir:
		"up": base = Vector2(0, -26)
		"right": base = Vector2(12, -13)
		"left": base = Vector2(-13, -13)
	var forward := float(Game.weapon_data().get("muzzle_forward", 0))
	match dir:
		"up": base.y -= forward
		"down": base.y += forward
		"right": base.x += forward
		"left": base.x -= forward
	return global_position + base


func _shoot() -> void:
	if not Game.indoor.is_empty():
		return
	var kind := Game.weapon_kind()
	if kind == "melee":
		_melee_attack()
		return
	if kind == "throwable":
		_throw_grenade()
		return
	if Game.mag() <= 0:
		_start_reload()
		return
	var wd := Game.weapon_data()
	if wd.is_empty():
		return
	if not Game.consume_round():
		return
	fire_cd = 60.0 / maxf(30.0, float(wd.get("rpm", 300)))
	_play_shoot_anim()
	var origin := _muzzle_pos()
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


func _melee_attack() -> void:
	var wd := Game.weapon_data()
	if wd.is_empty():
		return
	fire_cd = 60.0 / maxf(30.0, float(wd.get("rpm", 120)))
	_play_shoot_anim()
	var reach := float(wd.get("range", 48.0))
	var arc := deg_to_rad(float(wd.get("arc", 100.0)))
	var dmg := float(wd.get("damage", 26.0))
	var origin := global_position
	var hit_any := false
	for node in get_tree().get_nodes_in_group("peds"):
		if not (node is Pedestrian) or node.dead:
			continue
		var to_target: Vector2 = node.global_position - origin
		if to_target.length() > reach + 12.0:
			continue
		if to_target.normalized().dot(aim_dir) < cos(arc * 0.5):
			continue
		if not Combat.has_line_of_sight(get_world_2d(), origin, node.global_position, 1):
			continue
		node.take_damage(dmg, aim_dir, self)
		hit_any = true
		if node.faction == "civilian" and Game.wanted == 0:
			Game.add_wanted(1)
	for v in get_tree().get_nodes_in_group("vehicles"):
		if v is Vehicle and not v.destroyed_flag:
			if v.global_position.distance_to(origin) < reach + 26.0:
				v.take_damage(dmg * 0.6)
				hit_any = true
	Audio.sfx("hit", -4.0, randf_range(0.9, 1.1) if hit_any else 1.4)
	Effects.instance.impact(origin + aim_dir * reach * 0.6)
	add_shake(1.4)
	_spook_nearby(float(wd.get("noise", 200.0)))


func _throw_grenade() -> void:
	if not Game.has_weapon("grenade"):
		return
	var w: Dictionary = Game.weapons.get("grenade", {})
	if int(w.get("reserve", 0)) <= 0:
		Game.say(Loc.t("hud.no_ammo"), Cfg.RED)
		return
	w["reserve"] = int(w.get("reserve", 0)) - 1
	Game._emit_ammo()
	fire_cd = 60.0 / maxf(30.0, float(Game.weapon_data().get("rpm", 45)))
	_play_shoot_anim()
	var wd := Game.weapon_data()
	var mouse := get_global_mouse_position()
	var target := mouse
	if global_position.distance_to(mouse) > float(wd.get("range", 420.0)):
		target = global_position + aim_dir * float(wd.get("range", 420.0))
	var g := Grenade.new()
	get_parent().add_child(g)
	g.setup(global_position, target, float(wd.get("fuse", 2.0)),
		float(wd.get("damage", 140.0)), float(wd.get("blast_radius", 170.0)), self)
	Game.say(Loc.t("hud.throwable", {"n": int(w.get("reserve", 0))}), Cfg.ACCENT)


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
	if wd.is_empty() or Game.weapon_kind() != "gun":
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
	sprite.rotation = 0.0
	gun.visible = false
	is_reloading = false
	vehicle_exited.emit(v)


func take_damage(amount: float, dir: Vector2 = Vector2.ZERO, _source = null) -> void:
	if dead or amount <= 0.0 or Game.is_invulnerable():
		return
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
	Game.player_dead = true
	velocity = Vector2.ZERO
	collision.set_deferred("disabled", true)
	sprite.play("idle_down")
	sprite.pause()
	sprite.rotation += PI * 0.5
	sprite.modulate = Color(0.7, 0.6, 0.6)
	gun.visible = false
	Effects.instance.blood(global_position, Vector2.ZERO)
	Audio.sfx("death", -2.0)
	died.emit()


func respawn_at(pos: Vector2) -> void:
	dead = false
	Game.player_dead = false
	global_position = pos
	velocity = Vector2.ZERO
	collision.set_deferred("disabled", false)
	sprite.rotation = 0.0
	sprite.modulate = Color.WHITE
	sprite.play("idle_down")
	gun.visible = false
	if vehicle != null:
		vehicle = null
	is_reloading = false
	reload_t = 0.0
	_shoot_t = 0.0


func respawn_node() -> void:
	pass
