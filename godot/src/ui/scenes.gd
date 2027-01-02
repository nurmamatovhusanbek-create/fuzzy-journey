## The pictures of the windows: which one belongs to an event, a battle, a war, the end of a game, and how it is drawn. They are real paintings and photographs in the public domain
## (data/art/<key>.pic; tools/art/gallery.txt says which one fits what, tools/art/build_gallery.py makes them and data/art.json). A dated event has its own picture where one was painted;
## anything else takes the best of its kind for the age and the land it happens in. Every kind has something for every age and land (tests/scenes.gd).
## Loaded when first shown; the last few stay in memory. The texture knows what it shows: caption(tex).
class_name TBScenes
extends RefCounted

const KEEP := 6
static var _have: Dictionary = {}                  # name -> texture, oldest first
static var PART: Dictionary = {"arab": "middle", "turan": "middle", "india": "middle", "africa": "middle", "steppe": "middle", "china": "east", "japan": "east", "seasia": "east"}       # way of building -> part of the world; the others are the west

static func age(year: int) -> int: return TBMapTowns.age_of(year)

## the way of building at a nation's capital
static func way(g: TBGame, n: int) -> String:
	if g == null or n <= 0 or n >= g.N1: return "europe"
	var p: int = g.capital_of[n]
	if p <= 0 or p >= g.world.lon.size(): return "europe"
	return TBMapTowns.STYLES[TBMapTowns.style(g.world.vlon[p], g.world.vlat[p], age(g.year))]

static func pic(kind: String, g: TBGame, n: int = -1) -> Texture2D:
	return named(kind, age(g.year) if g != null else 2, way(g, n if n > 0 else (g.human_id if g != null else 0)), g.turn if g != null else 0)

# ---------------------------------------------------------------------------------------------------------------- the gallery
static var _art: Dictionary = {}                   # key -> {k kinds, a ages, w lands, e dated events, y the height that stays in view, t title, by, on}
static var _of: Dictionary = {}                    # id of a dated event -> key

static func gallery() -> Dictionary:
	if _art.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/art.json"))
		_art = j if j is Dictionary else {"": {}}
		for k in _art:
			for id in (_art[k] as Dictionary).get("e", []): _of[id] = k
	return _art

static func part(w: String) -> String: return PART.get(w, "west")

## the picture of a kind that fits an age and a land best; `salt` picks among those that fit equally well. "" when none really fits
static func choose(kind: String, a: int, w: String, salt: int = 0, not_these: Dictionary = {}) -> String:
	var best: Array = []; var top := 3.4
	for k in gallery():
		var d: Dictionary = _art[k]; var ks: Array = d.get("k", [])
		if not ks.has(kind) or not_these.has(k): continue
		var ws: Array = d["w"]; var s := 0.0
		if ws.has(w): s = 4.0
		elif ws.has("*"): s = 2.6
		elif ws.any(func(x) -> bool: return part(x) == part(w)): s = 2.4
		var far := 9.0
		for y in d["a"]: far = minf(far, absf(float(y) - a))
		s += (3.0 if far < 0.5 else 1.0 - 2.0 * far) + (0.5 if ks[0] == kind else 0.0)
		if s > top + 0.01: top = s; best = [k]
		elif absf(s - top) <= 0.01: best.append(k)
	return "" if best.is_empty() else String(best[absi(hash(salt * 7919 + kind.hash())) % best.size()])

static func art(key: String) -> Texture2D:
	if _have.has(key):
		var t: Texture2D = _have[key]; _have.erase(key); _have[key] = t; return t
	var raw := FileAccess.get_file_as_bytes("res://data/art/%s.pic" % key); var img := Image.new()
	if raw.is_empty() or img.load_webp_from_buffer(raw) != OK: return null
	var d: Dictionary = gallery().get(key, {})
	return _keep(key, img, {"y": float(d.get("y", 0.55)), "art": key})

## small pictures for the cards of a window: one for each kind asked for, no picture twice. An empty array when the skin shows none (high contrast)
static var _small: Dictionary = {}                 # key -> texture, oldest first
static func cards(kinds: Array, g: TBGame, salt: int = 0) -> Array:
	if g == null or TBTokens.is_hc() or TBKit.text_scale >= 1.4: return []
	var out: Array = []; var used := {}; var a := age(g.year); var w := way(g, g.human_id)
	for kind in kinds:
		var key := choose(String(kind), a, w, salt, used); used[key] = true
		out.append(small(key))
	return out
static func small(key: String) -> Texture2D:
	if _small.has(key):
		var t: Texture2D = _small[key]; _small.erase(key); _small[key] = t; return t
	var raw := FileAccess.get_file_as_bytes("res://data/art/s/%s.pic" % key); var img := Image.new()
	if key == "" or raw.is_empty() or img.load_webp_from_buffer(raw) != OK: return null
	img.generate_mipmaps(); var tex := ImageTexture.create_from_image(img)
	tex.set_meta("y", float(gallery().get(key, {}).get("y", 0.55))); tex.set_meta("art", key)
	_small[key] = tex
	if _small.size() > 36: _small.erase(_small.keys()[0])
	return tex

static func _keep(key: String, img: Image, meta: Dictionary) -> Texture2D:
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	for m in meta: tex.set_meta(m, meta[m])
	_have[key] = tex
	if _have.size() > KEEP: _have.erase(_have.keys()[0])
	return tex

## who made the picture and when ("J. M. W. Turner, 1812")
static func caption(tex: Texture2D, full: bool = false) -> String:
	if tex == null or not tex.has_meta("art"): return ""
	var d: Dictionary = gallery().get(tex.get_meta("art"), {}); var by := String(d.get("by", "")); var on := String(d.get("on", ""))
	var s: String = by if on == "" else (on if by == "" else "%s, %s" % [by, on])
	return "%s. %s" % [d.get("t", ""), s] if full and d.get("t", "") != "" else s

static func named(kind: String, a: int, w: String = "europe", salt: int = 0) -> Texture2D:
	var key := choose(kind, a, w, salt)
	return art(key) if key != "" else null

## the picture fills the rectangle and keeps its proportions; `zoom` over 1 moves nearer, `fy` is the height it holds on to (0 top, 1 bottom; the picture's own when left out)
static func cover(ci: CanvasItem, r: Rect2, tex: Texture2D, tint: Color, zoom: float = 1.0, fy: float = -1.0) -> void:
	if tex == null or r.size.x < 1.0 or r.size.y < 1.0: return
	if fy < 0.0: fy = float(tex.get_meta("y", 0.62))
	var ts := tex.get_size(); var k: float = maxf(r.size.x / ts.x, r.size.y / ts.y) * zoom; var s := r.size / k
	ci.draw_texture_rect_region(tex, r, Rect2(Vector2((ts.x - s.x) * 0.5, (ts.y - s.y) * fy), s), tint)

## the same, cut to a shape that lies inside the rectangle
static func cover_shape(ci: CanvasItem, r: Rect2, shape: PackedVector2Array, tex: Texture2D, tint: Color = Color.WHITE, fy: float = -1.0, zoom: float = 1.0) -> void:
	if tex == null or r.size.x < 1.0 or r.size.y < 1.0: return
	if fy < 0.0: fy = float(tex.get_meta("y", 0.62))
	var ts := tex.get_size(); var k: float = maxf(r.size.x / ts.x, r.size.y / ts.y) * zoom; var s := r.size / k; var o := Vector2((ts.x - s.x) * 0.5, (ts.y - s.y) * fy)
	var uv := PackedVector2Array()
	for q in shape: uv.append((o + (q - r.position) / k) / ts)
	ci.draw_colored_polygon(shape, tint, uv, tex)

## the picture at the head of a window: its kind in the land and the age of the game. Each window asks with its own number, so that two windows of one kind show two pictures
static func head(kind: String, g: TBGame, salt: int = 0) -> Texture2D:
	if g == null or TBTokens.is_hc(): return null
	var key := choose(kind, age(g.year), way(g, g.human_id), salt)
	return art(key) if key != "" else null

## the picture of a province: a court in a capital, ships on a coast, a frontier in the mountains, fields elsewhere; painted for the land it lies in
static func of_province(g: TBGame, p: int) -> Texture2D:
	var key := province_key(g, p)
	return art(key) if key != "" else null
static func province_key(g: TBGame, p: int) -> String:
	if g == null or p < 0 or p >= g.P or TBTokens.is_hc(): return ""
	var a := age(g.year); var kind := "harvest"
	if g.owner[p] != 0 and g.capital_of[g.owner[p]] == p: kind = "court"
	elif p < g.world.geo.size() and g.world.geo[p] & 1: kind = "voyage" if p % 3 == 0 else "trade"
	elif p < g.world.terr.size() and g.world.terr[p] == 2: kind = "frontier"
	return choose(kind, a, TBMapTowns.STYLES[TBMapTowns.style(g.world.vlon[p], g.world.vlat[p], a)], p)

## the sheet of soldiers (data/soldiers.pic, modelled by tools/forge3d/soldiers.py): eight columns; for each row of figures two rows of cells, the whole man and then only his coat in grey
const MAN := Vector2(192, 256)
const MEN_DRAB := Vector2i(20, 21)          # helmet, modern
const TANKS := 22                            # from this column on
static var MEN: Array = ["legionary", "celt", "parthian", "han", "african", "indian", "jaguar", "knight", "rus", "sipahi", "mongol", "ming", "samurai", "musketeer", "pikeman", "strelets", "janissary", "grenadier", "rifleman", "fezman", "helmet", "modern", "renault_ft", "t34", "sherman", "tiger", "abrams", "t90", "leopard"]
## who fights for a land, by age; the columns are TBMapTowns.STYLES: europe med rus arab turan india china japan seasia africa mesoam steppe
static var FIGHTS: Array = [
	["celt", "legionary", "celt", "parthian", "parthian", "indian", "han", "han", "han", "african", "jaguar", "parthian"],
	["knight", "knight", "rus", "sipahi", "sipahi", "indian", "ming", "samurai", "ming", "african", "jaguar", "mongol"],
	["musketeer", "musketeer", "strelets", "janissary", "sipahi", "indian", "ming", "samurai", "ming", "african", "musketeer", "mongol"],
	["rifleman", "rifleman", "rifleman", "fezman", "fezman", "fezman", "rifleman", "rifleman", "rifleman", "fezman", "rifleman", "rifleman"]]
static var _men: Texture2D; static var _men_none := false
static func men() -> Texture2D:
	if _men == null and not _men_none:
		var img := Image.new(); var raw := FileAccess.get_file_as_bytes("res://data/soldiers.pic")
		if raw.is_empty() or img.load_webp_from_buffer(raw) != OK: _men_none = true; return null
		img.convert(Image.FORMAT_RGBA8); img.generate_mipmaps(); _men = ImageTexture.create_from_image(img)
	return _men
static func man_of(g: TBGame, o: int) -> int:
	var w: int = maxi(0, TBMapTowns.STYLES.find(way(g, o))); var y: int = g.year; var a: int = age(y)
	if y >= 1980: return MEN.find("modern")
	if y >= 1915: return MEN.find("helmet")
	var who: String = FIGHTS[mini(a, 3)][w]
	if a == 2:
		if who == "musketeer" and y < 1550 and w == 10: who = "jaguar"
		elif who == "musketeer" and y < 1620: who = "pikeman"
		elif who == "strelets" and y >= 1700: who = "musketeer"
		if who == "musketeer" and y >= 1790: who = "grenadier"
	return MEN.find(who)
## the tank that stands behind the men of a land when there are many, or -1: the types that fought there, by where its capital lies
static func tank_of(g: TBGame, o: int) -> int:
	var y: int = g.year
	if y < 1917: return -1
	if y < 1937: return MEN.find("renault_ft")
	var p: int = g.capital_of[o]; var lon: float = g.world.vlon[p] if p > 0 and p < g.world.vlon.size() else 0.0; var w: String = way(g, o)
	var west: bool = lon < -30.0 or (lon < 5.5 and lon > -20.0) or (lon > 110.0 and g.world.vlat[p] < -11.0)
	if y < 1980:
		if west or w == "japan": return MEN.find("sherman")
		return MEN.find("tiger") if y < 1950 and w in ["europe", "med"] and lon < 17.0 else MEN.find("t34")
	if lon < -30.0 and g.world.vlat[p] > 24.0 or (west and lon > 110.0) or w == "arab": return MEN.find("abrams")
	return MEN.find("leopard") if w in ["europe", "med", "japan"] else MEN.find("t90")
## one figure in a rectangle (three wide to four high), its coat in the country's colour
static func draw_man(ci: CanvasItem, r: Rect2, c: int, coat: Color, tone: Color = Color.WHITE) -> void:
	var tex := men()
	if tex == null: return
	if c == MEN_DRAB[0] or c == MEN_DRAB[1]: coat = TBTokens.P_DRAB.lerp(coat, 0.30)              # from 1915 on a man in the field does not want to be seen: the colour is only a cast
	var src := Rect2(Vector2(c % 8, (c / 8) * 2) * MAN, MAN)
	ci.draw_texture_rect_region(tex, r, src, tone); src.position.y += MAN.y
	ci.draw_texture_rect_region(tex, r, src, coat * tone)
## a country's cloth: its colour, bright enough to be seen on a small figure
static func coat_of(rgb: int) -> Color:
	var c := Color.hex((rgb << 8) | 0xFF); c.s = minf(0.66, c.s * 0.95); c.v = clampf(c.v * 1.15, 0.50, 0.84)                    # dyed wool, not paint
	return c
## a shade over the picture from one alpha to another, top to bottom
static func shade(ci: CanvasItem, r: Rect2, col: Color, a0: float, a1: float) -> void:
	var c0 := TBTokens.with_a(col, a0); var c1 := TBTokens.with_a(col, a1)
	ci.draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([c0, c0, c1, c1]))

## the same shade inside a shape with hollow corners: it reaches the frame everywhere and leaves no step where a rectangle would have to stop. `r` = where it runs from a0 to a1; along x or down y
static func veil(ci: CanvasItem, shape: PackedVector2Array, r: Rect2, col: Color, a0: float, a1: float, along_x: bool = false) -> void:
	if r.size.x < 1.0 or r.size.y < 1.0: return
	for pg in Geometry2D.intersect_polygons(shape, PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])):
		var cols := PackedColorArray()
		for q in pg: cols.append(TBTokens.with_a(col, lerpf(a0, a1, clampf(((q.x - r.position.x) / r.size.x) if along_x else ((q.y - r.position.y) / r.size.y), 0.0, 1.0))))
		TBBz.poly_g(ci.get_canvas_item(), pg, cols)

## a picture in a shape that melts into what lies under it: whole down to `solid` (0..1 of r's height), gone at the foot
static func melt(ci: CanvasItem, r: Rect2, shape: PackedVector2Array, tex: Texture2D, solid: float) -> void:
	if tex == null or r.size.x < 1.0 or r.size.y < 1.0: return
	var ts := tex.get_size(); var k: float = maxf(r.size.x / ts.x, r.size.y / ts.y); var s := r.size / k; var o := Vector2((ts.x - s.x) * 0.5, (ts.y - s.y) * float(tex.get_meta("y", 0.62)))
	var ys: Array = [r.position.y, r.position.y + r.size.y * solid, r.position.y + r.size.y * lerpf(solid, 1.0, 0.5), r.end.y]; var al: Array = [1.0, 1.0, 0.42, 0.0]
	for i in 3:
		for pg in Geometry2D.intersect_polygons(shape, PackedVector2Array([Vector2(r.position.x, ys[i]), Vector2(r.end.x, ys[i]), Vector2(r.end.x, ys[i + 1]), Vector2(r.position.x, ys[i + 1])])):
			var uv := PackedVector2Array(); var cols := PackedColorArray()
			for q in pg: uv.append((o + (q - r.position) / k) / ts); cols.append(TBTokens.with_a(Color.WHITE, lerpf(al[i], al[i + 1], clampf((q.y - ys[i]) / maxf(0.01, ys[i + 1] - ys[i]), 0.0, 1.0))))
			ci.draw_polygon(pg, cols, uv, tex)

## a picture whose light changes from left to right: `xs` are places along r (0..1), `al` how much of it is seen there. What is behind it shows through where it is dim
static func fade_x(ci: CanvasItem, r: Rect2, shape: PackedVector2Array, tex: Texture2D, xs: Array, al: Array, k: float = 1.0) -> void:
	if tex == null or r.size.x < 1.0 or r.size.y < 1.0 or k <= 0.0: return
	var ts := tex.get_size(); var z: float = maxf(r.size.x / ts.x, r.size.y / ts.y); var s := r.size / z; var o := Vector2((ts.x - s.x) * 0.5, (ts.y - s.y) * float(tex.get_meta("y", 0.62)))
	for i in xs.size() - 1:
		var a: float = r.position.x + r.size.x * float(xs[i]); var b: float = r.position.x + r.size.x * float(xs[i + 1])
		if b - a < 0.5: continue
		for pg in Geometry2D.intersect_polygons(shape, PackedVector2Array([Vector2(a, r.position.y), Vector2(b, r.position.y), Vector2(b, r.end.y), Vector2(a, r.end.y)])):
			var uv := PackedVector2Array(); var cols := PackedColorArray()
			for q in pg: uv.append((o + (q - r.position) / z) / ts); cols.append(TBTokens.with_a(TBTokens.P_BONE, k * lerpf(float(al[i]), float(al[i + 1]), clampf((q.x - a) / (b - a), 0.0, 1.0))))
			ci.draw_polygon(pg, cols, uv, tex)

## the maker's name in the lower right corner of a picture, on a shade of its own
static func signed(ci: CanvasItem, r: Rect2, tex: Texture2D, shape: PackedVector2Array = PackedVector2Array()) -> void:
	var s := caption(tex)
	if s == "" or r.size.x < 300.0 or r.size.y < 100.0: return
	var f := TBKit.body(); var z := TBKit.fs(12); var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
	if w > r.size.x - 24.0: return
	var foot := Rect2(r.position.x, r.end.y - 52.0, r.size.x, 52.0); var hollow: float = 6.0 if shape.size() > 4 else 0.0
	if shape.is_empty(): shade(ci, foot, TBTokens.P_NIGHT, 0.0, 0.66)
	else: veil(ci, shape, foot, TBTokens.P_NIGHT, 0.0, 0.70)
	ci.draw_string(f, Vector2(r.end.x - w - 10.0 - hollow, r.end.y - 10.0 - hollow), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, TBTokens.with_a(TBTokens.P_BONE, 0.82))

## the same, from left to right
static func shade_x(ci: CanvasItem, r: Rect2, col: Color, a0: float, a1: float) -> void:
	var c0 := TBTokens.with_a(col, a0); var c1 := TBTokens.with_a(col, a1)
	ci.draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([c0, c1, c1, c0]))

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
static var ICON: Dictionary = {"coins": "trade", "swords": "war", "plague": "plague", "grave": "ruin", "torch": "unrest", "men": "triumph", "scroll": "court", "book": "learn", "shield": "frontier", "dove": "pact", "warning": "war", "flask": "learn", "crown": "court", "eye": "learn",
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

## words in the title of a dated event that say where it happens; without one it is the player's own land
static var WHERE: Array = [["great wall", "china"], ["kaifeng", "china"], ["ming", "china"], ["qing", "china"], ["qin ", "china"], ["han ", "china"], ["treasure fleets", "china"], ["boxer", "china"], ["taiping", "china"], ["opium", "china"], ["movable type", "china"],
	["baghdad", "arab"], ["jerusalem", "arab"], ["mahdi", "arab"], ["suez", "arab"], ["red sea", "arab"], ["ctesiphon", "arab"], ["templars", "europe"], ["timbuktu", "africa"], ["samarkand", "turan"], ["timur", "turan"], ["kurultai", "steppe"], ["mughal", "india"], ["sepoy", "india"], ["panipat", "india"], ["battle of diu", "india"],
	["black ships", "japan"], ["meiji", "japan"], ["sekigahara", "japan"], ["pearl harbor", "seasia"], ["midway", "seasia"], ["hadrian", "europe"], ["berlin", "europe"], ["verdun", "europe"], ["runnymede", "europe"], ["reformation", "europe"], ["battle of britain", "europe"], ["stalingrad", "rus"], ["serfs", "rus"], ["russian", "rus"],
	["cannae", "med"], ["trasimene", "med"], ["pantheon", "med"], ["carthago", "med"], ["clermont", "med"], ["tordesillas", "med"], ["world's desire", "med"], ["second of may", "med"], ["duce", "med"]]
static func for_event(e: Dictionary, g: TBGame) -> Texture2D:
	gallery()
	if _of.has(String(e.get("id", ""))):
		var own := art(_of[String(e["id"])])
		if own != null: return own
	var t = e.get("title", {}); var en := (String((t as Dictionary).get("en", "")) if t is Dictionary else String(t)).to_lower()
	if g != null and e.get("kind", "") != "rand":
		for kv in WHERE:
			if en.contains(String(kv[0])): return named(of_event(e), age(g.year), kv[1], g.turn)
	return pic(of_event(e), g)

# ---------------------------------------------------------------------------------------------------------------- the ages of the New Game screen
## the painting an age is announced with: whole behind the globe on the New Game screen, small in its dialog
static var ERA_ART: Dictionary = {"title": "an_carthage2.0", "ancient": "an_alps.0", "roman": "an_syracuse.0", "medieval": "me_devol.0", "mongol": "va_igor.0", "timurid": "ve_beggar.1", "discovery": "cl_embark.0",
	"gunpowder": "ko_poltava.0", "napoleonic": "gr_eylau.0", "victorian": "tu_rain.0", "ww1": "na_nash.2", "ww2": "h_dunkirk", "coldwar": "us_control", "modern": "us_night"}
static func backdrop(id: String) -> Texture2D: return art(ERA_ART[id]) if ERA_ART.has(id) and not TBTokens.is_hc() else null
static func of_era(id: String) -> Texture2D: return art(ERA_ART.get(id, "title"))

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
		TBScenes.cover_shape(self, r, TBBz.scoop(0, 0, size.x, size.y, 10.0), tex)
		TBScenes.signed(self, r, tex, TBBz.scoop(0, 0, size.x, size.y, 10.0))
		TBPic.rim(get_canvas_item(), r, 10.0)
