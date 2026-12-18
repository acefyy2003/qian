class_name Vehicle
extends CharacterBody2D
## 车辆基类：街机式驾驶、碰撞损伤、起火爆炸、上下车与抢车。

signal destroyed(v: Vehicle)
signal player_entered(v: Vehicle)
signal player_exited(v: Vehicle)

var type_id := "sedan"
var spec: Dictionary = {}
var health := 260.0
var max_health := 260.0
var speed := 0.0
var rotation_speed := 0.0
var driver: Node = null
var driver_is_player := false
var auto_drive := false
var is_police := false
var is_traffic := false
var paper_driver := false
var destroyed_flag := false
var burning := false
var burn_t := 3.2
var engine_on := false
var speed_scale := 1.0

var sprite: Sprite2D
var visual_root: Node2D
var engine_player: AudioStreamPlayer2D
var siren_player: AudioStreamPlayer2D
var hit_area: Area2D
var head_l: Sprite2D
var head_r: Sprite2D

var throttle_in := 0.0
var steer_in := 0.0
var brake_in := false
var _crash_cd := 0.0
var _smoke_t := 0.0
var _hit_cd := {}
var _stuck_t := 0.0
var _snap_dir := 0
## 贴图回退日志去重（同一车型只记一次）。
static var _fallback_logged := {}


func _ready() -> void:
	add_to_group("vehicles")
	collision_layer = 4
	collision_mask = 1 | 4
	z_index = 3
	spec = Data.vehicle(type_id)
	max_health = float(spec.get("health", 260.0))
	health = max_health

	visual_root = Node2D.new()
	visual_root.name = "Visual"
	add_child(visual_root)
	_snap_dir = int(round(rotation / (PI * 0.5)))
	visual_root.rotation = float(_snap_dir) * PI * 0.5

	sprite = Sprite2D.new()
	sprite.texture = resolve_texture_for(spec, type_id)
	sprite.rotation = deg_to_rad(float(spec.get("sprite_rotation_deg", 0)))
	sprite.z_index = 1
	visual_root.add_child(sprite)

	var sz: Array = spec.get("collision_size", spec.get("size", [40, 86]))
	var shape := RectangleShape2D.new()
	shape.size = Vector2(float(sz[0]), float(sz[1]))
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)

	hit_area = Area2D.new()
	hit_area.collision_layer = 0
	hit_area.collision_mask = 8
	hit_area.monitoring = true
	var hs := CollisionShape2D.new()
	var hshape := RectangleShape2D.new()
	hshape.size = Vector2(float(sz[0]) + 8.0, float(sz[1]) + 8.0)
	hs.shape = hshape
	hit_area.add_child(hs)
	add_child(hit_area)
	hit_area.body_entered.connect(_on_hit_body)

	engine_player = AudioStreamPlayer2D.new()
	engine_player.stream = _looped("res://assets/audio/engine.wav")
	engine_player.volume_db = -80.0
	engine_player.max_distance = 1200.0
	engine_player.attenuation = 1.2
	engine_player.bus = "SFX"
	add_child(engine_player)

	if is_police:
		siren_player = AudioStreamPlayer2D.new()
		siren_player.stream = _looped("res://assets/audio/siren.wav")
		siren_player.volume_db = -80.0
		siren_player.max_distance = 1400.0
		siren_player.bus = "SFX"
		add_child(siren_player)

	var glow_tex: Texture2D = preload("res://assets/art/glow.png")
	var car_len: float = float(sz[1])
	head_l = _make_light(glow_tex, Vector2(-10, -car_len * 0.42))
	head_r = _make_light(glow_tex, Vector2(10, -car_len * 0.42))


## 新图 → legacy 旧图 → 空；回退/缺失同一车型只记录一次，不崩溃。
static func resolve_texture_for(spec_dict: Dictionary, id: String) -> Texture2D:
	var tex := _load_tex(str(spec_dict.get("sprite", "")))
	if tex != null:
		return tex
	var legacy := str(spec_dict.get("legacy_sprite", ""))
	if legacy != "":
		tex = _load_tex(legacy)
		if tex != null:
			if not _fallback_logged.has(id):
				_fallback_logged[id] = true
				print("[VEHICLE] fallback id=%s sprite=%s" % [id, legacy])
			return tex
	if not _fallback_logged.has("missing:" + id):
		_fallback_logged["missing:" + id] = true
		push_warning("车辆贴图缺失: " + id)
	return null


static func _load_tex(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _make_light(tex: Texture2D, pos: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.position = pos
	s.scale = Vector2(0.55, 0.55)
	s.modulate = Color(1.0, 0.93, 0.7, 0.0)
	Effects.make_additive(s)
	s.z_index = 2
	visual_root.add_child(s)
	return s


func _looped(path: String) -> AudioStream:
	var s: AudioStream = load(path)
	if s is AudioStreamWAV:
		var w: AudioStreamWAV = s
		if w.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = w.data.size() / 2
	return s


func _physics_process(delta: float) -> void:
	if destroyed_flag:
		return
	_crash_cd = maxf(0.0, _crash_cd - delta)
	var driving := driver != null or auto_drive
	if driver_is_player:
		throttle_in = Input.get_axis("move_down", "move_up")
		steer_in = Input.get_axis("move_left", "move_right")
		brake_in = Input.is_action_pressed("handbrake")
	elif auto_drive:
		_ai_controls(delta)
	else:
		throttle_in = 0.0
		steer_in = 0.0
		brake_in = true

	var hp_factor := clampf(health / max_health, 0.35, 1.0)
	var max_fwd: float = float(spec.get("max_speed", 500.0)) * hp_factor * speed_scale
	var accel: float = float(spec.get("accel", 300.0)) * hp_factor
	var brake_f: float = float(spec.get("brake", 700.0))
	var reverse_max: float = float(spec.get("reverse_speed", 170.0))

	if throttle_in > 0.05:
		speed = move_toward(speed, max_fwd * throttle_in, accel * delta)
	elif throttle_in < -0.05:
		speed = move_toward(speed, -reverse_max, accel * 0.8 * delta)
	else:
		speed = move_toward(speed, 0.0, (140.0 if driving else 420.0) * delta)
	if brake_in:
		speed = move_toward(speed, 0.0, brake_f * delta)

	if not driving:
		speed = move_toward(speed, 0.0, 500.0 * delta)

	var turn: float = float(spec.get("turn", 2.4))
	if absf(speed) > 6.0:
		var turn_factor := clampf(absf(speed) / 220.0, 0.0, 1.0)
		rotation += steer_in * turn * delta * turn_factor * signf(speed)

	velocity = Vector2.UP.rotated(rotation) * speed
	move_and_slide()
	_handle_collisions(delta)
	_update_visuals(delta)
	_update_audio()
	if burning:
		burn_t -= delta
		if burn_t <= 0.0:
			_explode()


func _ai_controls(_delta: float) -> void:
	throttle_in = 0.0
	steer_in = 0.0
	brake_in = true


func _handle_collisions(delta: float) -> void:
	if _crash_cd > 0.0:
		return
	var count := get_slide_collision_count()
	if count == 0:
		return
	var strong := 0.0
	for i in count:
		var col := get_slide_collision(i)
		var other = col.get_collider()
		if other == null:
			continue
		if other is Vehicle:
			if absf(speed) > 140.0:
				strong = maxf(strong, absf(speed) * 0.4)
			continue
		if absf(speed) > 170.0:
			strong = maxf(strong, absf(speed))
	if strong > 0.0:
		_crash_cd = 0.35
		var dmg := (strong - 120.0) * 0.085 * float(spec.get("weight", 1.0))
		if dmg > 1.0:
			take_damage(dmg, Vector2.ZERO, null)
			speed *= -0.12
			Effects.instance.impact(global_position + Vector2.UP.rotated(rotation) * 30.0)
			Audio.sfx_at("hit_wall", global_position, -2.0, randf_range(0.7, 1.0))
			if driver_is_player:
				Effects.shake(clampf(dmg * 0.5, 2.0, 10.0))


func _update_visuals(delta: float) -> void:
	_update_visual_snap()
	var ratio := clampf(health / max_health, 0.0, 1.0)
	if ratio < 0.75:
		sprite.modulate = Color(1.0, 0.82 + ratio * 0.18, 0.8 + ratio * 0.2)
	else:
		sprite.modulate = Color.WHITE
	if ratio < 0.45 and not burning:
		_smoke_t -= delta
		if _smoke_t <= 0.0:
			_smoke_t = 0.18
			Effects.instance.smoke(global_position + Vector2(0, -10), 0.5)
	var night := Game.night_factor
	var light_a := 0.0
	if night > 0.35:
		light_a = (night - 0.35) / 0.65 * 0.55
	if head_l:
		head_l.modulate.a = light_a
		head_r.modulate.a = light_a


## 视觉吸附：物理连续，贴图只在 0/90/180/270 之间切换（3° 回差）。
func _update_visual_snap() -> void:
	if visual_root == null:
		return
	var quarter := PI * 0.5
	var q := rotation / quarter
	var dq := q - float(_snap_dir)
	while dq > 2.0:
		dq -= 4.0
	while dq < -2.0:
		dq += 4.0
	var hyst := deg_to_rad(3.0) / quarter
	if dq > 0.5 + hyst:
		_snap_dir += 1
	elif dq < -0.5 - hyst:
		_snap_dir -= 1
	_snap_dir = posmod(_snap_dir, 4)
	visual_root.rotation = float(_snap_dir) * quarter


func visual_angle() -> float:
	return visual_root.rotation if visual_root != null else rotation


func _update_audio() -> void:
	if engine_player == null:
		return
	var active := driver != null or auto_drive
	if not active:
		engine_player.volume_db = move_toward(engine_player.volume_db, -80.0, 220.0 * get_process_delta_time())
		if engine_player.volume_db <= -79.0 and engine_player.playing:
			engine_player.stop()
		if siren_player and siren_player.playing:
			siren_player.stop()
		return
	if not engine_player.playing:
		engine_player.play()
	var t := clampf(absf(speed) / maxf(1.0, float(spec.get("max_speed", 500.0))), 0.0, 1.0)
	engine_player.pitch_scale = 0.62 + t * 1.15
	engine_player.volume_db = -16.0 + t * 7.0
	if is_police and siren_player:
		if not siren_player.playing:
			siren_player.play()
		siren_player.volume_db = -12.0


func _on_hit_body(body: Node) -> void:
	if destroyed_flag:
		return
	if not (body is Pedestrian):
		return
	var ped := body as Pedestrian
	if ped.dead:
		return
	if absf(speed) < 250.0:
		return
	var now := Time.get_ticks_msec()
	if _hit_cd.has(ped.get_instance_id()) and now - int(_hit_cd[ped.get_instance_id()]) < 900:
		return
	_hit_cd[ped.get_instance_id()] = now
	ped.take_damage(absf(speed) * 0.32, Vector2.UP.rotated(rotation))
	Effects.instance.blood(ped.global_position, Vector2.UP.rotated(rotation))
	Audio.sfx_at("hit", global_position, 0.0, 0.8)


func take_damage(amount: float, _dir: Vector2 = Vector2.ZERO, _source = null) -> void:
	if destroyed_flag:
		return
	health -= amount
	health = maxf(0.0, health)
	if health <= 0.0 and not burning:
		_start_burning()


func _start_burning() -> void:
	if burning:
		return
	burning = true
	burn_t = 3.2
	Effects.instance.fire_glow(global_position)
	Audio.sfx_at("explosion", global_position, -14.0, 0.7)
	if driver_is_player and driver is Player:
		var p := driver as Player
		p.take_damage(20.0, Vector2.ZERO, self)
		force_exit()
	elif driver is Pedestrian:
		var ped := driver as Pedestrian
		ped.exit_vehicle_forced()
		driver = null


func _explode() -> void:
	if destroyed_flag:
		return
	destroyed_flag = true
	Effects.instance.explosion(global_position)
	Audio.sfx_at("explosion", global_position, 2.0)
	# 爆炸伤害
	var players := get_tree().get_nodes_in_group("player")
	for p in players:
		if p is Player and not p.dead and p.global_position.distance_to(global_position) < 190.0:
			p.take_damage(55.0, (p.global_position - global_position).normalized(), self)
	for ped in get_tree().get_nodes_in_group("peds"):
		if ped is Pedestrian and not ped.dead:
			var d: float = ped.global_position.distance_to(global_position)
			if d < 200.0:
				ped.take_damage(120.0, (ped.global_position - global_position).normalized())
	for v in get_tree().get_nodes_in_group("vehicles"):
		if v is Vehicle and v != self and not v.destroyed_flag:
			if v.global_position.distance_to(global_position) < 170.0:
				v.take_damage(90.0, Vector2.ZERO, self)
	if driver_is_player and driver is Player:
		force_exit()
	destroyed.emit(self)
	queue_free()


func force_exit() -> void:
	if driver is Player:
		var p := driver as Player
		var exit_pos := get_exit_position()
		driver = null
		driver_is_player = false
		p.exit_vehicle(self, exit_pos)
		player_exited.emit(self)


func request_enter(player: Player) -> void:
	if destroyed_flag or burning:
		return
	if driver_is_player:
		return
	if driver == null:
		if is_police:
			Game.add_wanted(1)
		_set_driver(player, true)
		return
	if driver is Pedestrian:
		var ped := driver as Pedestrian
		ped.exit_vehicle_forced()
		driver = null
		_set_driver(player, true)
		Game.add_wanted(1)
		Game.say(Loc.t("notify.carjack"), Cfg.ACCENT)
		Audio.sfx("ui_click", -2.0, 0.7)


func _set_driver(who: Node, is_player: bool) -> void:
	driver = who
	driver_is_player = is_player
	auto_drive = false
	if is_player:
		engine_on = true
		var p := who as Player
		p.enter_vehicle(self)
		player_entered.emit(self)
	else:
		engine_on = true


func request_exit() -> void:
	if not driver_is_player or driver == null:
		return
	var p := driver as Player
	var exit_pos := get_exit_position()
	driver = null
	driver_is_player = false
	auto_drive = false
	p.exit_vehicle(self, exit_pos)
	player_exited.emit(self)


func get_exit_position() -> Vector2:
	var dims: Array = spec.get("collision_size", spec.get("size", [40, 86]))
	var half: float = float(dims[1]) * 0.5 + 18.0
	var side := Vector2.RIGHT.rotated(rotation)
	var candidates := [global_position + side * (half + 10.0), global_position - side * (half + 10.0),
		global_position - Vector2.UP.rotated(rotation) * (half + 26.0)]
	var space := get_world_2d().direct_space_state
	for c in candidates:
		var params := PhysicsPointQueryParameters2D.new()
		params.position = c
		params.collision_mask = 1
		if space.intersect_point(params, 1).is_empty():
			return c
	return global_position + side * (half + 20.0)


func is_driven_by_player() -> bool:
	return driver_is_player


func get_speed_px() -> float:
	return absf(speed)


func _on_destroyed_cleanup() -> void:
	pass
