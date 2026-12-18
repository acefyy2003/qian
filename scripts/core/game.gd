extends Node
## 全局游戏状态：角色资源、通缉、任务进度、模态 UI 状态、存档 v2 读写。

signal money_changed(value: int)
signal health_changed(health: float, armor: float)
signal wanted_changed(stars: int)
signal weapon_changed(id: String)
signal ammo_changed(mag: int, reserve: int)
signal notify(text: String, color: Color)
signal player_died
signal ui_changed(kind: String, open: int)
## 统一模态栈：Esc 只请求关闭栈顶，由拥有者真正关闭并 pop（QA-1301）。
signal close_modal_requested(kind: String)

const SAVE_VERSION := 2
const GAME_VERSION := "0.1.5"
## 模态 kind → 是否暂停世界；结果面板入栈但不暂停世界。
const MODAL_PAUSES := {
	"pause": true,
	"map": true,
	"shop": true,
	"dialog": true,
	"mission_list": true,
	"help": true,
	"result": false,
}
const DEFAULT_START_POS := Vector2(1968, 5344)
const MAX_SLOT := 3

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
## 室内状态（v0.1.5）：{} 表示室外；室内为 {"id": "safehouse_start", "x": .., "y": ..}。
var indoor: Dictionary = {}

var weapons_order := ["fist", "bat", "pistol", "smg", "shotgun", "rifle", "grenade"]

# 全局输入/模态状态（BS-01/03/06/07）
var ui_open := 0
var ui_kind := "none"
var ui_stack: Array = []
var loading := false
var arresting := false
var player_dead := false
var protection_t := 0.0
var last_slot_used := 1
## 会话来源：new_game / load / reload / menu；用于“只在新游戏首次进入”的欢迎提示。
var session_source := "menu"
var welcome_shown := false

var _vehicle_provider: Callable = Callable()
var _checkpoint_provider: Callable = Callable()
var _pending_vehicle: Dictionary = {}
var _pending_checkpoint: Dictionary = {}
var _parse_logged: Dictionary = {}

# 通知队列：HUD 连接前发出的提示不丢，连接后按优先级 drain（QA-1203）。
var notify_history: Array = []
var _pending_notifies: Array = []
var _notify_ready := false
var _notify_dedup: Dictionary = {}


var input_blocked: bool:
	get:
		var paused: bool = get_tree() != null and get_tree().paused
		return ui_open > 0 or paused or player_dead or arresting or loading


func _ready() -> void:
	if weapons.is_empty():
		reset_new_game()


func _process(delta: float) -> void:
	if protection_t > 0.0:
		protection_t = maxf(0.0, protection_t - delta)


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
		"fist": {"owned": true, "mag": 0, "reserve": 0},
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
		"auto_started": false,
		"tutorial_seen": {},
		"checkpoint": {},
		"slot_cooldowns": {},
	}
	stats = {"kills": 0, "missions": 0, "earned": 0, "deaths": 0, "driven": 0.0, "robbed": 0}
	playtime = 0.0
	indoor = {}
	ui_open = 0
	ui_kind = "none"
	ui_stack = []
	loading = false
	arresting = false
	player_dead = false
	protection_t = 0.0
	_pending_vehicle = {}
	_pending_checkpoint = {}
	welcome_shown = false
	_pending_notifies = []
	_notify_dedup = {}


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


# ------------------------------------------------------------------ 模态 UI
## 统一 LIFO 栈：同一 kind 不重复入栈；元素 {kind, pauses_world}。
func push_ui(kind: String, pauses_world: int = -1) -> void:
	if kind == "":
		return
	for e in ui_stack:
		if str((e as Dictionary).get("kind", "")) == kind:
			_sync_modal(true)
			return
	var pauses := bool(MODAL_PAUSES.get(kind, true)) if pauses_world < 0 else pauses_world == 1
	ui_stack.append({"kind": kind, "pauses_world": pauses})
	_sync_modal(true)


## 只移除指定 kind（幂等）；kind 为空时弹栈顶；不减少其他层。
func pop_ui(kind: String = "") -> void:
	if ui_stack.is_empty():
		_sync_modal(true)
		return
	if kind == "":
		ui_stack.pop_back()
	else:
		for i in range(ui_stack.size() - 1, -1, -1):
			if str((ui_stack[i] as Dictionary).get("kind", "")) == kind:
				ui_stack.remove_at(i)
				break
	_sync_modal(true)


func _sync_modal(emit_signal: bool = false) -> void:
	ui_open = ui_stack.size()
	ui_kind = top_modal() if ui_open > 0 else "none"
	if get_tree() != null:
		if any_pausing_modal():
			get_tree().paused = true
		elif not arresting and not loading and not player_dead:
			get_tree().paused = false
	if emit_signal:
		ui_changed.emit(ui_kind, ui_open)


func top_modal() -> String:
	if ui_stack.is_empty():
		return ""
	return str((ui_stack.back() as Dictionary).get("kind", ""))


func modal_depth() -> int:
	return ui_stack.size()


func any_modal_open() -> bool:
	return not ui_stack.is_empty()


func any_pausing_modal() -> bool:
	for e in ui_stack:
		if bool((e as Dictionary).get("pauses_world", true)):
			return true
	return false


## Esc 唯一入口：只请求关闭栈顶，不直接弹栈。
func request_close_top() -> void:
	var top := top_modal()
	if top == "":
		return
	close_modal_requested.emit(top)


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
	if amount <= 0.0 or is_invulnerable():
		return
	if armor > 0.0:
		var absorbed := minf(armor, amount * 0.7)
		armor -= absorbed
		amount -= absorbed
	health = maxf(0.0, health - amount)
	health_changed.emit(health, armor)
	if health <= 0.0:
		player_dead = true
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
	player_dead = false
	stats["deaths"] = int(stats.get("deaths", 0)) + 1
	_emit_all()


func start_protection(seconds: float = 3.0) -> void:
	protection_t = maxf(protection_t, seconds)


func is_protected() -> bool:
	return protection_t > 0.0


## 统一免伤判断：保护期、被捕演出、载入、已死亡四者任一为真。
func is_invulnerable() -> bool:
	return protection_t > 0.0 or arresting or loading or player_dead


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


func weapon_kind(id: String = "") -> String:
	return str(weapon_data(id).get("kind", "gun"))


func is_melee(id: String = "") -> bool:
	return weapon_kind(id) == "melee"


func is_throwable(id: String = "") -> bool:
	return weapon_kind(id) == "throwable"


func weapon_for_slot(n: int) -> String:
	match n:
		1: return "pistol"
		2: return "smg"
		3: return "shotgun"
		4: return "rifle"
		5: return "fist"
		6: return "bat"
		7: return "grenade"
	return ""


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
	if str(wd.get("kind", "gun")) == "melee":
		return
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
	if str(wd.get("kind", "gun")) != "gun":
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
## 入队/直发统一入口：HUD 未就绪时先排队，避免迁移提示等早期通知被信号丢弃。
func say(text: String, color: Color = Cfg.TEXT, priority: int = 0) -> void:
	if text == "":
		return
	var now := Time.get_ticks_msec()
	if _notify_dedup.has(text) and now - int(_notify_dedup[text]) < 1000:
		return
	_notify_dedup[text] = now
	notify_history.append({"text": text, "time": now / 1000.0, "priority": priority})
	if notify_history.size() > 20:
		notify_history.pop_front()
	if _notify_ready:
		notify.emit(text, color)
		return
	_pending_notifies.append({"text": text, "color": color, "priority": priority})
	while _pending_notifies.size() > 20:
		var drop := 0
		for i in _pending_notifies.size():
			if int(_pending_notifies[i]["priority"]) <= int(_pending_notifies[drop]["priority"]):
				drop = i
		if int(_pending_notifies[drop]["priority"]) > 0:
			break
		_pending_notifies.remove_at(drop)


## HUD 连接后调用：把排队中的通知按顺序补发。
func flush_notify_queue() -> void:
	_notify_ready = true
	var queued := _pending_notifies
	_pending_notifies = []
	for n in queued:
		notify.emit(str(n["text"]), n["color"])


func notify_count(text: String) -> int:
	var n := 0
	for e in notify_history:
		if str(e.get("text", "")) == text:
			n += 1
	return n


## 场景切换：旧 HUD 已释放，后续通知重新排队等待新 HUD。
func reset_notify_listener() -> void:
	_notify_ready = false


# ------------------------------------------------------------------ 存档 v2
func save_path(slot: int) -> String:
	return Qa.save_path(slot)


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(save_path(slot))


func any_save() -> bool:
	for i in range(0, MAX_SLOT + 1):
		if has_save(i):
			return true
	return false


func register_world_providers(vehicle_cb: Callable, checkpoint_cb: Callable) -> void:
	_vehicle_provider = vehicle_cb
	_checkpoint_provider = checkpoint_cb


func _vehicle_state() -> Dictionary:
	if _vehicle_provider.is_valid():
		return _vehicle_provider.call()
	return {}


func _checkpoint_state() -> Dictionary:
	if _checkpoint_provider.is_valid():
		return _checkpoint_provider.call()
	return {}


func collect_payload() -> Dictionary:
	var ms := mission_state.duplicate(true)
	var active := str(ms.get("active", ""))
	if active != "":
		var m := Data.mission_by_id(active)
		if m.has("revision"):
			var revs: Dictionary = ms.get("mission_revision", {})
			revs[active] = int(m.get("revision", 0))
			ms["mission_revision"] = revs
	var payload := {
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
		"mission_state": ms,
		"stats": stats.duplicate(true),
		"playtime": playtime,
		"vehicle": _vehicle_state(),
		"checkpoint": _checkpoint_state(),
	}
	# 室内为可选字段：旧档没有该键 = 室外。
	if not indoor.is_empty():
		payload["indoor"] = indoor.duplicate(true)
	return payload


func collect_save_data(slot: int, kind: String = "manual") -> Dictionary:
	var payload := collect_payload()
	var now := Time.get_datetime_string_from_system()
	var ms := _mission_summary()
	var meta := {
		"slot": slot,
		"kind": kind,
		"created_at": now,
		"updated_at": now,
		"playtime_seconds": int(playtime),
		"game_version": GAME_VERSION,
		"summary": {
			"mission_title_key": ms["key"],
			"mission_title": ms["title"],
			"money": money,
			"wanted": wanted,
			"district_key": str(_vehicle_state().get("district_key", "")),
		},
	}
	var old := _read_json(save_path(slot))
	if old is Dictionary and old.has("meta") and old["meta"] is Dictionary:
		meta["created_at"] = str(old["meta"].get("created_at", now))
	var checksum := _checksum(payload)
	return {
		"save_version": SAVE_VERSION,
		"meta": meta,
		"checksum": checksum,
		"payload": payload,
	}


func _mission_summary() -> Dictionary:
	var active := str(mission_state.get("active", ""))
	if active != "":
		var m := Data.mission_by_id(active)
		if not m.is_empty():
			return {"key": str(m.get("title", "")), "title": Loc.t(str(m.get("title", "")))}
	return {"key": "menu.free_mode", "title": Loc.t("menu.free_mode")}


func save_game(slot: int, kind: String = "manual", allow_auto_slot: bool = false) -> bool:
	if slot == 0 and not allow_auto_slot:
		return false
	if slot < 0 or slot > MAX_SLOT:
		return false
	var data := collect_save_data(slot, kind)
	var text := JSON.stringify(data, "\t")
	var tmp_path := save_path(slot) + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	f.close()
	var final_global := ProjectSettings.globalize_path(save_path(slot))
	var tmp_global := ProjectSettings.globalize_path(tmp_path)
	if FileAccess.file_exists(save_path(slot)):
		DirAccess.copy_absolute(final_global, ProjectSettings.globalize_path(save_path(slot) + ".bak"))
	var err := DirAccess.rename_absolute(tmp_global, final_global)
	if err != OK:
		DirAccess.copy_absolute(tmp_global, final_global)
		DirAccess.remove_absolute(tmp_global)
	last_slot_used = slot if slot > 0 else last_slot_used
	if slot > 0:
		mission_state["last_manual_slot"] = slot
	return FileAccess.file_exists(save_path(slot))


func autosave() -> bool:
	return save_game(0, "auto", true)


func load_game(slot: int) -> bool:
	var wrapper := _read_with_backup(slot)
	if wrapper.is_empty():
		return false
	var payload: Dictionary = wrapper.get("payload", {})
	if payload.is_empty():
		return false
	var version := int(wrapper.get("save_version", 1))
	money = int(payload.get("money", 800))
	health = float(payload.get("health", max_health))
	armor = float(payload.get("armor", 0.0))
	wanted = int(payload.get("wanted", 0))
	time_of_day = float(payload.get("time_of_day", 19.5))
	weather = str(payload.get("weather", "clear"))
	var pp: Array = payload.get("player_pos", [DEFAULT_START_POS.x, DEFAULT_START_POS.y])
	player_pos = Vector2(float(pp[0]), float(pp[1]))
	safehouse = str(payload.get("safehouse", "poi.safehouse_start"))
	current_weapon = str(payload.get("current_weapon", "pistol"))
	weapons = payload.get("weapons", {})
	if weapons.is_empty():
		weapons = {"fist": {"owned": true, "mag": 0, "reserve": 0},
			"pistol": {"owned": true, "mag": 12, "reserve": 60}}
	mission_state = payload.get("mission_state", {})
	if mission_state.is_empty():
		mission_state = {"main_index": 0, "completed": [], "active": "", "step": 0,
			"progress": {}, "failed": [], "cooldowns": {}, "auto_started": false,
			"tutorial_seen": {}, "checkpoint": {}, "slot_cooldowns": {}}
	if not mission_state.has("tutorial_seen"):
		mission_state["tutorial_seen"] = {}
	if not mission_state.has("slot_cooldowns"):
		mission_state["slot_cooldowns"] = {}
	if not mission_state.has("checkpoint"):
		mission_state["checkpoint"] = {}
	_migrate_mission_revision()
	stats = payload.get("stats", {})
	if stats.is_empty():
		stats = {"kills": 0, "missions": 0, "earned": 0, "deaths": 0, "driven": 0.0, "robbed": 0}
	playtime = float(payload.get("playtime", 0.0))
	var ind = payload.get("indoor", {})
	indoor = ind if ind is Dictionary else {}
	last_slot_used = int(mission_state.get("last_manual_slot", slot if slot > 0 else 1))
	_pending_vehicle = payload.get("vehicle", {})
	_pending_checkpoint = payload.get("checkpoint", {})
	if version < 2:
		_migrate_v1()
	last_slot_used = slot if slot > 0 else last_slot_used
	player_dead = false
	loading = false
	arresting = false
	start_protection(float(Data.crime_val("protection", "after_load", 3.0)))
	_emit_all()
	return true


func _migrate_v1() -> void:
	# 旧档任务结构可能变化（M01 3 步 → 8 步）：进行中的旧任务回到可接取状态。
	var active := str(mission_state.get("active", ""))
	if active == "":
		return
	var m := Data.mission_by_id(active)
	if m.is_empty() or int(mission_state.get("step", 0)) >= (m.get("steps", []) as Array).size():
		mission_state["active"] = ""
		mission_state["step"] = 0
		mission_state["progress"] = {}
	elif active == "main_01":
		mission_state["active"] = ""
		mission_state["step"] = 0
		mission_state["progress"] = {}
		mission_state["auto_started"] = true


func _read_with_backup(slot: int) -> Dictionary:
	var d := _read_json(save_path(slot))
	var wrapper := _unwrap(d)
	if not wrapper.is_empty() and _verify_wrapper(wrapper):
		return wrapper
	var bak := _read_json(save_path(slot) + ".bak")
	var bw := _unwrap(bak)
	if not bw.is_empty() and _verify_wrapper(bw):
		return bw
	return {}


func _unwrap(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return {}
	if d.has("payload") and d.get("payload") is Dictionary:
		return d
	if d.has("version") or d.has("money"):
		# v1 扁平结构
		var payload := d.duplicate(true)
		payload.erase("version")
		payload.erase("saved_at")
		payload.erase("slot")
		return {
			"save_version": 1,
			"meta": {
				"slot": int(d.get("slot", 0)),
				"kind": "manual",
				"created_at": str(d.get("saved_at", "")),
				"updated_at": str(d.get("saved_at", "")),
				"playtime_seconds": int(float(d.get("playtime", 0.0))),
				"game_version": "0.1.0",
				"summary": {},
			},
			"payload": payload,
		}
	return {}


func _verify_wrapper(wrapper: Dictionary) -> bool:
	if int(wrapper.get("save_version", 1)) < 2:
		return true
	var payload = wrapper.get("payload", {})
	if not payload is Dictionary:
		return false
	var expected := str(wrapper.get("checksum", ""))
	if expected == "":
		return true
	var actual := _checksum(payload)
	return actual == expected


func _checksum(payload: Dictionary) -> String:
	return "sha256:" + JSON.stringify(_canonical(payload)).sha256_text()


func _canonical(value):
	if value is Dictionary:
		var keys: Array = (value as Dictionary).keys()
		keys.sort()
		var out := {}
		for k in keys:
			out[k] = _canonical((value as Dictionary)[k])
		return out
	if value is Array:
		var arr: Array = []
		for v in value:
			arr.append(_canonical(v))
		return arr
	if value is float:
		if absf(value - roundf(value)) < 0.00001:
			return int(roundi(value))
		return value
	return value


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(text) != OK:
		_log_parse_fail(path)
		return {}
	return j.data if j.data is Dictionary else {}


func _log_parse_fail(path: String) -> void:
	if bool(_parse_logged.get(path, false)):
		return
	_parse_logged[path] = true
	push_warning("存档解析失败（本会话仅记录一次）: " + path)


func delete_save(slot: int) -> bool:
	if slot <= 0:
		return false
	var existed := FileAccess.file_exists(save_path(slot)) or FileAccess.file_exists(save_path(slot) + ".bak")
	if not existed:
		return false
	var global := ProjectSettings.globalize_path(save_path(slot))
	DirAccess.remove_absolute(global)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path(slot) + ".bak"))
	return true


## 存档探测：missing / valid / recovered / corrupt。
func save_probe(slot: int) -> Dictionary:
	var main_path := save_path(slot)
	var bak_path := main_path + ".bak"
	var has_main := FileAccess.file_exists(main_path)
	var has_bak := FileAccess.file_exists(bak_path)
	if not has_main and not has_bak:
		return {"state": "missing", "info": {}, "source": ""}
	var main_w := _read_wrapper(main_path)
	if not main_w.is_empty():
		return {"state": "valid", "info": main_w, "source": "main"}
	var bak_w := _read_wrapper(bak_path)
	if not bak_w.is_empty():
		return {"state": "recovered", "info": bak_w, "source": "bak"}
	return {"state": "corrupt", "info": {}, "source": ""}


func _read_wrapper(path: String) -> Dictionary:
	var w := _unwrap(_read_json(path))
	if w.is_empty() or not _verify_wrapper(w):
		return {}
	return w


## 主档无效时回退到 .bak 摘要，并附带 source 标记。
func save_info(slot: int) -> Dictionary:
	var probe := save_probe(slot)
	var info: Dictionary = (probe.get("info", {}) as Dictionary).duplicate(true)
	if info.is_empty():
		return {}
	info["source"] = str(probe.get("source", "main"))
	return info


func save_valid(slot: int) -> bool:
	return str(save_probe(slot).get("state", "missing")) in ["valid", "recovered"]


func is_corrupt(slot: int) -> bool:
	return str(save_probe(slot).get("state", "missing")) == "corrupt"


## 从 .bak 原子恢复主档；返回是否恢复成功。
func restore_from_backup(slot: int) -> bool:
	var bak_path := save_path(slot) + ".bak"
	if _read_wrapper(bak_path).is_empty():
		return false
	var bak_global := ProjectSettings.globalize_path(bak_path)
	var final_global := ProjectSettings.globalize_path(save_path(slot))
	var tmp_global := ProjectSettings.globalize_path(save_path(slot) + ".restore")
	if DirAccess.copy_absolute(bak_global, tmp_global) != OK:
		return false
	if FileAccess.file_exists(save_path(slot)):
		DirAccess.remove_absolute(final_global)
	if DirAccess.rename_absolute(tmp_global, final_global) != OK:
		DirAccess.copy_absolute(tmp_global, final_global)
		DirAccess.remove_absolute(tmp_global)
	return not _read_wrapper(save_path(slot)).is_empty()


func latest_save_slot() -> int:
	var best := -1
	var best_time := ""
	for i in range(0, MAX_SLOT + 1):
		if not save_valid(i):
			continue
		var info := save_info(i)
		var meta: Dictionary = info.get("meta", {})
		var tstr := str(meta.get("updated_at", meta.get("created_at", "")))
		if tstr > best_time:
			best_time = tstr
			best = i
	return best


## 任务结构版本迁移：旧结构 active 任务清空回可接取，已完成/奖励不回滚。
func _migrate_mission_revision() -> void:
	var completed: Array = mission_state.get("completed", [])
	# 旧 M03 已完成但主线索引落后：修正索引保证 M04 可接，不重复发奖励。
	if completed.has("main_03") and int(mission_state.get("main_index", 0)) < 3:
		mission_state["main_index"] = 3
	var active := str(mission_state.get("active", ""))
	if active == "":
		return
	var m := Data.mission_by_id(active)
	if m.is_empty() or not m.has("revision"):
		return
	var revisions: Dictionary = mission_state.get("mission_revision", {})
	var saved := int(revisions.get(active, -1))
	if saved == int(m.get("revision", 0)):
		return
	mission_state["active"] = ""
	mission_state["step"] = 0
	mission_state["progress"] = {}
	mission_state["checkpoint"] = {}
	mission_state["revision_reset"] = active


func take_pending_vehicle() -> Dictionary:
	var v := _pending_vehicle
	_pending_vehicle = {}
	return v


func take_pending_checkpoint() -> Dictionary:
	var c := _pending_checkpoint
	_pending_checkpoint = {}
	return c


func rest() -> void:
	time_of_day = fmod(time_of_day + 6.0, 24.0)
	health = max_health
	armor = minf(max_armor, armor + 25.0)
	health_changed.emit(health, armor)


func update_playtime(delta: float) -> void:
	playtime += delta
