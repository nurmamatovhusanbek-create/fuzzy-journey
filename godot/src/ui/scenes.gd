## The pictures of the windows: which one belongs to an event, a battle, a war, the end of a game, and how it is drawn. They are real paintings and photographs in the public domain
## (data/art/<key>.pic; tools/art/gallery.txt says which one fits what, tools/art/build_gallery.py makes them and data/art.json). A dated event has its own picture where one was painted;
## anything else takes the best of its kind for the age and the land it happens in. Every kind has something for every age and land (tests/scenes.gd).
## Loaded when first shown; the last few stay in memory. The texture knows what it shows: caption(tex).
class_name TBScenes
extends RefCounted

const KEEP := 6
static var _have: Dictionary = {}                  # name -> texture, oldest first

static func age(year: int) -> int: return TBMapTowns.age_of(year)

# ---------------------------------------------------------------------------------------------------------------- the lands
## A picture belongs to a land and is shown in no other (but for its near neighbours, see NEAR). Every province lies in one of them, by the country of today it is part of and by the year:
## the steppe north of the Black Sea is the nomads' until Russia has it, Roman Africa is Mediterranean, Anatolia is Greek before the Turks come.
static var LANDS: Array = ["europe", "med", "rus", "arab", "egypt", "maghreb", "persia", "turan", "steppe", "india", "china", "korea", "japan", "seasia", "africa", "namerica", "farwest", "mesoam", "samerica", "oceania", "polar"]
static var NEAR: Dictionary = {"europe": ["med"], "med": ["europe"], "rus": [], "arab": ["egypt"], "egypt": ["arab"], "maghreb": ["arab"], "persia": ["turan"], "turan": ["persia"], "steppe": [], "india": [], "china": [], "korea": ["china"], "japan": [], "seasia": [],
	"africa": [], "namerica": ["farwest"], "farwest": ["namerica"], "mesoam": ["samerica"], "samerica": ["mesoam"], "oceania": [], "polar": []}
static var BY_COUNTRY: Dictionary = {"europe": "aut bel blr che cze deu dnk est fin fra fro gbr ggy hun imn irl isl jey lie ltu lux lva mda nld nor pol rou svk swe ald gib mco", "med": "alb and bgr bih cyn cyp esb esp grc hrv ita kos mkd mlt mne prt smr srb svn vat wsb arm geo",
	"rus": "rus ukr", "arab": "are bhr irq isr jor kwt lbn omn psx qat sau syr tur yem", "egypt": "egy", "maghreb": "dza lby mar sah tun", "persia": "irn aze", "turan": "afg kgz tjk tkm uzb", "steppe": "kaz kab mng", "india": "bgd btn ind kas lka mdv npl pak iot",
	"china": "chn hkg mac twn", "korea": "kor prk", "japan": "jpn", "seasia": "brn idn khm lao mmr mys phl sgp tha tls vnm pga", "africa": "ago bdi ben bfa bwa caf civ cmr cod cog com cpv dji eri eth gab gha gin gmb gnb gnq ken lbr lso mdg mli moz mrt mus mwi nam ner nga rwa sds sdn sen shn sle sol som stp swz syc tcd tgo tza uga zaf zmb zwe",
	"namerica": "usa can bmu spm", "mesoam": "abw aia atg bhs blm blz brb cri cub cuw cym dma dom gtm grd hnd hti jam kna lca maf mex msr nic pan pri slv sxm tca tto usg vct vgb vir clp", "samerica": "arg bol bra chl col ecu flk guy per pry sur ury ven sgs",
	"oceania": "asm atc aus cok csi fji fsm gum kir mhl mnp ncl nfk niu nru nzl pcn plw png pyf slb ton tuv umi vut wlf wsm hmd ioa", "polar": "ata atf grl"}
static var _country: Dictionary = {}
static func land(w: TBWorld, p: int, year: int) -> String:
	if p < 0 or p >= w.id.size(): return "europe"
	if _country.is_empty():
		var t := {}
		for l in BY_COUNTRY: for c in String(BY_COUNTRY[l]).split(" "): t[c] = l
		_country = t
	var id: String = w.id[p]; var c := id.left(3); var lon: float = w.vlon[p]; var lat: float = w.vlat[p]; var s: String = _country.get(c, "europe")
	match c:
		"usa":
			if lon < -150.0 and lat < 30.0: return "oceania"
			return "polar" if lat > 62.0 else ("farwest" if lon < -95.5 else "namerica")
		"can": return "polar" if lat > 61.0 else ("farwest" if lon < -96.0 else "namerica")
		"fra": return ("samerica" if lon < -30.0 else ("africa" if lat < 0.0 else "europe"))
		"chl": return "oceania" if lon < -100.0 else "samerica"
		"nld": return "mesoam" if lon < -30.0 else "europe"
		"rus":
			if lat > 66.5 or (lat > 61.5 and lon > 60.0): return "polar"
			if lon < 23.0: return "europe"
			if lon > 85.0 and lat < 58.0: return "steppe"                                            # Baikal and the Amur lie nearer to Mongolia than to Moscow
			if (lon > 60.0 and year < 1600) or (lat < 52.0 and lon > 38.0 and year < 1556): return "steppe"
		"ukr":
			if lon < 26.0: return "europe" if year >= 1350 and year < 1939 else "rus"
			if lat < 48.8 and lon > 29.5 and year < 1770: return "steppe"
		"blr": return "rus" if year < 1386 or year >= 1772 else "europe"
		"tur": return "med" if year < 1075 else "arab"
		"arm", "geo": return "rus" if year >= 1801 and year < 1991 else "med"
		"aze": return "rus" if year >= 1813 and year < 1991 else "persia"
		"dza", "lby", "mar", "tun": return "med" if year < 640 and lat > 30.0 else "maghreb"
		"chn": return "turan" if lon < 92.0 and lat > 36.5 else ("steppe" if lat > 41.5 and lon > 97.0 and lon < 118.0 else "china")
		"idn": return "oceania" if lon > 131.0 else "seasia"
		"nor", "swe", "fin": return "polar" if lat > 69.5 else "europe"
	return s

## the years before the ships came: in the new worlds the peoples of the land live as they did, whatever the calendar says; and where they still rule themselves, later too
static var SETTLED: Dictionary = {"namerica": 1607, "farwest": 1700, "mesoam": 1521, "samerica": 1533, "oceania": 1788}
static func age_in(l: String, year: int, free: bool = false) -> int:
	var a := age(year)
	return 1 if a >= 2 and SETTLED.has(l) and (year < int(SETTLED[l]) or (free and year < 1890)) else a
## does nation n keep the old life of the new worlds? (a tribe, or nobody at all)
static func free_people(g: TBGame, n: int) -> bool: return n <= 0 or (n < g.regime.size() and g.regime[n] == 0)

## the land a nation's capital lies in
static func way(g: TBGame, n: int) -> String:
	if g == null or n <= 0 or n >= g.N1: return "europe"
	var p: int = g.capital_of[n]
	return land(g.world, p, g.year) if p > 0 and p < g.world.lon.size() else "europe"
static func age_at(g: TBGame, n: int) -> int: return age_in(way(g, n), g.year, free_people(g, n))

static func pic(kind: String, g: TBGame, n: int = -1) -> Texture2D:
	if g == null: return named(kind, 2)
	var m: int = n if n > 0 else g.human_id
	var key := choose(kind, age_at(g, m), way(g, m), g.turn, {}, seat(g, m), g.year)
	return art(key) if key != "" else null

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

## what stands in for a kind of picture a land has none of: the nearest thing that is painted there
static var ELSE: Dictionary = {"war": ["triumph", "frontier"], "ruin": ["war", "plague", "drought", "frontier"], "burn": ["war", "ruin", "unrest"], "unrest": ["war", "court", "triumph"], "triumph": ["court", "war", "faith"], "court": ["triumph", "pact", "learn", "faith", "trade"],
	"pact": ["court", "trade", "triumph"], "learn": ["faith", "court", "industry"], "faith": ["court", "learn", "triumph", "ruin"], "trade": ["voyage", "harvest", "court"], "voyage": ["trade", "storm", "frontier"], "industry": ["trade", "learn", "harvest"],
	"harvest": ["trade", "frontier"], "drought": ["ruin", "frontier", "harvest"], "plague": ["ruin", "drought", "faith"], "storm": ["voyage", "frontier"], "frontier": ["harvest", "voyage", "storm"]}

## how well a picture's land serves another: its own 3, a near one 2, one that shows no land at all 1, any other 0 (never shown)
static func fits(ws: Array, l: String) -> int:
	if ws.has(l): return 3
	for x in NEAR.get(l, []): if ws.has(x): return 2
	return 1 if ws.has("*") else 0

## the picture of a kind that fits an age and a land best; `salt` picks among those that fit equally well. The land comes before all else: a picture of another land is never taken. Where a land has none of
## that kind and age, first a neutral one (a sea, a storm, a machine), then the nearest kind painted there, then the same kind of an age before or after; "" only when nothing at all is left
## `at` (longitude, latitude) and `year`: the place and time it is for. The nearest picture is taken, so that Mecca does not show Constantinople, nor 1492 the crowning of Napoleon
static func choose(kind: String, a: int, l: String, salt: int = 0, not_these: Dictionary = {}, at: Vector2 = Vector2.INF, year: int = 0, strict: bool = false) -> String:
	var best: Array = []; var top := -INF; var subs: Array = ELSE.get(kind, [])
	for k in gallery():
		var d: Dictionary = _art[k]; var ks: Array = d.get("k", [])
		if ks.is_empty() or not_these.has(k): continue
		var f := fits(d["w"], l)
		if f == 0: continue
		var far := 9
		for y in d["a"]: far = mini(far, absi(int(y) - a))
		var s := 0.0
		if ks.has(kind): s = ([0.0, 9.2, 9.6, 10.0][f] + (0.3 if ks[0] == kind else 0.0)) if far == 0 else ([0.0, 4.0, 5.2, 6.0][f] if far == 1 else 0.0)
		elif far == 0 and f > 1:
			for i in subs.size(): if ks.has(subs[i]): s = 8.0 - 0.4 * i - (0.5 if f == 2 else 0.0); break
			if s == 0.0: s = 3.0 if f == 3 else 2.6                                             # anything of this land and age
		elif far == 1 and f == 3: s = 2.0
		elif far == 0: s = 1.0 if (ks.has("storm") or ks.has("voyage")) else 0.0
		elif f == 3: s = 0.5 / far
		if s <= 0.0: continue
		if far > 0 and int((d["a"] as Array).min()) > a: s -= 14.0 if strict else 3.0                                                           # what it shows is not there yet: no trams in 1492
		if at.is_finite() and not d["w"].has("*"): 
			var km := _km(at, d["p"]) if d.has("p") else 1000.0
			s -= _away(km, strict) + (clampf((km - 250.0) / 60.0, 0.0, 8.0) if d.has("h") else 0.0)                                   # a nation's own hour is not its neighbour's: Paris does not hail the German emperor
		if year != 0 and year < int(d.get("s", -9999)): s -= 14.0 if strict else 5.0
		if year != 0 and d.has("n") and absi(int(d["n"]) - year) > (100 if a >= 2 else 500): s -= minf(3.5, 1.0 + (absi(int(d["n"]) - year) - 100) * 0.015)
		if s > top + 0.01: top = s; best = [k]
		elif absf(s - top) <= 0.01: best.append(k)
	return "" if best.is_empty() else String(best[absi(hash(salt * 7919 + kind.hash())) % best.size()])

## what distance costs. An event asks for its kind of picture first, so far away costs up to 9; a province (`strict`) asks for its land first, and there every 250 km count
static func _away(km: float, strict: bool) -> float:
	return snappedf(maxf(km - 300.0, 0.0) / 250.0 if strict else 6.0 * clampf((km - 300.0) / 2200.0, 0.0, 1.0) + 3.0 * clampf((km - 2500.0) / 2500.0, 0.0, 1.0), 0.5)
static func _km(a: Vector2, p: Array) -> float:
	var la := deg_to_rad(a.y); var lb := deg_to_rad(float(p[1]))
	return 6371.0 * acos(clampf(sin(la) * sin(lb) + cos(la) * cos(lb) * cos(deg_to_rad(a.x - float(p[0]))), -1.0, 1.0))
## where a nation's seat is
static func seat(g: TBGame, n: int) -> Vector2:
	var p: int = g.capital_of[n] if n > 0 and n < g.N1 else -1
	return Vector2(g.world.vlon[p], g.world.vlat[p]) if p >= 0 and p < g.P else Vector2.INF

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
	var out: Array = []; var used := {}; var a := age_at(g, g.human_id); var w := way(g, g.human_id)
	for kind in kinds:
		var key := choose(String(kind), a, w, salt, used, seat(g, g.human_id), g.year); used[key] = true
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
	var key := choose(kind, age_at(g, g.human_id), way(g, g.human_id), salt, {}, seat(g, g.human_id), g.year)
	return art(key) if key != "" else null

## the picture of a province: a court in a capital, ships on a coast, a frontier in the mountains, fields elsewhere; painted for the land it lies in
static func of_province(g: TBGame, p: int) -> Texture2D:
	var key := province_key(g, p)
	return art(key) if key != "" else null
static func province_key(g: TBGame, p: int) -> String:
	if g == null or p < 0 or p >= g.P or TBTokens.is_hc(): return ""
	var kind := "harvest"; var l := land(g.world, p, g.year)
	if g.owner[p] != 0 and g.capital_of[g.owner[p]] == p: kind = "court"
	elif p < g.world.geo.size() and g.world.geo[p] & 1: kind = "voyage" if p % 3 == 0 else "trade"
	elif p < g.world.terr.size() and g.world.terr[p] == 2: kind = "frontier"
	if _nowhere.is_empty():
		for k in gallery(): if (_art[k].get("w", []) as Array).has("*"): _nowhere[k] = true
	var a := age_in(l, g.year, free_people(g, g.owner[p])); var at := Vector2(g.world.vlon[p], g.world.vlat[p]); var key := choose(kind, a, l, p, _nowhere, at, g.year, true)
	return key if key != "" else choose(kind, a, l, p, {}, at, g.year)
static var _nowhere: Dictionary = {}               # pictures that show no land: not for a province

## what open grass is called there (a prairie in America, a steppe in Asia): the string of a province's terrain
static var GRASS: Dictionary = {"namerica": "t_prairie", "farwest": "t_prairie", "samerica": "t_pampas", "mesoam": "t_savanna", "africa": "t_savanna", "oceania": "t_savanna", "india": "t_savanna", "seasia": "t_savanna"}
static func terrain_key(g: TBGame, p: int) -> String:
	var id: String = TBData.TERRAIN_ID[g.terrain[p]]
	return "t_" + id if id != "steppe" else String(GRASS.get(land(g.world, p, g.year), "t_steppe"))

## the sheet of soldiers (data/soldiers.pic, modelled by tools/forge3d/soldiers.py): eight columns; for each row of figures two rows of cells, the whole man and then only his coat in grey
const MAN := Vector2(192, 256)
const MEN_DRAB := Vector2i(20, 21)          # helmet, modern
const TANKS := 22                            # seven of them from this place on
static var MEN: Array = ["legionary", "celt", "parthian", "han", "african", "indian", "jaguar", "knight", "rus", "sipahi", "mongol", "ming", "samurai", "musketeer", "pikeman", "strelets", "janissary", "grenadier", "rifleman", "fezman", "helmet", "modern", "renault_ft", "t34", "sherman", "tiger", "abrams", "t90", "leopard", "woodland", "pacific"]
static func is_tank(c: int) -> bool: return c >= TANKS and c <= TANKS + 6
## who fights for a land, by age (up to 450, 1450, 1830, 1915)
static var FIGHTS: Dictionary = {"europe": ["celt", "knight", "musketeer", "rifleman"], "med": ["legionary", "knight", "musketeer", "rifleman"], "rus": ["celt", "rus", "strelets", "rifleman"], "arab": ["parthian", "sipahi", "janissary", "fezman"], "egypt": ["legionary", "sipahi", "janissary", "fezman"],
	"maghreb": ["legionary", "sipahi", "janissary", "fezman"], "persia": ["parthian", "sipahi", "sipahi", "fezman"], "turan": ["parthian", "sipahi", "sipahi", "fezman"], "steppe": ["parthian", "mongol", "mongol", "rifleman"], "india": ["indian", "indian", "indian", "fezman"],
	"china": ["han", "ming", "ming", "rifleman"], "korea": ["han", "ming", "ming", "rifleman"], "japan": ["han", "samurai", "samurai", "rifleman"], "seasia": ["indian", "indian", "indian", "rifleman"], "africa": ["african", "african", "african", "fezman"],
	"namerica": ["woodland", "woodland", "musketeer", "rifleman"], "farwest": ["woodland", "woodland", "musketeer", "rifleman"], "mesoam": ["jaguar", "jaguar", "musketeer", "rifleman"], "samerica": ["jaguar", "jaguar", "musketeer", "rifleman"], "oceania": ["pacific", "pacific", "musketeer", "rifleman"],
	"polar": ["woodland", "woodland", "woodland", "rifleman"]}
static var _men: Texture2D; static var _men_none := false
static func men() -> Texture2D:
	if _men == null and not _men_none:
		var img := Image.new(); var raw := FileAccess.get_file_as_bytes("res://data/soldiers.pic")
		if raw.is_empty() or img.load_webp_from_buffer(raw) != OK: _men_none = true; return null
		img.convert(Image.FORMAT_RGBA8); img.generate_mipmaps(); _men = ImageTexture.create_from_image(img)
	return _men
static func man_of(g: TBGame, o: int) -> int:
	var l := way(g, o); var y: int = g.year
	if y >= 1980: return MEN.find("modern")
	if y >= 1915: return MEN.find("helmet")
	var who: String = (FIGHTS[l] as Array)[mini(age_at(g, o), 3)]
	if age(y) == 2:
		if who == "musketeer" and y < 1620: who = "pikeman"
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
		if west or w in ["japan", "korea"] or (w == "maghreb" and y >= 1942): return MEN.find("sherman")
		return MEN.find("tiger") if y < 1950 and w in ["europe", "med"] and lon < 17.0 else MEN.find("t34")
	if lon < -30.0 and g.world.vlat[p] > 24.0 or (west and lon > 110.0) or w in ["arab", "egypt", "korea"]: return MEN.find("abrams")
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

## where a dated event without a picture of its own happens; one that is not here happens in the player's own land (tests/scenes.gd knows which may)
static var WHERE: Dictionary = {"china": "h_anc_great_wall h_anc_burning_books h_anc_chen_sheng h_anc_han_founding h_cold_china h_dis_ming_wokou h_med_jurchen h_med_kaifeng h_mon_red_turbans h_rom_embassy_han h_rom_eunuchs h_rom_yellow_turbans tim_ming_treasure h_tim_ming_fleets",
	"steppe": "h_anc_modu h_anc_baideng h_med_kurultai mon_khan_succession",
	"turan": "h_rom_han_xiyu",
	"persia": "h_anc_antiochus_east h_cold_iran h_gun_afghans h_rom_parthia_war h_mon_ilkhan_end",
	"india": "h_anc_shunga h_cold_india dis_dagama_india h_gun_nader h_vic_mutiny",
	"med": "h_anc_hasdrubal h_anc_macedon h_anc_magnesia h_rom_tour dis_tordesillas h_med_myriokephalon h_tim_constantinople h_vic_garibaldi h_ww1_italy h_ww2_axis_spain h_ww2_italy_armistice",
	"rus": "h_gun_petersburg h_ww2_stalingrad h_ww2_pact",
	"seasia": "h_cold_bandung",
	"africa": "h_rom_axum h_mon_hajj h_tim_timbuktu",
	"arab": "h_dis_chaldiran h_med_second_crusade mon_ottoman_beylik h_rom_euphrates h_tim_ottoman_civil h_ww1_gallipoli h_ww2_turkey",
	"namerica": "h_dis_cabot h_nap_1812 crisis_2008 h_ww1_wilson h_ww1_zimmermann h_ww2_atom mod_reshoring_2035",
	"europe": "cw_marshall_1948 h_cold_tito h_cold_wall dis_reformation h_dis_charles med_great_schism h_med_charter med_concordat_worms h_med_anarchy h_med_barbarossa h_med_magna_carta h_mon_courtrai h_mon_estates h_mon_templars h_mon_bannockburn h_mon_golden_bull h_mon_louis_hungary h_mon_peasants rom_hadrian_wall h_tim_hussites tim_printing h_tim_roses h_tim_belgrade ww1_outbreak_1914 h_ww1_versailles ww2_poland_1939"}
static var _where: Dictionary = {}
static func where(id: String) -> String:
	if _where.is_empty():
		for l in WHERE: for e in String(WHERE[l]).split(" "): _where[e] = l
	return _where.get(id, "")
static func for_event(e: Dictionary, g: TBGame) -> Texture2D:
	gallery()
	if _of.has(String(e.get("id", ""))):
		var own := art(_of[String(e["id"])])
		if own != null: return own
	var l := where(String(e.get("id", ""))) if g != null else ""
	if l != "":
		var key := choose(of_event(e), age_in(l, g.year), l, g.turn, {}, Vector2.INF, g.year)
		return art(key) if key != "" else null
	return pic(of_event(e), g)

# ---------------------------------------------------------------------------------------------------------------- the ages of the New Game screen
## the painting an age is announced with: whole behind the globe on the New Game screen, small in its dialog
static var ERA_ART: Dictionary = {"title": "an_carthage2.0", "ancient": "an_alps.0", "roman": "an_syracuse.0", "medieval": "me_devol.0", "mongol": "va_igor.0", "timurid": "ve_beggar.1", "discovery": "van.0",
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
