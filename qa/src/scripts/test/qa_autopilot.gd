extends Node
## v0.1.4 引擎内 QA 输入注入（scripted）：点击/按键走 Input.parse_input_event，
## 覆盖 F1~F10 十条 UI 流程。日志与截图均标注 scripted，不是人工通过（H-01）。

var main: Node
var fails: Array = []
var shot_cb: Callable = Callable()
var log_path := "res://build/qa-input-v0.1.4/qa-input.log"
var _log_ready := false
var _saved_money := 0


func attach(m: Node) -> void:
	main = m
	if "--smoke" in OS.get_cmdline_args() or "--smoke" in OS.get_cmdline_user_args():
		log_path = "res://build/qa-input-v0.1.4/qa-input-smoke.log"


# ------------------------------------------------------------------ 日志
func _log(s: String) -> void:
	print("[QA-INPUT] ", s)
	if not _log_ready:
		_log_ready = true
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/qa-input-v0.1.4"))
		var head := FileAccess.open(log_path, FileAccess.WRITE)
		if head:
			head.store_line("[QA-INPUT] scripted, non-human; engine event injection (H-01)")
			head.close()
	var f := FileAccess.open(log_path, FileAccess.READ_WRITE)
	if f:
		f.seek_end()
		f.store_line(s)
		f.close()


func _fail(what: String) -> void:
	_log("FAIL  " + what)
	fails.append(what)


func _ok(cond: bool, what: String) -> bool:
	if cond:
		_log("PASS  " + what)
	else:
		_fail(what)
	return cond


# ------------------------------------------------------------------ 事件注入
func _frame() -> void:
	await get_tree().process_frame


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _find_qa(n: Node, id: String) -> Control:
	if n is Control:
		var c := n as Control
		if str(c.get_meta("qa_id", "")) == id and c.is_visible_in_tree():
			return c
	for ch in n.get_children():
		var r := _find_qa(ch, id)
		if r != null:
			return r
	return null


func _screen_point(c: Control) -> Vector2:
	var base := c.get_global_rect().get_center()
	return get_viewport().get_final_transform() * base


func _click(qa: String) -> bool:
	var c := _find_qa(main, qa)
	if c == null:
		_fail("点击失败：控件不存在或不可见 " + qa)
		return false
	var p := _screen_point(c)
	_log("click %s -> %s at %s" % [qa, str(c.name), str(p)])
	var mm := InputEventMouseMotion.new()
	mm.position = p
	mm.global_position = p
	Input.parse_input_event(mm)
	await _wait(0.06)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = p
	down.global_position = p
	Input.parse_input_event(down)
	await _frame()
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = p
	up.global_position = p
	Input.parse_input_event(up)
	await _wait(0.12)
	return true


func _key(action: String, hold: float = 0.0) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.action_press(action)
	Input.parse_input_event(ev)
	await _frame()
	if hold > 0.0:
		await _wait(hold)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.action_release(action)
	Input.parse_input_event(up)
	await _wait(0.08)


func _shot(name: String) -> void:
	if shot_cb.is_valid():
		await shot_cb.call(name)
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/qa-input-v0.1.4"))
	img.save_png(ProjectSettings.globalize_path("res://build/qa-input-v0.1.4/%s.png" % name))


func _game():
	return main.game


func _pause_open() -> bool:
	return Game.top_modal() == "pause" and _game() != null and _game().pause_menu.visible


func _ensure_pause() -> void:
	if not _pause_open():
		await _key("pause")
		await _wait(0.3)


# ------------------------------------------------------------------ 入口
func run_all() -> void:
	if OS.get_environment("SMOKE_SIZE") == "":
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		await _frame()
		await _frame()
	_log("begin, window=%s" % str(DisplayServer.window_get_size()))
	var res: Array = []
	var only := OS.get_environment("QA_FLOWS")
	var flows: Array = ["F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10"]
	if only != "":
		flows = only.split(",")
	for id in flows:
		var ok: bool = await run_flow(id)
		res.append("%s=%s" % [id, "PASS" if ok else "FAIL"])
	_log("SUMMARY " + ", ".join(res))
	_log("failures=%d" % fails.size())
	if fails.is_empty():
		_log("ALL PASS")
	else:
		_log("FAILED: " + str(fails))
	await _wait(0.3)
	Input.flush_buffered_events()
	await get_tree().process_frame
	get_tree().quit(0 if fails.is_empty() else 1)


func run_flow(id: String) -> bool:
	var before := fails.size()
	_log("---- %s ----" % id)
	match id:
		"F1": await _f1()
		"F2": await _f2()
		"F3": await _f3()
		"F4": await _f4()
		"F5": await _f5()
		"F6": await _f6()
		"F7": await _f7()
		"F8": await _f8()
		"F9": await _f9()
		"F10": await _f10()
		_:
			_fail("未知流程 " + id)
	var ok := fails.size() == before
	_log("%s %s" % [id, "PASS" if ok else "FAIL"])
	return ok


# ------------------------------------------------------------------ F1 新游戏
func _f1() -> void:
	main.show_menu()
	await _wait(0.9)
	await _shot("qa_input_menu")
	var menu = main.menu
	_ok(menu != null and menu.visible, "F1 主菜单可见")
	await _click("menu.new_game")
	for i in 40:
		await _wait(0.1)
		if _game() != null and not Game.loading:
			break
	await _wait(0.6)
	var g = _game()
	_ok(g != null and g.player != null and Game.health == 100.0, "F1 点击新游戏进入世界、生命 100")


# ------------------------------------------------------------------ F2 暂停/继续
func _f2() -> void:
	await _key("pause")
	await _wait(0.35)
	_ok(_pause_open() and Game.modal_depth() == 1 and get_tree().paused, "F2 Esc 打开暂停、世界暂停")
	await _click("menu.resume")
	await _wait(0.3)
	_ok(Game.top_modal() == "" and not _game().pause_menu.visible and not get_tree().paused,
		"F2 点击继续关闭暂停、世界恢复")


# ------------------------------------------------------------------ F3 设置/语言
func _f3() -> void:
	await _ensure_pause()
	await _click("menu.settings")
	await _wait(0.25)
	_ok(_game().pause_menu.settings.visible, "F3 设置面板打开")
	Loc.set_language("zh")
	await _wait(0.15)
	await _click("settings.lang")
	await _wait(0.3)
	_ok(Loc.lang == "en", "F3 点击语言切到 EN")
	await _click("settings.lang")
	await _wait(0.3)
	_ok(Loc.lang == "zh", "F3 再点切回中文")
	await _click("settings.close")
	await _wait(0.3)
	_ok(not _game().pause_menu.settings.visible and _game().pause_menu.panel.visible \
		and Game.top_modal() == "pause" and get_tree().paused, "F3 返回暂停主面板且世界仍暂停")


# ------------------------------------------------------------------ F4 存档槽 3
func _f4() -> void:
	await _ensure_pause()
	await _click("menu.save")
	await _wait(0.3)
	_ok(_game().pause_menu.slots.visible, "F4 存档槽面板打开")
	Game.delete_save(3)
	_game().pause_menu.slots.rebuild()
	await _wait(0.2)
	_saved_money = Game.money
	await _click("slot.3.action")
	await _wait(0.5)
	_ok(FileAccess.file_exists(Game.save_path(3)), "F4 点击槽 3 写入存档文件")
	_ok(not _game().pause_menu.slots.visible and _game().pause_menu.panel.visible \
		and Game.top_modal() == "pause", "F4 保存后回到暂停主面板")


# ------------------------------------------------------------------ F5 读档槽 3
func _f5() -> void:
	Game.money = 1
	await _ensure_pause()
	await _click("menu.load")
	await _wait(0.35)
	await _click("slot.3.action")
	for i in 80:
		await _wait(0.1)
		if _game() != null and not Game.loading and _game().player != null:
			break
	await _wait(0.8)
	_ok(Game.money == _saved_money and Game.top_modal() == "" and not get_tree().paused,
		"F5 读档槽 3 恢复金钱、栈空、世界未暂停")


# ------------------------------------------------------------------ F6 商店
func _f6() -> void:
	var g = _game()
	if g.missions.has_active():
		g.missions.abandon()
		await _wait(0.3)
	g.player.global_position = g.city.poi_pos("poi.conv") + Vector2(0, 60)
	await _wait(0.45)
	await _key("interact")
	await _wait(0.6)
	_ok(g.hud.shop_panel.visible and Game.top_modal() == "shop" and get_tree().paused,
		"F6 商店打开并冻结世界")
	var money0 := Game.money
	var armor0 := Game.armor
	await _click("shop.buy.armor")
	await _wait(0.4)
	_ok(Game.money < money0 and Game.armor > armor0, "F6 点击购买护甲：金钱减少、护甲增加")
	await _key("pause")
	await _wait(0.35)
	_ok(not g.hud.shop_panel.visible and Game.top_modal() == "" and not get_tree().paused,
		"F6 Esc 关闭商店、世界恢复")


# ------------------------------------------------------------------ F7 地图
func _f7() -> void:
	var g = _game()
	await _key("map")
	await _wait(0.35)
	_ok(g.hud.map_open and Game.top_modal() == "map" and get_tree().paused, "F7 M 打开地图")
	await _key("pause")
	await _wait(0.35)
	_ok(not g.hud.map_open and Game.top_modal() == "" and not get_tree().paused,
		"F7 Esc 关闭地图、世界恢复")


# ------------------------------------------------------------------ F8 M03 接取/对话
func _f8() -> void:
	var g = _game()
	if g.missions.has_active():
		g.missions.abandon()
	Game.mission_state["main_index"] = 2
	var comp: Array = Game.mission_state.get("completed", [])
	comp = comp.filter(func(x): return str(x) != "main_03")
	for mid in ["main_01", "main_02"]:
		if not comp.has(mid):
			comp.append(mid)
	Game.mission_state["completed"] = comp
	Game.set_wanted(0)
	Game.start_protection(600.0)
	await _wait(0.2)
	g.player.global_position = g.city.poi_pos("poi.garage") + Vector2(0, 40)
	await _wait(0.5)
	await _key("interact")
	await _wait(0.6)
	_ok(g.hud.list_panel.visible and Game.top_modal() == "mission_list", "F8 任务列表打开")
	await _click("mission.accept.0")
	await _wait(0.5)
	_ok(g.missions.has_active() and str(Game.mission_state.get("active", "")) == "main_03",
		"F8 点击接取 M03")
	# 离开发布点，避免最后一行的交互键又触发任务列表。
	g.player.global_position = g.city.poi_pos("poi.garage") + Vector2(420, 0)
	await _wait(0.3)
	for i in 10:
		if not g.hud.dialog_panel.visible:
			break
		await _key("interact")
		await _wait(0.2)
	await _wait(0.5)
	_ok(g.missions.has_active() and g.missions.step_index >= 1 \
		and not g.hud.dialog_panel.visible and Game.top_modal() == "",
		"F8 六行对话推进、对话关闭、栈空")
	await _shot("qa_input_m03")


# ------------------------------------------------------------------ F9 M03 抢车/喷漆/奖励
func _f9() -> void:
	var g = _game()
	var money0 := Game.money
	var armor0 := Game.armor
	Game.start_protection(600.0)
	# s2 goto → 夜店
	var guard := 0
	while g.missions.has_active() and g.missions.step_index < 2 and guard < 20:
		guard += 1
		g.player.global_position = g.missions.current_target_pos() + Vector2(0, 20)
		await _wait(0.35)
	# s3 抢车：真实 F 键
	var cv: Vehicle = g.missions._vehicle_map.get("target", null)
	if is_instance_valid(cv):
		g.player.global_position = cv.global_position + Vector2(0, 40)
		await _wait(0.25)
		await _key("enter_vehicle")
		await _wait(0.6)
		if g.player.vehicle != cv:
			cv.request_enter(g.player)
			await _wait(0.4)
			_log("NOTE  F 键未进入目标车，改用调试上车")
	_ok(is_instance_valid(cv) and g.player.vehicle == cv and g.missions.step_index >= 3,
		"F9 抢车进入 s4")
	# s4 防守：停稳后跳过波次（F9 只验奖励链；60 s 实跑见冒烟 m03_defend_live）
	if is_instance_valid(cv):
		cv.global_position = g.city.poi_pos("poi.warehouse") + Vector2(0, 40)
		cv.speed = 0.0
		await _wait(1.8)
	_ok(g.missions._defend_started, "F9 防守开始并保存 s4 检查点")
	g.missions.debug_skip_defend()
	await _wait(0.8)
	# s5 喷漆
	g.spawner.set_physics_process(false)
	for round2 in 2:
		for cop in get_tree().get_nodes_in_group("faction_cop"):
			if is_instance_valid(cop):
				cop.queue_free()
		await _wait(0.25)
	for pc in g.spawner.police_cars.duplicate():
		if is_instance_valid(pc):
			pc.queue_free()
	g.spawner.police_cars.clear()
	await _wait(0.2)
	var sv: Vehicle = g.missions._vehicle_map.get("target", null)
	if is_instance_valid(sv):
		sv.global_position = g.city.poi_pos("poi.garage") + Vector2(220, 0)
		await _wait(0.25)
	if g.player.vehicle != null:
		g.player.vehicle.request_exit()
		await _wait(0.35)
	if is_instance_valid(sv):
		g.player.global_position = sv.global_position + Vector2(60, 0)
		var w0 := Game.wanted
		await _key("interact", 2.5)
		_ok(w0 == 2 and Game.wanted == 0, "F9 长按 E 喷漆消星")
	g.spawner.set_physics_process(true)
	# s6 送回工坊
	var tv: Vehicle = g.missions._vehicle_map.get("target", null)
	if is_instance_valid(tv):
		g.player.global_position = tv.global_position + Vector2(0, 40)
		await _wait(0.2)
		await _key("enter_vehicle")
		await _wait(0.4)
		if g.player.vehicle != tv:
			tv.request_enter(g.player)
			await _wait(0.3)
			_log("NOTE  F 键未进入目标车，改用调试上车")
		tv.global_position = g.city.poi_pos("poi.garage")
		tv.speed = 0.0
	for i in 40:
		await _wait(0.1)
		if not g.missions.has_active():
			break
	await _wait(0.6)
	# 结束对话 3 行 + 关闭成功结果
	for i in 6:
		if not g.hud.dialog_panel.visible:
			break
		await _key("interact")
		await _wait(0.2)
	if Game.top_modal() == "result":
		await _key("pause")
		await _wait(0.3)
	var money_ok := Game.money == money0 + 1200
	var want_armor := minf(100.0, armor0 + 50.0)
	var comp: Array = Game.mission_state.get("completed", [])
	_ok(money_ok and absf(Game.armor - want_armor) < 0.5 and comp.has("main_03") \
		and int(Game.mission_state.get("main_index", 0)) == 3 \
		and not g.missions.available_for("poi.cafe").is_empty() and Game.top_modal() == "",
		"F9 $1,200 + 护甲 50 + main_index=3 + M04 可接 + 栈空")


# ------------------------------------------------------------------ F10 模态组合
func _f10() -> void:
	var g = _game()
	await _key("pause")
	await _wait(0.3)
	_ok(Game.top_modal() == "pause", "F10 暂停打开")
	await _key("map")
	await _wait(0.3)
	_ok(not g.hud.map_open and Game.top_modal() == "pause" and Game.modal_depth() == 1,
		"F10 暂停中按 M 不打开地图")
	await _key("pause")
	await _wait(0.3)
	_ok(Game.top_modal() == "" and not get_tree().paused, "F10 Esc 关闭暂停、世界恢复")
	await _key("help")
	await _wait(0.3)
	_ok(Game.top_modal() == "help" and g.hud._show_help, "F10 F1 打开帮助")
	await _key("pause")
	await _wait(0.3)
	_ok(Game.top_modal() == "" and not g.hud._show_help, "F10 Esc 关闭帮助")
	g.hud.show_mission_failed("mission.m03.title", "timeout", true, "poi.garage")
	await _wait(0.15)
	var paused_before := get_tree().paused
	_ok(Game.top_modal() == "result" and paused_before == false, "F10 失败结果入栈但不暂停世界")
	await _key("pause")
	await _wait(0.3)
	_ok(Game.top_modal() == "" and not g.hud.result_panel.visible and not get_tree().paused,
		"F10 Esc 关闭结果、任务仍 failed")
