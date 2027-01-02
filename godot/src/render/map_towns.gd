## Towns on the map: once the provinces are wide enough to read, each carries a small model of its town, as large as its people are many and built in the manner of its age (six) and of its land (twelve ways of building);
## forts, harbours (on the real shore), workshops and farms stand beside it. The pictures come from data/towns_<age>.pic (models tools/gen_towns.py, light tools/forge3d/towns.py); only the one of the game's own age is in memory. Drawn only when the camera, the game or a building changes.
## They belong to the map of buildings (SHOWS) and to its close view: on every other map the land is free of them, and they are gone before a country the size of France fits the screen.
class_name TBMapTowns
extends Control

const D = preload("res://src/engine/data.gd")
const CELL := Vector2(176, 132)
const FOOT := 0.77                       # where a model stands in its cell, from the top
const AWAY := 0.42; const FULL := 0.16    # how far out the camera is between the closest view (0) and the view of countries (1) where the towns are gone, and where they are all there
enum { TOWNS = 1, FORTS = 2, WORKS = 4 }
static var SHOWS: Dictionary = {"buildings": TOWNS | FORTS | WORKS}      # map mode -> the pictures it is about; any other mode: none. On the political map they only stood in the way of borders, names and armies
static var STYLES: Array = ["europe", "med", "rus", "arab", "turan", "india", "china", "japan", "seasia", "africa", "mesoam", "steppe", "woods", "isles"]       # the rows of the pictures
const OLD_AMERICA := 14                  # a row more in the pictures of 1450-1830: Mexico and Peru before the Spaniards built there
enum { FORT1 = 5, FORT2, PORT, WORK, FARM }

var map: TBMapView
var g: TBGame
var _sig := 0
var _slow := 0
var _slow_t := 0.0
var _unit := PackedVector3Array()
var _span := PackedFloat32Array()        # half the width of a province, radians
var _row := PackedByteArray()            # its way of building: a row of the picture
var _row_age := -1
static var _atlas: Texture2D = null; static var _atlas_age := -1       # the pictures of one age
static var _task := -1; static var _task_age := -1; static var _img: Image = null
var _q := [0, 0, 0, 0]                   # people needed for each size of town
var _shore := {}                         # province -> Vector3 on its coast, or null
var _up := {}                            # "province:column" -> time a building appeared (it rises when it is finished)
var _had := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func attach(view: TBMapView) -> void: map = view

func set_game(game: TBGame) -> void:
	g = game; _shore.clear(); _had.clear(); _up.clear(); _sig = 0; _row_age = -1
	var w := g.world
	_unit.resize(g.P); _span.resize(g.P); _row.resize(g.P)
	for p in g.P:
		var la := deg_to_rad(w.vlat[p]); var lo := deg_to_rad(w.vlon[p])
		_unit[p] = Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))
		_span[p] = sqrt(maxf(4.0, float(w.area[p])) * maxf(0.12, cos(la)) / PI) * TAU / float(w.W)
	queue_redraw()

## how people build in a place and age: an index into STYLES
static func style(lon: float, lat: float, a: int, year: int = 1800) -> int:
	if lon < -30.0:                                                                    # the Americas: until settlers build there as at home, as their own peoples do
		if lon < -125.0 and lat < 30.0: return 13 if a < 3 else 0
		if lat < 32.5 and not (lat > 24.5 and lon > -98.0): return 13 if a < 2 and lon > -69.0 and lat < 11.0 else (OLD_AMERICA if a == 2 and year < 1521 else 10)
		if lat > 62.0 or a < 2 or (a == 2 and (lon < -98.0 or year < 1607)): return 12
		return 0
	if lat < -11.0 and (lon > 110.0 or lon < -150.0): return 13 if a < 3 else 0         # Australia, New Zealand
	if (lon > 128.5 and lat < 2.0) or (lon > 142.0 and lat < 24.0): return 13                # the islands of the Pacific
	if lon > 129.4 and lat > 29.0 and lat < 46.0 and not (lat > 37.6 and lon < 136.0) and not (lat > 42.5 and lon < 139.5): return 7
	if (lon > 92.3 and lat < 20.6) or (lon > 92.3 and lon < 98.6 and lat < 27.0): return 8
	if lon > 97.0: return (11 if lat > 42.0 and lon < 119.0 and lat < 53.0 else (6 if lat < 50.0 else (11 if a < 2 else 2)))
	if lon > 78.5 and lat > 28.6 and lat < 36.0: return 6                                # Tibet
	if lon > 66.6 and lat < (34.6 if lon < 73.0 else 36.2): return 5
	if lon > 44.8 and lat > 25.0 and lat < 44.4 and lon < 93.0 and not (lon < 47.8 and lat < 34.5) and not (lon < 49.5 and lat > 41.8): return 4       # Persia, Turan, Kashgar
	if lon > 93.0 and lat < 43.0: return 6
	if lon > 47.0 and lat >= 44.4 and lat < 52.5: return 11
	if lon > 60.0 and lat >= 44.4: return 11 if a < 2 else 2
	if lon > -19.0 and lon < 52.5 and lat < 19.0 and not (lon > 42.4 and lat > 12.4): return 9
	if lat < (35.95 if lon < -1.0 else (37.3 if lon < 11.6 else (34.0 if lon < 26.0 else 37.0))) or (lon >= 44.0 and lat < 37.0): return 3
	if lon > 26.0 and lon < 45.0 and lat < 41.9: return 1 if a == 0 else 3                # Asia Minor
	if a < 2 and lat > 44.4 and ((lon > 30.5 and lat < 48.8) or (lon > 37.5 and lat < 53.0)): return 11      # the steppe north of the Black Sea and on the lower Volga
	if (lon > 27.8 and lat > 44.4 and not (lat > 60.5 and lon < 30.5)) or (lon > 23.5 and lat > 49.8 and lat < 54.0): return 2
	if lat < 44.4 or (lon > 7.0 and lon < 13.8 and lat < 46.3): return 1
	return 0

static func age_of(y: int) -> int: return 0 if y < 450 else (1 if y < 1450 else (2 if y < 1830 else (3 if y < 1935 else (4 if y < 1980 else 5))))

static func _load(a: int) -> void:
	var raw := FileAccess.get_file_as_bytes("res://data/towns_%d.pic" % a); var im := Image.new()
	if raw.is_empty() or im.load_webp_from_buffer(raw) != OK: return
	im.convert(Image.FORMAT_RGBA8); im.generate_mipmaps(); _img = im
## the pictures of this age, decoded on a worker thread; null until they are there
static func atlas(a: int) -> Texture2D:
	if _atlas_age == a: return _atlas
	if _task < 0: _task_age = a; _img = null; _task = WorkerThreadPool.add_task(_load.bind(a)); return null
	if not WorkerThreadPool.is_task_completed(_task): return null
	WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if _task_age != a: return null
	_atlas = ImageTexture.create_from_image(_img) if _img != null else null; _atlas_age = a; _img = null
	return _atlas

func _what() -> int: return int(SHOWS.get(map.lenses.mode, 0)) if map.lenses != null else 7

## 1 close to the ground, 0 once whole countries come into view
func fade() -> float:
	if g == null or g.human_id <= 0 or map == null or _what() == 0 or not map.relief_look(): return 0.0
	var near: float = 14.0 if map.mode == 0 else 24.0; var far: float = map.labels.name_switch() if map.labels != null else 5.2
	return 1.0 - smoothstep(FULL, AWAY, log(near / maxf(0.1, map.zoom)) / log(near / far))

func _process(d: float) -> void:
	if g == null or map == null or not is_visible_in_tree(): return
	var a := fade()
	if a <= 0.0:
		if _sig != 0:
			_sig = 0; queue_redraw()
			if not low.is_empty(): low.clear(); rects.clear(); _low_sig = 0; map.names_again()
		return
	if atlas(age_of(g.year)) == null: return
	_slow_t -= d
	if _slow_t <= 0.0 or _slow == 0:
		_slow_t = 0.4; _slow = hash([hash(g.b_lv), g.turn, g.year, g.human_id, map.lenses.mode if map.lenses != null else ""])
	var sig: int = hash([_slow, map.lon0, map.lat0, map.zoom, map.size, map.mode, map.labels != null and map.labels.pills_fit()])
	if sig != _sig: _sig = sig; queue_redraw()
	elif not _up.is_empty(): queue_redraw()

func _sizes() -> void:
	var a := g.pop.duplicate(); a.sort()
	var n := a.size()
	_q = [a[int(n * 0.40)], a[int(n * 0.72)], a[int(n * 0.91)], a[int(n * 0.982)]]

## a point on the province's own shore nearest its middle (searched once)
func _coast(p: int) -> Variant:
	if _shore.has(p): return _shore[p]
	var w := g.world; var best: Variant = null; var bd := 1e9
	var cx := int((w.vlon[p] / 360.0 + 0.5) * w.W); var cy := int((0.5 - w.vlat[p] / 180.0) * w.H)
	var kx := maxf(0.12, cos(deg_to_rad(w.vlat[p])))
	for a in 28:
		var dx := cos(float(a) * TAU / 28.0) / kx; var dy := sin(float(a) * TAU / 28.0)
		var mine := Vector2i(-1, -1)
		for s in range(1, 60):
			var x := posmod(cx + int(roundf(dx * s)), w.W); var y := clampi(cy + int(roundf(dy * s)), 0, w.H - 1)
			var i := (y * w.W + x) * 2
			var q: int = (w.ids[i] | (w.ids[i + 1] << 8)) - 1
			if q == p: mine = Vector2i(x, y)
			elif q < 0:
				if mine.x >= 0 and float(s) < bd:
					bd = float(s)
					var lo := ((float(x) + 0.5) / float(w.W) - 0.5) * TAU; var la := (0.5 - (float(y) + 0.5) / float(w.H)) * PI
					best = Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))
				break
			elif s > 6: break
	_shore[p] = best
	return best

## what the pictures cover, for the names: province -> how far below its middle the town reaches (a name stands under its town), and the rectangles of the larger towns
var low := {}
var rects: Array = []
static var REACH: Array = [10.9, 14.4, 21.6, 25.2, 27.9]        # of each size of town: points of its cell below its foot
var _low_sig := 0
static var draws := 0                    # tests
func _draw() -> void:
	var al := fade()
	if al <= 0.0 or _atlas == null: return
	draws += 1; var what := _what(); low.clear(); rects.clear()
	_sizes()
	var tex := _atlas; var me: int = g.human_id
	var then := _atlas_age - (0 if g.year >= 1607 else (10 if g.year >= 1521 else 20))                          # the first Spanish and English towns change America
	if _row_age != then:
		_row_age = then
		for p in g.P: _row[p] = style(g.world.vlon[p], g.world.vlat[p], _atlas_age, g.year)
	TBVision.sync(g)
	var R := map.radius_px(); var c := map.view_centre(); var c0 := cos(map.lat0); var s0 := sin(map.lat0); var cl := cos(map.lon0); var sl := sin(map.lon0)
	var flat: bool = map.mode != 0; var fl: float = map.flat_local() if flat else 0.0
	var all: Array = []; var sw := map.size.x; var sh := map.size.y
	for p in g.P:
		var pos: Vector2; var lim := 1.0; var px: float
		if flat:
			var pt := map.project(g.world.vlon[p], g.world.vlat[p]); pos = Vector2(pt.x, pt.y); px = _span[p] * fl
		else:
			var u := _unit[p]; var z0 := u.x * sl + u.z * cl; var z := u.y * s0 + z0 * c0
			if z < 0.3: continue
			pos = Vector2(c.x + R * (u.x * cl - u.z * sl), c.y - R * (u.y * c0 - z0 * s0)); lim = clampf((z - 0.3) * 5.0, 0.0, 1.0); px = _span[p] * R
		if pos.x < -80.0 or pos.y < -60.0 or pos.x > sw + 80.0 or pos.y > sh + 90.0: continue
		var pop: int = g.pop[p]; var sz := 0
		for q in 4:
			if pop >= int(_q[q]): sz = q + 1
		if g.capital[p] != 0: sz = mini(4, maxi(sz + 1, 4 if g.own_count(g.owner[p]) >= 20 else 2))           # the seat of a great empire is a great city
		all.append([sz, px, p, pos, lim])
	all.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[2] < b[2])      # the great cities claim their place first
	var taken := {}; var out: Array = []
	for e in all:
		var p: int = e[2]; var px: float = e[1]; var pos: Vector2 = e[3]
		var w: float = clampf(px * 1.75, 52.0, 172.0) * [0.70, 0.78, 0.86, 1.0, 1.12][int(e[0])]
		if g.capital[p] != 0: w = maxf(w, 40.0 + 14.0 * float(e[0]))
		if (px < (26.0 if int(e[0]) == 0 else 15.0) and g.capital[p] == 0) or not _claim(taken, pos, w * 0.42): continue
		var la: float = al * float(e[4])
		var row: int = _row[p]
		if what & TOWNS and al > 0.5:
			var dn: float = w / CELL.x * float(REACH[int(e[0])]); low[p] = dn - 5.0
			if int(e[0]) >= 2: rects.append([p, Rect2(pos.x - w * 0.33, pos.y - 9.0 - dn, w * 0.66, dn * 2.0)])
		if what & TOWNS: out.append([pos.y - 9.0, int(e[0]), row, pos + Vector2(0, -9), w, la])
		if g.b_lv.is_empty() or not TBVision.sees_fast(g, p): continue
		var bw: float = clampf(px * 1.35, 36.0, 132.0)
		var f: int = g.bl(p, D.B_FORTRESS)
		if f > 0 and what & FORTS: out.append(_built(p, FORT1 + mini(f, 2) - 1, row, _beside(p, pos, Vector2(-w * 0.52 - bw * 0.16, bw * 0.02 - 6.0)), bw, la))
		if px < 24.0 or not (what & WORKS): continue
		if g.bl(p, D.B_WORKSHOP) > 0: out.append(_built(p, WORK, row, _beside(p, pos, Vector2(w * 0.55 + bw * 0.14, -bw * 0.20)), bw * 0.82, la))
		if g.bl(p, D.B_FARM) > 0: out.append(_built(p, FARM, row, _beside(p, pos, Vector2(w * 0.46, maxf(bw * 0.46 + 14.0, w / CELL.x * float(REACH[int(e[0])]) + 18.0 + bw * 0.36))), bw * 0.88, la))
		if g.bl(p, D.B_PORT) > 0:
			var v: Variant = _coast(p)
			if v != null:
				var u: Vector3 = v; var at: Vector2
				if flat:
					var pt := map.project(rad_to_deg(atan2(u.x, u.z)), rad_to_deg(asin(u.y))); at = Vector2(pt.x, pt.y)
				else:
					var z0 := u.x * sl + u.z * cl; at = Vector2(c.x + R * (u.x * cl - u.z * sl), c.y - R * (u.y * c0 - z0 * s0))
				at.y += bw * 0.10
				if absf(at.x - pos.x) < (w + bw) * 0.36:                          # a shore close by: the harbour lies out on the water, clear of the town and of the name under it
					var foot: float = w / CELL.x * float(REACH[int(e[0])])
					if at.y > pos.y: at.y = maxf(at.y, pos.y + foot + 16.0 + bw * 0.44)
					else: at.y = minf(at.y, pos.y - 9.0 - w * 0.24)
				out.append(_built(p, PORT, row, at, bw * 0.92, la))
	out.sort_custom(func(a, b): return a[0] < b[0])
	var ls := hash(low.keys())
	if ls != _low_sig: _low_sig = ls; map.names_again.call_deferred()
	for e in out:
		var w: float = e[4]; var hgt: float = w * CELL.y / CELL.x; var at: Vector2 = e[3]; var k: float = e[6] if e.size() > 6 else 1.0
		var dst := Rect2(at.x - w * 0.5, at.y - hgt * FOOT * k, w, hgt * k)
		draw_texture_rect_region(tex, dst, Rect2(float(e[1]) * CELL.x + 0.5, float(e[2]) * CELL.y + 0.5, CELL.x - 1.0, CELL.y - 1.0), Color(1, 1, 1, float(e[5]) * minf(1.0, k * 1.4)))

## where a building goes: at its usual side of the town if that is this province's own land, else on the other side, else close in
func _beside(p: int, pos: Vector2, d: Vector2) -> Vector2:
	for k in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(0.6, 0.6), Vector2(-0.6, 0.6)]:
		var at: Vector2 = pos + d * k
		if map.pick_at(at) == p and map.pick_at(at + Vector2(signf(d.x * k.x) * 9.0, 0)) == p: return at
	return pos + d * 0.5

## a building beside the town; one that was not there a moment ago rises from the ground (Light and Full)
func _built(p: int, col: int, row: int, at: Vector2, w: float, al: float) -> Array:
	var key := p * 16 + col; var k := 1.0; var now := Time.get_ticks_msec()
	if not _had.has(key):
		_had[key] = g.turn
		if g.owner[p] == g.human_id and _had.size() > 1 and _seen_once.has(p) and TBFx.on(TBFx.LIGHT): _up[key] = now
	_seen_once[p] = true
	if _up.has(key):
		var t: float = float(now - int(_up[key])) / 650.0
		if t >= 1.0: _up.erase(key)
		else: k = 1.0 + 0.22 * sin(t * PI) * (1.0 - t) - pow(1.0 - t, 3.0)
	return [at.y, col, row, at, w, al, maxf(0.02, k)]
var _seen_once := {}

func _claim(taken: Dictionary, at: Vector2, r: float) -> bool:
	var gx := int(floor(at.x / 40.0)); var gy := int(floor(at.y / 40.0))
	for x in range(gx - 2, gx + 3):
		for y in range(gy - 2, gy + 3):
			for q in taken.get(Vector2i(x, y), []):
				var d: Vector3 = q
				if absf(d.x - at.x) < (d.z + r) * 0.62 and absf(d.y - at.y) < (d.z + r) * 0.42: return false
	var k := Vector2i(gx, gy)
	if not taken.has(k): taken[k] = []
	taken[k].append(Vector3(at.x, at.y, r))
	return true
