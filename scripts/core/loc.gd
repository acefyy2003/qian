extends Node
## 双语本地化：JSON 词典 + {参数} 插值。

signal language_changed(lang: String)

const LANGS := ["zh", "en"]

var lang := "zh"
var _dict: Dictionary = {}
var _fallback: Dictionary = {}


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


func set_language(code: String) -> void:
	if not LANGS.has(code) or code == lang:
		return
	lang = code
	Cfg.set_setting("language", code)
	_reload()
	language_changed.emit(lang)


func toggle_language() -> void:
	set_language("en" if lang == "zh" else "zh")
