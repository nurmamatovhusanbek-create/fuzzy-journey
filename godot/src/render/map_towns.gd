## Towns on the map: once the provinces are wide enough to read, each carries a small model of its town, as large as its people are many and built in the manner of its age and its part of the world;
## forts, harbours (on the real shore), workshops and farms stand beside it. The pictures come from data/towns.webp (tools/gen_towns.py). Drawn only when the camera, the game or a building changes.
class_name TBMapTowns
extends Control

const D = preload("res://src/engine/data.gd")
const CELL := Vector2(176, 132)
const FOOT := 0.80                       # where a model stands in its cell, from the top
const FROM := 4.6; const FULL := 6.2     # zoom of the globe where the towns appear, and where they are all there
enum { FORT1 = 5, FORT2, PORT, WORK, FARM }

var map: TBMapView
var g: TBGame
var _sig := 0
var _slow := 0
var _slow_t := 0.0
var _unit := PackedVector3Array()
var _span := PackedFloat32Array()        # half the width of a province, radians
var _row := PackedByteArray()            # its building tradition
var _q := [0, 0, 0, 0]                   # people needed for each size of town
var _shore := {}                         # province -> Vector3 on its coast, or null
var _up := {}                            # "province:column" -> time a building appeared (it rises when it is finished)
var _had := {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func attach(view: TBMapView) -> void: map = view

func set_game(game: TBGame) -> void:
	g = game; _shore.clear(); _had.clear(); _up.clear(); _sig = 0
	var w := g.world
	_unit.resize(g.P); _span.resize(g.P); _row.resize(g.P)
	for p in g.P:
		var la := deg_to_rad(w.lat[p]); var lo := deg_to_rad(w.lon[p])
		_unit[p] = Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))
		_span[p] = sqrt(maxf(4.0, float(w.area[p])) * maxf(0.12, cos(la)) / PI) * TAU / float(w.W)
		_row[p] = _tradition(w.lon[p], w.lat[p])
	queue_redraw()

## 0 west, 1 middle (flat roofs, domes, brick of mud), 2 east (curved roofs)
static func _tradition(lon: float, lat: float) -> int:
	if lon > 97.0 and lat > -11.0 and lat < 56.0: return 2
	if lon > 78.0 and lat > 27.0 and lat < 50.0: return 2                     # Tibet and western China
	if lon > 44.0 and lon <= 97.0 and lat > -12.0 and lat < 45.5: return 1
	if lon > 26.5 and lon <= 44.0 and lat < 41.6: return 1
	if lon > -20.0 and lon <= 26.5 and lat < 36.0: return 1
	if lon < -60.0 and lat < 33.0 and lat > -24.0: return 1                   # the south-west, Mexico, the Andes
	return 0

func _age() -> int:
	var y: int = g.year
	return 0 if y < 450 else (1 if y < 1450 else (2 if y < 1830 else (3 if y < 1935 else 4)))

func fade() -> float:
	if g == null or g.human_id <= 0 or map == null or not map.relief_look(): return 0.0
	if map.lenses != null and ["routes", "diplomatic"].has(map.lenses.mode): return 0.0
	var k: float = 1.0 if map.mode == 0 else 1.33
	return smoothstep(FROM * k, FULL * k, map.zoom)

func _process(d: float) -> void:
	if g == null or map == null or not is_visible_in_tree(): return
	var a := fade()
	if a <= 0.0:
		if _sig != 0: _sig = 0; queue_redraw()
		return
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
	var cx := int((w.lon[p] / 360.0 + 0.5) * w.W); var cy := int((0.5 - w.lat[p] / 180.0) * w.H)
	var kx := maxf(0.12, cos(deg_to_rad(w.lat[p])))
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

static var draws := 0                    # tests
func _draw() -> void:
	var al := fade()
	if al <= 0.0 or not TBMapView._relief_tex.has("towns"): return
	draws += 1
	_sizes()
	var tex: Texture2D = TBMapView._relief_tex["towns"]
	var age := _age(); var me: int = g.human_id
	TBVision.sync(g)
	var R := map.radius_px(); var c := map.view_centre(); var c0 := cos(map.lat0); var s0 := sin(map.lat0); var cl := cos(map.lon0); var sl := sin(map.lon0)
	var flat: bool = map.mode != 0; var fl: float = map.flat_local() if flat else 0.0
	var all: Array = []; var sw := map.size.x; var sh := map.size.y
	for p in g.P:
		var pos: Vector2; var lim := 1.0; var px: float
		if flat:
			var pt := map.project(g.world.lon[p], g.world.lat[p]); pos = Vector2(pt.x, pt.y); px = _span[p] * fl
		else:
			var u := _unit[p]; var z0 := u.x * sl + u.z * cl; var z := u.y * s0 + z0 * c0
			if z < 0.3: continue
			pos = Vector2(c.x + R * (u.x * cl - u.z * sl), c.y - R * (u.y * c0 - z0 * s0)); lim = clampf((z - 0.3) * 5.0, 0.0, 1.0); px = _span[p] * R
		if pos.x < -80.0 or pos.y < -60.0 or pos.x > sw + 80.0 or pos.y > sh + 90.0: continue
		var pop: int = g.pop[p]; var sz := 0
		for q in 4:
			if pop >= int(_q[q]): sz = q + 1
		if g.capital[p] != 0: sz = mini(4, sz + 1)
		all.append([sz, px, p, pos, lim])
	all.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[2] < b[2])      # the great cities claim their place first
	var taken := {}; var out: Array = []
	for e in all:
		var p: int = e[2]; var px: float = e[1]; var pos: Vector2 = e[3]
		var w: float = clampf(px * 1.75, 40.0, 172.0) * [0.70, 0.78, 0.86, 1.0, 1.12][int(e[0])]
		if px < 9.0 or not _claim(taken, pos, w * 0.42): continue
		var la: float = al * float(e[4])
		var row: int = age * 3 + int(_row[p]) if age < 4 else 12
		out.append([pos.y - 9.0, int(e[0]), row, pos + Vector2(0, -9), w, la])
		if g.b_lv.is_empty() or not TBVision.sees_fast(g, p): continue
		var bw: float = clampf(px * 1.35, 36.0, 132.0)
		var f: int = g.bl(p, D.B_FORTRESS)
		if f > 0: out.append(_built(p, FORT1 + mini(f, 2) - 1, row, _beside(p, pos, Vector2(-w * 0.52 - bw * 0.16, bw * 0.02 - 6.0)), bw, la))
		if px < 24.0: continue
		if g.bl(p, D.B_WORKSHOP) > 0: out.append(_built(p, WORK, row, _beside(p, pos, Vector2(w * 0.55 + bw * 0.14, -bw * 0.20)), bw * 0.82, la))
		if g.bl(p, D.B_FARM) > 0: out.append(_built(p, FARM, row, _beside(p, pos, Vector2(w * 0.40, bw * 0.46 + 14.0)), bw * 0.78, la))
		if g.bl(p, D.B_PORT) > 0:
			var v: Variant = _coast(p)
			if v != null:
				var u: Vector3 = v; var at: Vector2
				if flat:
					var pt := map.project(rad_to_deg(atan2(u.x, u.z)), rad_to_deg(asin(u.y))); at = Vector2(pt.x, pt.y)
				else:
					var z0 := u.x * sl + u.z * cl; at = Vector2(c.x + R * (u.x * cl - u.z * sl), c.y - R * (u.y * c0 - z0 * s0))
				out.append(_built(p, PORT, row, at + Vector2(0, bw * 0.10), bw * 0.92, la))
	out.sort_custom(func(a, b): return a[0] < b[0])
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
