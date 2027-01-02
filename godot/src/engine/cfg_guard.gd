## Settings read from user://settings.cfg come from a file anyone can edit: a value is taken only when it has the type of the default and sits in the allowed set or range.
class_name TBCfgGuard
extends RefCounted

static var ENUMS: Dictionary = {
	"quality": ["auto", "low", "medium", "high"], "view": ["flat", "globe"], "map_look": ["relief", "plain"], "difficulty": ["easy", "normal", "hard"], "hc": ["off", "light", "dark"], "fx": ["off", "light", "full"], "icons": ["colour", "brass", "classic"],
	"lang": ["en", "ru", "uz"], "ui": ["small", "normal", "large"],
}
static var RANGES: Dictionary = {"text_scale": [0.8, 2.5], "vol_master": [0, 100], "vol_music": [0, 100], "vol_sfx": [0, 100], "vol_ui": [0, 100], "aggression": [0, 2], "players": [1, 8]}
const MAX_STR := 32
static var LONG: Dictionary = {"mp_url": 200}          # an address is longer than a word
const MAX_DICT := 4000

## the value to use for `key`: the loaded one when it is acceptable, else the default
static func accept(key: String, value: Variant, default: Variant) -> Variant:
	if default is bool: return value if value is bool else default
	if default is int or default is float:
		if not (value is int or value is float) or (value is float and (is_nan(value) or is_inf(value))): return default
		var v: float = float(value)
		if RANGES.has(key): v = clampf(v, float(RANGES[key][0]), float(RANGES[key][1]))
		return int(round(v)) if default is int else v
	if default is String:
		if not (value is String) or String(value).length() > int(LONG.get(key, MAX_STR)): return default
		if ENUMS.has(key) and not (value in ENUMS[key]): return default
		return value
	if default is Dictionary: return value if (value is Dictionary and value.size() <= MAX_DICT) else default
	if default is Array:                                                         # a short list of short strings (the muted alerts)
		if not (value is Array) or (value as Array).size() > 64: return default
		for e in value: if not (e is String) or String(e).length() > MAX_STR: return default
		return value
	return default

# ---------------------------------------------------------------- the file itself: it holds the player's medals, deeds and records, so a power cut in the middle of a write must not cost them
const PATH := "user://settings.cfg"
const MAX_BYTES := 4 * 1024 * 1024
static var CODE: Array = ["Object(", "Resource(", "ExtResource(", "SubResource("]          # a settings file holds words and numbers; these would have the engine build things out of it

## the settings as they were last written: the file, or the one before it when the file is damaged. Empty when there is neither
static func read_file(path: String = PATH) -> ConfigFile:
	for p in [path, path + ".bak"]:
		if not FileAccess.file_exists(p): continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null or f.get_length() == 0 or f.get_length() > MAX_BYTES: continue
		var text := f.get_as_text(); f.close()
		var words := RegEx.create_from_string("\"(?:\\\\.|[^\"\\\\])*\"").sub(text, "", true)                 # what stands between quotes is only text
		if CODE.any(func(w: String) -> bool: return words.contains(w)): continue
		var c := ConfigFile.new()
		if c.parse(text) == OK and not c.get_sections().is_empty(): return c
	return ConfigFile.new()

## writes one section and leaves the others as they are; the new file takes the old one's place only when it is whole, and the old one stays beside it
static func write_section(section: String, values: Dictionary, path: String = PATH) -> bool:
	var c := read_file(path)
	for k in values: c.set_value(section, String(k), values[k])
	var tmp := path + ".tmp"
	if c.save(tmp) != OK or ConfigFile.new().load(tmp) != OK: return false
	var whole: bool = FileAccess.file_exists(path) and ConfigFile.new().load(path) == OK       # a damaged file does not push the good copy out
	var main_abs := ProjectSettings.globalize_path(path)
	if whole:
		if FileAccess.file_exists(path + ".bak"): DirAccess.remove_absolute(main_abs + ".bak")
		DirAccess.rename_absolute(main_abs, main_abs + ".bak")
	elif FileAccess.file_exists(path): DirAccess.remove_absolute(main_abs)
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), main_abs) == OK
