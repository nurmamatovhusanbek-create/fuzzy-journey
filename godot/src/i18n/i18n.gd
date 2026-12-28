## Tiny i18n: JSON dictionaries in res://data/i18n/<lang>.json. T("key", {var: value}).
class_name TBI18n
extends RefCounted

static var lang := "en"
static var _dicts := {}

static func load_lang(l: String) -> void:
	if not _dicts.has("en"):
		_dicts["en"] = _read("en")
	if l != "en" and not _dicts.has(l):
		_dicts[l] = _read(l)
	lang = l if _dicts.has(l) else "en"

static func _read(l: String) -> Dictionary:
	var path := "res://data/i18n/%s.json" % l
	if not FileAccess.file_exists(path): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

static var _names: Dictionary = {}
static var _names_lang := ""

## display name of a nation / polity: Russian atlas names when the language is Russian (state keeps the English id name)
static func nation(name: String) -> String:
	if lang == "en": return name
	if _names_lang != lang:
		_names_lang = lang
		var path := "res://data/i18n/names_%s.json" % lang
		_names = {}
		if FileAccess.file_exists(path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary: _names = d
	return String(_names.get(name, name))

static var _places: Dictionary = {}
static var _places_lang := ""

## localised province / region name (Russian atlas forms); unknown names stay as they are
static func place(name: String) -> String:
	if lang == "en": return name
	if _places_lang != lang:
		_places_lang = lang
		var path := "res://data/i18n/places_%s.json" % lang
		_places = {}
		if FileAccess.file_exists(path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary: _places = d
		var hpath := "res://data/i18n/hist_%s.json" % lang                        # the names the provinces had in earlier eras (tools/hist)
		if FileAccess.file_exists(hpath):
			var hd = JSON.parse_string(FileAccess.get_file_as_string(hpath))
			if hd is Dictionary: for k in hd: if not _places.has(k): _places[k] = hd[k]
	return String(_places.get(name, name))

static func T(key: String, vars: Dictionary = {}) -> String:
	var s: String = _dicts.get(lang, {}).get(key, _dicts.get("en", {}).get(key, key))
	for k in vars:
		s = s.replace("{" + String(k) + "}", str(vars[k]))
	return s

static func has_key(key: String) -> bool:
	return _dicts.get(lang, {}).has(key) or _dicts.get("en", {}).has(key)

## a year as the language writes it: "1804 AD" / "218 BC"; `bare` = no "AD" mark where the year stands beside others ("1804", "218 BC")
static func year(y: int, bare: bool = false) -> String:
	if y < 0: return T("year_bc", {"y": -y})
	return str(y) if bare else T("year_ad", {"y": y})
