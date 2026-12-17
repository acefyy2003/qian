extends Node
## v0.1.2 自动冒烟：47 项断言 + 截图基线（build/shots-v0.1.2）。

var main: Node
var _fails: Array = []
var _shot_n := 0
var _requested := Vector2i.ZERO

const SHOT_DIR := "res://build/shots-v0.1.2"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _shot(name: String, base: String = SHOT_DIR) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var wsz := DisplayServer.window_get_size()
	var sub := "%dx%d" % [wsz.x, wsz.y]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base + "/" + sub))
	var path := ProjectSettings.globalize_path("%s/%s/%02d_%s.png" % [base, sub, _shot_n, name])
	img.save_png(path)
	_shot_n += 1
	print("[SHOT] ", path)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		print("[FAIL] ", label)
		_fails.append(label)


func _has_cjk(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x4E00 and c <= 0x9FFF:
			return true
	return false


func _buttons_text(root: Node) -> String:
	var out := ""
	for n in root.find_children("*", "Button", true, false):
		var t := (n as Button).text
		if t == "中文 / EN" or t == "中文 / English":
			continue
		out += t + "|"
	return out


func run() -> void:
	if OS.get_environment("SMOKE_PROBE") == "1":
		print("[PROBE] before=", DisplayServer.window_get_size())
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(2560, 1440))
		DisplayServer.window_set_position(Vector2i(0, 0))
		await get_tree().process_frame
		await get_tree().process_frame
		print("[PROBE] after=", DisplayServer.window_get_size(), " screen=", DisplayServer.screen_get_size(),
			" usable=", DisplayServer.screen_get_usable_rect())
		get_tree().quit()
		return
	print("[SMOKE] begin v0.1.2")
	var forced := OS.get_environment("SMOKE_SIZE")
	if forced != "":
		var wh := forced.split("x")
		if wh.size() == 2:
			_requested = Vector2i(int(wh[0]), int(wh[1]))
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_position(Vector2i(0, 0))
			DisplayServer.window_set_size(_requested)
			await _wait(0.3)
	var actual := DisplayServer.window_get_size()
	print("[RES] requested=%dx%d actual=%dx%d screen=%dx%d" % [
		_requested.x if _requested.x > 0 else actual.x,
		_requested.y if _requested.y > 0 else actual.y,
		actual.x, actual.y, DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y])
	if OS.get_environment("SMOKE_NIGHT") == "1":
		main._start_new()
		await _wait(3.2)
		var gn = main.game
		gn.daynight.hour = 23.5
		gn.daynight._apply()
		await _wait(0.8)
		await _shot("night_2330", "res://build/night-v0.1.2")
		get_tree().quit()
		return
	if OS.get_environment("SMOKE_SHOTS") == "1":
		main._start_new()
		await _wait(3.0)
		var g2 = main.game
		g2._open_pause()
		await _wait(0.4)
		await _shot("ui_pause")
		g2.pause_menu.open_settings()
		await _wait(0.4)
		await _shot("ui_settings")
		g2.pause_menu.settings.closed.emit()
		g2.pause_menu.panel.visible = true
		g2.pause_menu._open_slots("load")
		await _wait(0.5)
		await _shot("ui_slots")
		g2.pause_menu.slots.visible = false
		g2.pause_menu.panel.visible = true
		g2._resume()
		get_tree().quit()
		return
	await _wait(0.8)
	await _shot("menu")

	# ---- i18n 主菜单
	var menu = main.menu
	var zh_text := _buttons_text(menu) if menu else ""
	Loc.set_language("en")
	await _wait(0.4)
	var en_text := _buttons_text(menu) if menu else ""
	_check(menu != null and en_text.contains("New Game") and not _has_cjk(en_text), "i18n_menu_buttons")
	Loc.set_language("zh")
	await _wait(0.3)

	main._start_new()
	await _wait(4.2)
	var game = main.game
	_check(game != null, "game scene created")
	if game == null:
		_finish()
		return
	var s: Player = game.player
	_check(Game.health == 100.0 and s != null, "spawn health 100")
	await _shot("spawn")

	# ---- 移动
	var p0: Vector2 = s.global_position
	Input.action_press("move_up")
	await _wait(0.8)
	Input.action_release("move_up")
	await _wait(0.2)
	_check(s.global_position.distance_to(p0) > 8.0, "player movement tick")
	await _shot("walk")

	# ---- 商店打开
	game.hud.open_shop("poi.gunshop")
	await _wait(0.4)
	_check(game.hud.shop_panel.visible, "gunshop opens")
	await _shot("shop")
	game.hud.close_shop()
	await _wait(0.2)

	# ---- 上车 / 驾驶
	var road: Vector2 = game.city.nearest_road_point(s.global_position) + Vector2(0, 150)
	var car: Vehicle = game.spawner.spawn_vehicle("sports", road, 0.0)
	s.global_position = car.global_position + Vector2(0, 70)
	car.request_enter(s)
	await _wait(0.6)
	_check(s.vehicle != null, "player enters vehicle")
	var prev := car.global_position
	Input.action_press("move_up")
	await _wait(1.0)
	Input.action_release("move_up")
	await _wait(0.3)
	_check(car.global_position.distance_to(prev) > 20.0, "vehicle drives")
	await _shot("drive")
	car.request_exit()
	await _wait(0.5)

	# ---- M01 自动开始
	_check(game.missions.has_active(), "mission active after dialog")
	await _shot("mission_active")

	# ---- 抢劫规则
	s.set_physics_process(false)
	s.aim_dir = Vector2.RIGHT
	Data.crime["robbery"]["require_line_of_sight"] = false
	var ped: Pedestrian = game.spawner.spawn_ped("civilian", s.global_position + Vector2(200, 0), s.global_position)
	ped.set_physics_process(false)
	await _wait(0.4)
	var money0 := Game.money
	var wanted0 := Game.wanted
	var robbed0 := int(Game.stats.get("robbed", 0))
	await _wait(3.0)
	_check(Game.money == money0 and Game.wanted == wanted0, "robbery_no_input_no_wanted")
	Input.action_press("interact")
	await _wait(1.2)
	Input.action_release("interact")
	await _wait(0.3)
	var robbed1 := int(Game.stats.get("robbed", 0))
	await _shot("robbery_hold")
	Input.action_press("interact")
	await _wait(1.6)
	Input.action_release("interact")
	await _wait(0.3)
	_check(robbed1 == robbed0 + 1 and Game.wanted == wanted0 + 1
		and int(Game.stats.get("robbed", 0)) == robbed1, "robbery_hold_e_once")
	# UI 阻断
	var ped2: Pedestrian = game.spawner.spawn_ped("civilian", s.global_position + Vector2(200, 0), s.global_position)
	ped2.set_physics_process(false)
	await _wait(0.2)
	game.hud.open_shop("poi.gunshop")
	await _wait(0.3)
	var robbed2 := int(Game.stats.get("robbed", 0))
	Input.action_press("interact")
	await _wait(1.8)
	Input.action_release("interact")
	await _wait(0.2)
	_check(int(Game.stats.get("robbed", 0)) == robbed2, "robbery_blocked_in_ui")
	# 商店冻结世界
	var t0 := Game.time_of_day
	var hp0 := Game.health
	await _wait(3.0)
	_check(game.get_tree().paused and Game.time_of_day == t0 and Game.health == hp0, "shop_freezes_world")
	game.hud.close_shop()
	await _wait(0.3)
	# 地图冻结世界
	game.hud._toggle_map()
	await _wait(0.4)
	var t1 := Game.time_of_day
	await _wait(2.0)
	_check(game.hud.map_open and Game.time_of_day == t1, "map_freezes_world")
	await _shot("map")
	game.hud._toggle_map()
	await _wait(0.3)
	s.set_physics_process(true)
	Data.crime["robbery"]["require_line_of_sight"] = true

	# ---- 暂停与嵌套模态
	game._open_pause()
	await _wait(0.4)
	_check(game.pause_menu.visible, "pause menu opens")
	await _shot("pause")
	game.pause_menu.open_settings()
	await _wait(0.3)
	await _shot("settings")
	game.pause_menu.settings.closed.emit()
	await _wait(0.3)
	_check(game.pause_menu.visible and game.get_tree().paused and Game.ui_kind == "pause", "modal_nested_close")
	# ---- F11 在暂停/设置等任意 UI 下都可全屏，且不解除暂停
	var fs0 := bool(Cfg.settings.get("fullscreen", false))
	var ev_on := InputEventAction.new()
	ev_on.action = "fullscreen"
	ev_on.pressed = true
	get_viewport().push_input(ev_on)
	await _wait(0.5)
	var fs1 := bool(Cfg.settings.get("fullscreen", false))
	var paused_ok: bool = game.get_tree().paused and game.pause_menu.visible
	var ev_off := InputEventAction.new()
	ev_off.action = "fullscreen"
	ev_off.pressed = true
	get_viewport().push_input(ev_off)
	await _wait(0.5)
	var fs2 := bool(Cfg.settings.get("fullscreen", false))
	_check(fs1 != fs0 and fs2 == fs0 and paused_ok, "fullscreen_any_ui")
	if _requested.x > 0:
		DisplayServer.window_set_size(_requested)
		await _wait(0.2)

	# ---- i18n 暂停/设置
	Loc.set_language("en")
	await _wait(0.4)
	var pause_en := _buttons_text(game.pause_menu)
	_check(pause_en.contains("Resume") and not _has_cjk(pause_en), "i18n_pause")
	game.pause_menu.settings.closed.emit()
	game.pause_menu.open_settings()
	await _wait(0.3)
	var settings_en := _buttons_text(game.pause_menu.settings)
	var check_en := ""
	for n in game.pause_menu.settings.find_children("*", "CheckButton", true, false):
		check_en += (n as CheckButton).text + "|"
	_check(settings_en.contains("Close") and check_en.contains("Fullscreen"), "i18n_settings")
	Loc.set_language("zh")
	await _wait(0.2)
	game.pause_menu.settings.closed.emit()
	game.pause_menu.panel.visible = true
	game._resume()
	await _wait(0.3)

	# ---- 商店 i18n
	game.hud.open_shop("poi.gunshop")
	await _wait(0.3)
	Loc.set_language("en")
	await _wait(0.5)
	var shop_txt := ""
	for n in game.hud.shop_box.find_children("*", "Label", true, false):
		shop_txt += (n as Label).text + "|"
	_check(shop_txt.contains("Beacon M9") and not _has_cjk(shop_txt), "i18n_shop")
	await _shot("shop_en")
	Loc.set_language("zh")
	await _wait(0.3)
	game.hud.close_shop()
	await _wait(0.2)

	# ---- 世界标签 i18n
	var poi_node = null
	for n in game.builder._buildings:
		if str(n.data.get("poi", "")) != "":
			poi_node = n
			break
	Loc.set_language("en")
	await _wait(0.35)
	var lbl_key := ""
	var lbl_en := ""
	if poi_node != null:
		lbl_key = str(poi_node.data.get("label_key", ""))
		lbl_en = Loc.t(lbl_key)
	_check(poi_node != null and lbl_key != "" and not _has_cjk(lbl_en) and Loc.t(lbl_key) == lbl_en,
		"world_labels_i18n")
	await _shot("world_labels_en")
	Loc.set_language("zh")
	await _wait(0.2)

	# ---- i18n 数据校验
	_check(Data.i18n_key_parity().is_empty(), "i18n_key_parity")
	_check(Data.referenced_keys_exist().is_empty() and _no_hardcoded_ui_text(), "no_hardcoded_ui_text")

	# ---- 存档槽
	Game.money = 1111
	var ok1 := Game.save_game(1)
	Game.money = 2222
	var ok2 := Game.save_game(2)
	Game.load_game(1)
	var v1 := Game.money
	Game.load_game(2)
	_check(ok1 and ok2 and v1 == 1111 and Game.money == 2222, "save_slots_independent")
	var auto_manual := Game.save_game(0)
	var auto_ok := Game.autosave()
	_check(not auto_manual and auto_ok, "autosave_readonly")
	# 损坏回退 .bak
	Game.money = 3333
	Game.save_game(3)
	Game.save_game(3)
	var f := FileAccess.open(Game.save_path(3), FileAccess.WRITE)
	f.store_string("{ broken json")
	f.close()
	var recovered := Game.load_game(3)
	_check(recovered and Game.money == 3333, "save_bak_recover")
	# v1 迁移
	var legacy := {
		"version": 1, "saved_at": "2026-12-18T10:00:00", "slot": 3, "money": 777,
		"health": 88.0, "armor": 12.0, "wanted": 2, "time_of_day": 9.0, "weather": "rain",
		"player_pos": [2000.0, 5400.0], "safehouse": "poi.safehouse_start", "current_weapon": "pistol",
		"weapons": {"pistol": {"owned": true, "mag": 5, "reserve": 20}},
		"mission_state": {"main_index": 0, "completed": [], "active": "main_01", "step": 2,
			"progress": {}, "failed": [], "cooldowns": {}},
		"stats": {"missions": 0}, "playtime": 120.0,
	}
	var lf := FileAccess.open(Game.save_path(3), FileAccess.WRITE)
	lf.store_string(JSON.stringify(legacy))
	lf.close()
	var migrated := Game.load_game(3)
	var v1_cleared := str(Game.mission_state.get("active", "")) == ""
	Game.save_game(3)
	var after := Game.save_info(3)
	_check(migrated and Game.money == 777 and v1_cleared and int(after.get("save_version", 0)) == 2, "save_v1_migration")
	# ---- 存档摘要随语言
	Game.mission_state["active"] = "main_02"
	Game.save_game(1)
	var sum_info := Game.save_info(1)
	Loc.set_language("en")
	await _wait(0.2)
	var sum_en := Loc.save_mission_title(sum_info.get("meta", {}))
	Loc.set_language("zh")
	await _wait(0.2)
	var sum_zh := Loc.save_mission_title(sum_info.get("meta", {}))
	_check(sum_en == "First Job" and sum_zh == "第一单", "save_summary_i18n")
	Game.mission_state["active"] = ""
	# ---- 损坏槽四态与 .bak 恢复
	Game.money = 5150
	Game.save_game(3)
	Game.save_game(3)
	var pf := FileAccess.open(Game.save_path(3), FileAccess.WRITE)
	pf.store_string("{ broken json")
	pf.close()
	var probe1 := str(Game.save_probe(3).get("state", ""))
	var recovered_info := Game.save_info(3)
	var restored := Game.restore_from_backup(3)
	var probe2 := str(Game.save_probe(3).get("state", ""))
	var mf := FileAccess.open(Game.save_path(3), FileAccess.WRITE)
	mf.store_string("{ broken json again")
	mf.close()
	var bf := FileAccess.open(Game.save_path(3) + ".bak", FileAccess.WRITE)
	bf.store_string("{ broken backup")
	bf.close()
	var probe3 := str(Game.save_probe(3).get("state", ""))
	_check(probe1 == "recovered" and str(recovered_info.get("source", "")) == "bak" and restored \
		and probe2 == "valid" and probe3 == "corrupt", "save_probe_corrupt")
	game._open_pause()
	game.pause_menu._open_slots("load")
	await _wait(0.5)
	await _shot("slot_cards")
	game.pause_menu.slots.visible = false
	game.pause_menu.panel.visible = true
	game._resume()
	await _wait(0.3)

	# ---- 载具存读档
	Game.money = 4321
	var car2: Vehicle = game.spawner.spawn_vehicle("sedan", game.city.nearest_road_point(s.global_position), 0.0)
	s.global_position = car2.global_position + Vector2(0, 60)
	car2.request_enter(s)
	await _wait(0.6)
	Game.save_game(1)
	Game.load_game(1)
	main._reload_game()
	await _wait(3.0)
	game = main.game
	s = game.player
	_check(game != null and s.vehicle != null and Game.money == 4321, "load_vehicle_restores")
	await _shot("load_vehicle")
	# ---- 欢迎提示只在新游戏出现一次（读档/重载不再弹）
	var welcome_txt := Loc.t("notify.welcome")
	var welcomed := false
	for n in game.hud._notifs:
		if str(n.get("text", "")) == welcome_txt:
			welcomed = true
	_check(Game.welcome_shown and not welcomed, "welcome_once")

	# ---- 安全落点
	if s.vehicle != null:
		s.vehicle.request_exit()
		await _wait(0.4)
	s.global_position = game.city.nearest_road_point(s.global_position)
	Game.save_game(2)
	Game.load_game(2)
	main._reload_game()
	await _wait(1.2)
	game = main.game
	s = game.player
	_check(not game._is_road(s.global_position), "load_safe_spawn")
	# ---- 读档保护
	var hp1 := Game.health
	s.take_damage(12.0)
	_check(Game.protection_t > 0.0 and Game.health == hp1, "load_invuln")

	# ---- 救护/巴士交通
	var art_pos := Vector2.ZERO
	for p in game.city.intersections:
		var gg: Vector2i = game.city.nearest_grid(p)
		if int(gg.x) % 3 == 0 or int(gg.y) % 3 == 0:
			art_pos = p
			break
	var bus_ok := false
	if art_pos != Vector2.ZERO:
		s.global_position = art_pos + Vector2(0, 40)
		var bdir: Vector2 = game.spawner._traffic_dir_for(art_pos, "bus")
		var bus: TrafficCar = TrafficCar.new()
		bus.type_id = "bus"
		game.actors.add_child(bus)
		bus.global_position = art_pos
		bus.setup_traffic(game.city, art_pos, bdir)
		game.spawner.traffic.append(bus)
		await _wait(0.4)
		var no_second := true
		for i in 40:
			if game.spawner._pick_traffic_type() == "bus":
				no_second = false
		var near_bus := 0
		for v in game.spawner.traffic:
			if is_instance_valid(v) and str(v.type_id) == "bus" \
					and v.global_position.distance_to(s.global_position) < 2200.0:
				near_bus += 1
		bus_ok = bus.arterial_only and bus.speed_scale < 1.0 and near_bus <= 1 and no_second
		bus.queue_free()
	_check(bus_ok and int(Data.vehicle("ambulance").get("traffic_weight", 0)) == 3 \
		and int(Data.vehicle("bus").get("traffic_weight", 0)) == 2, "traffic_ambulance_bus")
	await _shot("traffic_bus")

	# ---- 90° 视觉吸附（3° 回差）
	var sv: Vehicle = game.spawner.spawn_vehicle("sedan", game.city.nearest_road_point(s.global_position), 0.0)
	sv.rotation = deg_to_rad(60.0)
	await _wait(0.45)
	var a1: float = sv.visual_angle()
	sv.rotation = deg_to_rad(44.0)
	await _wait(0.35)
	var a2: float = sv.visual_angle()
	sv.rotation = deg_to_rad(20.0)
	await _wait(0.35)
	var a3: float = sv.visual_angle()
	_check(absf(a1 - PI * 0.5) < 0.01 and absf(a2 - PI * 0.5) < 0.01 and absf(a3) < 0.01,
		"vehicle_visual_snap")
	sv.queue_free()
	await _wait(0.2)

	# ---- 采集任务（包裹生成 / 完成）
	var amb := Data.mission_by_id("amb_drop")
	if game.missions.has_active():
		game.missions.abandon()
	game.missions.begin(amb, 0)
	await _wait(0.5)
	_check(game.missions._pickups.size() > 0, "mission packages spawned")
	for pk in game.missions._pickups.duplicate():
		if is_instance_valid(pk):
			pk.collected_by(s)
			await _wait(0.15)
	await _wait(0.5)
	_check((Game.mission_state.get("completed", []) as Array).has("amb_drop"), "mission completed")
	await _shot("mission_complete")

	# ---- 检查点 / 死亡重试
	s.global_position = game.city.poi_pos("poi.safehouse_start")
	game.missions.begin(Data.mission_by_id("main_01"), 0)
	await _wait(0.3)
	game.missions.step_index = 3
	game.missions._begin_step()
	await _wait(0.4)
	var cp_step: int = game.missions.step_index
	var cp_pos: Vector2 = s.global_position
	game.missions.fail_mission("timeout")
	await _wait(0.2)
	var retried: bool = game.missions.retry_last_checkpoint()
	await _wait(0.4)
	_check(retried and game.missions.step_index == cp_step and s.global_position.distance_to(cp_pos) < 260.0,
		"mission_checkpoint_retry")
	await _shot("checkpoint")
	# 任务中死亡不进医院
	cp_pos = s.global_position
	Game.health = 100.0
	Game.protection_t = 0.0
	Game.damage_player(9999.0)
	await _wait(4.2)
	game = main.game
	s = game.player
	var hospital: Vector2 = game.city.poi_pos("poi.hospital")
	_check(game.missions.has_active() and s.global_position.distance_to(hospital) > 600.0,
		"mission_death_no_hospital")
	await _shot("death")
	# 放弃后重接
	var giver := "poi.garage"
	var before_avail: Array = game.missions.available_for(giver)
	game.missions.abandon()
	await _wait(0.3)
	var after_avail: Array = game.missions.available_for(giver)
	_check(not before_avail.is_empty() and not after_avail.is_empty() and not game.missions.has_active(),
		"mission_abandon_reavailable")

	# ---- 失败指引（无检查点 → 回发布点，面板持久）
	game.missions.begin(Data.mission_by_id("main_01"), 0)
	await _wait(0.35)
	game.missions.fail_mission("timeout")
	await _wait(0.35)
	var giver_pos: Vector2 = game.city.poi_pos("poi.garage")
	var marker_ok: bool = game.marker.active \
		and game.marker.global_position.distance_to(giver_pos) < 260.0
	_check(game.missions.state == "failed" and game.hud._result_persistent \
		and game.hud.result_panel.visible and marker_ok \
		and game.missions.current_objective() == Loc.t("mission.return_giver"),
		"mission_fail_guidance")
	await _shot("mission_failed_guidance")
	game.hud.hide_mission_failed()
	await _wait(0.2)
	game.missions.begin(Data.mission_by_id("amb_drop"), 0)
	await _wait(0.2)
	game.missions.abandon()
	await _wait(0.2)

	# ---- 被捕
	game.missions.abandon()
	await _wait(0.3)
	Game.set_wanted(1)
	Game.money = 1000
	var money_before_arrest := Game.money
	game.spawner.spawn_cop(s.global_position + Vector2(30, 0))
	await _wait(3.4)
	_check(Game.wanted == 0 and Game.money < money_before_arrest, "arrest_by_cop")
	await _shot("arrest")
	Game.set_wanted(2)
	s.surrender_pressed.emit()
	await _wait(3.2)
	_check(Game.wanted == 0, "arrest_surrender")
	Game.set_wanted(3)
	Game.start_protection(12.0)
	game.spawner.spawn_cop(s.global_position + Vector2(30, 0))
	await _wait(2.6)
	_check(Game.wanted == 3, "arrest_blocked_3stars")
	await _shot("3stars")
	Game.set_wanted(0)
	Game.start_protection(30.0)

	# ---- 任务中被捕：立即停止计时，释放后以 arrest 失败
	Game.mission_state["main_index"] = 1
	Game.mission_state["completed"] = ["main_01"]
	game.missions.begin(Data.mission_by_id("main_02"), 2)
	await _wait(0.4)
	var remain_before: float = game.missions.current_time_left()
	Game.money = 1000
	game._begin_arrest()
	await _wait(0.4)
	var frozen: bool = game.missions.current_time_left() == remain_before
	await _wait(3.2)
	_check(frozen and game.missions.state == "failed" and game.missions.failure_reason == "arrest" \
		and game.hud._result_persistent and Game.mission_state.get("failure_reason", "") == "arrest" \
		and Game.wanted == 0, "arrest_fails_mission")
	await _shot("arrest_fail_mission")
	game.hud.hide_mission_failed()
	await _wait(0.3)

	# ---- 拳 / 球棒 / 手雷
	Game.give_weapon("fist")
	Game.give_weapon("bat")
	Game.give_weapon("grenade")
	var kinds_ok := Game.weapon_kind("fist") == "melee" and Game.weapon_kind("bat") == "melee" \
		and Game.weapon_kind("grenade") == "throwable"
	var open_pos: Vector2 = game.city.ped_points[0] if not game.city.ped_points.is_empty() else s.global_position
	s.global_position = open_pos
	var ped3: Pedestrian = game.spawner.spawn_ped("civilian", s.global_position + Vector2(26, 0), s.global_position)
	ped3.set_physics_process(false)
	s.aim_dir = Vector2.RIGHT
	Game.switch_weapon("bat")
	var ped_hp: float = ped3.health
	s._shoot()
	await _wait(0.3)
	var melee_ok: bool = ped3.health < ped_hp
	Game.switch_weapon("grenade")
	var nades := int(Game.weapons.get("grenade", {}).get("reserve", 0))
	s.aim_dir = Vector2.RIGHT
	s._shoot()
	await _wait(0.3)
	var grenade_spawned: bool = not game.find_children("*", "Grenade", true, false).is_empty()
	_check(kinds_ok and melee_ok and grenade_spawned
		and int(Game.weapons.get("grenade", {}).get("reserve", 0)) == nades - 1, "weapons_melee_grenade")
	await _shot("melee_grenade")
	await _wait(2.4)

	# ---- M01 全流程
	var m01 := Data.mission_by_id("main_01")
	if game.missions.has_active():
		game.missions.abandon()
	Game.mission_state["completed"] = (Game.mission_state.get("completed", []) as Array).filter(
		func(x): return str(x) != "main_01")
	game.missions.begin(m01, 0)
	await _wait(0.4)
	await _shot("m01_start")
	var guard := 0
	while game.missions.has_active() and guard < 60:
		guard += 1
		var steps: Array = game.missions.active_mission.get("steps", [])
		if game.missions.step_index >= steps.size():
			break
		var st: Dictionary = steps[game.missions.step_index]
		var typ := str(st.get("type", "goto"))
		if typ == "goto":
			s.global_position = game.missions.current_target_pos() + Vector2(0, 20)
		elif typ == "dialogue":
			for i in 10:
				if game.hud.dialog_panel.visible:
					game.hud.advance_dialog()
					await _wait(0.18)
				else:
					break
		elif typ == "vehicle_enter":
			var mv: Vehicle = game.missions._vehicle_map.get("mission", null)
			if is_instance_valid(mv):
				s.global_position = mv.global_position + Vector2(0, 40)
				mv.request_enter(s)
		elif typ == "vehicle_arrive":
			var key := str(st.get("require_vehicle", ""))
			var vv: Vehicle = game.missions._vehicle_map.get(key, null)
			if is_instance_valid(vv):
				if s.vehicle != vv:
					s.global_position = vv.global_position + Vector2(0, 40)
					vv.request_enter(s)
				vv.global_position = game.missions.current_target_pos()
				vv.speed = 0.0
		elif typ == "interact":
			if s.vehicle != null:
				s.vehicle.request_exit()
			s.global_position = game.missions.current_target_pos()
			Input.action_press("interact")
			await _wait(1.9)
			Input.action_release("interact")
		await _wait(0.35)
	await _wait(1.0)
	var m01_done: bool = (Game.mission_state.get("completed", []) as Array).has("main_01")
	_check(m01_done, "m01_full_playthrough")
	await _shot("m01_done")

	# ---- M02 五阶段全流程（抢车 → 通缉 → 送车 → 交接）
	Game.mission_state["main_index"] = maxi(1, int(Game.mission_state.get("main_index", 1)))
	Game.mission_state["completed"] = (Game.mission_state.get("completed", []) as Array).filter(
		func(x): return str(x) != "main_02")
	game.missions.begin(Data.mission_by_id("main_02"), 0)
	await _wait(0.4)
	await _shot("m02_start")
	var guard2 := 0
	while game.missions.has_active() and guard2 < 80:
		guard2 += 1
		var steps2: Array = game.missions.active_mission.get("steps", [])
		if game.missions.step_index >= steps2.size():
			break
		var st2: Dictionary = steps2[game.missions.step_index]
		match str(st2.get("type", "")):
			"dialogue":
				for i in 12:
					if game.hud.dialog_panel.visible:
						game.hud.advance_dialog()
						await _wait(0.16)
					else:
						break
			"goto":
				if s.vehicle != null:
					s.vehicle.request_exit()
					await _wait(0.2)
				s.global_position = game.missions.current_target_pos() + Vector2(0, 20)
			"carjack":
				var cvv: Vehicle = game.missions._vehicle_map.get("target", null)
				if is_instance_valid(cvv):
					s.global_position = cvv.global_position + Vector2(0, 40)
					cvv.request_enter(s)
			"vehicle_arrive":
				var tv: Vehicle = game.missions._vehicle_map.get("target", null)
				if is_instance_valid(tv):
					if s.vehicle != tv:
						s.global_position = tv.global_position + Vector2(0, 40)
						tv.request_enter(s)
					tv.global_position = game.missions.current_target_pos()
					tv.speed = 0.0
		await _wait(0.4)
	await _wait(1.0)
	var m02_done: bool = (Game.mission_state.get("completed", []) as Array).has("main_02")
	_check(m02_done and int(Game.mission_state.get("main_index", 0)) >= 2, "m02_full_playthrough")
	await _shot("m02_done")

	# ---- 结束
	await _shot("final")
	Loc.set_language("en")
	await _wait(0.4)
	await _shot("final_en")
	Loc.set_language("zh")
	_finish()


func _no_hardcoded_ui_text() -> bool:
	var dir := DirAccess.open("res://scripts")
	if dir == null:
		return true
	var files: Array = []
	_scan_gd(dir, "res://scripts", files)
	var re := RegEx.new()
	re.compile("\\.text\\s*=\\s*\"([^\"]*)\"")
	for path in files:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var text := f.get_as_text()
		f.close()
		for m in re.search_all(text):
			var val := m.get_string(1)
			if _has_cjk(val) and val != "中文 / EN" and val != "中文 / English":
				print("[LINT] hardcoded text in ", path, ": ", val)
				return false
	return true


func _scan_gd(dir: DirAccess, base: String, out: Array) -> void:
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := base + "/" + name
		if dir.current_is_dir():
			var sub := DirAccess.open(full)
			if sub:
				_scan_gd(sub, full, out)
		elif name.ends_with(".gd"):
			out.append(full)
		name = dir.get_next()
	dir.list_dir_end()


func _finish() -> void:
	print("[SMOKE] failures=", _fails.size())
	if _fails.is_empty():
		print("[SMOKE] ALL PASS")
	else:
		print("[SMOKE] FAILED: ", _fails)
	await _wait(0.4)
	get_tree().quit()
