extends Node2D
## 游戏世界场景：组装城市、玩家、人口、任务、UI、昼夜天气。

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
var poi_markers: Array = []
var _dead := false
var _death_t := 0.0
var _poi_tick := 0.0
var _interact_target := ""


func _ready() -> void:
	randomize()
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
	player.global_position = start_pos
	Game.player_pos = start_pos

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
	pause_menu.menu_requested.connect(_to_menu)

	player.interact_pressed.connect(_on_interact)
	player.died.connect(_on_player_died)
	player.vehicle_entered.connect(_on_vehicle_entered)
	Game.register_view_provider(Callable(self, "_view_state"))

	Audio.start_ambient()
	if Game.wanted > 0:
		Audio.music("chase", 1.0)
	else:
		Audio.music("city", 1.5)
	Game.say(Loc.t("notify.welcome"), Cfg.ACCENT)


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
	Game.player_pos = player.global_position
	if _dead:
		_death_t -= delta
		if _death_t <= 0.0:
			_respawn()
	_poi_tick -= delta
	if _poi_tick <= 0.0:
		_poi_tick = 0.5
		_refresh_poi_markers()
	# 通缉清零时恢复城市音乐
	if Game.wanted == 0 and Audio._current_music == "chase":
		Audio.music("city", 2.5)


func _refresh_poi_markers() -> void:
	for m in poi_markers:
		if not is_instance_valid(m):
			continue
		var pid := str(m.poi.get("id", ""))
		m.has_mission = not missions.available_for(pid).is_empty()


func _on_interact() -> void:
	if player.dead or hud.is_ui_open() or get_tree().paused:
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


func _on_player_died() -> void:
	if _dead:
		return
	_dead = true
	_death_t = 3.2
	missions.on_player_death()
	Audio.music("", 0.6)
	hud.show_death()
	pause_menu.visible = false


func _respawn() -> void:
	_dead = false
	hud.hide_death()
	var penalty := int(Game.money * 0.1)
	Game.add_money(-penalty, false)
	Game.respawn()
	var pos := city.poi_pos("poi.hospital")
	if pos == Vector2.ZERO:
		pos = city.spawn_pos
	Game.say(Loc.t("notify.respawn", {"cost": penalty}), Cfg.RED)
	player.respawn_at(pos + Vector2(0, 70))
	Game.player_pos = player.global_position
	Audio.music("city", 1.5)


func _on_vehicle_entered(_v: Vehicle) -> void:
	Game.say(Loc.t("notify.drive"), Cfg.TEXT_DIM)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		Cfg.set_setting("fullscreen", not bool(Cfg.settings.get("fullscreen", false)))
		return
	if event.is_action_pressed("pause"):
		if hud.is_ui_open() or hud.map_open or _dead:
			return
		if pause_menu.visible:
			_resume()
		else:
			_open_pause()
		get_viewport().set_input_as_handled()


func _open_pause() -> void:
	pause_menu.open()
	Audio.sfx("ui_click", -10.0, 0.9)


func _resume() -> void:
	pause_menu.close()


func _quick_load() -> void:
	if Game.load_game(0):
		reload_requested.emit()


func _quick_save() -> void:
	Game.player_pos = player.global_position
	if Game.save_game(0):
		Game.say(Loc.t("notify.saved"), Cfg.ACCENT)


func _to_menu() -> void:
	Game.player_pos = player.global_position
	Game.save_game(0)
	get_tree().paused = false
	Audio.stop_music(0.8)
	exit_to_menu.emit()


func _view_state() -> Dictionary:
	return {
		"wanted": Game.wanted,
		"district": city.district_name_at(player.global_position),
	}


func _exit_tree() -> void:
	get_tree().paused = false
	Audio.stop_ambient()
