class_name MissionManager
extends Node
## 任务系统：主线链、支线委托、随机事件；数据驱动步骤推进。

signal objective_changed(text: String)
signal mission_started(data: Dictionary)
signal mission_finished(data: Dictionary, success: bool)

var city: CityData
var player: Player
var spawner: Spawner
var hud: HUD
var marker: MissionMarker

var active_mission: Dictionary = {}
var step_index := 0
var progress: Dictionary = {}
var state := "idle"
var _enemies: Array = []
var _pickups: Array = []
var _spawned_vehicle: Vehicle = null
var _time_left := 0.0
var _ambient_timer := 150.0
var _complete_popup_t := 0.0


func setup(c: CityData, p: Player, s: Spawner, h: HUD, m: MissionMarker) -> void:
	city = c
	player = p
	spawner = s
	hud = h
	marker = m
	if marker:
		marker.z_index = 5
	var st := Game.mission_state
	if str(st.get("active", "")) != "":
		resume_active()
	_ambient_timer = randf_range(90.0, 150.0)


func _process(delta: float) -> void:
	if state == "active":
		if _time_left > 0.0:
			_time_left -= delta
			if _time_left <= 0.0:
				fail_mission("timeout")
				return
		_check_step()
	elif state == "idle":
		_ambient_timer -= delta
		if _ambient_timer <= 0.0:
			_ambient_timer = randf_range(160.0, 280.0)
			_try_ambient()
	if marker and marker.active:
		marker.queue_redraw()


# ------------------------------------------------------------------ 查询
func available_for(poi_id: String) -> Array:
	var out: Array = []
	var st := Game.mission_state
	var completed: Array = st.get("completed", [])
	for m in Data.missions:
		var mission: Dictionary = m
		if str(mission.get("giver", "")) != poi_id:
			continue
		var id := str(mission.get("id", ""))
		if completed.has(id):
			continue
		if str(mission.get("kind", "side")) == "main":
			if int(mission.get("order", 0)) != int(st.get("main_index", 0)):
				continue
		elif str(mission.get("kind", "side")) == "ambient":
			continue
		out.append(mission)
	return out


func has_active() -> bool:
	return not active_mission.is_empty() and state == "active"


func current_objective() -> String:
	if active_mission.is_empty() or state != "active":
		return ""
	var steps: Array = active_mission.get("steps", [])
	if step_index < steps.size():
		return Loc.t(str(steps[step_index].get("obj", "")))
	return ""


func current_target_pos() -> Vector2:
	if active_mission.is_empty():
		return Vector2.ZERO
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		return Vector2.ZERO
	var st: Dictionary = steps[step_index]
	var target := str(st.get("target", ""))
	if target.begins_with("poi."):
		return city.poi_pos(target)
	var pa: Array = st.get("pos", [0, 0])
	return Vector2(float(pa[0]), float(pa[1]))


func current_title() -> String:
	return Loc.t(str(active_mission.get("title", ""))) if not active_mission.is_empty() else ""


# ------------------------------------------------------------------ 开始
func offer(mission: Dictionary) -> void:
	if mission.is_empty() or state != "idle":
		return
	var lines: Array = mission.get("dialog_start", [])
	if lines.is_empty():
		begin(mission)
	else:
		state = "dialog"
		hud.show_dialog(lines, func() -> void: begin(mission))


func begin(mission: Dictionary) -> void:
	active_mission = mission
	step_index = 0
	progress = {"kills": 0, "collected": 0}
	state = "active"
	_time_left = float(mission.get("time_limit", 0.0))
	Game.mission_state["active"] = str(mission.get("id", ""))
	Game.mission_state["step"] = 0
	Game.mission_state["progress"] = progress
	var sw := int(mission.get("start_wanted", 0))
	if sw > Game.wanted:
		Game.set_wanted(sw)
	mission_started.emit(mission)
	Game.say(Loc.t("notify.mission_start", {"name": Loc.t(str(mission.get("title", "")))}), Cfg.ACCENT)
	_begin_step()


func resume_active() -> void:
	var id := str(Game.mission_state.get("active", ""))
	var mission := Data.mission_by_id(id)
	if mission.is_empty():
		Game.mission_state["active"] = ""
		return
	active_mission = mission
	step_index = int(Game.mission_state.get("step", 0))
	progress = Game.mission_state.get("progress", {"kills": 0, "collected": 0})
	state = "active"
	_time_left = float(mission.get("time_limit", 0.0))
	_begin_step(true)


func _begin_step(resume: bool = false) -> void:
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		_complete_mission()
		return
	_enemies.clear()
	_pickups.clear()
	_spawned_vehicle = null
	var st: Dictionary = steps[step_index]
	var target := current_target_pos()
	var obj := Loc.t(str(st.get("obj", "")))
	objective_changed.emit(obj)
	if hud:
		hud.set_objective(obj)
	if marker:
		marker.set_target(target, obj)
	Game.mission_state["step"] = step_index
	Game.mission_state["progress"] = progress
	match str(st.get("type", "goto")):
		"kill":
			var count := int(st.get("count", 2))
			var kind := str(st.get("spawn", "gang"))
			if kind == "cop":
				_enemies = []
				for i in count:
					_enemies.append(spawner.spawn_cop(target + Vector2(randf_range(-140, 140), randf_range(-140, 140))))
			else:
				_enemies = spawner.spawn_gang(target, count, float(st.get("spread", 130.0)))
			for e in _enemies:
				if is_instance_valid(e):
					e.died.connect(_on_enemy_died)
		"collect":
			if not resume:
				progress["collected"] = 0
			var total := int(st.get("count", 1))
			for i in total:
				var ang := float(i) / float(total) * TAU + randf()
				var pos := target + Vector2(cos(ang), sin(ang)) * randf_range(60.0, float(st.get("radius", 220.0)) * 0.6)
				var pk := spawner.spawn_pickup("package", pos, 0, "")
				pk.picked.connect(_on_pickup_taken)
				_pickups.append(pk)
		"steal":
			var vid := str(st.get("vehicle", "sports"))
			var pos := city.nearest_road_point(target) + Vector2(0, 24)
			_spawned_vehicle = spawner.spawn_vehicle(vid, pos, PI)
			_spawned_vehicle.paper_driver = false
	if str(st.get("type", "")) == "goto" or str(st.get("type", "")) == "talk":
		# 到达提示
		pass


func _on_enemy_died(_ped) -> void:
	progress["kills"] = int(progress.get("kills", 0)) + 1
	Game.mission_state["progress"] = progress
	var steps: Array = active_mission.get("steps", [])
	if step_index < steps.size():
		var need := int(steps[step_index].get("count", 1))
		if int(progress["kills"]) >= need:
			_advance()


func _on_pickup_taken(_pickup) -> void:
	progress["collected"] = int(progress.get("collected", 0)) + 1
	Game.mission_state["progress"] = progress
	var steps: Array = active_mission.get("steps", [])
	if step_index < steps.size():
		var need := int(steps[step_index].get("count", 1))
		if int(progress["collected"]) >= need:
			_advance()


func _check_step() -> void:
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		return
	var st: Dictionary = steps[step_index]
	var target := current_target_pos()
	var radius := float(st.get("radius", 140.0))
	var ppos: Vector2 = player.global_position
	if player.vehicle != null:
		ppos = player.vehicle.global_position
	var dist := ppos.distance_to(target)
	match str(st.get("type", "goto")):
		"goto", "talk":
			if dist < radius:
				_advance()
		"deliver":
			var need_vehicle := bool(st.get("need_vehicle", false))
			if need_vehicle and player.vehicle == null:
				return
			if dist < radius:
				_advance()
		"steal":
			if player.vehicle != null and (dist < radius + 260.0):
				_advance()
		"escape":
			if Game.wanted == 0:
				_advance()
		"kill", "collect":
			pass


func _advance() -> void:
	step_index += 1
	Game.mission_state["step"] = step_index
	if step_index >= (active_mission.get("steps", []) as Array).size():
		_complete_mission()
	else:
		Audio.sfx("ui_click", -8.0, 1.3)
		_begin_step()


func _complete_mission() -> void:
	if active_mission.is_empty():
		return
	var mission := active_mission
	state = "idle"
	var id := str(mission.get("id", ""))
	var reward: Dictionary = mission.get("reward", {})
	var money := int(reward.get("money", 0))
	if money > 0:
		Game.add_money(money)
	if reward.has("weapon"):
		Game.give_weapon(str(reward["weapon"]))
	var ammo: Dictionary = reward.get("ammo", {})
	for wid in ammo.keys():
		Game.add_ammo(str(wid), int(ammo[wid]))
	if reward.has("armor"):
		Game.add_armor(float(reward["armor"]))
	Game.stats["missions"] = int(Game.stats.get("missions", 0)) + 1
	var completed: Array = Game.mission_state.get("completed", [])
	if not completed.has(id):
		completed.append(id)
	Game.mission_state["completed"] = completed
	if str(mission.get("kind", "side")) == "main":
		Game.mission_state["main_index"] = int(Game.mission_state.get("main_index", 0)) + 1
	Game.mission_state["active"] = ""
	Game.mission_state["step"] = 0
	Game.mission_state["progress"] = {}
	Audio.sfx("mission_complete", 0.0)
	if marker:
		marker.clear()
	if hud:
		hud.set_objective("")
		hud.hide_dialog()
		hud.show_mission_result(mission, true, _reward_text(reward))
	var lines: Array = mission.get("dialog_done", [])
	if not lines.is_empty() and hud:
		hud.show_dialog(lines, func() -> void: pass)
	mission_finished.emit(mission, true)
	active_mission = {}
	_enemies.clear()
	_pickups.clear()
	_spawned_vehicle = null


func _reward_text(reward: Dictionary) -> String:
	var parts: Array = []
	if int(reward.get("money", 0)) > 0:
		parts.append("$%d" % int(reward["money"]))
	if reward.has("weapon"):
		parts.append(Loc.t("weapon." + str(reward["weapon"])))
	if reward.has("armor"):
		parts.append(Loc.t("hud.armor") + " +%d" % int(reward["armor"]))
	return "  ".join(parts)


func fail_mission(reason: String) -> void:
	if active_mission.is_empty():
		return
	var mission := active_mission
	state = "idle"
	var failed: Array = Game.mission_state.get("failed", [])
	var id := str(mission.get("id", ""))
	if not failed.has(id):
		failed.append(id)
	Game.mission_state["failed"] = failed
	Game.mission_state["active"] = ""
	Game.mission_state["step"] = 0
	Game.mission_state["progress"] = {}
	if marker:
		marker.clear()
	if hud:
		hud.set_objective("")
		hud.hide_dialog()
		hud.show_mission_result(mission, false, Loc.t("mission.failed." + reason))
	Audio.sfx("mission_fail", 0.0)
	for e in _enemies:
		if is_instance_valid(e):
			e.queue_free()
	_enemies.clear()
	_pickups.clear()
	_spawned_vehicle = null
	active_mission = {}
	mission_finished.emit(mission, false)


func on_player_death() -> void:
	if state == "active":
		fail_mission("death")


func _try_ambient() -> void:
	if state != "idle" or has_active():
		return
	for m in Data.missions:
		var mission: Dictionary = m
		if str(mission.get("kind", "")) != "ambient":
			continue
		var id := str(mission.get("id", ""))
		var completed: Array = Game.mission_state.get("completed", [])
		var failed: Array = Game.mission_state.get("failed", [])
		if completed.has(id) or failed.has(id):
			continue
		var target := str((mission.get("steps", [{}]) as Array)[0].get("target", ""))
		var pos := city.poi_pos(target)
		if player.global_position.distance_to(pos) < 3000.0:
			Game.say(Loc.t("notify.ambient", {"name": Loc.t(str(mission.get("title", "")))}), Cfg.ACCENT)
			begin(mission)
			return


func marker_position() -> Vector2:
	if marker and marker.active:
		return marker.global_position
	return Vector2.ZERO
