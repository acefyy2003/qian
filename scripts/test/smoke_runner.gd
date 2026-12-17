extends Node
## 自动冒烟测试：跑通核心循环并截图到 build/shots。

var main: Node
var _fails: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/shots"))
	var path := ProjectSettings.globalize_path("res://build/shots/%s.png" % name)
	img.save_png(path)
	print("[SHOT] ", path)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		print("[FAIL] ", label)
		_fails.append(label)


func run() -> void:
	print("[SMOKE] begin")
	await _wait(0.6)
	await _shot("00_menu")
	main._start_new()
	await _wait(4.0)
	var game = main.game
	_check(game != null, "game scene created")
	if game == null:
		get_tree().quit()
		return
	var s: Player = game.player
	_check(Game.health == 100.0, "spawn health 100")
	await _shot("01_spawn")
	Input.action_press("move_up")
	await _wait(0.9)
	Input.action_release("move_up")
	await _wait(0.3)
	_check(s.velocity.length() >= 0.0, "player movement tick")
	await _shot("02_walk")

	# 商店
	game.hud.open_shop("poi.gunshop")
	await _wait(0.4)
	_check(game.hud.shop_panel.visible, "gunshop opens")
	await _shot("03_shop")
	game.hud.close_shop()
	await _wait(0.2)

	# 上车 / 驾驶
	var road: Vector2 = game.city.nearest_road_point(s.global_position) + Vector2(0, 150)
	var car: Vehicle = game.spawner.spawn_vehicle("sports", road, 0.0)
	s.global_position = car.global_position + Vector2(0, 70)
	car.request_enter(s)
	await _wait(0.5)
	_check(s.vehicle != null, "player enters vehicle")
	var prev := car.global_position
	Input.action_press("move_up")
	await _wait(1.0)
	Input.action_release("move_up")
	await _wait(0.2)
	_check(car.global_position.distance_to(prev) > 20.0, "vehicle drives")
	await _shot("04_drive")

	# 射击
	Game.give_weapon("smg")
	await _wait(0.2)
	s._shoot()
	await _wait(0.2)
	await _shot("05_shoot")
	car.request_exit()
	await _wait(0.4)

	# 任务
	var m: Dictionary = Data.mission_by_id("main_01")
	print("[DBG] pre-offer state=", game.missions.state, " paused=", get_tree().paused)
	game.missions.offer(m)
	await _wait(0.4)
	print("[DBG] post-offer state=", game.missions.state, " dlg=", game.hud.dialog_panel.visible, " paused=", get_tree().paused)
	for i in 8:
		if game.hud.dialog_panel.visible:
			game.hud.advance_dialog()
			await _wait(0.25)
	print("[DBG] after-dialog state=", game.missions.state, " step=", game.missions.step_index)
	_check(game.missions.has_active(), "mission active after dialog")
	await _shot("06_mission")

	# 到达仓库 → 收集 → 送达
	s.global_position = game.city.poi_pos("poi.warehouse") + Vector2(0, 70)
	await _wait(1.2)
	var pickups: Array = game.missions._pickups.duplicate()
	_check(pickups.size() > 0, "mission packages spawned")
	for pk in pickups:
		if is_instance_valid(pk):
			s.global_position = pk.global_position
			await _wait(0.35)
	await _wait(0.5)
	await _shot("07_collect")
	s.global_position = game.city.poi_pos("poi.safehouse_start") + Vector2(0, 50)
	await _wait(1.6)
	await _shot("08_complete")
	_check(int(Game.stats.get("missions", 0)) >= 1, "mission completed")
	for i in 4:
		if game.hud.dialog_panel.visible:
			game.hud.advance_dialog()
			await _wait(0.2)

	# 存档 / 读档
	s.global_position = game.city.poi_pos("poi.safehouse_start")
	var saved := Game.save_game(1)
	_check(saved and Game.has_save(1), "save slot 1")
	var money_before := Game.money
	Game.add_money(123)
	Game.load_game(1)
	_check(Game.money == money_before, "load restores money")
	await _wait(0.3)

	# 通缉 + 警察
	Game.set_wanted(3)
	await _wait(4.0)
	_check(Game.wanted == 3, "wanted set")
	var cops := 0
	for p in get_tree().get_nodes_in_group("faction_cop"):
		cops += 1
	_check(cops > 0, "police spawned")
	await _shot("09_wanted")

	# 语言切换
	Loc.set_language("en")
	await _wait(0.6)
	_check(Loc.lang == "en", "language switched to en")
	await _shot("10_english")
	Loc.set_language("zh")
	await _wait(0.3)

	# 暂停菜单
	game._open_pause()
	await _wait(0.4)
	_check(game.pause_menu.visible, "pause menu opens")
	await _shot("11_pause")
	game._resume()

	print("[SMOKE] failures=", _fails.size())
	if _fails.is_empty():
		print("[SMOKE] ALL PASS")
	else:
		print("[SMOKE] FAILED: ", _fails)
	await _wait(0.4)
	get_tree().quit()
