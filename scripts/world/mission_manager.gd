class_name MissionManager
extends Node
## 任务系统：主线链、支线委托、随机事件、检查点与失败重试；数据驱动步骤推进。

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
var _vehicle_map: Dictionary = {}
var _time_left := 0.0
var _step_time_left := 0.0
var _stop_t := 0.0
var _interact_t := 0.0
var _ambient_timer := 150.0
var _retry: Dictionary = {}
var _retry_ready := false
var failure_reason := ""
var _return_poi := ""
var _mission_owner: Pedestrian = null
var _carjack_wanted_applied := false
var _revision_notice := ""
var _defend_t := 0.0
var _defend_started := false
var _wave_idx := 0
## 防守波次可观测计数（供冒烟/QA 断言，不参与玩法）。
var defend_spawn_count := 0
var defend_retreat_count := 0
var defend_wave_log: Array = []
var _leave_t := 0.0
var _leave_warned := false
var _car_critical_sent := false
var _spray_t := 0.0


func setup(c: CityData, p: Player, s: Spawner, h: HUD, m: MissionMarker) -> void:
	city = c
	player = p
	spawner = s
	hud = h
	marker = m
	if marker:
		marker.z_index = 5
	var st := Game.mission_state
	_revision_notice = str(st.get("revision_reset", ""))
	if _revision_notice != "":
		st.erase("revision_reset")
	if str(st.get("active", "")) != "":
		resume_active()
	else:
		_maybe_auto_start()
	_ambient_timer = randf_range(60.0, 110.0)


## 迁移提示由 game.gd 在 HUD 就绪、载入遮罩结束后延迟发出（QA-1203）。
func has_revision_notice() -> bool:
	return _revision_notice != ""


func emit_revision_notice() -> void:
	if _revision_notice == "":
		return
	_revision_notice = ""
	Game.say(Loc.t("mission.revision_reset"), Cfg.ACCENT, 2)


func _maybe_auto_start() -> void:
	if bool(Game.mission_state.get("auto_started", false)):
		return
	if int(Game.mission_state.get("main_index", 0)) > 0:
		return
	for m in Data.missions:
		var mission: Dictionary = m
		if str(mission.get("kind", "")) != "main" or not bool(mission.get("auto_start", false)):
			continue
		if int(mission.get("order", 0)) != 0:
			continue
		Game.mission_state["auto_started"] = true
		call_deferred("begin", mission, 0)


func _process(delta: float) -> void:
	if state == "active":
		if Game.arresting or Game.loading or hud == null:
			return
		if _time_left > 0.0:
			_time_left -= delta
			if _time_left <= 0.0:
				fail_mission("timeout")
				return
		if _step_time_left > 0.0:
			_step_time_left -= delta
			if _step_time_left <= 0.0:
				fail_mission("timeout")
				return
		_check_step(delta)
	elif state == "idle":
		_ambient_timer -= delta
		if _ambient_timer <= 0.0:
			_ambient_timer = randf_range(150.0, 260.0)
			_try_ambient()
	if marker and marker.active:
		marker.queue_redraw()


# ------------------------------------------------------------------ 查询
func available_for(poi_id: String) -> Array:
	var out: Array = []
	var st := Game.mission_state
	var completed: Array = st.get("completed", [])
	var cooldowns: Dictionary = st.get("cooldowns", {})
	var now := Time.get_unix_time_from_system()
	for m in Data.missions:
		var mission: Dictionary = m
		if str(mission.get("giver", "")) != poi_id:
			continue
		var id := str(mission.get("id", ""))
		var repeatable := bool(mission.get("repeatable", false))
		if completed.has(id) and not repeatable:
			continue
		if repeatable and float(cooldowns.get(id, 0.0)) > now:
			continue
		if str(mission.get("kind", "side")) == "main":
			if int(mission.get("order", 0)) != int(st.get("main_index", 0)):
				continue
		elif str(mission.get("kind", "side")) == "ambient":
			continue
		if bool(mission.get("debug_only", false)) and not _debug_allowed():
			continue
		out.append(mission)
	return out


func has_active() -> bool:
	return not active_mission.is_empty() and state == "active"


func current_objective() -> String:
	if state == "failed":
		return Loc.t("mission.retry_hint") if has_retry() else Loc.t("mission.return_giver")
	if active_mission.is_empty() or state != "active":
		return ""
	var steps: Array = active_mission.get("steps", [])
	if step_index < steps.size():
		return Loc.t(str(steps[step_index].get("obj", "")))
	return ""


func current_title() -> String:
	if active_mission.is_empty():
		return ""
	return Loc.t(str(active_mission.get("title", "")))


func failure_reason_text() -> String:
	if failure_reason == "":
		return ""
	return Loc.t("mission.failed." + failure_reason)


func return_poi_id() -> String:
	if _return_poi != "":
		return _return_poi
	if not active_mission.is_empty():
		return str(active_mission.get("return_poi", active_mission.get("giver", "")))
	return ""


func return_poi_name() -> String:
	var pid := return_poi_id()
	if pid == "" or city == null:
		return ""
	var poi: Dictionary = city.pois.get(pid, {})
	return Loc.t(str(poi.get("name", pid)))


func current_time_left() -> float:
	if not active_mission.is_empty() and state == "active":
		var steps: Array = active_mission.get("steps", [])
		if _defend_started and step_index < steps.size() \
				and str((steps[step_index] as Dictionary).get("type", "")) == "defend":
			return maxf(0.0, float((steps[step_index] as Dictionary).get("duration", 60.0)) - _defend_t)
		if _step_time_left > 0.0:
			return _step_time_left
		return _time_left
	return 0.0


func _step_target(st: Dictionary) -> Vector2:
	if st.has("require_vehicle"):
		var v: Vehicle = _vehicle_map.get(str(st["require_vehicle"]), null)
		if is_instance_valid(v):
			return v.global_position
	if str(st.get("type", "")) == "vehicle_enter":
		var mv: Vehicle = _vehicle_map.get("mission", null)
		if is_instance_valid(mv):
			return mv.global_position
	if str(st.get("type", "")) == "carjack":
		var def: Dictionary = st.get("spawn_vehicle", {})
		var cv: Vehicle = _vehicle_map.get(str(def.get("key", "target")), null)
		if is_instance_valid(cv):
			return cv.global_position
	if str(st.get("type", "")) == "spray":
		var sv: Vehicle = _vehicle_map.get(str(st.get("target_vehicle", "target")), null)
		if is_instance_valid(sv):
			return sv.global_position
	var target := str(st.get("target", ""))
	if target.begins_with("poi."):
		var base := city.poi_pos(target)
		var off: Array = st.get("offset", [0, 0])
		return base + Vector2(float(off[0]), float(off[1]))
	var pa: Array = st.get("pos", [0, 0])
	return Vector2(float(pa[0]), float(pa[1]))


func current_target_pos() -> Vector2:
	if active_mission.is_empty():
		return Vector2.ZERO
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		return Vector2.ZERO
	return _step_target(steps[step_index])


func mission_interact_state() -> Dictionary:
	if state != "active" or active_mission.is_empty():
		return {}
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		return {}
	var st: Dictionary = steps[step_index]
	if str(st.get("type", "")) == "spray":
		if player == null or player.vehicle != null or Game.input_blocked:
			return {}
		var sv: Vehicle = _vehicle_map.get(str(st.get("target_vehicle", "target")), null)
		if not is_instance_valid(sv):
			return {}
		if player.global_position.distance_to(sv.global_position) > float(st.get("radius", 140.0)):
			return {}
		return {
			"active": true,
			"progress": _spray_t,
			"required": float(st.get("hold_seconds", 2.0)),
			"text": Loc.t(str(st.get("obj", ""))),
		}
	if str(st.get("type", "")) != "interact":
		return {}
	if player == null or player.vehicle != null or Game.input_blocked:
		return {}
	var target := _step_target(st)
	if player.global_position.distance_to(target) > float(st.get("radius", 96.0)):
		return {}
	return {
		"active": true,
		"progress": _interact_t,
		"required": float(st.get("hold_seconds", 1.5)),
		"text": Loc.t(str(st.get("obj", ""))),
	}


# ------------------------------------------------------------------ 开始
func offer(mission: Dictionary) -> void:
	if mission.is_empty() or not state in ["idle", "failed"]:
		return
	var first_steps: Array = mission.get("steps", [])
	var starts_with_dialog := not first_steps.is_empty() \
		and str((first_steps[0] as Dictionary).get("type", "")) == "dialogue"
	var lines: Array = mission.get("dialog_start", [])
	if lines.is_empty() or starts_with_dialog:
		begin(mission, _accept_index(mission))
	else:
		state = "dialog"
		hud.show_dialog(lines, func() -> void: begin(mission, _accept_index(mission)))


func _accept_index(mission: Dictionary) -> int:
	var sid := str(mission.get("accept_step", ""))
	if sid == "":
		return 0
	var steps: Array = mission.get("steps", [])
	for i in steps.size():
		if str((steps[i] as Dictionary).get("id", "")) == sid:
			return i
	return 0


func begin(mission: Dictionary, start_index: int = -1) -> void:
	if mission.is_empty():
		return
	active_mission = mission
	_clear_failed(str(mission.get("id", "")))
	failure_reason = ""
	_return_poi = ""
	_mission_owner = null
	_carjack_wanted_applied = false
	step_index = clamp(start_index if start_index >= 0 else 0, 0, maxi(0, (mission.get("steps", []) as Array).size() - 1))
	progress = {"kills": 0, "collected": 0}
	state = "active"
	_time_left = float(mission.get("time_limit", 0.0))
	_step_time_left = 0.0
	_vehicle_map.clear()
	Game.mission_state["active"] = str(mission.get("id", ""))
	Game.mission_state["step"] = step_index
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
	_step_time_left = 0.0
	_retry = Game.mission_state.get("checkpoint", {})
	_retry_ready = not _retry.is_empty()
	if _retry_ready:
		# 读档只回到最近检查点，不恢复半波次/半喷漆等中间状态。
		step_index = mini(step_index, int(_retry.get("step", step_index)))
		Game.mission_state["step"] = step_index
	_begin_step(true)
	if _retry_ready:
		_restore_checkpoint_vehicles()


func _begin_step(resume: bool = false) -> void:
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		_complete_mission()
		return
	_cleanup_step()
	var st: Dictionary = steps[step_index]
	_stop_t = 0.0
	_interact_t = 0.0
	_defend_t = 0.0
	_defend_started = false
	_wave_idx = 0
	_leave_t = 0.0
	_leave_warned = false
	_car_critical_sent = false
	_spray_t = 0.0
	_step_time_left = float(st.get("time_limit", 0.0))
	if str(st.get("type", "")) == "defend":
		# 只在进入防守阶段时清零波次统计，避免推进到喷漆时把证据抹掉。
		defend_spawn_count = 0
		defend_retreat_count = 0
		defend_wave_log = []
	var target := _step_target(st)
	var obj := Loc.t(str(st.get("obj", "")))
	objective_changed.emit(obj)
	if hud:
		hud.set_objective(obj)
	_show_tutorial(str(st.get("tutorial", "")))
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
			_spawn_key_vehicle("steal", vid, target, 0.0)
		"dialogue":
			var lines: Array = st.get("dialog", [])
			if not lines.is_empty() and hud:
				hud.show_dialog(lines, _on_step_dialog_done)
		"vehicle_enter":
			var def: Dictionary = st.get("spawn_vehicle", {})
			if not def.is_empty() and not _has_vehicle(str(def.get("key", "mission"))):
				_spawn_key_vehicle(str(def.get("key", "mission")), str(def.get("id", "sedan")), target, 0.0)
		"carjack":
			_carjack_wanted_applied = false
			var cdef: Dictionary = st.get("spawn_vehicle", {})
			var ckey := str(cdef.get("key", "target"))
			if not cdef.is_empty() and not _has_vehicle(ckey):
				_spawn_key_vehicle(ckey, str(cdef.get("id", "sports")), target, 0.0)
			_spawn_mission_owner(st, target)
		"defend":
			var dkey := str(st.get("require_vehicle", ""))
			if dkey != "" and not _has_vehicle(dkey):
				_spawn_key_vehicle(dkey, "sports", target, 0.0)
		"spray":
			pass
	if bool(st.get("checkpoint", false)) and not resume:
		_save_checkpoint()
	if marker:
		marker.set_target(_step_target(st), str(st.get("obj", "")))


func _spawn_mission_owner(st: Dictionary, base: Vector2) -> void:
	if spawner == null:
		return
	if is_instance_valid(_mission_owner) and not _mission_owner.dead:
		return
	var owner_def: Dictionary = st.get("owner", {})
	if owner_def.is_empty():
		return
	var off: Array = owner_def.get("offset", [-40, 0])
	var pos := base + Vector2(float(off[0]), float(off[1]))
	var ped := spawner.spawn_ped(str(owner_def.get("faction", "civilian")), pos, pos)
	ped.mission_npc = bool(owner_def.get("mission_npc", true))
	ped.robbable = bool(owner_def.get("robbable", false))
	ped.set_physics_process(false)
	_mission_owner = ped


func _on_carjack_taken(st: Dictionary) -> void:
	if _carjack_wanted_applied:
		return
	var owner_def: Dictionary = st.get("owner", {})
	var stars := int(st.get("wanted_on_enter", 1))
	# require_witness=false（M03 帮派车）：无论车主是否目击/存活都升星。
	if not bool(st.get("require_witness", true)):
		Game.add_wanted(stars)
		_carjack_wanted_applied = true
		Game.say(Loc.t("notify.m03_alarm" if stars >= 2 else "notify.carjack_witness"), Cfg.RED, 1)
		if is_instance_valid(_mission_owner) and not _mission_owner.dead:
			_mission_owner.set_physics_process(true)
			_mission_owner.hostile = true
			_mission_owner.threat = player.global_position
		return
	var radius := float(owner_def.get("witness_radius", 260.0))
	if is_instance_valid(_mission_owner) and not _mission_owner.dead \
			and player.global_position.distance_to(_mission_owner.global_position) <= radius:
		Game.add_wanted(stars)
		_carjack_wanted_applied = true
		_mission_owner.set_physics_process(true)
		_mission_owner.scared = float(owner_def.get("flee_seconds", 8.0))
		_mission_owner.threat = player.global_position
		_mission_owner.state = "flee"
		Game.say(Loc.t("notify.carjack_witness"), Cfg.RED)
	else:
		Game.say(Loc.t("notify.carjack_clean"), Cfg.ACCENT)


## s3 靠近目标车时的 [F] 抢车提示；无目标返回空串。
func carjack_prompt() -> String:
	if state != "active" or active_mission.is_empty() or player == null or player.vehicle != null:
		return ""
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		return ""
	var st: Dictionary = steps[step_index]
	if str(st.get("type", "")) != "carjack":
		return ""
	var def: Dictionary = st.get("spawn_vehicle", {})
	var v: Vehicle = _vehicle_map.get(str(def.get("key", "target")), null)
	if not is_instance_valid(v):
		return ""
	if player.global_position.distance_to(v.global_position) > 180.0:
		return ""
	return Loc.t("prompt.carjack")


func _cleanup_step() -> void:
	for e in _enemies:
		_retire_ped(e)
	_enemies.clear()
	for pk in _pickups:
		if is_instance_valid(pk):
			pk.call_deferred("queue_free")
	_pickups.clear()
	if is_instance_valid(_mission_owner):
		_retire_ped(_mission_owner)
	_mission_owner = null


## 延迟清理（QA-1402）：立即退出活跃列表并停止 AI/伤害，物理帧结束后再释放。
func _retire_ped(ped) -> void:
	if not is_instance_valid(ped):
		return
	var p := ped as Pedestrian
	if p == null:
		return
	p.retiring = true
	p.hostile = false
	p.velocity = Vector2.ZERO
	p.remove_from_group("peds")
	if p.collision:
		p.collision.set_deferred("disabled", true)
	p.call_deferred("queue_free")


func _show_tutorial(id: String) -> void:
	if id == "" or hud == null:
		return
	var seen: Dictionary = Game.mission_state.get("tutorial_seen", {})
	if bool(seen.get(id, false)):
		return
	seen[id] = true
	Game.mission_state["tutorial_seen"] = seen
	hud.show_tutorial("tutorial." + id)


func _on_step_dialog_done() -> void:
	if state == "active":
		_advance()


func _on_enemy_died(_ped) -> void:
	var steps0: Array = active_mission.get("steps", [])
	if step_index >= steps0.size():
		return
	# defend 的敌人死亡不计入 kill 进度（波次结束由计时判定）。
	if str((steps0[step_index] as Dictionary).get("type", "")) != "kill":
		return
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


func _check_step(delta: float) -> void:
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		return
	var st: Dictionary = steps[step_index]
	var target := _step_target(st)
	var radius := float(st.get("radius", 140.0))
	var ppos: Vector2 = player.global_position
	if player.vehicle != null:
		ppos = player.vehicle.global_position
	var dist := ppos.distance_to(target)
	match str(st.get("type", "goto")):
		"goto", "talk":
			if dist < radius:
				_advance()
		"dialogue":
			pass
		"vehicle_enter":
			var key := str((st.get("spawn_vehicle", {}) as Dictionary).get("key", "mission"))
			var v: Vehicle = _vehicle_map.get(key, null)
			if not is_instance_valid(v) or v.destroyed_flag:
				if v != null:
					fail_mission("vehicle_destroyed")
				return
			if player.vehicle == v:
				_advance()
		"vehicle_arrive":
			var key2 := str(st.get("require_vehicle", ""))
			var v2: Vehicle = _vehicle_map.get(key2, null)
			if key2 != "" and (not is_instance_valid(v2) or v2.destroyed_flag):
				fail_mission("vehicle_destroyed")
				return
			if key2 != "" and player.vehicle != v2:
				_stop_t = 0.0
				return
			if dist < radius and player.vehicle != null and absf(player.vehicle.speed) < 26.0:
				_stop_t += delta
				if _stop_t >= float(st.get("stop_seconds", 1.0)):
					if bool(st.get("exit_vehicle", false)) and player.vehicle != null:
						player.vehicle.request_exit()
					_advance()
			else:
				_stop_t = 0.0
		"carjack":
			var cdef: Dictionary = st.get("spawn_vehicle", {})
			var ckey := str(cdef.get("key", "target"))
			var cv: Vehicle = _vehicle_map.get(ckey, null)
			if not is_instance_valid(cv) or cv.destroyed_flag:
				fail_mission("vehicle_destroyed")
				return
			if player.vehicle == cv:
				_on_carjack_taken(st)
				_advance()
		"defend":
			_check_defend(delta, st)
		"spray":
			_check_spray(delta, st)
		"interact":
			if player.vehicle != null:
				_interact_t = 0.0
				return
			if dist > radius:
				_interact_t = 0.0
				return
			if Input.is_action_pressed("interact") and not Game.input_blocked:
				_interact_t += delta
				if _interact_t >= float(st.get("hold_seconds", 1.5)):
					_interact_t = 0.0
					var after: Dictionary = st.get("spawn_after", {})
					if not after.is_empty():
						_spawn_key_vehicle(str(after.get("key", "mission_old")),
							str(after.get("id", "sedan2")), target, 0.0)
					var stars := int(st.get("wanted_on_complete", 0))
					if stars > 0:
						Game.set_wanted(stars)
						Game.say(Loc.t("notify.wanted_up", {"stars": stars}), Cfg.RED, 1)
					_advance()
			else:
				_interact_t = 0.0
		"deliver":
			var need_vehicle := bool(st.get("need_vehicle", false))
			if need_vehicle and player.vehicle == null:
				return
			if dist < radius:
				_advance()
		"steal":
			if player.vehicle != null and dist < radius + 260.0:
				_advance()
		"escape":
			if Game.wanted == 0:
				_advance()
		"kill", "collect":
			pass


func _smoke_mode() -> bool:
	return "--smoke" in OS.get_cmdline_args() or "--smoke" in OS.get_cmdline_user_args() \
		or "--qa-input" in OS.get_cmdline_args() or "--qa-input" in OS.get_cmdline_user_args()


## debug_only 白盒任务只在测试/调试模式可见；正常模式不列出、不可接取。
## 用 Qa.test_mode 而不是命令行判定，便于冒烟中临时模拟正常模式。
func _debug_allowed() -> bool:
	return Qa.test_mode


## 冒烟专用：快进防守计时；正常游玩不生效。
func debug_skip_defend() -> void:
	if not _smoke_mode() or state != "active":
		return
	var steps: Array = active_mission.get("steps", [])
	if step_index >= steps.size():
		return
	var st: Dictionary = steps[step_index]
	if str(st.get("type", "")) != "defend":
		return
	_defend_started = true
	_defend_t = float(st.get("duration", 60.0))
	_wave_idx = (st.get("waves", []) as Array).size()
	_end_defend()


## 冒烟专用：把指定任务的防守步骤直接置于进行中（不依赖载具/到达），供延迟清理压力用例。
func debug_force_defend(mission_id: String) -> bool:
	if not _smoke_mode():
		return false
	var m: Dictionary = Data.mission_by_id(mission_id).duplicate(true)
	if m.is_empty():
		return false
	var steps: Array = m.get("steps", [])
	var idx := -1
	for i in steps.size():
		if str((steps[i] as Dictionary).get("type", "")) == "defend":
			idx = i
			break
	if idx < 0:
		return false
	(steps[idx] as Dictionary)["require_vehicle"] = ""
	_cleanup_step()
	active_mission = m
	state = "active"
	step_index = idx
	progress = {"kills": 0, "collected": 0}
	_time_left = 0.0
	_step_time_left = 0.0
	_retry = {}
	_retry_ready = false
	Game.mission_state["active"] = mission_id
	Game.mission_state["step"] = idx
	_defend_started = true
	_defend_t = 0.0
	_wave_idx = 1
	defend_spawn_count = 0
	defend_retreat_count = 0
	defend_wave_log = []
	_spawn_defend_wave(steps[idx], 0)
	return true


## s4 防守：到达停稳 → 保存检查点 → 60 s / 3 波 → 结束推进。
func _check_defend(delta: float, st: Dictionary) -> void:
	var key := str(st.get("require_vehicle", ""))
	var dv: Vehicle = _vehicle_map.get(key, null)
	if key != "" and (not is_instance_valid(dv) or dv.destroyed_flag):
		fail_mission("vehicle_destroyed")
		return
	if not _defend_started:
		var arrive := float(st.get("arrive_radius", 192.0))
		var near := false
		var still := false
		if key == "":
			# 无载具防守（M04 白盒）：玩家进入半径并停稳即开始。
			near = player.global_position.distance_to(_step_poi_pos(st)) <= arrive
			if player.vehicle == null:
				still = player.velocity.length() < 26.0
			else:
				still = absf(player.vehicle.speed) < 26.0
		else:
			if player.vehicle == null or not is_instance_valid(dv) or player.vehicle != dv:
				_stop_t = 0.0
				return
			near = player.global_position.distance_to(dv.global_position) <= arrive \
				and dv.global_position.distance_to(_step_poi_pos(st)) <= arrive
			still = absf(dv.speed) < 26.0
		if near and still:
			_stop_t += delta
			if _stop_t >= float(st.get("stop_seconds", 1.0)):
				_save_checkpoint()
				_defend_started = true
				_defend_t = 0.0
				_wave_idx = 1
				_step_time_left = 0.0
				Game.say(Loc.t("notify.m03_defend_start"), Cfg.ACCENT, 1)
				_spawn_defend_wave(st, 0)
		else:
			_stop_t = 0.0
		return
	_defend_t += delta
	var waves: Array = st.get("waves", [])
	while _wave_idx < waves.size() and _defend_t >= float((waves[_wave_idx] as Dictionary).get("at", 0.0)):
		_spawn_defend_wave(st, _wave_idx)
		_wave_idx += 1
	if is_instance_valid(dv) and dv.health < dv.max_health * 0.4 and not _car_critical_sent:
		_car_critical_sent = true
		Game.say(Loc.t("notify.m03_car_critical"), Cfg.RED, 1)
	var leash := float(st.get("leash_radius", 280.0))
	if is_instance_valid(dv) and player.global_position.distance_to(dv.global_position) > leash:
		_leave_t += delta
		if _leave_t >= float(st.get("leash_grace", 8.0)):
			fail_mission("left_area")
			return
		if _leave_t > 4.0 and not _leave_warned:
			_leave_warned = true
			Game.say(Loc.t("mission.defend_return"), Cfg.RED, 1)
	else:
		_leave_t = 0.0
		_leave_warned = false
	if _defend_t >= float(st.get("duration", 60.0)):
		_end_defend()
		_advance()


func _step_poi_pos(st: Dictionary) -> Vector2:
	var target := str(st.get("target", ""))
	if target.begins_with("poi."):
		var base := city.poi_pos(target)
		var off: Array = st.get("offset", [0, 0])
		return base + Vector2(float(off[0]), float(off[1]))
	return _step_target(st)


func _spawn_defend_wave(st: Dictionary, idx: int) -> void:
	var waves: Array = st.get("waves", [])
	if idx < 0 or idx >= waves.size():
		return
	var wave: Dictionary = waves[idx]
	var need := int(wave.get("count", 3))
	var max_alive := int(st.get("max_alive", 6))
	var guarantee := bool(st.get("wave_spawn_guarantee", false))
	if guarantee:
		# 保证每波生成：空位不足时最老一波撤退/清理，总生成不缩水、同屏不超上限。
		var alive := _defend_alive()
		while alive + need > max_alive and alive > 0:
			if not _retreat_oldest():
				break
			alive -= 1
		need = mini(need, maxi(0, max_alive - _defend_alive()))
	else:
		need = mini(need, maxi(0, max_alive - _defend_alive()))
	if need <= 0:
		return
	var base := _step_target(st)
	if not is_instance_valid(_vehicle_map.get(str(st.get("require_vehicle", "")), null)):
		base = city.poi_pos(str(st.get("target", "")))
	var sr: Array = st.get("spawn_radius", [360, 520])
	var spawned := 0
	for i in need:
		var ang := randf() * TAU
		var d := randf_range(float(sr[0]), float(sr[1]))
		var ped := spawner.spawn_ped("gang", base + Vector2(cos(ang), sin(ang)) * d, base)
		if is_instance_valid(ped):
			ped.hostile = true
			ped.died.connect(_on_enemy_died)
			_enemies.append(ped)
			spawned += 1
			defend_spawn_count += 1
	if spawned <= 0:
		return
	defend_wave_log.append({"idx": idx, "t": _defend_t, "count": spawned})
	Game.say(Loc.t("notify.m03_wave", {"n": idx + 1}), Cfg.ACCENT, 1)


func _defend_alive() -> int:
	var alive := 0
	for e in _enemies:
		if is_instance_valid(e) and not (e as Pedestrian).dead:
			alive += 1
	return alive


## 撤退最老的一批敌人：静默清理，不算击杀、不掉落、不加钱/通缉。
func _retreat_oldest() -> bool:
	var living: Array = []
	for e in _enemies:
		if is_instance_valid(e) and not (e as Pedestrian).dead:
			living.append(e)
	if living.is_empty():
		return false
	living.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	var victim = living[0]
	_enemies.erase(victim)
	_retire_ped(victim)
	defend_retreat_count += 1
	return true


func _end_defend() -> void:
	for e in _enemies:
		_retire_ped(e)
	_enemies.clear()


## s5 喷漆：靠近目标车长按 E 2 s，开始即消星。
func _check_spray(delta: float, st: Dictionary) -> void:
	var key := str(st.get("target_vehicle", "target"))
	var sv: Vehicle = _vehicle_map.get(key, null)
	if not is_instance_valid(sv) or sv.destroyed_flag:
		fail_mission("vehicle_destroyed")
		return
	if player.vehicle != null or Game.input_blocked:
		_spray_t = 0.0
		return
	if player.global_position.distance_to(sv.global_position) > float(st.get("radius", 140.0)):
		_spray_t = 0.0
		return
	if Input.is_action_pressed("interact"):
		_spray_t += delta
		if _spray_t >= float(st.get("hold_seconds", 2.0)):
			_spray_t = 0.0
			if bool(st.get("clear_wanted", true)):
				Game.set_wanted(0)
				Game.say(Loc.t("notify.m03_police_clear"), Cfg.CYAN, 1)
			if bool(st.get("fade", true)) and hud:
				hud.flash_fade(0.85)
			Game.say(Loc.t("notify.m03_sprayed"), Cfg.ACCENT, 1)
			_advance()
	else:
		_spray_t = 0.0


## 读档/重试：按检查点重建载具位置、朝向、血量。
func _restore_checkpoint_vehicles() -> void:
	if _retry.is_empty():
		return
	for k in (_retry.get("vehicles", {}) as Dictionary).keys():
		if _has_vehicle(str(k)):
			continue
		var vd: Dictionary = _retry["vehicles"][k]
		var pos: Array = vd.get("pos", [0, 0])
		var v := _spawn_key_vehicle(str(k), str(vd.get("id", "sedan")),
			Vector2(float(pos[0]), float(pos[1])), float(vd.get("rotation", 0.0)))
		if is_instance_valid(v):
			v.global_position = Vector2(float(pos[0]), float(pos[1]))
			v.rotation = float(vd.get("rotation", 0.0))
			v.health = float(vd.get("health", v.max_health))
	var in_key := str(_retry.get("in_vehicle", ""))
	if in_key != "" and player.vehicle == null:
		var cv: Vehicle = _vehicle_map.get(in_key, null)
		if is_instance_valid(cv):
			cv.request_enter(player)
			player.global_position = cv.global_position


func _spawn_key_vehicle(key: String, id: String, at: Vector2, rot: float) -> Vehicle:
	var existing: Vehicle = _vehicle_map.get(key, null)
	if is_instance_valid(existing) and not existing.destroyed_flag:
		return existing
	var pos := city.nearest_road_point(at)
	var v := spawner.spawn_vehicle(id, pos, rot)
	_vehicle_map[key] = v
	v.destroyed.connect(func(_v: Vehicle) -> void:
		if state == "active" and _vehicle_map.get(key, null) == v:
			fail_mission("vehicle_destroyed"))
	return v


func _has_vehicle(key: String) -> bool:
	var v: Vehicle = _vehicle_map.get(key, null)
	return is_instance_valid(v) and not v.destroyed_flag


func _vehicle_key_of(v: Vehicle) -> String:
	if not is_instance_valid(v):
		return ""
	for key in _vehicle_map.keys():
		if _vehicle_map[key] == v:
			return str(key)
	return ""


func _advance() -> void:
	if state != "active":
		return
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
	var bonus := int(maxf(0.0, _time_left) * float(mission.get("bonus_per_second", 0)))
	if bonus > 0:
		Game.say(Loc.t("mission.bonus", {"n": bonus}), Cfg.ACCENT)
	money += bonus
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
	if str(mission.get("kind", "side")) == "main" and bool(mission.get("progression", true)):
		Game.mission_state["main_index"] = int(Game.mission_state.get("main_index", 0)) + 1
	var cooldown := float(mission.get("cooldown", 0.0))
	if cooldown > 0.0:
		var cds: Dictionary = Game.mission_state.get("cooldowns", {})
		cds[id] = Time.get_unix_time_from_system() + cooldown
		Game.mission_state["cooldowns"] = cds
	Game.mission_state["active"] = ""
	Game.mission_state["step"] = 0
	Game.mission_state["progress"] = {}
	Game.mission_state["checkpoint"] = {}
	_retry = {}
	_retry_ready = false
	Audio.sfx("mission_complete", 0.0)
	if marker:
		marker.clear()
	if hud:
		hud.set_objective("")
		hud.hide_dialog()
		hud.show_mission_result(mission, true, _reward_text(reward, bonus))
	var lines: Array = mission.get("dialog_done", [])
	if not lines.is_empty() and hud:
		hud.show_dialog(lines, func() -> void: pass)
	mission_finished.emit(mission, true)
	active_mission = {}
	_cleanup_step()
	_vehicle_map.clear()
	Game.autosave()


func _reward_text(reward: Dictionary, bonus: int = 0) -> String:
	var parts: Array = []
	var money := int(reward.get("money", 0)) + bonus
	if money > 0:
		parts.append("$%d" % money)
	if reward.has("weapon"):
		parts.append(Loc.t("weapon." + str(reward["weapon"])))
	if reward.has("armor"):
		parts.append(Loc.t("hud.armor") + " +%d" % int(reward["armor"]))
	return "  ".join(parts)


func fail_mission(reason: String) -> void:
	if active_mission.is_empty() or state != "active":
		return
	_apply_failed(reason)


## 统一失败结算：面板持久、失败原因、回发布点/检查点指引。
func _apply_failed(reason: String) -> void:
	var mission := active_mission
	state = "failed"
	failure_reason = reason
	var failed: Array = Game.mission_state.get("failed", [])
	var id := str(mission.get("id", ""))
	if not failed.has(id):
		failed.append(id)
	Game.mission_state["failed"] = failed
	Game.mission_state["active"] = ""
	Game.mission_state["step"] = 0
	Game.mission_state["progress"] = {}
	Game.mission_state["failure_reason"] = reason
	_return_poi = str(mission.get("return_poi", mission.get("giver", "")))
	Game.mission_state["failed_return_poi"] = _return_poi
	_retry_ready = not _retry.is_empty()
	if hud:
		hud.set_objective("")
		hud.hide_dialog()
		hud.hide_retry_hint()
		hud.show_mission_failed(str(mission.get("title", "")), reason, has_retry(), return_poi_name())
	if marker:
		if has_retry():
			var steps: Array = mission.get("steps", [])
			var rs := int(_retry.get("step", 0))
			if rs >= 0 and rs < steps.size():
				marker.set_target(_step_target(steps[rs]), "mission.retry_hint")
			else:
				marker.clear()
		else:
			var pid := return_poi_id()
			if pid != "" and city != null:
				marker.set_target(city.poi_pos(pid), "mission.return_giver")
			else:
				marker.clear()
	Audio.sfx("mission_fail", 0.0)
	_cleanup_step()
	mission_finished.emit(mission, false)


## 被捕开始：立即停止计时、清目标，失败结算延后到释放。
func on_arrest_started() -> void:
	if state != "active":
		return
	state = "failed_pending_release"
	failure_reason = "arrest"
	_time_left = 0.0
	_step_time_left = 0.0
	Game.mission_state["failure_reason"] = "arrest"
	if hud:
		hud.set_objective("")
		hud.hide_dialog()
		hud.hide_retry_hint()
	if marker:
		marker.clear()
	_cleanup_step()


## 被捕结束（警局释放）：展示失败面板与重试/回发布点指引。
func on_arrest_finished() -> void:
	if state != "failed_pending_release":
		return
	_apply_failed("arrest")


func _clear_failed(id: String) -> void:
	if id == "":
		return
	Game.mission_state["failed"] = (Game.mission_state.get("failed", []) as Array).filter(
		func(x): return str(x) != id)
	Game.mission_state["checkpoint"] = {}
	Game.mission_state.erase("failure_reason")
	Game.mission_state.erase("failed_return_poi")
	_retry = {}
	_retry_ready = false


func has_retry() -> bool:
	return _retry_ready and not _retry.is_empty()


func retry_last_checkpoint() -> bool:
	if Game.arresting or _retry.is_empty():
		return false
	var mission := Data.mission_by_id(str(_retry.get("mission", "")))
	if mission.is_empty():
		return false
	active_mission = mission
	state = "active"
	failure_reason = ""
	Game.mission_state.erase("failure_reason")
	Game.mission_state.erase("failed_return_poi")
	_mission_owner = null
	step_index = int(_retry.get("step", 0))
	progress = _retry.get("progress", {"kills": 0, "collected": 0})
	Game.mission_state["active"] = str(mission.get("id", ""))
	Game.mission_state["step"] = step_index
	Game.mission_state["progress"] = progress
	Game.mission_state["failed"] = (Game.mission_state.get("failed", []) as Array).filter(
		func(x): return str(x) != str(mission.get("id", "")))
	_time_left = float(mission.get("time_limit", 0.0))
	_step_time_left = 0.0
	var pp: Array = _retry.get("player_pos", [player.global_position.x, player.global_position.y])
	Game.health = float(_retry.get("health", Game.max_health))
	Game.armor = float(_retry.get("armor", 0.0))
	Game.set_wanted(int(_retry.get("wanted", 0)))
	Game.player_dead = false
	Game.start_protection(float(Data.crime_val("protection", "after_respawn", 3.0)))
	player.respawn_at(Vector2(float(pp[0]), float(pp[1])))
	Game.health_changed.emit(Game.health, Game.armor)
	for key in (_retry.get("vehicles", {}) as Dictionary).keys():
		var vd: Dictionary = _retry["vehicles"][key]
		var pos2: Array = vd.get("pos", [0, 0])
		var v := _spawn_key_vehicle(str(key), str(vd.get("id", "sedan")),
			Vector2(float(pos2[0]), float(pos2[1])), float(vd.get("rotation", 0.0)))
		if is_instance_valid(v):
			v.health = float(vd.get("health", v.max_health))
			v.global_position = Vector2(float(pos2[0]), float(pos2[1]))
			v.rotation = float(vd.get("rotation", 0.0))
	var in_key := str(_retry.get("in_vehicle", ""))
	if in_key != "":
		var iv: Vehicle = _vehicle_map.get(in_key, null)
		if is_instance_valid(iv):
			iv.request_enter(player)
	_begin_step(true)
	_retry_ready = not _retry.is_empty()
	if hud:
		hud.hide_retry_hint()
		hud.hide_mission_failed()
	return true


func _save_checkpoint() -> void:
	var vehicles := {}
	for key in _vehicle_map.keys():
		var v: Vehicle = _vehicle_map[key]
		if is_instance_valid(v) and not v.destroyed_flag:
			vehicles[str(key)] = {"id": v.type_id, "pos": [v.global_position.x, v.global_position.y],
				"rotation": v.rotation, "health": v.health}
	_retry = {
		"mission": str(active_mission.get("id", "")),
		"step": step_index,
		"progress": progress.duplicate(true),
		"player_pos": [player.global_position.x, player.global_position.y],
		"health": Game.health,
		"armor": Game.armor,
		"wanted": Game.wanted,
		"vehicles": vehicles,
		"in_vehicle": _vehicle_key_of(player.vehicle),
	}
	_retry_ready = true
	Game.mission_state["checkpoint"] = _retry


func abandon() -> bool:
	if not has_active():
		return false
	var id := str(active_mission.get("id", ""))
	var mission := active_mission
	state = "idle"
	failure_reason = ""
	_return_poi = ""
	Game.mission_state.erase("failure_reason")
	Game.mission_state.erase("failed_return_poi")
	Game.mission_state["active"] = ""
	Game.mission_state["step"] = 0
	Game.mission_state["progress"] = {}
	Game.mission_state["checkpoint"] = {}
	_retry = {}
	_retry_ready = false
	if marker:
		marker.clear()
	if hud:
		hud.set_objective("")
		hud.hide_dialog()
		hud.hide_retry_hint()
		hud.hide_mission_failed()
	Audio.sfx("mission_fail", -4.0)
	Game.say(Loc.t("mission.abandoned"), Cfg.TEXT_DIM)
	_cleanup_step()
	active_mission = {}
	mission_finished.emit(mission, false)
	return true


func on_player_death() -> void:
	if state == "active":
		fail_mission("death")


func _try_ambient() -> void:
	if state != "idle" or has_active():
		return
	var now := Time.get_unix_time_from_system()
	var cds: Dictionary = Game.mission_state.get("cooldowns", {})
	for m in Data.missions:
		var mission: Dictionary = m
		if str(mission.get("kind", "")) != "ambient":
			continue
		var id := str(mission.get("id", ""))
		var completed: Array = Game.mission_state.get("completed", [])
		var failed: Array = Game.mission_state.get("failed", [])
		if completed.has(id) and not bool(mission.get("repeatable", false)):
			continue
		if failed.has(id):
			continue
		if float(cds.get(id, 0.0)) > now:
			continue
		var target := str((mission.get("steps", [{}]) as Array)[0].get("target", ""))
		var pos := city.poi_pos(target)
		if player.global_position.distance_to(pos) < 3000.0:
			Game.say(Loc.t("notify.ambient", {"name": Loc.t(str(mission.get("title", "")))}), Cfg.ACCENT)
			begin(mission, 0)
			return


func marker_position() -> Vector2:
	if marker and marker.active:
		return marker.global_position
	return Vector2.ZERO
