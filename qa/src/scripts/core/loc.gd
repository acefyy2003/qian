extends Node
## 双语本地化：JSON 词典 + {参数} 插值 + 控件注册刷新。

signal language_changed(lang: String)

const LANGS := ["zh", "en"]

var lang := "zh"
var _dict: Dictionary = {}
var _fallback: Dictionary = {}
var _bindings: Array = []


func _ready() -> void:
	lang = str(Cfg.settings.get("language", "zh"))
	if not LANGS.has(lang):
		lang = "zh"
	_reload()


func _reload() -> void:
	_dict = _load_lang(lang)
	_fallback = _load_lang("en" if lang == "zh" else "zh")


func _load_lang(code: String) -> Dictionary:
	var path := "res://data/i18n/%s.json" % code
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}


func t(key: String, params: Dictionary = {}) -> String:
	var s: String = str(_dict.get(key, _fallback.get(key, key)))
	if not params.is_empty():
		for k in params.keys():
			s = s.replace("{%s}" % str(k), str(params[k]))
	return s


func has_key(key: String) -> bool:
	return _dict.has(key) or _fallback.has(key)


## 注册控件文本，语言切换时统一刷新；控件释放后自动失效。
func bind(control: Object, key: String, prop: String = "text", params: Dictionary = {}) -> void:
	if control == null:
		return
	_bindings.append({"ref": weakref(control), "key": key, "prop": prop, "params": params})
	_apply_binding(_bindings.back())


func _apply_binding(b: Dictionary) -> void:
	var obj = b["ref"].get_ref() if b["ref"] is WeakRef else null
	if obj == null or not is_instance_valid(obj):
		return
	var value := t(str(b["key"]), b["params"])
	if obj is Label or obj is Button or obj is CheckButton:
		obj.set(str(b["prop"]), value)


func refresh_bindings() -> void:
	var live: Array = []
	for b in _bindings:
		var obj = b["ref"].get_ref() if b["ref"] is WeakRef else null
		if obj == null or not is_instance_valid(obj):
			continue
		_apply_binding(b)
		live.append(b)
	_bindings = live


func set_language(code: String) -> void:
	if not LANGS.has(code) or code == lang:
		return
	lang = code
	Cfg.set_setting("language", code)
	_reload()
	refresh_bindings()
	language_changed.emit(lang)


func toggle_language() -> void:
	set_language("en" if lang == "zh" else "zh")


# ------------------------------------------------------------------ 格式化
func thousands(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if v < 0 else "") + out


func mission_count(n: int) -> String:
	var key := "menu.mission_count_one" if n == 1 else "menu.mission_count_other"
	return t(key, {"n": n})


func slot_name(slot: int) -> String:
	if slot <= 0:
		return t("save.slot_auto")
	return t("save.slot_n", {"n": slot})


func format_datetime(raw: String) -> String:
	if raw.length() >= 16:
		return raw.substr(0, 16).replace("T", " ")
	return raw


const SAVE_TITLE_ALIAS := {
	"mission.main_01.title": "mission.m01.title",
	"mission.main_02.title": "mission.m02.title",
}


## 存档摘要任务名：优先用保存时的 key 按当前语言重译，旧档回退到已存文本。
func save_mission_title(meta: Dictionary) -> String:
	var summary: Dictionary = meta.get("summary", {})
	var key := str(summary.get("mission_title_key", ""))
	if key != "":
		if SAVE_TITLE_ALIAS.has(key):
			key = str(SAVE_TITLE_ALIAS[key])
		if has_key(key):
			return t(key)
	var legacy := str(summary.get("mission_title", ""))
	if legacy != "":
		return legacy
	return t("menu.free_mode")
