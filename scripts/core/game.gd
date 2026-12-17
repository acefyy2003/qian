extends Node
## 全局游戏状态：角色资源、通缉、任务进度、存档读写。

signal money_changed(value: int)
signal health_changed(health: float, armor: float)
signal wanted_changed(stars: int)
signal weapon_changed(id: String)
signal ammo_changed(mag: int, reserve: int)
signal notify(text: String, color: Color)
signal player_died

const SAVE_VERSION := 1
const DEFAULT_START_POS := Vector2(1968, 5344)

var money := 800
var health := 100.0
var max_health := 100.0
var armor := 0.0
var max_armor := 100.0
var wanted := 0
var wanted_decay := 0.0
var time_of_day := 19.5
var weather := "clear"
var player_pos := DEFAULT_START_POS
var safehouse := "poi.safehouse_start"
var current_weapon := "pistol"
var weapons: Dictionary = {}
var mission_state: Dictionary = {}
var stats: Dictionary = {}
var playtime := 0.0
var difficulty := 1.0
var night_factor := 0.0

var weapons_order := ["pistol", "smg", "shotgun", "rifle"]


func _ready() -> void:
	if weapons.is_empty():
		reset_new_game()


func reset_new_game() -> void:
	money = 800
	health = max_health
	armor = 0.0
	wanted = 0
	wanted_decay = 0.0
	time_of_day = 19.5
	weather = "clear"
	player_pos = DEFAULT_START_POS
	safehouse = "poi.safehouse_start"
	current_weapon = "pistol"
	weapons = {
		"pistol": {"owned": true, "mag": 12, "reserve": 60},
	}
	mission_state = {
		"main_index": 0,
		"completed": [],
		"active": "",
		"step": 0,
		"progress": {},
		"failed": [],
		"cooldowns": {},
	}
	stats = {"kills": 0, "missions": 0, "earned": 0, "deaths": 0, "driven": 0.0, "robbed": 0}
	playtime = 0.0


func new_game_start() -> void:
	reset_new_game()
	_emit_all()


func _emit_all() -> void:
	money_changed.emit(money)
	health_changed.emit(health, armor)
	wanted_changed.emit(wanted)
	weapon_changed.emit(current_weapon)
	var w: Dictionary = weapons.get(current_weapon, {})
	ammo_changed.emit(int(w.get("mag", 0)), int(w.get("reserve", 0)))


# ------------------------------------------------------------------ 金钱
func add_money(amount: int, announce: bool = true) -> void:
	money += amount
	if amount > 0:
		stats["earned"] = int(stats.get("earned", 0)) + amount
	money_changed.emit(money)
	if announce and amount != 0:
		var txt := "+$%d" % amount if amount > 0 else "-$%d" % abs(amount)
		notify.emit(txt, Color(0.55, 0.92, 0.6) if amount > 0 else Color(0.92, 0.45, 0.4))
		Audio.sfx("cash", -4.0)


func can_afford(price: int) -> bool:
	return money >= price


# ------------------------------------------------------------------ 生命 / 护甲
func damage_player(amount: float) -> void:
	if amount <= 0.0:
		return
	if armor > 0.0:
		var absorbed := minf(armor, amount * 0.7)
		armor -= absorbed
		amount -= absorbed
	health = maxf(0.0, health - amount)
	health_changed.emit(health, armor)
	if health <= 0.0:
		player_died.emit()


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	health_changed.emit(health, armor)


func add_armor(amount: float) -> void:
	armor = minf(max_armor, armor + amount)
	health_changed.emit(health, armor)


func respawn() -> void:
	health = max_health
	armor = 0.0
	wanted = 0
	wanted_decay = 0.0
	stats["deaths"] = int(stats.get("deaths", 0)) + 1
	_emit_all()


# ------------------------------------------------------------------ 通缉
func add_wanted(stars: int) -> void:
	set_wanted(mini(5, wanted + stars))


func set_wanted(stars: int) -> void:
	var v := clampi(stars, 0, 5)
	if v == wanted:
		return
	var rising := v > wanted
	wanted = v
	wanted_decay = 0.0
	wanted_changed.emit(wanted)
	if rising:
		Audio.sfx("ui_click", -6.0, 0.7)
		if wanted >= 3:
			Audio.music("chase", 0.8)


# ------------------------------------------------------------------ 武器 / 弹药
func weapon_data(id: String = "") -> Dictionary:
	var wid := id if id != "" else current_weapon
	return Data.weapon(wid)


func give_weapon(id: String, announce: bool = true) -> void:
	var wd := Data.weapon(id)
	if wd.is_empty():
		return
	var owned := weapons.has(id) and bool(weapons[id].get("owned", false))
	if not owned:
		weapons[id] = {
			"owned": true,
			"mag": int(wd.get("mag", 12)),
			"reserve": int(wd.get("reserve", 60)),
		}
		current_weapon = id
		weapon_changed.emit(current_weapon)
		_emit_ammo()
		if announce:
			notify.emit(Loc.t("notify.weapon_get", {"name": Loc.t(str(wd.get("name_key", "weapon." + id)))}),
				Cfg.ACCENT)
			Audio.sfx("levelup", -4.0)


func has_weapon(id: String) -> bool:
	return weapons.has(id) and bool(weapons[id].get("owned", false))


func add_ammo(id: String, amount: int) -> void:
	if not has_weapon(id):
		give_weapon(id)
		return
	var wd := Data.weapon(id)
	var cap := int(wd.get("reserve_max", 300))
	weapons[id]["reserve"] = mini(cap, int(weapons[id].get("reserve", 0)) + amount)
	if id == current_weapon:
		_emit_ammo()


func switch_weapon(id: String) -> void:
	if not has_weapon(id) or id == current_weapon:
		return
	current_weapon = id
	weapon_changed.emit(id)
	_emit_ammo()
	Audio.sfx("reload", -18.0, 1.6)


func cycle_weapon(dir: int) -> void:
	var owned: Array = []
	for id in weapons_order:
		if has_weapon(id):
			owned.append(id)
	if owned.size() <= 1:
		return
	var idx := owned.find(current_weapon)
	idx = (idx + dir + owned.size()) % owned.size()
	switch_weapon(owned[idx])


func mag() -> int:
	var w: Dictionary = weapons.get(current_weapon, {})
	return int(w.get("mag", 0))


func reserve() -> int:
	var w: Dictionary = weapons.get(current_weapon, {})
	return int(w.get("reserve", 0))


func consume_round() -> bool:
	var w: Dictionary = weapons.get(current_weapon, {})
	if int(w.get("mag", 0)) <= 0:
		return false
	w["mag"] = int(w.get("mag", 0)) - 1
	_emit_ammo()
	return true


func do_reload() -> bool:
	var wd := weapon_data()
	var w: Dictionary = weapons.get(current_weapon, {})
	if w.is_empty() or not bool(w.get("owned", false)):
		return false
	var need := int(wd.get("mag", 12)) - int(w.get("mag", 0))
	var avail := int(w.get("reserve", 0))
	if need <= 0 or avail <= 0:
		return false
	var take := mini(need, avail)
	w["mag"] = int(w.get("mag", 0)) + take
	w["reserve"] = avail - take
	_emit_ammo()
	return true


func _emit_ammo() -> void:
	ammo_changed.emit(mag(), reserve())


# ------------------------------------------------------------------ 通知
func say(text: String, color: Color = Cfg.TEXT) -> void:
	notify.emit(text, color)


# ------------------------------------------------------------------ 存档
func save_path(slot: int) -> String:
	return "user://save_%d.json" % slot


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(save_path(slot))


func any_save() -> bool:
	for i in range(0, 4):
		if has_save(i):
			return true
	return false


func collect_save_data(slot: int) -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"slot": slot,
		"money": money,
		"health": health,
		"armor": armor,
		"wanted": wanted,
		"time_of_day": time_of_day,
		"weather": weather,
		"player_pos": [player_pos.x, player_pos.y],
		"safehouse": safehouse,
		"current_weapon": current_weapon,
		"weapons": weapons.duplicate(true),
		"mission_state": mission_state.duplicate(true),
		"stats": stats.duplicate(true),
		"playtime": playtime,
		"view": _view_state(),
	}


var _view_provider: Callable = Callable()


func register_view_provider(cb: Callable) -> void:
	_view_provider = cb


func _view_state() -> Dictionary:
	if _view_provider.is_valid():
		return _view_provider.call()
	return {}


func save_game(slot: int) -> bool:
	var data := collect_save_data(slot)
	var f := FileAccess.open(save_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func load_game(slot: int) -> bool:
	if not has_save(slot):
		return false
	var f := FileAccess.open(save_path(slot), FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not parsed is Dictionary:
		return false
	var d: Dictionary = parsed
	money = int(d.get("money", 800))
	health = float(d.get("health", max_health))
	armor = float(d.get("armor", 0.0))
	wanted = int(d.get("wanted", 0))
	time_of_day = float(d.get("time_of_day", 19.5))
	weather = str(d.get("weather", "clear"))
	var pp: Array = d.get("player_pos", [DEFAULT_START_POS.x, DEFAULT_START_POS.y])
	player_pos = Vector2(float(pp[0]), float(pp[1]))
	safehouse = str(d.get("safehouse", "poi.safehouse_start"))
	current_weapon = str(d.get("current_weapon", "pistol"))
	weapons = d.get("weapons", {})
	if weapons.is_empty():
		weapons = {"pistol": {"owned": true, "mag": 12, "reserve": 60}}
	mission_state = d.get("mission_state", {})
	stats = d.get("stats", {})
	playtime = float(d.get("playtime", 0.0))
	_pending_view = d.get("view", {})
	_emit_all()
	return true


var _pending_view: Dictionary = {}


func take_pending_view() -> Dictionary:
	var v := _pending_view
	_pending_view = {}
	return v


func latest_save_slot() -> int:
	var best := -1
	var best_time := ""
	for i in range(0, 4):
		if not has_save(i):
			continue
		var info := save_info(i)
		var tstr := str(info.get("saved_at", ""))
		if tstr > best_time:
			best_time = tstr
			best = i
	return best


func save_info(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var f := FileAccess.open(save_path(slot), FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		return parsed
	return {}


func update_playtime(delta: float) -> void:
	playtime += delta
