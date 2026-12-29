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
## on the map and in the ring a name stands without its explanation: "Balkh (Mother of Cities)" is Balkh
static func place_short(name: String) -> String:
	var s := place(name); var i := s.find(" (")
	return s.left(i) if i > 2 else s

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
	var out := String(_places.get(name, name))
	return _old_div(out) if lang == "ru" and place_year < 1917 else out

## the start year of the game on screen (TBGame.pname sets it): a Soviet "область" is a губерния under the tsars and simply a land before them
static var place_year := 2000
const ASIAN := ["Нарынская", "Баткенская", "Ошская", "Джалал-Абадская", "Самаркандская", "Джизакская", "Павлодарская", "Мангистауская"]
static func _old_div(s: String) -> String:
	if s == "Республика Коми": return "Земля Коми"
	if s.ends_with("ский край"): s = s.trim_suffix("ский край") + "ская область"
	if not s.ends_with("кая область"): return s
	var adj := s.trim_suffix(" область")
	if adj in ASIAN: return s if place_year >= 1868 else adj + " земля"
	return adj + (" губерния" if place_year >= 1708 else " земля")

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
