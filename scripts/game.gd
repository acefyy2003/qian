extends Node2D
## 游戏世界场景：组装城市、玩家、人口、任务、UI、昼夜天气；处理抢劫、被捕与读档落点。

signal exit_to_menu
signal reload_requested

var city: CityData
var builder: CityBuilder
var player: Player
var spawner: Spawner
var missions: MissionManager
var hud: HUD
var daynight: DayNight
var weather: Weather
var effects: Effects
var actors: Node2D
var marker: MissionMarker
var pause_menu: PauseMenu
var interior: Interior
var poi_markers: Array = []
var _dead := false
var _death_t := 0.0
var _poi_tick := 0.0

var _rob_target: Pedestrian = null
var _rob_t := 0.0
var _rob_release_lock := 0.0
var _rob_global_cd := 0.0
var _rob_targets: Dictionary = {}

var _arresting := false
var _arrest_t := 0.0
var _arrest_fine := 0
var _auto_t := 0.0


func _ready() -> void:
	randomize()
	# 新场景开始即断开旧 HUD 通知，保证载入期间的通知进入队列（QA-1203）。
	Game.reset_notify_listener()
	Game.loading = true
	city = CityData.build(Data.city)

	var world := Node2D.new()
	world.name = "World"
	add_child(world)

	actors = Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	actors.z_index = 3
	world.add_child(actors)

	effects = Effects.new()
	effects.name = "Effects"
	world.add_child(effects)

	player = Player.new()
	player.name = "Player"
	world.add_child(player)
	var start_pos := city.spawn_pos
	if Game.player_pos != Game.DEFAULT_START_POS and city.bounds.has_point(Game.player_pos):
		start_pos = Game.player_pos
	player.global_position = _safe_spawn(start_pos)
	Game.player_pos = player.global_position

	builder = CityBuilder.new()
	world.add_child(builder)
	builder.build(city, player, actors)

	spawner = Spawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.max_traffic = int(Data.city.get("traffic", {}).get("max_cars", 20))
	spawner.max_peds = int(Data.city.get("traffic", {}).get("max_peds", 26))
	spawner.setup(city, player, actors)

	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)

	marker = MissionMarker.new()
	marker.name = "MissionMarker"
	world.add_child(marker)
	marker.clear()

	missions = MissionManager.new()
	missions.name = "Missions"
	add_child(missions)
	missions.setup(city, player, spawner, hud, marker)
	hud.setup(player, city, missions)
	hud.set_objective(missions.current_objective())

	_build_poi_markers(world)
	_build_interior(world)

	daynight = DayNight.new()
	daynight.name = "DayNight"
	daynight.add_to_group("daynight")
	add_child(daynight)
	daynight.setup(Game.time_of_day)

	weather = Weather.new()
	weather.name = "Weather"
	weather.add_to_group("weather")
	add_child(weather)
	weather.setup(Game.weather)

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	pause_menu.visible = false
	add_child(pause_menu)
	pause_menu.resume_requested.connect(_resume)
	pause_menu.save_requested.connect(_quick_save)
	pause_menu.load_requested.connect(_quick_load)
	pause_menu.load_slot_requested.connect(_load_slot)
	pause_menu.abandon_requested.connect(_on_abandon)
	pause_menu.menu_requested.connect(_to_menu)
	Game.close_modal_requested.connect(_on_close_modal)

	player.interact_pressed.connect(_on_interact)
	player.died.connect(_on_player_died)
	player.surrender_pressed.connect(_on_surrender)
	player.vehicle_entered.connect(_on_vehicle_entered)
	Game.register_world_providers(Callable(self, "_vehicle_state"), Callable(self, "_mission_checkpoint"))
	_restore_vehicle()

	Audio.start_ambient()
	if Game.wanted > 0:
		Audio.music("chase", 1.0)
	else:
		Audio.music("city", 1.5)
	if Game.session_source == "new_game" and not Game.welcome_shown:
		Game.welcome_shown = true
		Game.say(Loc.t("notify.welcome"), Cfg.ACCENT)
	Game.loading = false
	if missions.has_revision_notice():
		get_tree().create_timer(0.55).timeout.connect(missions.emit_revision_notice)
	if Game.protection_t <= 0.0:
		Game.start_protection(float(Data.crime_val("protection", "after_load", 3.0)))
	_apply_pending_indoor()


func _build_interior(world: Node2D) -> void:
	var st: Dictionary = Data.interior_style.get("safehouse_start", {})
	if st.is_empty():
		return
	interior = Interior.new()
	interior.name = "Interior"
	world.add_child(interior)
	interior.setup(st)


## 读档回室内：把玩家放到床边，进入相机/小地图/暂停 AI 的室内模式。
func _apply_pending_indoor() -> void:
	if Game.indoor.is_empty() or interior == null:
		return
	if str(Game.indoor.get("id", "")) != "safehouse_start":
		return
	player.global_position = interior.bed_pos + Vector2(0, 44)
	player.velocity = Vector2.ZERO
	Game.player_pos = player.global_position
	_set_indoor_mode(true)
	if player.camera:
		player.camera.reset_smoothing()


func _enter_safehouse() -> void:
	if interior == null or not Game.indoor.is_empty():
		return
	hud.flash_fade(0.5)
	await get_tree().create_timer(0.18).timeout
	player.global_position = interior.spawn_pos
	player.velocity = Vector2.ZERO
	Game.indoor = {"id": "safehouse_start", "x": interior.spawn_pos.x, "y": interior.spawn_pos.y}
	Game.player_pos = player.global_position
	_set_indoor_mode(true)
	if player.camera:
		player.camera.reset_smoothing()
	Audio.sfx("ui_click", -8.0, 1.2)


func _exit_safehouse() -> void:
	if Game.indoor.is_empty():
		return
	hud.flash_fade(0.5)
	await get_tree().create_timer(0.18).timeout
	Game.indoor = {}
	_set_indoor_mode(false)
	var base := city.poi_pos("poi.safehouse_start")
	player.global_position = base + Vector2(0, 72)
	player.velocity = Vector2.ZERO
	Game.player_pos = player.global_position
	if player.camera:
		player.camera.reset_smoothing()


## 室内模式：暂停室外 AI/任务，相机夹取到房间，小地图切到房间。
func _set_indoor_mode(on: bool) -> void:
	if spawner:
		spawner.set_process(not on)
	if missions:
		missions.set_process(not on)
	if player and player.camera:
		if on and interior:
			var r := interior.room_rect
			player.camera.limit_left = int(r.position.x) - 96
			player.camera.limit_top = int(r.position.y) - 96
			player.camera.limit_right = int(r.end.x) + 96
			player.camera.limit_bottom = int(r.end.y) + 96
			# 房间小于视口，按分辨率放大相机，避免室内只占屏幕中心一小块。
			var vp := get_viewport().get_visible_rect().size
			var z := maxf(1.0, minf(vp.x / (r.size.x * 1.7), vp.y / (r.size.y * 1.7)))
			player.camera_zoom_override = z
			player.camera.zoom = Vector2(z, z)
		else:
			player.camera_zoom_override = 0.0
			player.camera.limit_left = 0
			player.camera.limit_top = 0
			player.camera.limit_right = 240 * 32
			player.camera.limit_bottom = 240 * 32
			player.camera.zoom = Vector2.ONE
	if hud:
		if on and interior:
			hud.indoor_rect = interior.room_rect
			hud.indoor_door = interior.door_pos
			hud.indoor_bed = interior.bed_pos
		else:
			hud.indoor_rect = Rect2()



func _restore_vehicle() -> void:
	var pv := Game.take_pending_vehicle()
	if not bool(pv.get("active", false)):
		return
	var pos: Array = pv.get("pos", [player.global_position.x, player.global_position.y])
	var v := spawner.spawn_vehicle(str(pv.get("type_id", "sedan")),
		Vector2(float(pos[0]), float(pos[1])), float(pv.get("rotation", 0.0)))
	v.health = float(pv.get("health", v.max_health))
	v._set_driver(player, true)
	player.global_position = v.global_position


func _safe_spawn(p: Vector2) -> Vector2:
	if not _is_road(p):
		return p
	var best := p
	var best_d := 99999.0
	for pp in city.ped_points:
		var d: float = p.distance_to(pp)
		if d < best_d and d < 700.0 and not _is_road(pp):
			best_d = d
			best = pp
	if best_d < 99999.0:
		return best
	for r in range(1, 9):
		for i in 12:
			var ang := float(i) / 12.0 * TAU
			var cand := p + Vector2(cos(ang), sin(ang)) * float(r) * 32.0
			if not _is_road(cand):
				return cand
	return p + Vector2(0, 56)


func _is_road(p: Vector2) -> bool:
	var tx := int(p.x / 32.0)
	var ty := int(p.y / 32.0)
	var id := city.get_tile(tx, ty)
	return id in [8, 9, 10, 11, 12, 13, 14, 21, 22]


func _build_poi_markers(world: Node2D) -> void:
	var container := Node2D.new()
	container.name = "PoiMarkers"
	container.z_index = 1
	world.add_child(container)
	for pid in city.pois.keys():
		var m := PoiMarker.new()
		container.add_child(m)
		m.setup(city.pois[pid])
		poi_markers.append(m)


func _process(delta: float) -> void:
	Game.playtime += delta
	if player:
		Game.player_pos = player.global_position
	_update_robbery(delta)
	_update_arrest(delta)
	_auto_t += delta
	if _auto_t >= 300.0:
		_auto_t = 0.0
		Game.autosave()
	if _dead:
		_death_t -= delta
		if _death_t <= 0.0:
			_respawn()
	_poi_tick -= delta
	if _poi_tick <= 0.0:
		_poi_tick = 0.5
		_refresh_poi_markers()
	if Game.wanted == 0 and Audio._current_music == "chase":
		Audio.music("city", 2.5)


func _refresh_poi_markers() -> void:
	for m in poi_markers:
		if not is_instance_valid(m):
			continue
		var pid := str(m.poi.get("id", ""))
		m.has_mission = not missions.available_for(pid).is_empty()


# ------------------------------------------------------------------ 抢劫（显式长按 E）
func _update_robbery(delta: float) -> void:
	_rob_release_lock = maxf(0.0, _rob_release_lock - delta)
	_rob_global_cd = maxf(0.0, _rob_global_cd - delta)
	if _rob_target != null and (not is_instance_valid(_rob_target) or not _rob_target.is_robbable()):
		_rob_target = null
		_rob_t = 0.0
		hud.set_robbery({})
		return
	if player == null or player.dead or player.vehicle != null or Game.input_blocked \
			or Game.arresting or Game.loading:
		_rob_t = 0.0
		_rob_target = null
		hud.set_robbery({})
		return
	if _rob_target == null and _rob_global_cd <= 0.0 and _rob_release_lock <= 0.0:
		_rob_target = _find_rob_target()
	if _rob_target == null:
		hud.set_robbery({})
		return
	if not _rob_target_ok(_rob_target):
		_rob_target = null
		_rob_t = 0.0
		hud.set_robbery({})
		return
	hud.set_robbery({
		"active": true,
		"name": Loc.t("prompt.civilian"),
		"progress": _rob_t,
		"required": float(Data.crime_val("robbery", "hold_seconds", 0.9)),
	})
	if Input.is_action_pressed("interact"):
		_rob_t += delta
		if _rob_t >= float(Data.crime_val("robbery", "hold_seconds", 0.9)):
			_settle_robbery(_rob_target)
	else:
		if _rob_t > 0.0:
			_rob_release_lock = float(Data.crime_val("robbery", "release_lockout", 0.5))
		_rob_t = 0.0


func _find_rob_target() -> Pedestrian:
	var best: Pedestrian = null
	var best_score := 999999.0
	var rng := float(Data.crime_val("robbery", "range_px", 320.0))
	var dot_min := float(Data.crime_val("robbery", "angle_dot", 0.93))
	for node in get_tree().get_nodes_in_group("peds"):
		if not (node is Pedestrian) or not node.is_robbable():
			continue
		var ped := node as Pedestrian
		var d: float = player.global_position.distance_to(ped.global_position)
		if d > rng:
			continue
		var to_me: Vector2 = (ped.global_position - player.global_position).normalized()
		var dot := to_me.dot(player.aim_dir)
		if dot < dot_min:
			continue
		if _rob_targets.has(ped.get_instance_id()):
			if float(_rob_targets[ped.get_instance_id()]) > Time.get_unix_time_from_system():
				continue
		if bool(Data.crime_val("robbery", "require_line_of_sight", true)):
			if not Combat.has_line_of_sight(get_world_2d(), player.global_position, ped.global_position, 1):
				continue
		var score := d * (1.5 - dot)
		if score < best_score:
			best_score = score
			best = ped
	return best


func _rob_target_ok(ped: Pedestrian) -> bool:
	var d: float = player.global_position.distance_to(ped.global_position)
	if d > float(Data.crime_val("robbery", "range_px", 320.0)):
		return false
	var dot: float = (ped.global_position - player.global_position).normalized().dot(player.aim_dir)
	return dot >= float(Data.crime_val("robbery", "angle_dot", 0.93))


func _settle_robbery(ped: Pedestrian) -> void:
	var cash := randi_range(int(Data.crime_val("robbery", "cash_min", 30)),
		int(Data.crime_val("robbery", "cash_max", 120)))
	var stars := int(Data.crime_val("robbery", "wanted_add", 1))
	ped.on_robbed(cash)
	Game.add_wanted(stars)
	Game.stats["robbed"] = int(Game.stats.get("robbed", 0)) + 1
	Game.say(Loc.t("notify.robbed_cash", {"cash": cash, "stars": stars}), Cfg.ACCENT)
	Audio.sfx("pickup", -6.0, 1.2)
	_rob_targets[ped.get_instance_id()] = Time.get_unix_time_from_system() \
		+ float(Data.crime_val("robbery", "target_cooldown", 30.0))
	_rob_target = null
	_rob_t = 0.0
	_rob_release_lock = float(Data.crime_val("robbery", "release_lockout", 0.5))
	_rob_global_cd = float(Data.crime_val("robbery", "global_cooldown", 1.5))
	hud.set_robbery({})


# ------------------------------------------------------------------ 被捕
func _update_arrest(delta: float) -> void:
	if _arresting:
		_arrest_t -= delta
		if _arrest_t <= 0.0:
			_finish_arrest()
		return
	if player == null or player.dead or Game.arresting or Game.loading:
		return
	if player.vehicle != null:
		return
	var max_stars := int(Data.crime_val("arrest", "max_stars", 2))
	if Game.wanted <= 0 or Game.wanted > max_stars:
		return
	var rng := float(Data.crime_val("arrest", "range_px", 110.0))
	for node in get_tree().get_nodes_in_group("faction_cop"):
		if not (node is Pedestrian) or node.dead:
			continue
		if node.global_position.distance_to(player.global_position) <= rng:
			_begin_arrest()
			return


func _on_surrender() -> void:
	if Game.input_blocked or _arresting or player.dead:
		return
	var max_stars := int(Data.crime_val("arrest", "max_stars", 2))
	if Game.wanted <= 0:
		return
	if Game.wanted <= max_stars:
		_begin_arrest()
	else:
		Game.add_wanted(1)
		Game.say(Loc.t("arrest.resisted"), Cfg.RED)


func _begin_arrest() -> void:
	if _arresting or player.dead:
		return
	if "--smoke" in OS.get_cmdline_user_args() or "--smoke" in OS.get_cmdline_args():
		var near := 99999.0
		for p in get_tree().get_nodes_in_group("faction_cop"):
			if is_instance_valid(p) and not (p as Pedestrian).dead:
				near = minf(near, p.global_position.distance_to(player.global_position))
		print("[ARREST] wanted=%d in_car=%s step=%d nearest_cop=%.0f pos=%s" % [
			Game.wanted, player.vehicle != null, missions.step_index if missions else -1,
			near, str(player.global_position.round())])
	_arresting = true
	Game.arresting = true
	player.velocity = Vector2.ZERO
	_arrest_t = float(Data.crime_val("arrest", "delay", 2.6))
	_arrest_fine = int(Game.money * float(Data.crime_val("arrest", "fine_ratio", 0.1)))
	hud.show_arrest(_arrest_fine)
	Audio.sfx("mission_fail", -6.0, 1.0)
	Game.say(Loc.t("arrest.surrender"), Cfg.TEXT_DIM)
	if missions:
		missions.on_arrest_started()


func _finish_arrest() -> void:
	_arresting = false
	Game.arresting = false
	hud.hide_arrest()
	Game.add_money(-_arrest_fine, false)
	Game.set_wanted(0)
	Game.health = Game.max_health
	Game.health_changed.emit(Game.health, Game.armor)
	var pos := city.poi_pos("poi.police")
	if pos == Vector2.ZERO:
		pos = city.spawn_pos
	player.respawn_at(_safe_spawn(pos + Vector2(0, 70)))
	Game.player_pos = player.global_position
	Game.start_protection(float(Data.crime_val("protection", "after_arrest", 3.0)))
	Game.say(Loc.t("arrest.release"), Cfg.TEXT_DIM)
	Audio.music("city", 1.5)
	if missions:
		missions.on_arrest_finished()


# ------------------------------------------------------------------ 交互
func _on_interact() -> void:
	if player.dead or Game.input_blocked or get_tree().paused:
		return
	if _rob_target != null:
		return
	if not Game.indoor.is_empty():
		if player.vehicle != null or interior == null:
			return
		if player.global_position.distance_to(interior.bed_pos) <= 72.0:
			_open_bed_save()
		elif player.global_position.distance_to(interior.door_pos) <= 96.0:
			_exit_safehouse()
		return
	var best := ""
	var best_d := 140.0
	for pid in city.pois.keys():
		var poi: Dictionary = city.pois[pid]
		var d: float = player.global_position.distance_to(poi["pos"])
		if d < best_d:
			best_d = d
			best = pid
	if best == "":
		return
	if best == "poi.safehouse_start" and not missions.has_active():
		_enter_safehouse()
		return
	var poi: Dictionary = city.pois[best]
	var available := missions.available_for(best)
	if not available.is_empty() and not missions.has_active():
		hud.show_mission_list(best, available)
		return
	if missions.has_active():
		Game.say(Loc.t("notify.busy"), Cfg.TEXT_DIM)
		return
	var shop_id := str(poi.get("shop", ""))
	if shop_id != "" and not Data.shop(shop_id).is_empty():
		hud.open_shop(best)
		return
	Game.say(Loc.t("poi.flavor." + str(poi.get("type", "shop"))), Cfg.TEXT_DIM)


func _open_bed_save() -> void:
	pause_menu.open()
	pause_menu.open_slots("save")


# ------------------------------------------------------------------ 死亡 / 复活
func _on_player_died() -> void:
	if _dead:
		return
	_dead = true
	_death_t = 3.2
	Game.player_dead = true
	# 死亡 > 被捕：取消被捕演出，不罚款、不释放、不显示被捕面板。
	if _arresting:
		_arresting = false
		Game.arresting = false
		hud.hide_arrest()
	hud.show_death()
	missions.on_player_death()
	Audio.music("", 0.6)
	if pause_menu.visible:
		pause_menu.close()


func _respawn() -> void:
	_dead = false
	if missions.has_retry():
		# 有检查点：清掉挂起的失败面板，直接回检查点。
		hud.clear_pending_failure()
		hud.hide_death(false)
		missions.retry_last_checkpoint()
		Game.player_dead = false
		Game.say(Loc.t("mission.retry_resumed"), Cfg.ACCENT, 1)
		Audio.music("city", 1.5)
		return
	# 无检查点：医院复活后再显示持久失败面板。
	hud.hide_death(true)
	var penalty := int(Game.money * 0.1)
	Game.add_money(-penalty, false)
	Game.respawn()
	var pos := city.poi_pos("poi.hospital")
	if pos == Vector2.ZERO:
		pos = city.spawn_pos
	Game.say(Loc.t("notify.respawn", {"cost": penalty}), Cfg.RED)
	player.respawn_at(_safe_spawn(pos + Vector2(0, 70)))
	Game.player_pos = player.global_position
	Game.start_protection(float(Data.crime_val("protection", "after_respawn", 3.0)))
	Audio.music("city", 1.5)


func _on_vehicle_entered(_v: Vehicle) -> void:
	Game.say(Loc.t("notify.drive"), Cfg.TEXT_DIM)


# ------------------------------------------------------------------ 输入 / 菜单
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reload") and missions.has_retry() and not missions.has_active():
		missions.retry_last_checkpoint()
		hud.hide_death()
		_dead = false
		get_viewport().set_input_as_handled()


## Esc 唯一入口（由 main.gd 在任意暂停状态下转发）：死亡/被捕/载入忽略，否则只关栈顶。
func handle_esc() -> void:
	if _dead or _arresting or Game.loading:
		return
	if Game.top_modal() != "":
		Game.request_close_top()
		return
	if pause_menu.visible:
		_resume()
	else:
		_open_pause()


## 栈顶拥有者关闭；暂停菜单的子视图（设置/槽位）先返回主面板，再关暂停。
func _on_close_modal(kind: String) -> void:
	match kind:
		"pause":
			if not pause_menu.handle_esc():
				_resume()
		"map":
			hud.close_map()
		"shop":
			hud.close_shop()
		"dialog":
			hud.hide_dialog()
		"mission_list":
			hud.close_mission_list()
		"help":
			hud.close_help()
		"result":
			hud.close_result()


func _open_pause() -> void:
	pause_menu.set_abandon_enabled(missions.has_active())
	pause_menu.open()
	Audio.sfx("ui_click", -10.0, 0.9)


func _resume() -> void:
	pause_menu.close()


func _on_abandon() -> void:
	if missions.abandon():
		pause_menu.close()


func _quick_load() -> void:
	var slot := Game.latest_save_slot()
	if slot >= 0 and Game.load_game(slot):
		reload_requested.emit()


func _load_slot(slot: int) -> void:
	if Game.load_game(slot):
		reload_requested.emit()


func _quick_save() -> void:
	Game.player_pos = player.global_position
	if Game.save_game(0, "auto", true):
		Game.say(Loc.t("notify.saved"), Cfg.ACCENT)


func _to_menu() -> void:
	Game.player_pos = player.global_position
	Game.autosave()
	get_tree().paused = false
	if pause_menu.visible:
		pause_menu.close()
	Audio.stop_music(0.8)
	exit_to_menu.emit()


func _view_state() -> Dictionary:
	return {
		"wanted": Game.wanted,
		"district": city.district_name_at(player.global_position),
	}


func _vehicle_state() -> Dictionary:
	if player == null or player.vehicle == null:
		return {"active": false}
	var v := player.vehicle
	return {
		"active": true,
		"type_id": v.type_id,
		"pos": [v.global_position.x, v.global_position.y],
		"rotation": v.rotation,
		"health": v.health,
		"district_key": city.district_name_at(v.global_position),
	}


func _mission_checkpoint() -> Dictionary:
	return Game.mission_state.get("checkpoint", {})


func _exit_tree() -> void:
	get_tree().paused = false
	Game.ui_open = 0
	Game.ui_kind = "none"
	Game.ui_stack = []
	Game.arresting = false
	Game.loading = false
	Audio.stop_ambient()
