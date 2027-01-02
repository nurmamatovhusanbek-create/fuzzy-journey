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

## what a country is called on the screen (data/i18n/names_<lang>.json, written by tools/names/nations.py); the state keeps the name of the era file.
## `era`: the start the game began in, for the few names that mean another country there
static func nation(name: String, era: String = "") -> String:
	if _names_lang != lang:
		_names_lang = lang
		var path := "res://data/i18n/names_%s.json" % lang
		_names = {}
		if FileAccess.file_exists(path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary: _names = d
	if era != "" and _names.has(name + "@" + era): return String(_names[name + "@" + era])
	return String(_names.get(name, name))

static var _places: Dictionary = {}
static var _places_lang := ""

## localised province name (data/i18n/hist_<lang>.json, written with every name of every age by tools/names/build.py); an unknown name stays as it is
static func place(name: String) -> String:
	if lang == "en": return name
	if _places_lang != lang:
		_places_lang = lang
		_places = {}
		var path := "res://data/i18n/hist_%s.json" % lang
		if FileAccess.file_exists(path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary: _places = d
	return String(_places.get(name, name))

static func T(key: String, vars: Dictionary = {}) -> String:
	var s: String = _dicts.get(lang, {}).get(key, _dicts.get("en", {}).get(key, key))
	for k in vars:
		var v := str(vars[k])
		if v == "1" and lang == "en": s = _one(s, "{" + String(k) + "} ")
		s = s.replace("{" + String(k) + "}", v)
	return s

## English after the number 1: "1 turn", not "1 turns" (the Russian and Uzbek lines are written so that the number stands apart)
const ONE := {"turns": "turn", "provinces": "province", "loose ends": "loose end", "envoys": "envoy", "moves": "move", "points": "point", "diplomacy points": "diplomacy point", "nations": "nation", "saves": "save", "players": "player",
	"decisions": "decision", "offers": "offer", "generals": "general", "conditions": "condition", "men": "man", "research points": "research point", "watchtowers": "watchtower", "alert kinds": "alert kind"}
static func _one(s: String, mark: String) -> String:
	var i := s.find(mark)
	if i < 0: return s
	var a := i + mark.length()
	for w in ONE:
		var e: int = a + String(w).length()
		if s.substr(a, String(w).length()) == w and (e >= s.length() or not s.unicode_at(e) in range(97, 123)): return s.left(a) + String(ONE[w]) + s.substr(e)
	return s

static func has_key(key: String) -> bool:
	return _dicts.get(lang, {}).has(key) or _dicts.get("en", {}).has(key)

## a year as the language writes it: "1804 AD" / "218 BC"; `bare` = no "AD" mark where the year stands beside others ("1804", "218 BC")
static func year(y: int, bare: bool = false) -> String:
	if y < 0: return T("year_bc", {"y": -y})
	return str(y) if bare else T("year_ad", {"y": y})
