## The names of the map lie on the ground. Every letter of a country's or a sea's name has one place, one size and one direction on the globe, worked out once; the camera only looks at them, so a name
## turns, leans and narrows with its land as if it were printed there, and never slides, jumps or faces the screen. What changes with the view is only how clearly it is seen: a name fades in as its
## letters become readable and fades out as they become too large, when the same name stands smaller at a few places of a great realm. Towns and provinces lie flat under their mark, at a size that grows
## slowly with the zoom; each has one fixed nearness from which it is written (the larger places first), so none comes and goes with its neighbours.
## The layer lies under the armies, the arrows and the windows, like ink under counters.
class_name TBGroundNames extends Control

const EM_MAX := 0.088                      # radians: the largest letter (a continent-wide realm)
const EM_TINY := 0.0074                    # the letters of a country too small to hold its name
const LOW := 12.0                          # px: a letter smaller than this is not written
const HIGH := 0.150                        # share of the view's height: a letter larger than this leaves the ground to smaller ones
const RASTER := [12, 14, 17, 21, 26, 32, 40, 50, 64, 82, 106, 134]
const INK := Color(0.0235, 0.0314, 0.0471)
const SEA := Color(0.66, 0.79, 0.88)

var L: TBMapLabels
var map: TBMapView
var g: TBGame
var lands := {}                            # key -> name (see _write); key: nation + N1 * body abroad, "r.." the small ones of a great realm
var leaving: Array = []                    # names that have just lost their place: they fade where they lie
var places := {}                           # province -> {txt, ff, big, w, from: the nearness it is written from, a, t, under, to}
var _fits := {}                            # nation's land and name -> its finished name, so that a turn only works out the countries that changed
var _sig: Array = []
var _psig: Array = []
var _seas: Array = []
var _sea_sig := ""
var build_ms := 0.0                        # tests
var place_ms := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT); show_behind_parent = true

func set_game(game: TBGame) -> void:
	g = game; lands = {}; leaving = []; places = {}; _live = {}; _fits = {}; _sig = []; _psig = []; _lj = {}; _pj = {}

## another age comes: the names of the old one fade on the ground they lie on
func turn_game(game: TBGame) -> void:
	var old: Array = []
	for k in lands:
		if float(lands[k]["a"]) > 0.02: old.append(lands[k])
	set_game(game); leaving = old

# ---------------------------------------------------------------- the camera
var _b := Basis.IDENTITY
var _r := 1.0
var _c := Vector2.ZERO
var _flat := false
func _look() -> void:
	_flat = map.mode != 0; _c = map.view_centre()
	if _flat: _r = map.flat_scale(); return
	var s0 := sin(map.lat0); var c0 := cos(map.lat0); var sl := sin(map.lon0); var cl := cos(map.lon0); _r = map.radius_px()
	_b = Basis(Vector3(cl, -s0 * sl, c0 * sl), Vector3(0.0, c0, s0), Vector3(-sl, -s0 * cl, c0 * cl))

## a place on the ground with its two directions as the screen shows them: a unit of the ground along `t` and down from `u` -> px. A place beyond the edge has a zero transform
func _lie(p: Vector3, t: Vector3, u: Vector3) -> Transform2D:
	if not _flat:
		var a := _b * p
		if a.z < 0.10: return Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
		var x := _b * t; var y := _b * u
		return Transform2D(Vector2(x.x, -x.y) * _r, Vector2(-y.x, y.y) * _r, Vector2(_c.x + a.x * _r, _c.y - a.y * _r))
	var lat := asin(clampf(p.y, -1.0, 1.0)); var k: float = _r / maxf(0.09, cos(lat)); var dl := wrapf(atan2(p.x, p.z) - map.lon0, -PI, PI)
	var e := Vector3(p.z, 0.0, -p.x).normalized(); var n := p.cross(e)
	return Transform2D(Vector2(t.dot(e), -t.dot(n)) * k, Vector2(-u.dot(e), u.dot(n)) * k, Vector2(_c.x + dl * _r, _c.y - (TBMapView.merc(lat) - TBMapView.merc(map.lat0)) * _r))

## px per radian of ground at a place, by the camera's nearness alone
func _near(p: Vector3) -> float: return _r if not _flat else _r / maxf(0.09, sqrt(maxf(0.0, 1.0 - p.y * p.y)))

# ---------------------------------------------------------------- countries
## work out what has changed since the last look: the land of the nations, the language, the letters
func sync() -> void:
	if g == null or map == null: return
	_look()
	var off: bool = L.hold or map.names_off()
	if off:
		for k in lands: lands[k]["t"] = 0.0
		if L.hold or map.names_from > 50.0: return                       # (the nation pick: they are made ready while the whole globe is seen)
	var font := _face(); var sig: Array = [hash(g.owner), hash(g.capital_of), TBI18n.lang, TBKit.text_scale, font.get_instance_id(), map.lenses.mode if map.lenses.mode in ["wars", "routes"] else "", hash(g.alive), map.atlas_look()]
	if sig != _sig: _sig = sig; _begin_lands(font)
	_sync_seas()
	if off: return
	var me: int = g.human_id
	for k in lands:
		var e: Dictionary = lands[k]; e["t"] = 1.0
		if me > 0 and not e.has("small"): e["rel"] = -1 if e["n"] == me else g.get_rel(me, e["n"])

func _face() -> Font:
	if TBKit.readable_fonts: return TBKit.heavy()
	return TBMapLabels.label_font()

## the names are worked out a few at a time, the greatest realms first, so that no frame waits for them
const SLICE := 4000                        # microseconds of a frame
var _lj := {}                              # the work in hand: {font, mem, order, i, laid, old, routes, wars}
func _begin_lands(font: Font) -> void:
	var t0 := Time.get_ticks_usec(); L._rebuild_cores(); var mem := {}                # the provinces of each body
	for p in g.P:
		var b: int = L._body[p]
		if b <= 0: continue
		if mem.has(b): mem[b].append(p)
		else: mem[b] = PackedInt32Array([p])
	var order: Array = mem.keys(); order.sort_custom(func(a: int, b: int) -> bool: return L._b_cnt[a] > L._b_cnt[b] if L._b_cnt[a] != L._b_cnt[b] else a < b)
	if _fits.size() > 1200: _fits.clear()
	_lj = {"font": font, "mem": mem, "order": order, "i": 0, "laid": [], "old": lands.keys(), "kept": {}, "routes": L._routes_lens() and g.human_id != 0, "wars": map.lenses.mode == "wars"}
	build_ms = float(Time.get_ticks_usec() - t0) / 1000.0

func _step_lands(until: int) -> void:
	var font: Font = _lj["font"]; var mem: Dictionary = _lj["mem"]; var order: Array = _lj["order"]; var laid: Array = _lj["laid"]; var kept: Dictionary = _lj["kept"]
	while int(_lj["i"]) < order.size():
		if Time.get_ticks_usec() > until: return
		var b: int = order[_lj["i"]]; _lj["i"] += 1; var n: int = L._b_n[b]
		if g.alive[n] == 0 or n == g.rebel or (_lj["routes"] and not L._on_a_route(n)): continue
		var txt: String = g.dname(n)
		if _lj["wars"] and map.lenses.war_bloc.size() > n and map.lenses.war_bloc[n] >= 0: txt += " " + char(65 + map.lenses.war_bloc[n] % 26)
		var key: int = L._b_key[b]; var fk := hash([mem[b], txt, TBKit.text_scale, font.get_instance_id(), map.atlas_look(), g.capital_of[n]]); var got: Array = _fits.get(fk, [])
		if got.is_empty():
			var vars: Array = L._name_variants(txt, map.atlas_look() and not TBKit.readable_fonts); var e: Dictionary = _fit_land(b, n, vars, font) if L._cv[b] != null else {}
			if e.is_empty(): e = _fit_small(n, mem[b], vars, font, laid)
			got = [e]
			if not e.is_empty() and float(e["em"]) > 0.040: 
				for sm in _again(float(e["em"]), n, mem[b], vars, font): sm["over"] = _touch(sm, [e["c"], e["ext"], float(e["em"]), e["P"]]); got.append(sm)
			_fits[fk] = got
		if (got[0] as Dictionary).is_empty(): continue
		for i in got.size():
			var k2: Variant = key if i == 0 else "r%d_%d" % [key, i]; var e: Dictionary = got[i]; var was: Dictionary = lands.get(k2, {}); kept[k2] = true
			if was.get("P", null) == e["P"] and was.get("tx", "") == e["tx"]: continue
			if float(was.get("a", 0.0)) > 0.02: leaving.append(was)
			e = e.duplicate(); e["a"] = 0.0; e["t"] = 0.0 if map.names_off() else 1.0; e["n"] = n; lands[k2] = e
		laid.append([got[0]["c"], got[0]["ext"], float(got[0]["em"]), got[0]["P"]])
	for k in _lj["old"]:
		if kept.has(k) or not lands.has(k): continue
		if float(lands[k]["a"]) > 0.02: leaving.append(lands[k])
		lands.erase(k)
	_lj = {}; L.queue_redraw()                                            # (the relations are asked once more)
func ready_now() -> void:                                                # tests, and pictures taken at once
	sync()
	while not _lj.is_empty(): _step_lands(Time.get_ticks_usec() + 1000000)
	while not _pj.is_empty(): _step_places(Time.get_ticks_usec() + 1000000)

## letters laid along a line on the ground: `at` gives the point at a distance from its middle (radians) lifted across it
func _write(lines: Array, font: Font, em: float, gap: float, at: Callable, sh: float, lf: float) -> Dictionary:
	var P := PackedVector3Array(); var T := PackedVector3Array(); var U := PackedVector3Array(); var ch := PackedStringArray(); var hw := PackedFloat32Array()
	for li in lines.size():
		var tx: String = lines[li]; var mids := L._letters(font, tx); var w: float = L._sw(font, tx, 100) / 100.0 * em + gap * float(tx.length() - 1); var up: float = lf + (float(lines.size() - 1) * 0.5 - float(li)) * em * 1.02
		for i in tx.length():
			if tx[i] == " ": continue
			var s: float = sh - w * 0.5 + mids[i] * em + gap * float(i); var p: Vector3 = at.call(s, up); var q: Vector3 = at.call(s + em * 0.25, up)
			var t := (q - p).slide(p).normalized(); P.append(p); T.append(t); U.append(p.cross(t)); ch.append(tx[i]); hw.append(L._sw(font, tx[i], 100) / 200.0)
	var c := Vector3.ZERO
	for p in P: c += p
	c = c.normalized(); var ext := 0.0
	for p in P: ext = maxf(ext, p.distance_to(c))
	return {"P": P, "T": T, "U": U, "ch": ch, "hw": hw, "em": em, "c": c, "ext": ext + em, "font": font, "tx": " ".join(lines)}

## how far a name leaves its own land: 0 none of it, 1 all of it on foreign ground (the sea counts a third)
func _off_land(e: Dictionary, n: int) -> float:
	var bad := 0.0; var P: PackedVector3Array = e["P"]; var U: PackedVector3Array = e["U"]; var h: float = float(e["em"]) * 0.33
	for i in P.size():
		for s in [0.0, h, -h]:
			var o: int = L._owner_at((P[i] + U[i] * s).normalized()) if s != 0.0 else L._owner_at(P[i])
			if o != n: bad += 1.0 if o > 0 else 0.34
	return bad / float(maxi(1, P.size() * 3))

## along the land's own line: the form of the name that stands there largest, no letter on a neighbour and none on the star of the capital
func _fit_land(b: int, n: int, vars: Array, font: Font) -> Dictionary:
	var cv: Dictionary = L._cv[b]; var len: float = float(cv["h"]) * 2.0; var thick: float = float(cv["t"]) * 2.0; var best := 0.0; var pick: Array = []; var em := 0.0
	for vi in vars.size():
		var v: Array = vars[vi]; var w := 0.0
		for tx in v: w = maxf(w, L._sw(font, tx, 100) / 100.0)
		var e: float = minf(len * 0.86 / maxf(w, 0.1), thick * 0.64 / (1.0 if v.size() == 1 else 1.95)); var s: float = minf(e, EM_MAX) * (1.0 if vi == 0 else (0.92 if v.size() > 1 else 0.70))
		if s > best: best = s; pick = v; em = minf(e, EM_MAX)
	if pick.is_empty(): return {}
	em = minf(em * minf(TBKit.text_scale, 1.25), EM_MAX * 1.1); var at := func(s: float, up: float) -> Vector3: return L._on_curve(cv, s, up)
	var got := {}; var least := 9.0; var w1 := 0.0; var nl := 0; var cap: int = g.capital_of[n]; var star: Vector3 = L._unit[cap] if cap >= 0 else Vector3.ZERO
	for tx in pick: w1 = maxf(w1, L._sw(font, tx, 100) / 100.0); nl = maxi(nl, String(tx).length())
	for i in 8:
		var full: float = clampf((len * 0.80 - w1 * em) / float(maxi(1, nl - 1)), 0.0, em * 0.85) if pick.size() == 1 else em * 0.06; var was := -1.0; var bare := {}; var bare_off := 9.0
		for gk in [1.0, 0.45, 0.08]:
			var gap: float = full * float(gk) if gk == 1.0 else minf(full, em * 0.85 * float(gk))
			if absf(gap - was) < em * 0.04: continue
			was = gap; var room: float = maxf(0.0, len * 0.5 - (w1 * em + gap * float(nl - 1)) * 0.5); var rise: float = maxf(0.0, float(cv["t"]) - em * 0.5 * float(pick.size()))
			for q in [[0.0, 0.0], [0.0, 0.6], [0.0, -0.6], [0.55, 0.0], [-0.55, 0.0], [0.55, 0.6], [-0.55, 0.6], [0.55, -0.6], [-0.55, -0.6]]:
				if (q[0] != 0.0 and room < em * 0.2) or (q[1] != 0.0 and rise < em * 0.12): continue
				var e := _write(pick, font, em, gap, at, float(q[0]) * room, float(q[1]) * rise); var off := _off_land(e, n)
				if off > 0.045:
					if off < least - 0.01: least = off; got = e
					continue
				if not _on(e, star): return e
				if off < bare_off: bare_off = off; bare = e
		if not bare.is_empty(): return bare                                    # it stands nowhere at this size without the star: better large than clear of it
		if em < EM_TINY * 1.15: break
		em *= 0.87
	return got if least < 0.22 else {}
## does a letter stand on this spot?
func _on(e: Dictionary, v: Vector3) -> bool:
	if v == Vector3.ZERO: return false
	var P: PackedVector3Array = e["P"]; var T: PackedVector3Array = e["T"]; var U: PackedVector3Array = e["U"]; var em: float = e["em"]; var hw: PackedFloat32Array = e["hw"]
	for i in P.size():
		var d := v - P[i]
		if absf(d.dot(T[i])) < hw[i] * em + 0.004 and absf(d.dot(U[i])) < em * 0.36 + 0.004: return true
	return false

## a country of one or two provinces, or one whose land holds no name: level over its largest piece; if it is smaller than its name, where the letters cover the least of others
func _fit_small(n: int, mine: PackedInt32Array, vars: Array, font: Font, laid: Array) -> Dictionary:
	var p0: int = mine[0]
	for p in mine: if g.world.area[p] > g.world.area[p0]: p0 = p
	var v: Array = vars[vars.size() - 1] if (vars[vars.size() - 1] as Array).size() == 1 else vars[0]; var bb: PackedInt32Array = map._pbb; var lat: float = deg_to_rad(g.world.vlat[p0]); var w := 0.02; var h := 0.02
	if p0 * 4 + 3 < bb.size() and bb[p0 * 4 + 2] >= 0: w = float(bb[p0 * 4 + 2] - bb[p0 * 4] + 1) / float(g.world.W) * TAU * cos(lat); h = float(bb[p0 * 4 + 3] - bb[p0 * 4 + 1] + 1) / float(g.world.H) * PI
	if w > 1.0: w = 0.02
	var star: Vector3 = L._unit[g.capital_of[n]] if g.capital_of[n] >= 0 else Vector3.ZERO
	var wide := 0.1
	for tx in v: wide = maxf(wide, L._sw(font, tx, 100) / 100.0)
	var fit: float = minf(w * 0.84 / wide, h * 0.5); var em: float = clampf(fit, EM_TINY, EM_MAX * 0.6); var o: Vector3 = L._unit[p0]; var best := {}; var least := 9.0
	while true:
		for q in ([[0.0, 0.0], [0.0, -1.0], [0.0, 1.0], [1.0, 0.0], [-1.0, 0.0]] if fit < EM_TINY else [[0.0, 0.0]]):
			var e := _write(v, font, em, em * 0.05, _level.bind(o), float(q[0]) * (w * 0.5 + em * (wide * 0.5 + 0.4)), float(q[1]) * (h * 0.5 + em * 0.75)); var off: float = _off_land(e, n) + (0.0 if q[0] == 0.0 and q[1] == 0.0 else 0.06) + (0.5 if fit < EM_TINY and _on(e, star) else 0.0)
			for l in laid:
				if (l[0] as Vector3).distance_to(e["c"]) < float(l[1]) + float(e["ext"]) and _touch(e, l): off += 2.0; break
			if off < least - 0.02: least = off; best = e
		if least < 0.2 or em <= EM_TINY: break
		em = maxf(EM_TINY, em * 0.8)
	return best if least < 1.0 else {}
func _level(s: float, up: float, o: Vector3) -> Vector3:
	var e := Vector3(o.z, 0.0, -o.x).normalized(); return (o + e * s + o.cross(e) * up).normalized()
func _touch(e: Dictionary, l: Array) -> bool:
	var d: float = float(e["em"]) * 0.5 + float(l[2]) * 0.5
	for a in (l[3] as PackedVector3Array):
		for b in (e["P"] as PackedVector3Array):
			if a.distance_squared_to(b) < d * d: return true
	return false

## a great realm seen from near: its everyday name again, small and level, at places far apart
func _again(first: float, n: int, mine: PackedInt32Array, vars: Array, font: Font) -> Array:
	var out: Array = []; var v: Array = vars[vars.size() - 1] if (vars[vars.size() - 1] as Array).size() == 1 else vars[0]; var em := 0.0165; var taken: Array = []; var order := Array(mine)
	order.sort_custom(func(a: int, c: int) -> bool: return g.world.area[a] > g.world.area[c] if g.world.area[a] != g.world.area[c] else a < c)
	for p in order:
		if out.size() >= 9: break
		var o: Vector3 = L._unit[p]; var near := false
		for t in taken: if (t as Vector3).distance_to(o) < 0.34: near = true; break
		if near: continue
		var e := _write(v, font, em, em * 0.22, _level.bind(o), 0.0, 0.0)
		if _off_land(e, n) > 0.02: continue
		e["small"] = first; out.append(e); taken.append(o)
	return out

# ---------------------------------------------------------------- seas
## [name, from (lon, lat), to, how far the line bows northward (degrees), size of the letters in thousandths of a radian]
static var SEAS: Array = [["n_atlantic", -58, 36, -24, 40, 5, 46], ["s_atlantic", -28, -24, 4, -24, -4, 44], ["n_pacific", 160, 34, 200, 34, 5, 50], ["n_pacific", -160, 24, -126, 24, 4, 46], ["s_pacific", -158, -30, -98, -30, -5, 50], ["indian", 62, -18, 100, -18, -4, 50],
	["arctic", -30, 84.5, 40, 84.5, 1, 26], ["arctic", 150, 82, 215, 82, 1, 26], ["southern", 30, -60, 84, -60, -1, 34], ["southern", -140, -62, -90, -62, -1, 34], ["mediterranean", 14, 35.2, 30, 33.4, -0.3, 13], ["black", 31, 43.3, 38.2, 43, 0.2, 12.5], ["caspian", 50.0, 44.0, 51.6, 38.2, 0, 11],
	["red", 35.2, 25.6, 41.2, 16.4, 0, 11.5], ["arabian", 58, 15, 70.5, 14, 0.8, 22], ["bengal", 84, 14.5, 93, 13.5, 0.6, 17], ["north", 0.4, 56.6, 7.0, 55.6, 0.3, 14], ["baltic", 17.6, 55.6, 20.6, 59.0, 0, 9.5], ["norwegian", -6, 68, 10, 69.6, 0.6, 18], ["barents", 30, 73.4, 50, 74, 0.5, 20],
	["caribbean", -80, 15.2, -64, 14.6, 0.8, 20], ["mexico", -95.5, 25, -84.6, 25, 0.6, 18], ["hudson", -91, 59.6, -80, 59.6, 0.3, 17], ["s_china", 110.4, 11.4, 117.6, 17.4, 0, 16], ["e_china", 122.4, 27.0, 127.6, 31.0, 0, 11.5], ["japan", 131.0, 37.4, 138.4, 42.2, 0.2, 13], ["okhotsk", 144, 53.4, 155, 54.4, 0.5, 18],
	["bering", 170, 58, 188, 58.4, 0.4, 20], ["philippine", 126.5, 18, 142, 18, 0.8, 22], ["coral", 149, -15.6, 163, -17.6, 0.2, 20], ["tasman", 152.6, -37.6, 168, -39, 0.4, 21], ["persian", 49.8, 28.9, 54.4, 25.7, 0.2, 8.5], ["guinea", -2, 2.2, 8, 2.2, 0.3, 14], ["labrador", -57, 55.6, -46, 60.6, 0.3, 17],
	["kara", 60, 73.2, 80, 76.2, 0.4, 16], ["laptev", 114, 76.4, 134, 76, 0.5, 16], ["mozambique", 38.4, -22.6, 43.2, -14.6, 0, 11], ["andaman", 93.6, 9.6, 97.4, 12.4, 0, 9.5], ["java", 107.6, -4.9, 114.6, -5.4, 0.1, 9.5], ["biscay", -8.6, 45.4, -2.4, 45.6, 0.2, 10], ["alaska", -154, 56.6, -138, 57, 0.8, 18]]
func _sync_seas() -> void:
	var font := TBKit.body_i(); var sig := "%s|%d" % [TBI18n.lang, font.get_instance_id()]
	if sig == _sea_sig: return
	_sea_sig = sig; _seas = []
	for d in SEAS:
		var tx: String = TBI18n.T("sea_" + String(d[0])); var a := Vector2(d[1], d[2]); var z := Vector2(d[3], d[4]); var bow: float = d[5]; var em: float = float(d[6]) * 0.001
		var at := func(s: float, up: float) -> Vector3:
			var m := a.lerp(z, 0.5); var k: float = cos(deg_to_rad(m.y)); var dir := Vector2((z.x - a.x) * k, z.y - a.y); var half: float = dir.length() * 0.5; dir = dir.normalized(); var x: float = rad_to_deg(s); var y: float = rad_to_deg(up) + bow * (1.0 - (x / half) * (x / half))
			var lon := deg_to_rad(m.x + (dir.x * x - dir.y * y) / k); var lat := deg_to_rad(m.y + dir.y * x + dir.x * y); return Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
		var k0: float = cos(deg_to_rad((a.y + z.y) * 0.5)); var len: float = deg_to_rad(Vector2((z.x - a.x) * k0, z.y - a.y).length()); var w: float = L._sw(font, tx, 100) / 100.0; em = minf(em, len * 0.96 / w)
		_seas.append(_write([tx], font, em, clampf((len * 0.94 - w * em) / float(maxi(1, tx.length() - 1)), 0.0, em * 0.55), at, 0.0, 0.0))

# ---------------------------------------------------------------- towns and provinces
func _size_of(big: bool) -> float: return TBKit.fs(14.5 if big else 12.5) * clampf(pow(map.zoom / L.name_switch(), 0.32), 1.0, 1.4)
## the nearness (px of the globe's radius per px of letter) from which each place is written: capitals first, then the larger places; worked out once, a slice of a frame at a time
var _pj := {}
func _sync_places() -> void:
	var f := TBKit.body_m(); var fb := TBKit.body_b(); var sig: Array = [g.get_instance_id(), hash(g.capital), TBI18n.lang, f.get_instance_id(), g.start_year, map.size.y < 560.0]
	if sig == _psig: return
	_psig = sig; var order := range(g.P); var cap := g.capital; var pop := g.pop
	order.sort_custom(func(a: int, b: int) -> bool:
		if cap[a] != cap[b]: return cap[a] > cap[b]
		return pop[a] > pop[b] if pop[a] != pop[b] else a < b)
	var least: float = minf(map.size.y, map.size.x) * 0.44 * TBMapLabels.NAME_SWITCH_GLOBE / (12.5 * 1.1)
	_pj = {"order": order, "i": 0, "cells": {}, "cell": 12.0 / least, "f": f, "fb": fb, "new": {}}; place_ms = 0.0
func _step_places(until: int) -> void:
	var t0 := Time.get_ticks_usec(); var order: Array = _pj["order"]; var cells: Dictionary = _pj["cells"]; var cell: float = _pj["cell"]; var made: Dictionary = _pj["new"]; var f: Font = _pj["f"]; var fb: Font = _pj["fb"]
	while int(_pj["i"]) < order.size():
		if Time.get_ticks_usec() > until: place_ms += float(Time.get_ticks_usec() - t0) / 1000.0; return
		var p: int = order[_pj["i"]]; _pj["i"] += 1; var big: bool = g.capital[p] != 0; var txt: String = TBI18n.place(g.pname(p)); var w: float = L._sw(fb if big else f, txt, 100) / 100.0 * (1.16 if big else 1.0)
		var u: Vector3 = L._unit[p]; var e := Vector3(u.z, 0.0, -u.x).normalized(); var nn := u.cross(e); var from := 0.0; var c0 := Vector3i(floori(u.x / cell), floori(u.y / cell), floori(u.z / cell)); var q: Array = []
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					var l: Variant = cells.get(c0 + Vector3i(dx, dy, dz))
					if l == null: continue
					for o in l:
						var d: Vector3 = (o[0] as Vector3) - u; q.append([o[2], minf((w + float(o[1]) + 0.9) * 0.5 / maxf(absf(d.dot(e)), 1e-5), 1.35 / maxf(absf(d.dot(nn)), 1e-5))])
		q.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for o in q: if o[0] < o[1]: from = maxf(from, o[1])
		var old: Dictionary = places.get(p, {}); made[p] = {"x": e, "y": nn, "txt": txt, "ff": fb if big else f, "big": big, "w": w, "from": from, "a": float(old.get("a", 0.0)), "t": float(old.get("t", 0.0)), "under": float(old.get("under", 8.0)), "to": float(old.get("to", 8.0))}
		if not cells.has(c0): cells[c0] = []
		cells[c0].append([u, w, from])
	places = made; _live = {}
	for p in places: if float(places[p]["a"]) > 0.0: _live[p] = true
	place_ms += float(Time.get_ticks_usec() - t0) / 1000.0; _pj = {}; L.queue_redraw()

var _live := {}                            # the places that are written, or on their way in or out
## what stands on the ground now (armies, towns, prices, arrows): a name steps below the mark of its own place and gives way to the mark of another
func lay_places() -> void:
	if g == null: return
	_sync_places()
	if map.zoom < L.name_switch() * 0.94:
		for p in _live: places[p]["t"] = 0.0
		return
	_look()
	var ways: Array = map.routes.march_lines() if map.routes != null else []; var tagged := {}
	for mr in L.mark_rects: tagged[int(mr["p"])] = mr["rect"]
	var low: Dictionary = map.feet(); var stood: Array = map.stood_on(); var vs := map.size; var size2 := [_size_of(false), _size_of(true)]; var bz := Vector3(_b.x.z, _b.y.z, _b.z.z)
	for p in places:
		var u: Vector3 = L._unit[p]; var e: Dictionary = places[p]
		if not _flat and u.dot(bz) < 0.3: e["t"] = 0.0; continue               # the far side
		var fs: float = size2[1 if e["big"] else 0]; var star: bool = L._stars.has(p) and float(L._stars[p]["t"]) > 0.5; e["t"] = 0.0
		if _near(u) / fs < float(e["from"]) and p != map.selected and not star and not tagged.has(p): continue
		var tr := _lie(u, e["x"], e["y"]); var at := tr.origin
		if tr.x == Vector2.ZERO or at.x < -60.0 or at.y < -40.0 or at.x > vs.x + 60.0 or at.y > vs.y + 40.0: continue
		var off := 8.0
		if tagged.has(p): off = (tagged[p] as Rect2).end.y + 4.0 - at.y
		elif low.has(p): off = maxf(8.0, float(low[p]))
		if star: off = maxf(off, 10.5)
		if L._pl.has(p) and float(L._pl[p]["t"]) > 0.5 and not tagged.has(p): off = maxf(off, float(L._pl[p].get("foot", 0.0)) + 2.5)
		if float(e["a"]) <= 0.01: e["under"] = off
		e["to"] = off; var w: float = float(e["w"]) * fs / (1.16 if e["big"] else 1.0); var r := Rect2(at.x - w * 0.5, at.y + off, w, fs * 1.2); var hit := false; var marked: bool = star or (L._pl.has(p) and float(L._pl[p]["t"]) > 0.5)
		for q in L._frame_rects:
			if (q as Rect2).intersects(r) and not (marked and (q as Rect2).grow(4.0).has_point(Vector2(at.x, at.y + 3.0))): hit = true; break
		if not hit: for q in stood: if int(q[0]) != p and (q[1] as Rect2).intersects(r): hit = true; break
		if not hit and not ways.is_empty(): hit = L._on_a_way(ways, r)
		e["t"] = 0.0 if hit else 1.0
		if not hit: _live[p] = true

# ---------------------------------------------------------------- what moves by itself
func _process(delta: float) -> void:
	if not _lj.is_empty(): _step_lands(Time.get_ticks_usec() + SLICE)
	elif not _pj.is_empty(): _step_places(Time.get_ticks_usec() + SLICE)
	var busy := false; var k: float = delta * 4.0 if TBKit.motion_ok() else 9.0
	for key in lands:
		var e: Dictionary = lands[key]
		if e["a"] != e["t"]: e["a"] = move_toward(e["a"], e["t"], k); busy = true
	for i in range(leaving.size() - 1, -1, -1):
		leaving[i]["a"] = move_toward(leaving[i]["a"], 0.0, k); busy = true
		if leaving[i]["a"] <= 0.0: leaving.remove_at(i)
	for p in _live.keys():
		var e: Dictionary = places[p]
		if e["a"] != e["t"]: e["a"] = move_toward(e["a"], e["t"], k * 1.4); busy = true
		elif float(e["a"]) <= 0.0: _live.erase(p); continue
		if e["under"] != e["to"]: e["under"] = lerpf(e["to"], e["under"], exp(-delta * 14.0)) if TBKit.motion_ok() and absf(float(e["under"]) - float(e["to"])) > 0.4 else e["to"]; busy = true
	if busy: queue_redraw()

# ---------------------------------------------------------------- drawing
static var draw_us := 0.0                  # tests
static var draws := 0
func _draw() -> void:
	if map == null or g == null: return
	var t0 := Time.get_ticks_usec(); _look(); var vs := map.size; var sw := L.name_switch(); var ts: float = TBKit.text_scale; var hc := TBTokens.is_hc()
	var far: float = 1.0 - smoothstep(sw * 0.98, sw * 1.10, map.zoom)          # the towns come while the countries go: no nearness is without names
	var lo: float = maxf(LOW * ts, float(TBKit.min_font())); var hi: float = vs.y * HIGH
	var flags: bool = map.flags_on_land(); var cream := TBTokens.c("cream"); var own := cream.lerp(TBTokens.c("brass_lt"), 0.35)
	if not map.names_off() and not L.hold and not hc:
		for e in _seas: _line(e, _near(e["c"]) * float(e["em"]), lo, hi * 0.62, 0.62, SEA, 0.30, vs)
	for set_ in [lands.values(), leaving]:
		for e in set_:
			if float(e["a"]) <= 0.01 or far <= 0.01: continue
			var px: float = _near(e["c"]) * float(e["em"]); var big: float = clampf((px - 18.0) / 60.0, 0.0, 1.0); var mine: bool = e.get("n", 0) == g.human_id and g.human_id != 0; var al: float = float(e["a"]) * far
			if e.has("small"): al *= smoothstep(hi * (1.16 if e["over"] else 0.80), hi * (1.36 if e["over"] else 1.15), px / float(e["em"]) * float(e["small"]))             # as the large one goes, or after it where both share the ground
			_line(e, px, lo, hi * (1.0 if not e.has("small") else 9.0), al * (1.0 if hc else lerpf(0.97, 0.78, big)), own if mine else cream, 1.0 if flags or hc else lerpf(0.84, 0.62, big), vs)
	if map.zoom > sw * 0.94 and not places.is_empty(): _draw_places(vs, cream, hc, smoothstep(sw * 0.94, sw * 1.04, map.zoom))
	draw_set_transform(Vector2.ZERO)
	draw_us += float(Time.get_ticks_usec() - t0); draws += 1

func _line(e: Dictionary, px: float, lo: float, hi: float, al: float, face: Color, rim: float, vs: Vector2) -> void:
	al *= smoothstep(lo * 0.94, lo * 1.16, px) * (1.0 - smoothstep(hi * 0.86, hi * 1.3, px))
	if al <= 0.01: return
	var c: Vector3 = e["c"]; var reach: float = (float(e["ext"]) + float(e["em"])) * _near(c) * (1.0 if not _flat else 1.5); var mid := _lie(c, Vector3.ZERO, Vector3.ZERO)
	if not _flat and (_b * c).z < 0.05 - float(e["ext"]): return
	if mid.origin != Vector2.ZERO and (mid.origin.x < -reach or mid.origin.y < -reach or mid.origin.x > vs.x + reach or mid.origin.y > vs.y + reach): return
	var rs: int = RASTER[RASTER.size() - 1]
	for q in RASTER: if float(q) >= px * 0.98: rs = q; break
	var k: float = float(e["em"]) / float(rs); var font: Font = e["font"]; var P: PackedVector3Array = e["P"]; var T: PackedVector3Array = e["T"]; var U: PackedVector3Array = e["U"]; var ch: PackedStringArray = e["ch"]; var hw: PackedFloat32Array = e["hw"]
	var run: Array = []
	if int(e.get("rs", 0)) != rs:
		var gls: Array = []; e["rs"] = rs
		for c1 in ch: gls.append(L._glyphs(font, c1, rs))
		e["gl"] = gls
	var gl_of: Array = e["gl"]
	var middle := P.size() / 2; var base := float(rs) * 0.345; var x1: float = vs.x + px; var y1: float = vs.y + px; var kr: float = k * _r; var half := float(rs)
	for i in P.size():
		var tr: Transform2D; var lit := al
		if _flat: tr = _lie(P[i], T[i] * k, U[i] * k)
		else:                                                                # (_lie written out: this is the hottest loop of the layer)
			var a := _b * P[i]
			if a.z < 0.14: continue
			var at := Vector2(_c.x + a.x * _r, _c.y - a.y * _r)
			if at.x < -px or at.y < -px or at.x > x1 or at.y > y1: continue
			var x := _b * T[i]; var y := _b * U[i]; tr = Transform2D(Vector2(x.x, -x.y) * kr, Vector2(-y.x, y.y) * kr, at)
			if a.z < 0.34: lit *= smoothstep(0.13, 0.34, a.z)
		if tr.origin.x < -px or tr.origin.y < -px or tr.origin.x > x1 or tr.origin.y > y1 or lit <= 0.01: continue
		run.append([tr, gl_of[i], Vector2(-hw[i] * half, base), lit])
		if i == middle and TBMapLabels.tracing: TBMapLabels.trace.append([Engine.get_frames_drawn(), "n", "%s %s" % [e["tx"], str(e["c"])], tr.origin, px, al])
	if int(e.get("rel", 0)) != 0 and not run.is_empty() and TBMapLabels.strong():                         # colour-vision help: the sign of the relation before the first letter
		var f0: Transform2D = run[0][0]; var gs := clampf(px * 0.8, 12.0, 26.0); draw_set_transform(Vector2.ZERO); L._rel_glyph(f0.origin - f0.x.normalized() * (px * 0.45 + gs * 0.75), int(e["rel"]), int(e["rel"]) < 0, int(gs), al, self)
	var ci := get_canvas_item(); var ts := TextServerManager.get_primary_interface(); var s: float = px / float(rs); var o0: int = int(8.0 / s); var o1: int = int(clampf(3.4 / s, 3.0, 9.0))
	for pass_i in 3:
		if pass_i == 0 and px < 26.0: continue
		for r in run:
			RenderingServer.canvas_item_add_set_transform(ci, r[0])
			for gl in r[1]:
				var at: Vector2 = (r[2] as Vector2) + (gl[2] as Vector2)
				if pass_i == 0: ts.font_draw_glyph_outline(gl[0], ci, rs, o0, at + Vector2(0, 1.2 / s), gl[1], Color(INK, 0.20 * rim * r[3]))
				elif pass_i == 1: ts.font_draw_glyph_outline(gl[0], ci, rs, o1, at, gl[1], Color(INK, rim * r[3]))
				else: ts.font_draw_glyph(gl[0], ci, rs, at, gl[1], Color(face, r[3]))

func _draw_places(vs: Vector2, cream: Color, hc: bool, near: float) -> void:
	var abroad := cream.lerp(TBTokens.c("table"), 0.16); var table := Color(TBTokens.c("table"), 1.0); var size2 := [_size_of(false), _size_of(true)]; var me: int = g.human_id; var ci := get_canvas_item(); var rim: float = 1.0 if hc else 0.86; var ow: int = 5 if hc else 4
	for p in _live:
		var e: Dictionary = places[p]; var al: float = float(e["a"]) * near
		if al <= 0.01: continue
		var u: Vector3 = L._unit[p]; var x: Vector3 = e["x"]; var tr := _lie(u, x, e["y"])
		if tr.x == Vector2.ZERO or tr.origin.x < -80.0 or tr.origin.y < -60.0 or tr.origin.x > vs.x + 80.0 or tr.origin.y > vs.y + 40.0: continue
		var fs: float = size2[1 if e["big"] else 0]; var rs: int = maxi(8, roundi(fs)); var k: float = fs / float(rs) / _near(u); var ff: Font = e["ff"]
		if not _flat: al *= smoothstep(0.16, 0.36, (_b * u).z)
		if int(e.get("rs", 0)) != rs:                                          # shaped once per size
			var tl := TextLine.new(); tl.add_string(e["txt"], ff, rs); e["rs"] = rs; e["tl"] = tl; e["bp"] = Vector2(-tl.get_line_width() * 0.5, 0.0)
		var at := tr.origin + Vector2(0.0, float(e["under"])); RenderingServer.canvas_item_add_set_transform(ci, Transform2D(tr.x * k, tr.y * k, at)); var line: TextLine = e["tl"]
		if TBMapLabels.tracing: TBMapLabels.trace.append([Engine.get_frames_drawn(), "p", str(p), at, fs, al])
		line.draw_outline(ci, e["bp"], ow, Color(table, al * rim)); line.draw(ci, e["bp"], Color(cream if hc or p == map.selected or g.owner[p] == me else abroad, al))
