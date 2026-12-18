extends Node
## 数据层：加载所有 JSON 数据表。

var weapons: Dictionary = {}
var vehicles: Dictionary = {}
var shops: Dictionary = {}
var missions: Array = []
var city: Dictionary = {}
var crime: Dictionary = {}
var building_style: Dictionary = {}
var interior_style: Dictionary = {}
var strings: Dictionary = {}


func _ready() -> void:
	weapons = _json("res://data/weapons.json")
	vehicles = _json("res://data/vehicles.json")
	shops = _json("res://data/shops.json")
	city = _json("res://data/city.json")
	crime = _json("res://data/crime.json")
	building_style = _json("res://data/building_style.json")
	interior_style = _json("res://data/interior_style.json")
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


func crime_val(section: String, key: String, default_value = 0.0):
	var sec: Dictionary = crime.get(section, {})
	return sec.get(key, default_value)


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


func i18n_key_parity() -> Array:
	## 返回 zh/en 键集合差异与空值问题列表。
	var out: Array = []
	var zh := _load_i18n("zh")
	var en := _load_i18n("en")
	for k in zh.keys():
		if not en.has(k):
			out.append("en missing: " + k)
		elif str(en[k]).strip_edges() == "":
			out.append("en empty: " + k)
	for k in en.keys():
		if not zh.has(k):
			out.append("zh missing: " + k)
		elif str(zh[k]).strip_edges() == "":
			out.append("zh empty: " + k)
	return out


func _load_i18n(code: String) -> Dictionary:
	var parsed = _json("res://data/i18n/%s.json" % code)
	return parsed if parsed is Dictionary else {}


func referenced_keys_exist() -> Array:
	## 扫描数据表里被引用的 i18n key。
	var out: Array = []
	var zh := _load_i18n("zh")
	var keys: Array = []
	for m in missions:
		if not m is Dictionary:
			continue
		for f in ["title", "brief"]:
			keys.append(str(m.get(f, "")))
		for st in m.get("steps", []):
			keys.append(str(st.get("obj", "")))
			for line in st.get("dialog", []):
				var parts := str(line).split("|", false, 1)
				if parts.size() > 1:
					keys.append(parts[1])
	for w in weapons.values():
		if w is Dictionary:
			keys.append(str(w.get("name_key", "")))
	for v in vehicles.values():
		if v is Dictionary:
			keys.append(str(v.get("name_key", "")))
	for k in keys:
		if k != "" and not zh.has(k):
			out.append("missing i18n: " + k)
	return out
