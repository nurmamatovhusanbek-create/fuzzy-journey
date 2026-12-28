## The painted pictures of the windows: which one belongs to an event, a battle, a war, the end of a game, and how it is drawn. The pictures are data/scenes/<kind>_<age>[_<tradition>].webp,
## painted by tools/gen_scenes.py: five ages (as the towns of the map, TBMapTowns) and, for scenes of a city, three ways of building. Loaded when first shown; the last few stay in memory.
class_name TBScenes
extends RefCounted

const KEEP := 10
static var _have: Dictionary = {}                  # name -> texture, oldest first
static var CITY: Array = ["court", "burn", "faith", "trade", "unrest", "triumph"]           # drawn for every way of building
static var WAYS: Array = ["west", "middle", "east"]

static func age(year: int) -> int: return 0 if year < 450 else (1 if year < 1450 else (2 if year < 1830 else (3 if year < 1935 else 4)))

## the way of building at a nation's capital
static func way(g: TBGame, n: int) -> int:
	if g == null or n <= 0 or n >= g.N1: return 0
	var p: int = g.capital_of[n]
	if p <= 0 or p >= g.world.lon.size(): return 0
	return TBMapTowns._tradition(g.world.lon[p], g.world.lat[p])

static func pic(kind: String, g: TBGame, n: int = -1) -> Texture2D:
	return named(kind, age(g.year) if g != null else 2, way(g, n if n > 0 else (g.human_id if g != null else 0)))

static func named(kind: String, a: int, w: int = 0) -> Texture2D:
	var nm := "%s_%d" % [kind, a]
	if CITY.has(kind): nm += "_west" if a >= 4 else "_" + String(WAYS[w])
	if _have.has(nm):
		var t: Texture2D = _have[nm]; _have.erase(nm); _have[nm] = t; return t
	var raw := FileAccess.get_file_as_bytes("res://data/scenes/%s.webp" % nm)
	var img := Image.new()
	if raw.is_empty() or img.load_webp_from_buffer(raw) != OK: return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_have[nm] = tex
	if _have.size() > KEEP: _have.erase(_have.keys()[0])
	return tex

## the picture fills the rectangle and keeps its proportions; `zoom` over 1 moves nearer, `fy` is the height it holds on to (0 top, 1 bottom)
static func cover(ci: CanvasItem, r: Rect2, tex: Texture2D, tint: Color, zoom: float = 1.0, fy: float = 0.62) -> void:
	if tex == null or r.size.x < 1.0 or r.size.y < 1.0: return
	var ts := tex.get_size(); var k: float = maxf(r.size.x / ts.x, r.size.y / ts.y) * zoom; var s := r.size / k
	ci.draw_texture_rect_region(tex, r, Rect2(Vector2((ts.x - s.x) * 0.5, (ts.y - s.y) * fy), s), tint)

## a shade over the picture from one alpha to another, top to bottom
static func shade(ci: CanvasItem, r: Rect2, col: Color, a0: float, a1: float) -> void:
	var c0 := TBTokens.with_a(col, a0); var c1 := TBTokens.with_a(col, a1)
	ci.draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([c0, c0, c1, c1]))

# ---------------------------------------------------------------------------------------------------------------- events
static var RANDOM: Dictionary = {"academy_charter": "learn", "army_mutinies": "unrest", "bandits": "frontier", "border_incident": "frontier", "bountiful_harvest": "harvest", "clergy_interdict": "faith", "clergy_sermons": "faith",
	"diplomatic_envoy": "pact", "famine": "drought", "foreign_tutors": "learn", "gold_strike": "industry", "golden_age": "court", "great_fire": "burn", "great_library": "learn", "guild_riots": "unrest", "heresy": "faith",
	"mercenary_company": "triumph", "merchant_charter": "trade", "merchants_demand": "trade", "merchants_strike": "trade", "military_innovation": "industry", "military_mutiny": "unrest", "natural_disaster": "storm",
	"noble_revolt": "unrest", "nobles_petition": "court", "nobles_rise": "unrest", "officers_grumble": "triumph", "peasant_uprising": "unrest", "plague": "plague", "pretender": "unrest", "railway_boom": "industry",
	"reform_clamour": "court", "royal_wedding": "court", "salon_season": "court", "scholar_discovery": "learn", "spy_ring": "learn", "trade_embargo": "trade", "trade_windfall": "trade", "veterans": "harvest"}
## words in the English title of a dated event, the first that fits decides
static var WORDS: Array = [
	["plague", "plague"], ["black death", "plague"], ["pandemic", "plague"], ["spanish flu", "plague"], ["famine", "drought"], ["drought", "drought"], ["displacement", "drought"], ["climate", "storm"], ["energy transition", "industry"],
	["trafalgar", "voyage"], ["midway", "voyage"], ["pearl harbor", "burn"], ["treasure fleets", "voyage"], ["voyage", "voyage"], ["sea road", "voyage"], ["battle of diu", "voyage"], ["black ships", "voyage"], ["submarine", "voyage"], ["court flees", "voyage"],
	["pacific", "voyage"], ["columbian", "trade"], ["tordesillas", "voyage"], ["sea ban", "trade"], ["suez canal", "trade"], ["red sea", "trade"], ["south sea", "trade"], ["dunkirk", "voyage"], ["gallipoli", "voyage"], ["scramble", "voyage"], ["over there", "voyage"],
	["great wall", "frontier"], ["hadrian's wall", "frontier"], ["berlin wall", "frontier"], ["verdun", "ruin"], ["cannae", "ruin"], ["trasimene", "ruin"], ["russian campaign", "ruin"], ["trading space", "ruin"],
	["siege", "burn"], ["fall of baghdad", "burn"], ["fall of kaifeng", "burn"], ["ctesiphon", "burn"], ["carthago", "burn"], ["world's desire", "burn"], ["jerusalem falls", "burn"], ["burning of the books", "burn"], ["timbuktu", "burn"], ["stalingrad", "burn"], ["battle of britain", "burn"], ["the weapon", "ruin"],
	["industrial", "industry"], ["arsenal", "industry"], ["factories", "industry"], ["exhibition", "industry"], ["oil", "industry"], ["automation", "industry"], ["chip", "industry"], ["fusion", "industry"], ["grid", "industry"], ["marshall", "industry"],
	["sputnik", "learn"], ["lunar", "learn"], ["quantum", "learn"], ["intelligence", "learn"], ["movable type", "learn"], ["madrasa", "learn"], ["scholars", "learn"],
	["revolt", "unrest"], ["rebellion", "unrest"], ["revolution", "unrest"], ["mutiny", "unrest"], ["turban", "unrest"], ["commune", "unrest"], ["second of may", "unrest"], ["estates-general", "unrest"], ["duce", "unrest"], ["ballots", "unrest"],
	["reformation", "faith"], ["concordat", "faith"], ["pilgrimage", "faith"], ["pantheon", "faith"], ["templars", "faith"], ["east and west divided", "faith"], ["clermont", "faith"], ["mahdi", "faith"], ["hussite", "war"],
	["treaty", "pact"], ["pact", "pact"], ["conference", "pact"], ["accord", "pact"], ["embassy", "pact"], ["union of", "pact"], ["telegram", "pact"], ["hendaye", "pact"], ["third way", "pact"], ["blocs", "pact"], ["kurultai", "pact"], ["runnymede", "pact"],
	["financial", "trade"], ["depression", "drought"], ["debt", "trade"], ["banking", "trade"], ["greying", "harvest"], ["land law", "harvest"], ["serfs", "harvest"], ["slave trade", "trade"], ["emperor travels", "triumph"], ["hundred days", "triumph"], ["thousand", "triumph"],
	["coronation", "court"], ["succession", "court"], ["reforms", "court"], ["constitution", "court"], ["restoration", "court"], ["death of", "court"], ["dies", "court"], ["council", "court"]]
static var ICON: Dictionary = {"coins": "trade", "swords": "war", "skull": "plague", "men": "triumph", "scroll": "court", "book": "learn", "shield": "frontier", "dove": "pact", "warning": "war", "flask": "learn", "crown": "court", "eye": "learn",
	"scales": "court", "star": "court", "anchor": "voyage", "globe": "war", "flag": "triumph"}
static var CATS: Dictionary = {"trade": "trade", "economy": "trade", "military": "war", "crisis": "plague", "enlightenment": "learn", "diplomacy": "pact", "disaster": "storm", "golden age": "court", "domestic": "court"}

static func of_event(e: Dictionary) -> String:
	var id := String(e.get("id", ""))
	if e.get("kind", "") == "prop": return "war" if id == "ultimatum" else ("trade" if id.contains("trade") else ("court" if id.contains("marriage") else "pact"))
	if e.get("kind", "") == "rand": return RANDOM.get(id, CATS.get(String(e.get("cat", "")).to_lower(), "court"))
	var t = e.get("title", {}); var en := (String((t as Dictionary).get("en", "")) if t is Dictionary else String(t)).to_lower()
	for kv in WORDS:
		if en.contains(String(kv[0])): return kv[1]
	return ICON.get(String(e.get("icon", "")), "court")

# ---------------------------------------------------------------------------------------------------------------- the ages of the New Game screen
static var ERA: Dictionary = {"ancient": ["war", 0, 0], "roman": ["triumph", 0, 0], "medieval": ["frontier", 1, 0], "mongol": ["pact", 1, 0], "timurid": ["faith", 1, 1], "discovery": ["voyage", 2, 0], "gunpowder": ["war", 2, 0],
	"napoleonic": ["triumph", 2, 0], "victorian": ["industry", 3, 0], "ww1": ["ruin", 3, 0], "ww2": ["war", 4, 0], "coldwar": ["voyage", 4, 0], "modern": ["court", 4, 0]}
static func of_era(id: String) -> Texture2D:
	var e: Array = ERA.get(id, ["court", 2, 0])
	return named(e[0], e[1], e[2])

## a framed picture that keeps its proportions in a column
class Frame extends Control:
	var tex: Texture2D
	func _init(t: Texture2D, high: float) -> void:
		tex = t; custom_minimum_size = Vector2(0, high); size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; clip_contents = true
		ready.connect(func():
			if TBFx.on(TBFx.LIGHT): modulate.a = 0.0; TBFx.tween(self, {"modulate:a": 1.0}, 0.35, TBFx.LIGHT))
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		TBScenes.cover(self, r, tex, Color.WHITE)
		TBScenes.shade(self, Rect2(0, size.y * 0.6, size.x, size.y * 0.4), TBTokens.BZ_SHADOW, 0.0, 0.4)
		draw_rect(r.grow(-0.5), TBTokens.with_a(TBTokens.BZ_LO, 0.9), false, 1.0); draw_rect(r.grow(-3.5), TBTokens.with_a(TBTokens.c("brass_lt"), 0.28), false, 1.0)
