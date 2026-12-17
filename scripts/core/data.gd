extends Node
## 数据层：加载所有 JSON 数据表。

var weapons: Dictionary = {}
var vehicles: Dictionary = {}
var shops: Dictionary = {}
var missions: Array = []
var city: Dictionary = {}
var strings: Dictionary = {}


func _ready() -> void:
	weapons = _json("res://data/weapons.json")
	vehicles = _json("res://data/vehicles.json")
	shops = _json("res://data/shops.json")
	city = _json("res://data/city.json")
	var m = _json("res://data/missions.json")
	missions = m if m is Array else []


func _json(path: String):
	if not FileAccess.file_exists(path):
		push_warning("数据文件缺失: " + path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("无法读取: " + path)
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_warning("JSON 解析失败: " + path)
		return {}
	return parsed


func weapon(id: String) -> Dictionary:
	return weapons.get(id, {})


func vehicle(id: String) -> Dictionary:
	return vehicles.get(id, vehicles.get("sedan", {}))


func shop(id: String) -> Dictionary:
	return shops.get(id, {})


func missions_of_kind(kind: String) -> Array:
	var out: Array = []
	for m in missions:
		if m is Dictionary and str(m.get("kind", "side")) == kind:
			out.append(m)
	return out


func mission_by_id(id: String) -> Dictionary:
	for m in missions:
		if m is Dictionary and str(m.get("id", "")) == id:
			return m
	return {}
