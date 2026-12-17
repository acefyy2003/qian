class_name Spawner
extends Node
## 世界人口管理：交通车流、行人、警察与通缉追捕、任务单位生成。

var city: CityData
var player: Player
var actors: Node2D
var rng := RandomNumberGenerator.new()

var max_traffic := 20
var max_peds := 26
var traffic: Array = []
var peds: Array = []
var police_cars: Array = []

var _tick := 0.0
var _cop_tick := 0.0
var _escape_t := 0.0
var _cop_target := 0

const TRAFFIC_TYPES := ["sedan", "sedan2", "taxi", "suv", "van"]
const MAX_NEAR_DIST := 2200.0


func setup(c: CityData, p: Player, actor_root: Node2D) -> void:
	city = c
	player = p
	actors = actor_root
	rng.seed = 202612
	add_to_group("spawner")
	initial_populate()


func initial_populate() -> void:
	for i in 8:
		_spawn_traffic_near()
	for i in 12:
		_spawn_ped_near()


func _process(delta: float) -> void:
	if player == null or city == null:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.55
		_maintain()
	_cop_tick -= delta
	if Game.wanted > 0:
		_police_logic(delta)


func _maintain() -> void:
	traffic = traffic.filter(func(v): return is_instance_valid(v) and not v.destroyed_flag)
	peds = peds.filter(func(p): return is_instance_valid(p) and not p.dead)
	police_cars = police_cars.filter(func(v): return is_instance_valid(v) and not v.destroyed_flag)

	var near_traffic := 0
	for v in traffic:
		var d: float = v.global_position.distance_to(player.global_position)
		if d > 3400.0:
			v.queue_free()
		elif d < 2200.0:
			near_traffic += 1
	if near_traffic < max_traffic:
		for i in mini(3, max_traffic - near_traffic):
			_spawn_traffic_near()

	var near_peds := 0
	for p in peds:
		var d2: float = p.global_position.distance_to(player.global_position)
		if p.faction == "civilian" and d2 > 2600.0:
			p.queue_free()
		elif d2 < 2000.0:
			near_peds += 1
	if near_peds < max_peds:
		for i in mini(3, max_peds - near_peds):
			_spawn_ped_near()


func _police_logic(delta: float) -> void:
	var world := player.get_world_2d()
	var seen := false
	var cop_count := 0
	var closest := 99999.0
	for p in peds:
		if not is_instance_valid(p) or p.dead:
			continue
		if p.faction != "cop" and p.faction != "swat":
			continue
		cop_count += 1
		var d: float = p.global_position.distance_to(player.global_position)
		closest = minf(closest, d)
		if d < 900.0:
			var target_pos: Vector2 = player.global_position
			if player.vehicle != null:
				target_pos = player.vehicle.global_position
			if Combat.has_line_of_sight(world, p.global_position, target_pos, 1):
				seen = true
	if seen:
		_escape_t = 0.0
		Game.wanted_decay = 0.0
	else:
		_escape_t += delta
		Game.wanted_decay = _escape_t
		if _escape_t > 11.0:
			_escape_t = 0.0
			if Game.wanted > 0:
				Game.set_wanted(Game.wanted - 1)
				if Game.wanted == 0:
					Game.say(Loc.t("notify.escaped"), Color(0.6, 0.9, 0.65))
					Audio.music("city", 2.0)
				else:
					Game.say(Loc.t("notify.wanted_down"), Cfg.ACCENT)

	var desired := clampi(1 + Game.wanted, 1, 8)
	if cop_count < desired:
		_cop_tick -= delta
		if _cop_tick <= 0.0:
			_cop_tick = 2.2
			_spawn_cop_near()
	if Game.wanted >= 2:
		var want_cars := 1 if Game.wanted < 4 else 2
		if police_cars.size() < want_cars:
			_cop_tick -= 1.0
			_spawn_police_car()
	# 通缉清零后警员逐渐撤退
	if Game.wanted == 0:
		for p in peds:
			if is_instance_valid(p) and (p.faction == "cop" or p.faction == "swat"):
				if p.global_position.distance_to(player.global_position) > 1500.0:
					p.queue_free()


func _spawn_cop_near() -> void:
	var pos := _road_point_between(700.0, 1400.0)
	if pos == Vector2.ZERO:
		return
	spawn_cop(pos)


func _spawn_police_car() -> void:
	var pos := _road_point_between(900.0, 1600.0)
	if pos == Vector2.ZERO:
		return
	var car := PoliceCar.new()
	car.type_id = "police"
	actors.add_child(car)
	car.global_position = pos
	car.rotation = 0.0
	car.setup_police(player)
	car.deploy_cops.connect(_on_police_deploy)
	police_cars.append(car)
	traffic.append(car)


func _on_police_deploy(pos: Vector2) -> void:
	for i in 2:
		var offset := Vector2(randf_range(-48, 48), randf_range(-48, 48))
		spawn_cop(pos + offset)


func _road_point_between(min_d: float, max_d: float) -> Vector2:
	var world := player.global_position
	for attempt in 24:
		var p := city.random_intersection(rng)
		var d := p.distance_to(world)
		if d >= min_d and d <= max_d and _is_free(p):
			return p
	for attempt2 in 12:
		var ang := rng.randf() * TAU
		var p2 := world + Vector2(cos(ang), sin(ang)) * rng.randf_range(min_d, max_d)
		var g := city.nearest_grid(p2)
		var p3 := city.intersection_world(g.x, g.y)
		if _is_free(p3):
			return p3
	return Vector2.ZERO


func _spawn_traffic_near() -> void:
	var tid := _pick_traffic_type()
	if tid == "":
		return
	var pos := Vector2.ZERO
	var dir := Vector2.ZERO
	if tid == "bus":
		for attempt in 8:
			var p := _road_point_between(1000.0, 2400.0)
			if p == Vector2.ZERO:
				break
			var d := _traffic_dir_for(p, "bus")
			if d != Vector2.ZERO:
				pos = p
				dir = d
				break
		if pos == Vector2.ZERO:
			return
	else:
		pos = _road_point_between(800.0, 2400.0)
		if pos == Vector2.ZERO:
			return
		dir = _traffic_dir_for(pos, tid)
	var car := TrafficCar.new()
	car.type_id = tid
	actors.add_child(car)
	car.global_position = pos
	car.setup_traffic(city, pos, dir)
	traffic.append(car)


func _pick_traffic_type() -> String:
	var entries: Array = []
	var total := 0
	for id in Data.vehicles.keys():
		var spec: Dictionary = Data.vehicles[id]
		var w := int(spec.get("traffic_weight", 0))
		if w <= 0:
			continue
		var cap := int(spec.get("traffic_max_near", 0))
		if cap > 0 and _near_count(str(id)) >= cap:
			continue
		entries.append({"id": str(id), "w": w})
		total += w
	if entries.is_empty():
		return "sedan"
	var roll := rng.randi_range(0, maxi(0, total - 1))
	for e in entries:
		roll -= int(e["w"])
		if roll < 0:
			return str(e["id"])
	return "sedan"


func _near_count(type_id: String) -> int:
	var n := 0
	for v in traffic:
		if is_instance_valid(v) and str(v.type_id) == type_id \
				and v.global_position.distance_to(player.global_position) < MAX_NEAR_DIST:
			n += 1
	return n


## 巴士只能走主干道（网格索引 0/3/6）；返回可行驶方向，非法返回 ZERO。
func _traffic_dir_for(pos: Vector2, type_id: String) -> Vector2:
	var dirs := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
	if type_id != "bus":
		return dirs[rng.randi() % dirs.size()]
	var grid := city.nearest_grid(pos)
	var v_art := int(grid.x) % 3 == 0
	var h_art := int(grid.y) % 3 == 0
	if not v_art and not h_art:
		return Vector2.ZERO
	var allowed: Array = []
	if v_art:
		allowed.append(Vector2(0, 1))
		allowed.append(Vector2(0, -1))
	if h_art:
		allowed.append(Vector2(1, 0))
		allowed.append(Vector2(-1, 0))
	return allowed[rng.randi() % allowed.size()]


func _spawn_ped_near() -> void:
	if city.ped_points.is_empty():
		return
	var world := player.global_position
	var candidates: Array = []
	for i in 40:
		var p: Vector2 = city.ped_points[rng.randi() % city.ped_points.size()]
		var d := p.distance_to(world)
		if d > 500.0 and d < 1900.0 and _is_free(p):
			candidates.append(p)
	if candidates.is_empty():
		return
	var pos: Vector2 = candidates[rng.randi() % candidates.size()]
	spawn_ped("civilian", pos, pos)


func spawn_ped(faction: String, pos: Vector2, anchor: Vector2 = Vector2.ZERO) -> Pedestrian:
	var ped := Pedestrian.new()
	ped.faction = faction
	actors.add_child(ped)
	ped.setup(faction, pos, anchor)
	peds.append(ped)
	return ped


func spawn_cop(pos: Vector2) -> Pedestrian:
	var ped := spawn_ped("cop", pos, pos)
	ped.state = "chase"
	return ped


func spawn_gang(pos: Vector2, count: int, spread: float = 120.0) -> Array:
	var out: Array = []
	for i in count:
		var p := pos + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
		if not _is_free(p):
			p = pos + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread))
		var ped := spawn_ped("gang", p, pos)
		ped.hostile = true
		out.append(ped)
	return out


func spawn_vehicle(id: String, pos: Vector2, rot: float = 0.0) -> Vehicle:
	var car := Vehicle.new()
	car.type_id = id
	actors.add_child(car)
	car.global_position = pos
	car.rotation = rot
	car.paper_driver = false
	return car


func spawn_pickup(kind: String, pos: Vector2, amount: int = 50, weapon_id: String = "pistol") -> Pickup:
	var p := Pickup.new()
	actors.add_child(p)
	p.setup(kind, pos, amount, weapon_id)
	return p


func _is_free(pos: Vector2) -> bool:
	if player == null:
		return true
	var space := player.get_world_2d().direct_space_state
	var q := PhysicsPointQueryParameters2D.new()
	q.position = pos
	q.collision_mask = 1
	return space.intersect_point(q, 1).is_empty()


func alive_cops() -> int:
	var n := 0
	for p in peds:
		if is_instance_valid(p) and not p.dead and (p.faction == "cop" or p.faction == "swat"):
			n += 1
	return n


func alert(_pos: Vector2, _radius: float) -> void:
	pass
