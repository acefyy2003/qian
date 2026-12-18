extends Node
## v0.1.4 自动冒烟：64 项断言 + 截图基线（build/shots-v0.1.4）。

var main: Node
var _fails: Array = []
var _shot_n := 0
var _requested := Vector2i.ZERO
var _log_name := "smoke.log"

const SHOT_BASE := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _shot(name: String, base: String = "") -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var wsz := DisplayServer.window_get_size()
	var sub := "%dx%d" % [wsz.x, wsz.y]
	var root := Qa.shots_dir(Qa.tier_name())
	if base != "":
		root = base
	DirAccess.make_dir_recursive_absolute(root.path_join(sub))
	var path := root.path_join(sub).path_join("%02d_%s.png" % [_shot_n, name])
	img.save_png(path)
	_shot_n += 1
	print("[SHOT] ", path)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
		Qa.append_log(_log_name, "[PASS] " + label)
	else:
		print("[FAIL] ", label)
		Qa.append_log(_log_name, "[FAIL] " + label)
		_fails.append(label)


## 屏幕中央区域是否非全黑（室内实包回归：防索引缺失导致空黑）。
func _not_black(min_ratio: float) -> bool:
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return false
	var w := img.get_width()
	var h := img.get_height()
	var lit := 0
	var total := 0
	for yy in 12:
		for xx in 16:
			var px := int(w * 0.2) + int(w * 0.6 * (float(xx) + 0.5) / 16.0)
			var py := int(h * 0.2) + int(h * 0.6 * (float(yy) + 0.5) / 12.0)
			var c := img.get_pixel(px, py)
			total += 1
			if (c.r + c.g + c.b) / 3.0 > 0.12:
				lit += 1
	return float(lit) / float(total) >= min_ratio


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
	# 门禁自检（复验 P2）：故意制造失败，验证失败时进程退出码非零。
	if OS.get_environment("SMOKE_FORCE_FAIL") == "1":
		_check(false, "smoke_force_fail_gate")
		await _wait(0.2)
		get_tree().quit(1)
		return
	if OS.get_environment("SMOKE_PROBE") == "1":
		print("[PROBE] before=", DisplayServer.window_get_size(), " mode=", DisplayServer.window_get_mode())
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		await get_tree().process_frame
		await get_tree().process_frame
		print("[PROBE] size-only=", DisplayServer.window_get_size())
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		await get_tree().process_frame
		print("[PROBE] windowed=", DisplayServer.window_get_size())
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		await get_tree().process_frame
		await get_tree().process_frame
		print("[PROBE] after=", DisplayServer.window_get_size(), " screen=", DisplayServer.screen_get_size(),
			" usable=", DisplayServer.screen_get_usable_rect())
		get_tree().quit()
		return
	print("[SMOKE] begin v0.1.5")
	_log_name = Qa.smoke_log_name()
	Qa.append_log(_log_name, "[SMOKE] begin v0.1.5 root=%s run_id=%s" % [Qa.root_abs, Qa.run_id])
	var forced := OS.get_environment("SMOKE_SIZE")
	if forced != "":
		var wh := forced.split("x")
		if wh.size() == 2:
			_requested = Vector2i(int(wh[0]), int(wh[1]))
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			await get_tree().process_frame
			DisplayServer.window_set_position(Vector2i(0, 0))
			DisplayServer.window_set_size(_requested)
			await get_tree().process_frame
			# 全屏切窗口后窗口管理器可能回落默认尺寸，重试两次。
			for attempt in 2:
				if DisplayServer.window_get_size() == _requested:
					break
				DisplayServer.window_set_size(_requested)
				await get_tree().process_frame
				await _wait(0.2)
			await _wait(0.3)
	var actual := DisplayServer.window_get_size()
	print("[RES] requested=%dx%d actual=%dx%d screen=%dx%d" % [
		_requested.x if _requested.x > 0 else actual.x,
		_requested.y if _requested.y > 0 else actual.y,
		actual.x, actual.y, DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y])
	if OS.get_environment("SMOKE_M03_STRESS") == "1":
		await _run_m03_stress()
		return
	if OS.get_environment("SMOKE_FPS") == "1":
		main._start_new()
		await _wait(4.0)
		var samples: Array = []
		for i in 100:
			await _wait(0.1)
			samples.append(Engine.get_frames_per_second())
		samples.sort()
		var n := samples.size()
		print("[FPS] res=%dx%d n=%d median=%d p1=%d min=%d max=%d" % [
			actual.x, actual.y, n, int(samples[n / 2]), int(samples[int(n * 0.01)]),
			int(samples[0]), int(samples[n - 1])])
		get_tree().quit()
		return
	if OS.get_environment("SMOKE_NIGHT") == "1":
		main._start_new()
		await _wait(3.2)
		var gn = main.game
		gn.daynight.hour = 23.5
		gn.daynight._apply()
		await _wait(0.8)
		await _shot("night_2330", Qa.shots_dir("night"))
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
	Game.player_dead = false
	Game.arresting = false
	game._arresting = false
	Game.protection_t = 0.0
	Game.health = 100.0
	s.global_position = game.city.poi_pos("poi.safehouse_start")
	game.missions.begin(Data.mission_by_id("main_01"), 0)
	await _wait(0.3)
	if not game.missions.has_active():
		game.missions.begin(Data.mission_by_id("main_01"), 0)
		await _wait(0.2)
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
	Game.set_wanted(0)
	Game.protection_t = 0.0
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
	Game.health = 100.0
	Game.armor = 100.0
	Game.set_wanted(0)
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
	print("[M02] done=%s index=%d state=%s step=%d" % [m02_done, int(Game.mission_state.get("main_index", 0)),
		game.missions.state, game.missions.step_index])
	_check(m02_done and int(Game.mission_state.get("main_index", 0)) >= 2, "m02_full_playthrough")
	await _shot("m02_done")

	# ---- 结束（v0.1.2 旧 29 张截图顺序不变）
	await _shot("final")
	Loc.set_language("en")
	await _wait(0.4)
	await _shot("final_en")
	Loc.set_language("zh")
	await _wait(0.2)

	# ---- 48 QA-1203：HUD 连接前的迁移提示不丢，且只出现一次
	if game.missions.has_active():
		game.missions.abandon()
	Game.mission_state["main_index"] = 0
	Game.mission_state["completed"] = []
	Game.mission_state["active"] = "main_02"
	Game.mission_state["step"] = 1
	Game.mission_state.erase("mission_revision")
	var legacy2 := {
		"version": 1, "saved_at": "2026-12-18T10:00:00", "slot": 2, "money": 900,
		"health": 100.0, "armor": 0.0, "wanted": 0, "time_of_day": 20.0, "weather": "clear",
		"player_pos": [1968.0, 5344.0], "safehouse": "poi.safehouse_start", "current_weapon": "pistol",
		"weapons": {"pistol": {"owned": true, "mag": 12, "reserve": 60}},
		"mission_state": {"main_index": 0, "completed": [], "active": "main_02", "step": 1,
			"progress": {}, "failed": [], "cooldowns": {}, "auto_started": false,
			"tutorial_seen": {}, "checkpoint": {}},
		"stats": {"missions": 0}, "playtime": 60.0,
	}
	var lf2 := FileAccess.open(Game.save_path(2), FileAccess.WRITE)
	lf2.store_string(JSON.stringify(legacy2))
	lf2.close()
	Game.load_game(2)
	main._reload_game()
	await _wait(2.8)
	game = main.game
	s = game.player
	var reset_txt := Loc.t("mission.revision_reset")
	var reset_n: int = Game.notify_count(reset_txt)
	var migrated_active := str(Game.mission_state.get("active", ""))
	var m01_takeover := migrated_active != "main_02"
	await _shot("migration_notice")
	await _wait(1.2)
	_check(reset_n == 1 and m01_takeover and Game.notify_count(Loc.t("notify.welcome")) == 0,
		"notify_before_hud_setup")
	if game.missions.has_active():
		game.missions.abandon()
	await _wait(0.3)

	# ---- 49 QA-1201：死亡只显示死亡遮罩，有检查点自动重试、无失败面板
	Game.mission_state["main_index"] = 0
	game.missions.begin(Data.mission_by_id("main_01"), 0)
	await _wait(0.4)
	game.missions.step_index = 3
	game.missions._begin_step()
	await _wait(0.5)
	var cp_ready: bool = game.missions.has_retry()
	Game.health = 100.0
	Game.armor = 0.0
	Game.protection_t = 0.0
	Game.player_dead = false
	Game.damage_player(9999.0)
	await _wait(0.6)
	var death_only: bool = game.hud._death and not game.hud.result_panel.visible
	await _shot("death_only")
	await _wait(3.0)
	var retried_ok: bool = not game.hud._death and game.missions.has_active() \
		and not game.hud.result_panel.visible and not game.hud.has_pending_failure()
	# 无检查点：复活后显示持久失败面板
	game.missions.abandon()
	await _wait(0.3)
	game.missions.begin(Data.mission_by_id("main_01"), 0)
	await _wait(0.3)
	Game.health = 100.0
	Game.armor = 0.0
	Game.protection_t = 0.0
	Game.player_dead = false
	Game.damage_player(9999.0)
	await _wait(4.2)
	var fail_panel: bool = game.hud.result_panel.visible and game.hud._result_reason == "death" \
		and game.missions.state == "failed"
	await _shot("after_death_fail")
	_check(cp_ready and death_only and retried_ok and fail_panel, "death_fail_no_overlap")
	game.hud.hide_mission_failed()
	await _wait(0.3)

	# ---- 50 QA-1202：被捕 2.6 s 内强制伤害不扣血
	Game.set_wanted(1)
	Game.money = 1000
	Game.health = 100.0
	Game.armor = 0.0
	Game.protection_t = 0.0
	Game.player_dead = false
	game._begin_arrest()
	await _wait(0.4)
	var hp_arrest := Game.health
	Game.damage_player(999.0)
	s.take_damage(999.0)
	var inv_ok: bool = Game.health == hp_arrest and not s.dead and not Game.player_dead \
		and Game.is_invulnerable()
	await _shot("arrest_invulnerable")
	await _wait(2.8)
	var arrest_ok: bool = Game.wanted == 0 and Game.money < 1000 and not Game.arresting and not game._arresting
	Game.set_wanted(3)
	game._on_surrender()
	await _wait(0.25)
	var resist_ok: bool = not game._arresting and Game.wanted >= 3
	_check(inv_ok and arrest_ok and resist_ok, "arrest_invulnerable")
	Game.set_wanted(0)
	Game.start_protection(30.0)
	await _wait(0.2)

	# ---- 51 QA-1204：商店（暂停态）切语言，任务标记即时刷新
	game.missions.begin(Data.mission_by_id("main_01"), 0)
	await _wait(0.4)
	s.global_position = game.city.poi_pos("poi.safehouse_start") + Vector2(420, 0)
	await _wait(0.4)
	game.hud.open_shop("poi.gunshop")
	await _wait(0.3)
	Loc.set_language("en")
	await _wait(0.3)
	var label_en: String = game.marker.debug_label()
	var marker_paused_ok: bool = game.hud.shop_panel.visible and game.get_tree().paused \
		and game.missions.has_active()
	var en_ok: bool = label_en != "" and not _has_cjk(label_en) and game.marker._lang == "en"
	await _shot("marker_i18n_paused")
	Loc.set_language("zh")
	await _wait(0.3)
	var label_zh: String = game.marker.debug_label()
	var zh_ok: bool = _has_cjk(label_zh) and game.marker._lang == "zh"
	_check(en_ok and zh_ok and marker_paused_ok and game.hud.shop_panel.visible and game.missions.has_active(),
		"marker_i18n_paused")
	game.hud.close_shop()
	await _wait(0.2)

	# ---- 52 QA-1205：空星底板
	Game.set_wanted(0)
	await _wait(0.25)
	var vp2: Vector2 = game.hud.painter.size
	var pr: Rect2 = game.hud.star_panel_rect()
	var inside: bool = pr.position.x >= 0.0 and pr.position.y >= 0.0 \
		and pr.end.x <= vp2.x and pr.end.y <= vp2.y
	var no_overlap: bool = not pr.intersects(game.hud.money_rect()) \
		and not pr.intersects(game.hud.clock_rect()) and not pr.intersects(game.hud.minimap_rect())
	var st0: Array = game.hud.star_states()
	var all_empty: bool = st0.size() == 5 and not st0.has("filled")
	await _shot("zero_stars")
	Game.set_wanted(3)
	await _wait(0.25)
	var star3: Array = game.hud.star_states()
	var three_ok: bool = star3.size() == 5 and star3[0] == "filled" and star3[1] == "filled" \
		and star3[2] == "filled" and star3[3] == "empty-with-base" and star3[4] == "empty-with-base"
	_check(inside and no_overlap and all_empty and three_ok, "wanted_star_backplate")
	Game.set_wanted(0)
	await _wait(0.2)

	# ---- 53 QA-1206：读档面板暗底 + 面板不透明
	game.missions.abandon()
	await _wait(0.3)
	game._open_pause()
	game.pause_menu._open_slots("load")
	await _wait(0.5)
	var pa: float = game.pause_menu.slots_backdrop_alpha()
	var pnl: float = game.pause_menu.slots.panel_alpha()
	var pause_ok: bool = pa >= 0.55 and pa <= 0.72 and pnl >= 0.94
	game.pause_menu.slots.visible = false
	game.pause_menu._slots_dim.visible = false
	game.pause_menu.panel.visible = true
	var closed_ok: bool = game.pause_menu.slots_backdrop_alpha() == 0.0
	game._resume()
	await _wait(0.3)
	var mm = MainMenu.new()
	main.add_child(mm)
	await _wait(0.3)
	mm._open_slots()
	await _wait(0.4)
	var ma: float = mm.slots_backdrop_alpha()
	var mp: float = mm.slots.panel_alpha()
	await _shot("load_panel_opaque")
	mm.queue_free()
	game._resume()
	await _wait(0.3)
	_check(pause_ok and closed_ok and ma >= 0.55 and ma <= 0.72 and mp >= 0.94, "save_panel_opaque")

	# ---- 54 救护/巴士确定性定点截图（仅冒烟，不写存档/不占配额）
	var art_pos2 := Vector2.ZERO
	for p in game.city.intersections:
		var gg2: Vector2i = game.city.nearest_grid(p)
		if int(gg2.x) % 3 == 0 or int(gg2.y) % 3 == 0:
			art_pos2 = p
			break
	var pay0 := JSON.stringify([Game.money, Game.mission_state.get("active", ""),
		Game.mission_state.get("completed", [])])
	s.global_position = art_pos2 + Vector2(60, 60)
	var amb_vis: Vehicle = game.spawner.spawn_vehicle("ambulance", art_pos2 + Vector2(-40, -150), 0.0)
	var busv: Vehicle = game.spawner.spawn_vehicle("bus", art_pos2 + Vector2(40, 170), 0.0)
	await _wait(0.9)
	await _shot("ambulance_bus_visual")
	var pay1 := JSON.stringify([Game.money, Game.mission_state.get("active", ""),
		Game.mission_state.get("completed", [])])
	var vis_ok: bool = is_instance_valid(amb_vis) and is_instance_valid(busv) \
		and amb_vis.type_id == "ambulance" and busv.type_id == "bus" \
		and not amb_vis.destroyed_flag and not busv.destroyed_flag
	var weights_ok: bool = int(Data.vehicle("ambulance").get("traffic_weight", 0)) == 3 \
		and int(Data.vehicle("bus").get("traffic_weight", 0)) == 2
	_check(vis_ok and weights_ok and pay0 == pay1 \
		and not game.spawner.traffic.has(amb_vis) and not game.spawner.traffic.has(busv),
		"ambulance_bus_visual")
	amb_vis.queue_free()
	busv.queue_free()
	await _wait(0.3)

	# ---- 55 M03 六阶段全流程
	var comp3: Array = Game.mission_state.get("completed", [])
	for mid in ["main_01", "main_02"]:
		if not comp3.has(mid):
			comp3.append(mid)
	Game.mission_state["completed"] = comp3.filter(func(x): return str(x) != "main_03")
	Game.mission_state["main_index"] = 2
	Game.money = 5000
	Game.armor = 0.0
	Game.set_wanted(0)
	Game.protection_t = 0.0
	game.missions.abandon()
	await _wait(0.4)
	var money_before := Game.money
	game.missions.begin(Data.mission_by_id("main_03"), 0)
	await _wait(0.5)
	await _shot("m03_start")
	var s3_stars := 0
	var m03_defend_ok := false
	var m03_spray_ok := false
	var m03_defend_shot := false
	var guard3 := 0
	while game.missions.has_active() and guard3 < 90:
		guard3 += 1
		var steps3: Array = game.missions.active_mission.get("steps", [])
		if game.missions.step_index >= steps3.size():
			break
		var st3: Dictionary = steps3[game.missions.step_index]
		match str(st3.get("type", "")):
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
				var cvv3: Vehicle = game.missions._vehicle_map.get("target", null)
				if is_instance_valid(cvv3):
					s.global_position = cvv3.global_position + Vector2(0, 40)
					var w0 := Game.wanted
					cvv3.request_enter(s)
					await _wait(0.4)
					s3_stars = Game.wanted - w0
			"defend":
				var dv3: Vehicle = game.missions._vehicle_map.get("target", null)
				if is_instance_valid(dv3):
					if s.vehicle != dv3:
						dv3.request_enter(s)
					dv3.global_position = game.city.poi_pos("poi.warehouse") + Vector2(0, 40)
					dv3.speed = 0.0
					await _wait(1.5)
					var cp_step3 := int(Game.mission_state.get("checkpoint", {}).get("step", -1))
					if game.missions._defend_started and cp_step3 == game.missions.step_index:
						m03_defend_ok = true
					if not m03_defend_shot:
						m03_defend_shot = true
						await _shot("m03_defend")
					game.missions.debug_skip_defend()
					await _wait(0.5)
			"spray":
				# 喷漆段冻结警察生成并清场，避免测试被“刚部署的警察”打断。
				game.spawner.set_physics_process(false)
				for round2 in 2:
					for cop in get_tree().get_nodes_in_group("faction_cop"):
						if is_instance_valid(cop):
							cop.queue_free()
					await _wait(0.25)
				for pc in game.spawner.police_cars.duplicate():
					if is_instance_valid(pc):
						pc.queue_free()
				game.spawner.police_cars.clear()
				await _wait(0.2)
				var dv5: Vehicle = game.missions._vehicle_map.get("target", null)
				if is_instance_valid(dv5):
					dv5.global_position = game.city.poi_pos("poi.garage") + Vector2(220, 0)
					await _wait(0.25)
				if s.vehicle != null:
					s.vehicle.request_exit()
					await _wait(0.3)
				var sv3: Vehicle = game.missions._vehicle_map.get("target", null)
				if is_instance_valid(sv3):
					s.global_position = sv3.global_position + Vector2(60, 0)
					var w_before_spray := Game.wanted
					Input.action_press("interact")
					await _wait(2.5)
					Input.action_release("interact")
					m03_spray_ok = w_before_spray == 2 and Game.wanted == 0
					await _wait(0.3)
				game.spawner.set_physics_process(true)
			"vehicle_arrive":
				var tv3: Vehicle = game.missions._vehicle_map.get("target", null)
				if is_instance_valid(tv3):
					if s.vehicle != tv3:
						s.global_position = tv3.global_position + Vector2(0, 40)
						tv3.request_enter(s)
					tv3.global_position = game.city.poi_pos("poi.garage")
					tv3.speed = 0.0
		await _wait(0.4)
	await _wait(1.2)
	if game.hud.dialog_panel.visible:
		game.hud.hide_dialog()
	var m03_done: bool = (Game.mission_state.get("completed", []) as Array).has("main_03")
	var m04_ok: bool = not game.missions.available_for("poi.cafe").is_empty()
	var rev_ok: bool = int(Data.mission_by_id("main_03").get("revision", 0)) == 2
	var money_ok: bool = Game.money == money_before + 1200
	var armor_ok: bool = absf(Game.armor - 50.0) < 0.01
	var idx_ok: bool = int(Game.mission_state.get("main_index", 0)) == 3
	_check(s3_stars == 2 and m03_defend_ok and m03_spray_ok and m03_done and m04_ok \
		and rev_ok and money_ok and armor_ok and idx_ok, "m03_full_playthrough")
	print("[M03] stars=%d defend=%s spray=%s done=%s m04=%s rev=%s money=%d/%d armor=%.1f idx=%d state=%s step=%d" % [
		s3_stars, m03_defend_ok, m03_spray_ok, m03_done, m04_ok, rev_ok, Game.money, money_before + 1200,
		Game.armor, int(Game.mission_state.get("main_index", 0)), game.missions.state,
		game.missions.step_index])
	await _shot("m03_done")

	# ---- 40 码头 tile 抽查
	if game.hud.result_panel.visible:
		game.hud.close_result()
	if s.vehicle != null:
		s.vehicle.request_exit()
	s.global_position = game.city.poi_pos("poi.warehouse") + Vector2(0, 200)
	await _wait(1.2)
	await _shot("docks_tile")

	# ---- 41 空槽文案
	Game.delete_save(3)
	game._open_pause()
	game.pause_menu._open_slots("load")
	await _wait(0.5)
	await _shot("empty_slot")
	game.pause_menu.slots.visible = false
	game.pause_menu._slots_dim.visible = false
	game.pause_menu.panel.visible = true
	game._resume()
	await _wait(0.2)

	# ================================================================ v0.1.4 新增项 56~64
	await _reset_modals(game)

	# ---- 56 模态栈 8 组合 + 2 补充
	var ok56 := true
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and Game.top_modal() == "pause" and game.pause_menu.visible \
		and get_tree().paused and Game.modal_depth() == 1
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and Game.top_modal() == "" and Game.modal_depth() == 0 \
		and not get_tree().paused and not game.pause_menu.visible
	# 暂停 + M：不打开地图
	await _esc_key()
	await _wait(0.2)
	await _key_action("map")
	await _wait(0.2)
	ok56 = ok56 and not game.hud.map_open and Game.top_modal() == "pause" and Game.modal_depth() == 1
	await _shot("modal_pause_map_blocked")
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and Game.modal_depth() == 0 and not get_tree().paused
	# 地图 + Esc
	await _key_action("map")
	await _wait(0.25)
	ok56 = ok56 and game.hud.map_open and Game.top_modal() == "map" and get_tree().paused
	await _shot("modal_map_esc")
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and not game.hud.map_open and Game.modal_depth() == 0 and not get_tree().paused
	# 地图 + M
	await _key_action("map")
	await _wait(0.2)
	await _key_action("map")
	await _wait(0.2)
	ok56 = ok56 and not game.hud.map_open and Game.modal_depth() == 0
	# 商店 + Esc
	game.hud.open_shop("poi.gunshop")
	await _wait(0.25)
	ok56 = ok56 and game.hud.shop_panel.visible and Game.top_modal() == "shop" and get_tree().paused
	await _shot("modal_shop_esc")
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and not game.hud.shop_panel.visible and Game.modal_depth() == 0 \
		and not get_tree().paused
	# 对话 + Esc：不接取、不执行回调
	var dialog_cb := {"n": 0}
	game.hud.show_dialog(["npc.mika|dlg.m03.intro.01"],
		func() -> void: dialog_cb["n"] = int(dialog_cb["n"]) + 1)
	await _wait(0.2)
	ok56 = ok56 and game.hud.dialog_panel.visible and Game.top_modal() == "dialog"
	await _shot("modal_dialog_esc")
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and not game.hud.dialog_panel.visible and Game.modal_depth() == 0 \
		and int(dialog_cb["n"]) == 0
	# 任务列表 + Esc
	game.hud.show_mission_list("poi.garage", game.missions.available_for("poi.garage"))
	await _wait(0.2)
	ok56 = ok56 and game.hud.list_panel.visible and Game.top_modal() == "mission_list"
	await _shot("modal_list_esc")
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and not game.hud.list_panel.visible and Game.modal_depth() == 0
	# 帮助 + Esc
	await _key_action("help")
	await _wait(0.25)
	ok56 = ok56 and game.hud._show_help and Game.top_modal() == "help"
	await _shot("modal_help_esc")
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and not game.hud._show_help and Game.modal_depth() == 0
	# 结果 + Esc：不暂停世界
	game.hud.show_mission_failed("mission.m03.title", "timeout", true, "poi.garage")
	await _wait(0.25)
	ok56 = ok56 and Game.top_modal() == "result" and not get_tree().paused \
		and game.hud.result_panel.visible
	await _shot("modal_result_esc")
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and not game.hud.result_panel.visible and Game.modal_depth() == 0 \
		and not get_tree().paused
	# 强制 pause + map：LIFO
	Game.push_ui("pause")
	game.pause_menu.visible = true
	Game.push_ui("map")
	game.hud.map_open = true
	await _wait(0.2)
	ok56 = ok56 and Game.modal_depth() == 2 and get_tree().paused and Game.top_modal() == "map"
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and Game.top_modal() == "pause" and get_tree().paused \
		and Game.modal_depth() == 1 and not game.hud.map_open
	await _shot("modal_lifo_after_first_esc")
	await _esc_key()
	await _wait(0.25)
	ok56 = ok56 and Game.modal_depth() == 0 and not get_tree().paused \
		and not game.pause_menu.visible and Game.ui_open == Game.ui_stack.size()
	_check(ok56, "modal_stack_esc")

	# ---- 57 LIFO 与暂停范围
	await _reset_modals(game)
	Game.push_ui("pause")
	game.pause_menu.visible = true
	Game.push_ui("map")
	game.hud.map_open = true
	var d0 := Game.modal_depth()
	await _esc_key()
	await _wait(0.2)
	var lifo_a := Game.top_modal() == "pause" and get_tree().paused and Game.modal_depth() == d0 - 1
	await _esc_key()
	await _wait(0.2)
	var lifo_b := Game.modal_depth() == 0 and not get_tree().paused \
		and Game.ui_open == Game.ui_stack.size()
	game.pause_menu.visible = false
	_check(d0 == 2 and lifo_a and lifo_b, "modal_lifo_pause_scope")

	# ---- 58 双 Esc 幂等
	await _reset_modals(game)
	Game.push_ui("help")
	game.hud._show_help = true
	Game.push_ui("result")
	game.hud.result_panel.visible = true
	game.hud._result_persistent = true
	var e1 := InputEventAction.new()
	e1.action = "pause"
	e1.pressed = true
	var e2 := InputEventAction.new()
	e2.action = "pause"
	e2.pressed = true
	get_viewport().push_input(e1)
	get_viewport().push_input(e2)
	await get_tree().process_frame
	var idem_ok: bool = Game.modal_depth() == 0 and not game.hud.result_panel.visible \
		and not game.hud._show_help and not get_tree().paused
	# 重复关闭同一面板不影响其他层
	Game.push_ui("help")
	game.hud._show_help = true
	Game.push_ui("result")
	game.hud.result_panel.visible = true
	game.hud._result_persistent = true
	game.hud.close_shop()
	game.hud.close_shop()
	var idem_keep := Game.modal_depth() == 2
	game.hud.close_result()
	var idem_d1 := Game.modal_depth()
	game.hud.close_result()
	var idem_d2 := Game.modal_depth()
	game.hud.close_help()
	idem_ok = idem_ok and idem_keep and idem_d1 == 1 and idem_d2 == 1 \
		and Game.modal_depth() == 0 and Game.ui_open == Game.ui_stack.size()
	_check(idem_ok, "modal_idempotent_double_esc")

	# ---- 59 M03 完整 60 s × 3 波（不跳过）
	await _reset_modals(game)
	if game.missions.has_active():
		game.missions.abandon()
		await _wait(0.3)
	Game.mission_state["completed"] = ["main_01", "main_02"]
	Game.mission_state["main_index"] = 2
	Game.money = 10000
	Game.armor = 0.0
	Game.set_wanted(0)
	Game.protection_t = 0.0
	Game.health = 100.0
	game.missions.begin(Data.mission_by_id("main_03"), 0)
	await _wait(0.5)
	var guard_live := 0
	while game.missions.has_active() and game.missions.step_index < 3 and guard_live < 40:
		guard_live += 1
		var steps_l: Array = game.missions.active_mission.get("steps", [])
		if game.missions.step_index >= steps_l.size():
			break
		var stl: Dictionary = steps_l[game.missions.step_index]
		match str(stl.get("type", "")):
			"dialogue":
				for i in 10:
					if game.hud.dialog_panel.visible:
						game.hud.advance_dialog()
						await _wait(0.16)
					else:
						break
			"goto":
				s.global_position = game.missions.current_target_pos() + Vector2(0, 20)
			"carjack":
				var cl: Vehicle = game.missions._vehicle_map.get("target", null)
				if is_instance_valid(cl):
					s.global_position = cl.global_position + Vector2(0, 40)
					cl.request_enter(s)
		await _wait(0.35)
	var dl: Vehicle = game.missions._vehicle_map.get("target", null)
	if is_instance_valid(dl):
		if s.vehicle != dl:
			s.global_position = dl.global_position + Vector2(0, 40)
			dl.request_enter(s)
			await _wait(0.4)
		dl.global_position = game.city.poi_pos("poi.warehouse") + Vector2(0, 40)
		dl.speed = 0.0
	await _wait(0.2)
	for i in 30:
		if game.missions._defend_started:
			break
		await _wait(0.1)
	var peak_alive := 0
	var nan_bad := false
	var wave_shots := [false, false, false]
	var live_guard := 0
	while game.missions.has_active() and game.missions.step_index == 3 and live_guard < 360:
		live_guard += 1
		Game.protection_t = 120.0
		Game.health = 100.0
		if is_instance_valid(dl):
			dl.health = dl.max_health
		var alive := 0
		for e in game.missions._enemies:
			if is_instance_valid(e) and not (e as Pedestrian).dead:
				alive += 1
				var ep: Vector2 = (e as Pedestrian).global_position
				if is_nan(ep.x) or is_nan(ep.y):
					nan_bad = true
		peak_alive = maxi(peak_alive, alive)
		var dt: float = float(game.missions._defend_t)
		if dt >= 1.5 and not wave_shots[0]:
			wave_shots[0] = true
			await _shot("m03_wave1")
		if dt >= 21.0 and not wave_shots[1]:
			wave_shots[1] = true
			await _shot("m03_wave2")
		if dt >= 41.0 and not wave_shots[2]:
			wave_shots[2] = true
			await _shot("m03_wave3")
		await _wait(0.2)
	var wlog: Array = game.missions.defend_wave_log
	var live_waves := wlog.size() == 3 \
		and absf(float((wlog[0] as Dictionary).get("t", -1.0)) - 0.0) <= 1.0 \
		and absf(float((wlog[1] as Dictionary).get("t", -1.0)) - 20.0) <= 1.5 \
		and absf(float((wlog[2] as Dictionary).get("t", -1.0)) - 40.0) <= 1.5
	var live_spawn: bool = game.missions.defend_spawn_count == 9
	var live_cp := int(Game.mission_state.get("checkpoint", {}).get("step", -1)) == 3
	print("[M03-LIVE] scripted, difficulty not evaluated; waves=%d spawn=%d peak=%d retreat=%d cp=%s state=%s step=%d" % [
		wlog.size(), game.missions.defend_spawn_count, peak_alive, game.missions.defend_retreat_count,
		str(live_cp), game.missions.state, game.missions.step_index])
	# 喷漆 → 交付 → 奖励
	var live_spray := false
	if game.missions.step_index == 4:
		game.spawner.set_physics_process(false)
		for round2 in 2:
			for cop in get_tree().get_nodes_in_group("faction_cop"):
				if is_instance_valid(cop):
					cop.queue_free()
			await _wait(0.25)
		for pc in game.spawner.police_cars.duplicate():
			if is_instance_valid(pc):
				pc.queue_free()
		game.spawner.police_cars.clear()
		if is_instance_valid(dl):
			dl.global_position = game.city.poi_pos("poi.garage") + Vector2(220, 0)
		await _wait(0.25)
		if s.vehicle != null:
			s.vehicle.request_exit()
			await _wait(0.3)
		if is_instance_valid(dl):
			s.global_position = dl.global_position + Vector2(60, 0)
			var wb := Game.wanted
			Input.action_press("interact")
			await _wait(2.5)
			Input.action_release("interact")
			live_spray = wb == 2 and Game.wanted == 0
		game.spawner.set_physics_process(true)
	if is_instance_valid(dl):
		if s.vehicle != dl:
			s.global_position = dl.global_position + Vector2(0, 40)
			dl.request_enter(s)
		dl.global_position = game.city.poi_pos("poi.garage")
		dl.speed = 0.0
	for i in 60:
		if not game.missions.has_active():
			break
		await _wait(0.1)
	await _wait(1.0)
	if game.hud.dialog_panel.visible:
		game.hud.hide_dialog()
	var live_done: bool = (Game.mission_state.get("completed", []) as Array).has("main_03")
	_check(live_waves and live_spawn and peak_alive <= 6 and not nan_bad and live_cp \
		and live_spray and live_done and Game.money == 11200 \
		and absf(Game.armor - 50.0) < 0.5 and int(Game.mission_state.get("main_index", 0)) == 3,
		"m03_defend_live")
	if game.hud.result_panel.visible:
		game.hud.close_result()
	await _wait(0.2)

	# ---- 60 M03 旧档 revision 迁移
	if game.missions.has_active():
		game.missions.abandon()
	var rev_txt := Loc.t("mission.revision_reset")
	var rev_n0: int = Game.notify_count(rev_txt)
	var ms_a := {"main_index": 2, "completed": [], "active": "main_03", "step": 1,
		"progress": {}, "failed": [], "cooldowns": {}, "auto_started": true,
		"tutorial_seen": {}, "checkpoint": {}, "slot_cooldowns": {}}
	_write_save_state(3, ms_a)
	Game.load_game(3)
	main._reload_game()
	await _wait(2.9)
	game = main.game
	s = game.player
	var rev_n1: int = Game.notify_count(rev_txt)
	var mig_a: bool = str(Game.mission_state.get("active", "")) == "" and rev_n1 - rev_n0 == 1 \
		and not game.missions.available_for("poi.garage").is_empty() \
		and int(Game.mission_state.get("main_index", 0)) == 2 and Game.money == 1000
	await _shot("m03_migration")
	await _wait(1.4)
	var ms_b := {"main_index": 2, "completed": ["main_03"], "active": "", "step": 0,
		"progress": {}, "failed": [], "cooldowns": {}, "auto_started": true,
		"tutorial_seen": {}, "checkpoint": {}, "slot_cooldowns": {}}
	_write_save_state(3, ms_b, "码头火并")
	Game.load_game(3)
	var sum_title := Loc.save_mission_title((Game.save_info(3) as Dictionary).get("meta", {}))
	var mig_b: bool = int(Game.mission_state.get("main_index", 0)) == 3 and Game.money == 1000 \
		and absf(Game.armor) < 0.01 and not game.missions.available_for("poi.cafe").is_empty() \
		and sum_title == "码头火并"
	var ms_c := {"main_index": 2, "completed": ["main_01"], "active": "", "step": 0,
		"progress": {}, "failed": ["main_03"], "cooldowns": {}, "auto_started": true,
		"tutorial_seen": {}, "checkpoint": {}, "slot_cooldowns": {}}
	_write_save_state(3, ms_c)
	Game.load_game(3)
	var mig_failed_kept: bool = (Game.mission_state.get("failed", []) as Array).has("main_03")
	game.missions.begin(Data.mission_by_id("main_03"), 0)
	await _wait(0.2)
	var mig_failed_cleared: bool = not (Game.mission_state.get("failed", []) as Array).has("main_03")
	game.hud.hide_dialog()
	game.missions.abandon()
	await _wait(0.2)
	var ms_d := {"main_index": 2, "completed": ["main_01", "main_02"], "active": "main_03",
		"step": 3, "progress": {}, "failed": [], "cooldowns": {}, "auto_started": true,
		"tutorial_seen": {}, "checkpoint": {"step": 3},
		"mission_revision": {"main_03": 2}, "slot_cooldowns": {}}
	_write_save_state(3, ms_d)
	Game.load_game(3)
	var mig_d := str(Game.mission_state.get("active", "")) == "main_03" \
		and str(Game.mission_state.get("revision_reset", "")) == ""
	print("[M03-MIGRATION] a=%s b=%s kept=%s cleared=%s d=%s title=%s" % [
		str(mig_a), str(mig_b), str(mig_failed_kept), str(mig_failed_cleared), str(mig_d), sum_title])
	_check(mig_a and mig_b and mig_failed_kept and mig_failed_cleared and mig_d,
		"m03_revision_migration")

	# ---- 61 被捕警察停火
	await _reset_modals(game)
	Game.set_wanted(1)
	Game.money = 1000
	Game.health = 100.0
	Game.armor = 0.0
	Game.protection_t = 0.0
	Game.player_dead = false
	if s.vehicle != null:
		s.vehicle.request_exit()
		await _wait(0.3)
	if not game.city.ped_points.is_empty():
		s.global_position = game.city.ped_points[0]
		await _wait(0.3)
	var cop: Pedestrian = game.spawner.spawn_cop(s.global_position + Vector2(24, 0))
	await _wait(0.4)
	game._begin_arrest()
	await _wait(0.3)
	var fired1 := cop.debug_try_shoot() if is_instance_valid(cop) else true
	var hp_hold := Game.health
	await _wait(0.9)
	var fired2 := cop.debug_try_shoot() if is_instance_valid(cop) else true
	var stop_ok := not fired1 and not fired2 and Game.health == hp_hold \
		and not s.dead and not Game.player_dead and Game.arresting
	await _wait(2.2)
	var released: bool = not Game.arresting and not game._arresting and Game.wanted == 0
	# 释放后玩家被送到警局，原警察留在原地；重新在玩家身边生成一名警察验证恢复射击。
	if is_instance_valid(cop):
		cop.queue_free()
	var cop2: Pedestrian = game.spawner.spawn_cop(s.global_position + Vector2(24, 0))
	await _wait(0.3)
	var fired3 := cop2.debug_try_shoot() if is_instance_valid(cop2) else false
	Game.set_wanted(3)
	game._on_surrender()
	await _wait(0.25)
	var hold_resist: bool = not game._arresting and Game.wanted >= 3
	Game.set_wanted(0)
	if is_instance_valid(cop2):
		cop2.queue_free()
	await _wait(0.2)
	print("[ARREST-FIRE] fired=%s/%s released=%s recover=%s resist=%s hp=%.1f" % [
		str(fired1), str(fired2), str(released), str(fired3), str(hold_resist), Game.health])
	_check(stop_ok and released and fired3 and hold_resist, "arrest_police_hold_fire")

	# ---- 62 夜间状态型断言
	await _reset_modals(game)
	game.daynight.hour = 23.5
	game.daynight._apply()
	await _wait(0.4)
	var nf_night := Game.night_factor
	var lift := s.sprite.self_modulate.r
	var rim_a := s._rim.modulate.a if s._rim.visible else 0.0
	var ground_lift: float = game.builder.ground.modulate.r
	var night_ok: bool = nf_night >= 0.9 and lift > 1.0 and lift <= 1.18 \
		and s._rim.visible and rim_a >= 0.25 and rim_a <= 0.40 and ground_lift > 1.0
	await _shot("night_contrast")
	game.daynight.hour = 12.0
	game.daynight._apply()
	await _wait(0.4)
	var day_ok := Game.night_factor <= 0.1 and s.sprite.self_modulate == Color.WHITE \
		and not s._rim.visible and absf(game.builder.ground.modulate.r - 1.0) < 0.03
	game.daynight.hour = 19.5
	game.daynight._apply()
	await _wait(0.15)
	var nf_t1 := Game.night_factor
	game.daynight.hour = 20.5
	game.daynight._apply()
	await _wait(0.15)
	var nf_t2 := Game.night_factor
	var trans_ok := nf_t1 > 0.1 and nf_t1 < 0.9 and nf_t2 > nf_t1
	game.daynight.hour = 19.5
	game.daynight._apply()
	print("[NIGHT] nf=%.2f lift=%.2f rim=%.2f ground=%.2f day_ok=%s trans=%.2f/%.2f" % [
		nf_night, lift, rim_a, ground_lift, str(day_ok), nf_t1, nf_t2])
	_check(night_ok and day_ok and trans_ok, "night_contrast_state")

	# ---- 63/64 QA Autopilot：F1~F7 / F8~F10（scripted）
	var ap = preload("res://scripts/test/qa_autopilot.gd").new()
	ap.name = "QaAutopilotSmoke"
	add_child(ap)
	ap.attach(main)
	ap.shot_cb = Callable(self, "_shot")
	var r63 := true
	for id in ["F1", "F2", "F3", "F4", "F5", "F6", "F7"]:
		r63 = (await ap.run_flow(id)) and r63
	_check(r63, "qa_input_menu_flow")
	var r64 := true
	for id in ["F8", "F9", "F10"]:
		r64 = (await ap.run_flow(id)) and r64
	_check(r64, "qa_input_m03_flow")
	ap.queue_free()
	# QA 输入 F5 会读档重载世界：后续新用例必须重新取当前实例，避免引用已释放对象。
	await _wait(0.8)
	game = main.game
	s = game.player
	await _wait(0.2)

	await _run_isolation_checks(game, s)
	await _run_vehicle_checks(game, s)
	game = main.game
	s = game.player
	await _wait(0.3)
	await _run_indoor_checks(game, s)
	await _run_m04_whitebox_checks(game, s)
	await _run_m03_cleanup_checks(game, s)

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


# ------------------------------------------------------------------ 模态/Esc 注入
func _esc_key() -> void:
	var ev := InputEventAction.new()
	ev.action = "pause"
	ev.pressed = true
	get_viewport().push_input(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = "pause"
	up.pressed = false
	get_viewport().push_input(up)
	await get_tree().process_frame


func _key_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	get_viewport().push_input(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	get_viewport().push_input(up)
	await get_tree().process_frame


## 清空模态栈与遮罩，保证新用例从零开始（只用于测试收尾段）。
func _reset_modals(g) -> void:
	g.hud._show_help = false
	g.hud.map_open = false
	g.hud.close_shop()
	g.hud.close_mission_list()
	g.hud.hide_dialog()
	g.hud.close_result()
	g.pause_menu.visible = false
	g.pause_menu.panel.visible = true
	Game.ui_stack.clear()
	Game._sync_modal(true)
	Game.player_dead = false
	Game.arresting = false
	g._arresting = false
	g._dead = false
	get_tree().paused = false
	await get_tree().process_frame


## 构造存档：写入 wrapper 后替换 mission_state/金钱/护甲并重算校验和。
func _write_save_state(slot: int, ms: Dictionary, title: String = "") -> void:
	Game.money = 3000
	Game.save_game(slot)
	var d: Dictionary = Game._read_json(Game.save_path(slot))
	var payload: Dictionary = d.get("payload", {})
	payload["mission_state"] = ms
	payload["money"] = 1000
	payload["armor"] = 0.0
	d["payload"] = payload
	if title != "":
		var meta: Dictionary = d.get("meta", {})
		var summary: Dictionary = meta.get("summary", {})
		summary["mission_title"] = title
		summary["mission_title_key"] = ""
		meta["summary"] = summary
		d["meta"] = meta
	d["checksum"] = Game._checksum(payload)
	var f := FileAccess.open(Game.save_path(slot), FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()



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


# ------------------------------------------------------------------ 65/66 隔离与门禁
func _run_isolation_checks(game, s: Player) -> void:
	var iso_ok: bool = Qa.test_mode and Qa.root_abs != "" \
		and DirAccess.dir_exists_absolute(Qa.root_abs) \
		and Game.save_path(3).begins_with(Qa.root_abs) \
		and Game.save_path(3).get_file() == "qa_save_3.json" \
		and Cfg.settings_path.begins_with(Qa.root_abs) \
		and Qa.shots_dir().begins_with(Qa.root_abs) \
		and Qa.logs_dir().begins_with(Qa.root_abs) \
		and Game.save_path(3) != "user://save_3.json" \
		and not DirAccess.dir_exists_absolute("res://build/shots-v0.1.5")
	Game.save_game(3)
	var written := FileAccess.get_file_as_string(Game.save_path(3))
	Game.delete_save(3)
	var del_ok: bool = written.length() > 0 and not FileAccess.file_exists(Game.save_path(3))
	await _shot("qa_root_tree")
	_check(iso_ok and del_ok, "qa_isolation_paths")

	var gate_ok: bool = Qa.gate_exit_code(["--smoke"], true, false) == 2 \
		and Qa.gate_exit_code(["--qa-input"], true, false) == 2 \
		and Qa.gate_exit_code(["--smoke"], true, true) == 0 \
		and Qa.gate_exit_code(["--smoke"], false, false) == 0 \
		and Qa.gate_exit_code([], true, false) == 0 \
		and Qa.test_mode
	await _shot("release_gate")
	_check(gate_ok, "qa_release_gate_sim")


# ------------------------------------------------------------------ 67 4 车接入
func _run_vehicle_checks(game, s: Player) -> void:
	var vok := true
	var base: Vector2 = game.city.nearest_road_point(s.global_position) + Vector2(0, 220)
	for vid in ["van", "suv", "gang", "tow"]:
		var spec: Dictionary = Data.vehicle(vid)
		vok = vok and str(spec.get("sprite", "")).contains("/kit/vehicles/")
		vok = vok and int(spec.get("sprite_rotation_deg", 0)) == -90
		var sz: Array = spec.get("collision_size", [])
		vok = vok and sz.size() == 2 and int(sz[0]) == 22
		var cars: Array = []
		for k in 4:
			cars.append(game.spawner.spawn_vehicle(vid,
				base + Vector2(-180 + k * 120, 0), float(k) * PI * 0.5))
		await _wait(0.3)
		for v in cars:
			var car := v as Vehicle
			var q := car.visual_angle() / (PI * 0.5)
			vok = vok and absf(q - roundf(q)) < 0.02
			vok = vok and car.sprite.texture != null
			vok = vok and car.get_exit_position().distance_to(car.global_position) > 18.0
		await _shot("%s_rotations" % vid)
		for v in cars:
			if is_instance_valid(v):
				v.queue_free()
		await _wait(0.15)
	# 旧图回退：新图缺失 → legacy 可用；两者都缺失 → 空且只记录一次
	var fb: Texture2D = Vehicle.resolve_texture_for(
		{"sprite": "res://missing_new.png", "legacy_sprite": "res://assets/art/car_van.png"}, "van")
	var fb_none: Texture2D = Vehicle.resolve_texture_for(
		{"sprite": "res://missing_new.png", "legacy_sprite": "res://missing_old.png"}, "van")
	vok = vok and fb != null and fb_none == null
	# 交通：gang/tow 不进普通交通
	var gang_traffic := false
	var tow_traffic := false
	for i in 240:
		var t: String = game.spawner._pick_traffic_type()
		if t == "gang":
			gang_traffic = true
		elif t == "tow":
			tow_traffic = true
	vok = vok and not gang_traffic and not tow_traffic
	var wall_car: Vehicle = game.spawner.spawn_vehicle("van", base + Vector2(0, 160), 0.0)
	await _wait(0.2)
	await _shot("vehicle_collision")
	if is_instance_valid(wall_car):
		wall_car.queue_free()
	await _wait(0.15)
	# 4 车存读档（槽 2）：车型/位置/朝向/血量逐车验证（复验 P3）。
	var vids := ["van", "suv", "gang", "tow"]
	for k in vids.size():
		var vid: String = vids[k]
		var road: Vector2 = game.city.nearest_road_point(s.global_position) + Vector2(60 + k * 40, 90 + k * 40)
		var car3: Vehicle = game.spawner.spawn_vehicle(vid, road, 0.6 + float(k) * 0.2)
		s.global_position = car3.global_position + Vector2(0, 52)
		car3.request_enter(s)
		await _wait(0.5)
		var want_pos := car3.global_position
		var want_rot := car3.rotation
		var want_hp := car3.health
		var saved: bool = Game.save_game(2)
		Game.load_game(2)
		game = await _reload_game_wait(game)
		s = game.player
		var got: Vehicle = s.vehicle
		var rot_ok: bool = got != null and absf(angle_difference(got.rotation, want_rot)) < 0.35
		var car_ok: bool = saved and got != null and got.type_id == vid \
			and got.global_position.distance_to(want_pos) < 160.0 and rot_ok \
			and absf(got.health - want_hp) < 1.0
		vok = vok and car_ok
		print("[VEH-SAVE] id=%s ok=%s type=%s pos_d=%.1f" % [
			vid, str(car_ok), str(got.type_id) if got else "-",
			got.global_position.distance_to(want_pos) if got else -1.0])
		if got != null:
			got.request_exit()
			await _wait(0.5)
	print("[VEHICLES] ok=%s gang_traffic=%s tow_traffic=%s fallback=%s" % [
		str(vok), str(gang_traffic), str(tow_traffic), str(fb != null)])
	_check(vok, "vehicle_assets_4")


## 读档重载并等到新世界可用（供 4 车/后续用例刷新实例）。
func _reload_game_wait(old_game) -> Node:
	main._reload_game()
	for i in 150:
		await _wait(0.1)
		if main.game != null and main.game != old_game and not Game.loading:
			break
	await _wait(0.8)
	return main.game


# ------------------------------------------------------------------ 68 安全屋室内样板
func _run_indoor_checks(game, s: Player) -> void:
	if game.missions.has_active():
		game.missions.abandon()
		await _wait(0.3)
	Game.set_wanted(0)
	Game.start_protection(900.0)
	Game.health = 100.0
	var t_before := Game.time_of_day
	var mi_before := int(Game.mission_state.get("main_index", 0))
	s.global_position = game.city.poi_pos("poi.safehouse_start") + Vector2(0, 70)
	await _wait(0.5)
	Input.action_press("interact")
	await _wait(0.12)
	Input.action_release("interact")
	await _wait(1.3)
	var entered: bool = str(Game.indoor.get("id", "")) == "safehouse_start"
	await _shot("indoor_enter")
	# 实包回归（复验 P1）：索引必须在 pck 内、房间必须真的画出瓦片、截图不能全黑。
	var idx_ok := FileAccess.file_exists("res://assets/art/kit/tiles/interior_tileset.index.txt")
	var cells_ok: bool = game.interior._floor.get_used_cells().size() >= 96 \
		and game.interior._props.get_used_cells().size() >= 20
	var shot_ok := _not_black(0.5)
	var camera_ok: bool = game.player.camera.limit_left > 10000 and not game.spawner.is_processing()
	var map_ok: bool = game.hud.indoor_rect.size.x > 0.0
	var r: Rect2 = game.interior.room_rect
	s.global_position = Vector2(r.position.x + 44.0, r.position.y + 120.0)
	await _wait(0.25)
	Input.action_press("move_left")
	await _wait(0.7)
	Input.action_release("move_left")
	await _wait(0.2)
	var wall_ok: bool = s.global_position.x >= r.position.x + 10.0
	s.global_position = game.interior.bed_pos + Vector2(0, 40)
	await _wait(0.3)
	Input.action_press("interact")
	await _wait(0.12)
	Input.action_release("interact")
	await _wait(0.5)
	var bed_ok: bool = game.pause_menu.visible and game.pause_menu.slots.visible
	var saved := Game.save_game(1)
	var ind_saved := false
	if saved:
		var d: Dictionary = Game._read_json(Game.save_path(1))
		var payload: Dictionary = d.get("payload", {})
		ind_saved = payload.has("indoor")
	game.pause_menu.slots.visible = false
	game.pause_menu._slots_dim.visible = false
	game.pause_menu.panel.visible = true
	game._resume()
	await _wait(0.3)
	await _shot("indoor_room")
	Game.indoor = {}
	Game.load_game(1)
	var load_indoor: bool = str(Game.indoor.get("id", "")) == "safehouse_start"
	game._apply_pending_indoor()
	await _wait(0.3)
	var bed_restore: bool = s.global_position.distance_to(game.interior.bed_pos) < 120.0
	s.global_position = game.interior.door_pos + Vector2(0, -28)
	await _wait(0.3)
	Input.action_press("interact")
	await _wait(0.12)
	Input.action_release("interact")
	await _wait(0.8)
	var out_ok: bool = Game.indoor.is_empty() and game.player.camera.limit_left == 0 \
		and game.spawner.is_processing() and get_tree().get_nodes_in_group("player").size() == 1
	var state_ok: bool = absf(Game.time_of_day - t_before) < 1.0 \
		and int(Game.mission_state.get("main_index", 0)) == mi_before
	await _shot("indoor_exit")
	print("[INDOOR] in=%s cam=%s map=%s wall=%s bed=%s saved=%s load=%s out=%s state=%s idx=%s cells=%s shot=%s" % [
		str(entered), str(camera_ok), str(map_ok), str(wall_ok), str(bed_ok),
		str(ind_saved), str(load_indoor), str(out_ok), str(state_ok), str(idx_ok),
		str(cells_ok), str(shot_ok)])
	_check(entered and camera_ok and map_ok and wall_ok and bed_ok and ind_saved \
		and load_indoor and bed_restore and out_ok and state_ok and idx_ok and cells_ok \
		and shot_ok, "indoor_safehouse_sample")


# ------------------------------------------------------------------ 69 M04 白盒
func _run_m04_whitebox_checks(game, s: Player) -> void:
	if game.missions.has_active():
		game.missions.abandon()
		await _wait(0.3)
	Game.mission_state["main_index"] = 3
	Game.mission_state["completed"] = ["main_01", "main_02", "main_03"]
	Game.set_wanted(0)
	Game.start_protection(900.0)
	Game.health = 100.0
	Game.money = 5000
	Game.armor = 0.0
	var avail_debug := false
	for m in game.missions.available_for("poi.garage"):
		if str((m as Dictionary).get("id", "")) == "main_04_wb":
			avail_debug = true
	Qa.test_mode = false
	var hidden_normal := true
	for m in game.missions.available_for("poi.garage"):
		if str((m as Dictionary).get("id", "")) == "main_04_wb":
			hidden_normal = false
	Qa.test_mode = true
	var m4 := Data.mission_by_id("main_04_wb")
	game.missions.begin(m4, 0)
	await _wait(0.5)
	for i in 4:
		if not game.hud.dialog_panel.visible:
			break
		game.hud.advance_dialog()
		await _wait(0.2)
	s.global_position = game.city.poi_pos("poi.warehouse")
	await _wait(0.6)
	await _shot("m04_whitebox_start")
	for i in 25:
		if game.missions._defend_started:
			break
		await _wait(0.1)
	var peak: int = game.missions._defend_alive()
	game.missions._defend_t = 19.7
	await _wait(0.4)
	peak = maxi(peak, game.missions._defend_alive())
	await _shot("m04_whitebox_waves")
	game.missions._defend_t = 44.9
	var guard := 0
	while game.missions.step_index == 2 and guard < 80:
		guard += 1
		peak = maxi(peak, game.missions._defend_alive())
		await _wait(0.1)
	var waves: int = game.missions.defend_wave_log.size()
	var spawn: int = game.missions.defend_spawn_count
	var cp_step := int(Game.mission_state.get("checkpoint", {}).get("step", -1))
	var cp_ok := cp_step >= 2
	var money0 := Game.money
	var ammo0 := int((Game.weapons.get("pistol", {}) as Dictionary).get("reserve", 0))
	s.global_position = game.city.poi_pos("poi.warehouse") + Vector2(0, 30)
	await _wait(0.3)
	Input.action_press("interact")
	await _wait(1.9)
	Input.action_release("interact")
	await _wait(0.4)
	var stars_ok := Game.wanted == 2
	Game.set_wanted(0)
	await _wait(0.5)
	s.global_position = game.city.poi_pos("poi.garage")
	for i in 50:
		if not game.missions.has_active():
			break
		await _wait(0.1)
	await _wait(0.6)
	if game.hud.dialog_panel.visible:
		game.hud.hide_dialog()
	if game.hud.result_panel.visible:
		game.hud.close_result()
	var money_ok := Game.money == money0 + 1600
	var armor_ok := absf(Game.armor - 60.0) < 0.5
	var cap := int(Data.weapon("pistol").get("reserve_max", 300))
	var ammo_ok := int((Game.weapons.get("pistol", {}) as Dictionary).get("reserve", 0)) \
		== mini(cap, ammo0 + 36)
	var comp: Array = Game.mission_state.get("completed", [])
	var done_ok := comp.has("main_04_wb") and int(Game.mission_state.get("main_index", 0)) == 3
	var m05_locked := true
	for m in game.missions.available_for("poi.cafe"):
		if int((m as Dictionary).get("order", -1)) == 4:
			m05_locked = false
	print("[M04-WB] debug=%s hidden=%s steps=%d waves=%d spawn=%d peak=%d cp=%s stars=%s money=%s armor=%s ammo=%d->%d done=%s m05=%s" % [
		str(avail_debug), str(hidden_normal), game.missions.step_index, waves, spawn, peak,
		str(cp_ok), str(stars_ok), str(money_ok), str(armor_ok), ammo0,
		int((Game.weapons.get("pistol", {}) as Dictionary).get("reserve", 0)),
		str(done_ok), str(m05_locked)])
	_check(avail_debug and hidden_normal and waves == 2 and spawn == 8 and peak <= 6 and cp_ok \
		and stars_ok and money_ok and armor_ok and ammo_ok and done_ok and m05_locked, "m04_whitebox")


# ------------------------------------------------------------------ 70 延迟清理压力
func _run_m03_cleanup_checks(game, s: Player) -> void:
	if game.missions.has_active():
		game.missions.abandon()
		await _wait(0.3)
	Game.start_protection(900.0)
	Game.health = 100.0
	Game.mission_state["main_index"] = 2
	Game.mission_state["completed"] = ["main_01", "main_02"]
	var forced: bool = game.missions.debug_force_defend("main_03")
	await _wait(0.4)
	var peak: int = game.missions._defend_alive()
	game.missions._defend_t = 19.7
	await _wait(0.4)
	peak = maxi(peak, game.missions._defend_alive())
	game.missions._defend_t = 39.7
	await _wait(0.4)
	peak = maxi(peak, game.missions._defend_alive())
	await _shot("m03_cleanup_stress")
	game.missions._defend_t = 59.7
	var guard := 0
	while game.missions.step_index == 3 and guard < 40:
		guard += 1
		peak = maxi(peak, game.missions._defend_alive())
		await _wait(0.1)
	var waves: int = game.missions.defend_wave_log.size()
	var spawn: int = game.missions.defend_spawn_count
	var retreat: int = game.missions.defend_retreat_count
	var ok: bool = forced and waves == 3 and spawn == 9 and peak <= 6 and retreat <= 3 \
		and game.missions.step_index >= 4
	print("[M03-CLEANUP] forced=%s waves=%d spawn=%d peak=%d retreat=%d step=%d ok=%s" % [
		str(forced), waves, spawn, peak, retreat, game.missions.step_index, str(ok)])
	_check(ok, "m03_delayed_cleanup_stress")


# ------------------------------------------------------------------ 1440p 压测入口

func _run_m03_stress() -> void:
	main._start_new()
	await _wait(4.0)
	var g = main.game
	var s: Player = g.player
	Game.mission_state["completed"] = ["main_01", "main_02"]
	Game.mission_state["main_index"] = 2
	Game.money = 10000
	Game.armor = 0.0
	Game.set_wanted(0)
	Game.protection_t = 9999.0
	Game.health = 100.0
	g.missions.begin(Data.mission_by_id("main_03"), 0)
	await _wait(0.5)
	var guard := 0
	while g.missions.has_active() and g.missions.step_index < 3 and guard < 40:
		guard += 1
		var steps: Array = g.missions.active_mission.get("steps", [])
		if g.missions.step_index >= steps.size():
			break
		var st: Dictionary = steps[g.missions.step_index]
		match str(st.get("type", "")):
			"dialogue":
				for i in 10:
					if g.hud.dialog_panel.visible:
						g.hud.advance_dialog()
						await _wait(0.15)
					else:
						break
			"goto":
				s.global_position = g.missions.current_target_pos() + Vector2(0, 20)
			"carjack":
				var cl: Vehicle = g.missions._vehicle_map.get("target", null)
				if is_instance_valid(cl):
					s.global_position = cl.global_position + Vector2(0, 40)
					cl.request_enter(s)
		await _wait(0.3)
	var dl: Vehicle = g.missions._vehicle_map.get("target", null)
	if is_instance_valid(dl):
		if s.vehicle != dl:
			s.global_position = dl.global_position + Vector2(0, 40)
			dl.request_enter(s)
			await _wait(0.3)
		dl.global_position = g.city.poi_pos("poi.warehouse") + Vector2(0, 40)
		dl.speed = 0.0
	await _wait(0.2)
	for i in 30:
		if g.missions._defend_started:
			break
		await _wait(0.1)
	var peak := 0
	var guard2 := 0
	while g.missions.has_active() and g.missions.step_index == 3 and guard2 < 900:
		guard2 += 1
		Game.protection_t = 9999.0
		if is_instance_valid(dl):
			dl.health = dl.max_health
		var alive := 0
		for e in g.missions._enemies:
			if is_instance_valid(e) and not (e as Pedestrian).dead and not (e as Pedestrian).retiring:
				alive += 1
		peak = maxi(peak, alive)
		await _wait(0.15)
	var waves: int = g.missions.defend_wave_log.size()
	var spawn: int = g.missions.defend_spawn_count
	var retreat: int = g.missions.defend_retreat_count
	var cp_ok := int(Game.mission_state.get("checkpoint", {}).get("step", -1)) == 3
	var ok: bool = waves == 3 and spawn == 9 and peak <= 6 and retreat <= 3 and cp_ok \
		and g.missions.step_index >= 4
	print("[M03-STRESS] waves=%d spawn=%d peak=%d retreat=%d cp=%s step=%d result=%s" % [
		waves, spawn, peak, retreat, str(cp_ok), g.missions.step_index,
		"PASS" if ok else "FAIL"])
	Qa.append_log(_log_name, "[M03-STRESS] waves=%d spawn=%d peak=%d retreat=%d" % [
		waves, spawn, peak, retreat])
	await _wait(0.2)
	get_tree().quit(0 if ok else 1)


func _finish() -> void:
	print("[SMOKE] failures=", _fails.size())
	if _fails.is_empty():
		print("[SMOKE] ALL PASS")
	else:
		print("[SMOKE] FAILED: ", _fails)
	await _wait(0.4)
	Input.flush_buffered_events()
	await get_tree().process_frame
	# 失败必须非零退出，否则 CI/门禁会把失败当通过（复验 P2）。
	get_tree().quit(0 if _fails.is_empty() else 1)
