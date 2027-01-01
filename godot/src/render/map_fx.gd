## What happens on the map is seen on the map: volleys and smoke where armies meet (arrows, muskets or shells, by the year), a banner that goes up where land is taken, fires where people rise,
## a red wave when war is declared, a line of light between two capitals that make peace or a pact, dust behind a march and a wake behind a crossing.
## Every effect is worked out from its age alone (no particles kept), ends by itself, and asks TBFx first: nothing with Effects Off or reduced motion, fewer parts on Light. A still map draws nothing.
class_name TBMapFx
extends Control

const MAX_LIVE := 14
var map: TBMapView
var g: TBGame
var _live: Array = []                    # {k: kind, p, q: provinces, t0, dur, seed, col, n: nation, age}
var _glow: Glow
var _halo: Glow
const FIRE := ["battle", "siege", "revolt", "built"]
var _was := false
var _rng := RandomNumberGenerator.new()

static var _tex := {}

class Glow extends Control:              # the light: added to what is below it
	var host: TBMapFx
	var fire: bool                         # fire and sparks lie over the smoke; the light of banners and treaties lies under their signs
	func _init(h: TBMapFx, over: bool) -> void:
		host = h; fire = over; show_behind_parent = not over; mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT)
		var m := CanvasItemMaterial.new(); m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; material = m
	func _draw() -> void: host._paint(self, true, fire)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow = Glow.new(self, true); _halo = Glow.new(self, false); add_child(_glow); add_child(_halo)

func attach(view: TBMapView) -> void: map = view
func set_game(game: TBGame) -> void: g = game; _live.clear()
func busy() -> bool: return not _live.is_empty()

## the soft shapes everything is drawn with, made once: a lump of smoke, a glow, a thin ring
static func _shapes() -> void:
	if not _tex.is_empty(): return
	var nz := FastNoiseLite.new(); nz.frequency = 0.045; nz.fractal_octaves = 4; nz.seed = 5
	for name in ["puff", "glow", "ring"]:
		var n: int = 128 if name == "ring" else 64
		var im := Image.create_empty(n, n, false, Image.FORMAT_LA8)
		for y in n:
			for x in n:
				var d := Vector2(float(x) + 0.5 - n * 0.5, float(y) + 0.5 - n * 0.5) / (n * 0.5); var r := d.length(); var a := 0.0; var l := 1.0
				if name == "puff":
					var v := nz.get_noise_2d(x * 1.6, y * 1.6) * 0.5 + 0.5
					a = clampf((1.0 - r) * 1.9 * (0.35 + v * 1.1), 0.0, 1.0) * smoothstep(1.0, 0.72, r); l = clampf(0.72 + 0.34 * (v - 0.4) - d.y * 0.22 - d.x * 0.12, 0.0, 1.0)
				elif name == "glow": a = pow(maxf(0.0, 1.0 - r), 2.2)
				else: a = exp(-pow((r - 0.86) / 0.045, 2.0)) + 0.35 * smoothstep(0.30, 0.86, r) * float(r < 0.86)
				if r > 0.985: a = 0.0
				im.set_pixel(x, y, Color(l, l, l, a))
		im.generate_mipmaps()
		_tex[name] = ImageTexture.create_from_image(im)

const SECS := {"battle": 2.3, "siege": 3.2, "banner": 2.1, "war": 2.2, "peace": 2.2, "ally": 2.2, "marriage": 2.2, "built": 1.2, "recruit": 1.7, "revolt": 2.8, "march": 1.5, "dawn": 2.2}

## play an effect at province p (from q, for those that travel). `n` = whose colours; `wait` seconds before it starts
func play(kind: String, p: int, q: int = -1, n: int = 0, wait: float = 0.0) -> void:
	if g == null or map == null or not TBFx.on(TBFx.LIGHT) or p < 0 or p >= g.P or not SECS.has(kind): return
	if _live.size() >= MAX_LIVE: return
	_shapes()
	var y: int = g.year
	_live.append({"k": kind, "p": p, "q": q if q >= 0 else p, "t0": Time.get_ticks_msec() + int(wait * 1000.0), "dur": float(SECS[kind]) * (1.0 if TBFx.on(TBFx.FULL) else 0.75), "seed": p * 7919 + q * 31 + _live.size() + 1, "n": n,
		"age": 0 if y < 1380 else (1 if y < 1925 else 2)})
	queue_redraw()

## the news of a turn that has a place on the map. Returns true when something will be seen.
func news(e: Dictionary, wait: float) -> bool:
	if not TBFx.on(TBFx.LIGHT): return false
	var a: int = int(e.get("a", 0)); var b: int = int(e.get("b", 0)) if e.get("b", 0) is int else 0
	var k := String(e.get("kind", ""))
	match k:
		"war", "peace", "ally", "marriage":
			var ca := _cap(a); var cb := _cap(b)
			if ca < 0 or cb < 0 or int(e.get("ally", 0)) == 1 or not (_seen(ca) or _seen(cb)): return false
			play(k, cb, ca, a, wait); return true
		"rebels", "independence", "liberated", "freed", "built", "project_done", "settle", "inst_born":
			var p: int = int(e.get("p", _cap(a) if k == "independence" else -1))
			if p < 0 or p >= g.P or not _seen(p): return false
			if k in ["built", "project_done", "settle"] and g.controller(p) != g.human_id: return false
			play({"rebels": "revolt", "independence": "banner", "liberated": "banner", "freed": "banner", "inst_born": "dawn"}.get(k, "built"), p, -1, g.owner[p] if k != "rebels" else a, wait); return true
		"era":
			if a != g.human_id or _cap(a) < 0: return false
			play("dawn", _cap(a), -1, a, wait); return true
	return false

func _cap(n: int) -> int: return g.capital_of[n] if n > 0 and n < g.N1 else -1
func _seen(p: int) -> bool:
	var v := map.project(g.world.vlon[p], g.world.vlat[p])
	return v.z > 0.1 and Rect2(Vector2.ZERO, map.size).grow(-10.0).has_point(Vector2(v.x, v.y))

func _process(_d: float) -> void:
	if _live.is_empty():
		if _was: _was = false; queue_redraw(); _glow.queue_redraw(); _halo.queue_redraw()
		return
	_was = true
	if not TBFx.on(TBFx.LIGHT): _live.clear(); return
	var now := Time.get_ticks_msec()
	_live = _live.filter(func(f): return float(now - int(f["t0"])) < float(f["dur"]) * 1000.0)
	queue_redraw(); _glow.queue_redraw(); _halo.queue_redraw()

func _draw() -> void: _paint(self, false)

func _paint(c: CanvasItem, light: bool, fire: bool = false) -> void:
	if g == null or map == null or _live.is_empty(): return
	var now := Time.get_ticks_msec()
	for f in _live:
		var t: float = float(now - int(f["t0"])) / 1000.0
		if t < 0.0 or (light and fire != FIRE.has(f["k"])): continue
		var pr := map.project(g.world.vlon[f["p"]], g.world.vlat[f["p"]])
		var pq := map.project(g.world.vlon[f["q"]], g.world.vlat[f["q"]])
		if pr.z <= 0.05 and pq.z <= 0.05: continue
		var at := Vector2(pr.x, pr.y); var from := Vector2(pq.x, pq.y)
		var k: float = clampf(t / float(f["dur"]), 0.0, 1.0)
		var span: float = map.towns._span[f["p"]] if map.towns != null and map.towns._span.size() > int(f["p"]) else 0.01
		var u: float = clampf(span * (map.radius_px() if map.mode == 0 else map.flat_local()) * 1.55, 27.0, 92.0)
		_rng.seed = int(f["seed"])
		match String(f["k"]):
			"battle", "siege":
				if pr.z > 0.05: _battle(c, light, at, from, u, t, k, int(f["age"]), f["k"] == "siege")
			"banner", "recruit":
				if pr.z > 0.05: _banner(c, light, at, u * (1.0 if f["k"] == "banner" else 0.75), t, k, int(f["n"]))
			"revolt":
				if pr.z > 0.05: _fires(c, light, at, u, t, k, 5)
			"built":
				if pr.z > 0.05: _built(c, light, at, u, t, k)
			"dawn":
				if pr.z > 0.05: _dawn(c, light, at, u, t, k)
			"march": _march(c, light, f, u, t, k)
			_: _treaty(c, light, f, u, t, k)

# ---------------------------------------------------------------- the parts
func _puff(c: CanvasItem, at: Vector2, r: float, col: Color, turn: float = 0.0) -> void:
	if col.a <= 0.004 or r <= 0.3: return
	c.draw_set_transform(at, turn, Vector2.ONE)
	c.draw_texture_rect(_tex["puff"], Rect2(-r, -r, r * 2.0, r * 2.0), false, col)
	c.draw_set_transform(Vector2.ZERO)
func _spot(c: CanvasItem, name: String, at: Vector2, r: float, col: Color, sq: float = 1.0) -> void:
	if col.a > 0.004 and r > 0.3: c.draw_texture_rect(_tex[name], Rect2(at.x - r, at.y - r * sq, r * 2.0, r * 2.0 * sq), false, col)
static func _tk(name: String, a: float) -> Color: return Color(TBTokens.FX[name] if TBTokens.FX.has(name) else TBTokens.c(name), clampf(a, 0.0, 1.0))
## up quickly, down slowly: the life of a puff that starts at `at` and lasts `len`
static func _life(t: float, at: float, len: float) -> float: return (t - at) / len if t >= at and t < at + len else -1.0
func _r(a: float, b: float) -> float: return _rng.randf_range(a, b)

func _ground_dust(c: CanvasItem, at: Vector2, u: float, t: float, n: int, k: float) -> void:
	for i in n:
		var a := _r(0.0, TAU); var s := _r(0.25, 0.95); var b := _r(0.0, 0.5); var r := _r(0.24, 0.5)
		var l := _life(t, b, 1.5)
		if l < 0.0: continue
		_puff(c, at + Vector2(cos(a), sin(a) * 0.5) * u * s * (0.55 + 0.6 * sqrt(l)) - Vector2(0, u * 0.18 * l), u * r * (0.55 + l), _tk("fx_dust", 0.52 * k * (1.0 - l) * minf(1.0, l * 7.0)), a + l * 0.6)

func _battle(c: CanvasItem, light: bool, at: Vector2, from: Vector2, u: float, t: float, k: float, age: int, siege: bool) -> void:
	var full := TBFx.on(TBFx.FULL)
	var d := (at - from).normalized() if at.distance_to(from) > 4.0 else Vector2(1, 0)
	var side := Vector2(-d.y, d.x) * Vector2(1.0, 0.72)
	var out := 1.0 - smoothstep(0.78, 1.0, k)
	if light: _spot(c, "ring", at, u * (0.4 + 2.0 * (1.0 - pow(1.0 - minf(t / 0.5, 1.0), 3.0))), _tk("fx_flash", 0.5 * (1.0 - minf(t / 0.5, 1.0))), 0.62)
	else: _ground_dust(c, at, u, t, 12 if full else 7, 1.0)
	if age == 0:                                                                   # arrows in two or three flights, steel where they meet
		for i in (30 if full else 18):
			var fl: float = float(i % 3) * 0.42; var b := fl + _r(0.0, 0.16); var off := _r(-0.75, 0.75); var foe := i % 5 == 4
			var s0 := (at + d * u * 1.0 if foe else at - d * u * 1.7) + side * off * u; var s1 := at + side * (off + _r(-0.2, 0.2)) * u * 0.8 + d * _r(-0.3, 0.45) * u * (-1.0 if foe else 1.0)
			var h := u * _r(0.8, 1.15); var l := _life(t, b, 0.52)
			if light or l < 0.0: continue
			var a0 := s0.lerp(s1, l) - Vector2(0, sin(l * PI) * h); var a1 := s0.lerp(s1, maxf(0.0, l - 0.10)) - Vector2(0, sin(maxf(0.0, l - 0.10) * PI) * h)
			c.draw_line(a0, a1, _tk("bar_0", 0.75), 2.6, true); c.draw_line(a0, a1, _tk("fx_dust", 1.0).lightened(0.35), 1.2, true)
		if light:
			for i in (12 if full else 7):
				var b := 0.45 + _r(0.0, 1.05); var p := at + Vector2(_r(-0.6, 0.6), _r(-0.35, 0.35)) * u; var l := _life(t, b, 0.22); var a := _r(0.0, TAU)
				if l < 0.0: continue
				_spot(c, "glow", p, u * 0.30 * (1.0 - l), _tk("fx_flash", 0.9 * (1.0 - l)))
				for j in 4:
					var v := Vector2.from_angle(a + j * 1.7) * u * 0.42 * l; c.draw_line(p + v * 0.5, p + v, _tk("fx_flash", 1.0 - l), 1.4, true)
	elif age == 1:                                                                  # two lines of fire: flash, then a white bank of smoke that drifts off
		var n := 26 if full else 15
		for i in n:
			var foe := i % 2 == 1; var row := at + d * u * (0.42 if foe else -0.55); var p := row + side * _r(-0.95, 0.95) * u; var b := 0.05 + _r(0.0, 0.18) + float(i % 4) * 0.36 + (0.16 if foe else 0.0)
			var dir := d * (-1.0 if foe else 1.0); var big := i % 7 == 0; var rs := _r(0.16, 0.26) * (1.7 if big else 1.0)
			if light:
				var l := _life(t, b, 0.13)
				if l >= 0.0: _spot(c, "glow", p + dir * u * 0.10, u * (0.62 if big else 0.36) * (1.0 - l * 0.5), _tk("fx_fire", 1.0 - l)); c.draw_line(p, p + dir * u * (0.26 if big else 0.13), _tk("fx_flash", 0.8 * (1.0 - l)), 1.8 if big else 1.1, true)
			else:
				var l := _life(t, b + 0.03, 1.35)
				if l >= 0.0: _puff(c, p + dir * u * 0.24 * sqrt(l) + Vector2(u * 0.22 * l, -u * 0.30 * l), u * rs * (0.8 + 1.7 * sqrt(l)), _tk("fx_smoke", 0.74 * out * (1.0 - l) * minf(1.0, l * 12.0)), float(i) + l * 0.5)
	else:                                                                           # shells: a flash, a ball of fire, black smoke
		for i in (9 if full else 5):
			var b := float(i) * (0.19 if full else 0.24) + _r(0.0, 0.08); var p := at + Vector2(_r(-0.95, 0.95), _r(-0.5, 0.5)) * u; var sz := _r(0.30, 0.52) * u; var a := _r(0.0, TAU)
			_boom(c, light, p, sz, t - b, a, out)
		if light:
			for i in (12 if full else 6):
				var b := _r(0.0, 1.5); var p0 := at - d * u * 1.5 + side * _r(-0.8, 0.8) * u; var p1 := at + side * _r(-0.7, 0.7) * u; var l := _life(t, b, 0.16)
				if l >= 0.0: c.draw_line(p0.lerp(p1, l * 0.8), p0.lerp(p1, l * 0.8 + 0.2), _tk("fx_fire", 0.9), 1.6, true)
	if siege: _fires(c, light, at, u * 1.15, maxf(0.0, t - 0.5), k, 6)

func _boom(c: CanvasItem, light: bool, p: Vector2, sz: float, t: float, a: float, out: float) -> void:
	if t < 0.0: return
	if light:
		var l := t / 0.42
		if l < 1.0:
			_spot(c, "glow", p, sz * (1.6 + 1.4 * l), _tk("fx_fire", 0.95 * (1.0 - l))); _puff(c, p - Vector2(0, sz * 0.3 * l), sz * (0.45 + 0.7 * sqrt(l)), _tk("fx_fire", 1.0 - l * l), a)
			_spot(c, "glow", p, sz * 0.8 * (1.0 - l), _tk("fx_flash", 1.0 - l))
			for j in 6:
				var v := Vector2.from_angle(a + j * 1.05) * Vector2(1, 0.8) * sz * 1.7 * (1.0 - pow(1.0 - l, 2.0)); c.draw_line(p + v * 0.72, p + v + Vector2(0, sz * 0.5 * l * l), _tk("fx_flash", 1.0 - l), 1.5, true)
	else:
		var l := (t - 0.10) / 1.25
		if l > 0.0 and l < 1.0:
			for j in 3: _puff(c, p + Vector2(cos(a + j * 2.1) * 0.35, -0.5 * l - 0.22 * j) * sz * 1.3, sz * (0.55 + 0.8 * sqrt(l) - 0.08 * j), _tk("fx_soot", 0.62 * out * (1.0 - l) * minf(1.0, l * 8.0)), a + j + l * 0.5)

func _fires(c: CanvasItem, light: bool, at: Vector2, u: float, t: float, k: float, n: int) -> void:
	var env := minf(1.0, t / 0.35) * (1.0 - smoothstep(0.66, 1.0, k))
	if env <= 0.0: return
	if light: _spot(c, "glow", at, u * 1.5, _tk("fx_fire", 0.34 * env * (0.86 + 0.14 * sin(t * 17.0))), 0.62)
	for i in n:
		var p := at + Vector2(_r(-0.75, 0.75), _r(-0.34, 0.34)) * u; var ph := _r(0.0, 1.0); var s := _r(0.75, 1.2)
		for j in 5:                                                                     # tongues of flame, one after another, then soot above them
			var l := fposmod(t * 1.7 + ph + float(j) * 0.2, 1.0)
			var sway := sin(t * 6.0 + ph * 9.0 + l * 4.0) * 0.05 * u
			if light: _puff(c, p + Vector2(sway * l, -u * 0.55 * l * s), u * 0.17 * s * (1.0 - l * 0.7), _tk("fx_fire" if l > 0.15 else "fx_flash", env * (0.50 if l > 0.15 else 0.32) * (1.0 - l * l)), l * 2.0 + i)
			else:
				var m := fposmod(t * 0.55 + ph + float(j) * 0.2, 1.0)
				_puff(c, p + Vector2(u * 0.34 * m + sway, -u * (0.35 + 1.35 * m)), u * (0.13 + 0.34 * m), _tk("fx_soot", env * 0.42 * (1.0 - m) * minf(1.0, m * 5.0)), m * 1.6 + i)

func _banner(c: CanvasItem, light: bool, at: Vector2, u: float, t: float, k: float, n: int) -> void:
	var a := 1.0 - smoothstep(0.80, 1.0, k); var h := clampf(u * 1.25, 30.0, 64.0)
	var e := clampf(t / 0.42, 0.0, 1.0); var rise := 1.0 + 0.35 * pow(1.0 - e, 2.0) * sin(e * PI) - pow(1.0 - e, 3.0)
	if light:
		_spot(c, "ring", at, u * (0.5 + 1.5 * (1.0 - pow(1.0 - minf(t / 0.8, 1.0), 3.0))), _tk("brass_lt", 0.75 * (1.0 - minf(t / 0.8, 1.0))), 0.6)
		_spot(c, "glow", at - Vector2(0, h * 0.55), h * 0.95, _tk("brass_lt", 0.30 * a * minf(1.0, t * 3.0)))
		for i in 9:
			var x := _r(-0.5, 0.5) * u; var b := _r(0.05, 0.8); var l := _life(t, b, 0.9)
			if l >= 0.0: _spot(c, "glow", at + Vector2(x, -h * (0.15 + 0.9 * l)), 3.6 * (1.0 - l), _tk("fx_flash", 1.0 - l))
		return
	_ground_dust(c, at, u * 0.6, t, 5, 0.8)
	var top := at - Vector2(0, h * rise); var ink := _tk("bar_0", 0.85 * a)
	c.draw_line(at, top, ink, 4.6, true); c.draw_line(at, top, _tk("brass_lt", a), 2.2, true); c.draw_circle(top, 3.2, ink); c.draw_circle(top, 2.2, _tk("brass_lt", a))
	var col := _nation(n); var w := h * 0.62 * smoothstep(0.12, 0.55, t); var fh := h * 0.42
	if w > 2.0:
		var up := PackedVector2Array(); var dn := PackedVector2Array(); var segs := 9
		for i in segs + 1:
			var x := float(i) / float(segs); var y := sin(x * 5.0 - t * 7.5) * h * 0.045 * x
			up.append(top + Vector2(x * w, h * 0.07 + y)); dn.append(top + Vector2(x * w * (0.90 if i == segs else 1.0), h * 0.07 + fh + y))
		var poly := up.duplicate(); var rev := dn.duplicate(); rev.reverse(); poly.append_array(rev)
		var edge := poly.duplicate(); edge.append(poly[0]); c.draw_polyline(edge, ink, 4.6, true); c.draw_polyline(edge, _tk("brass_lt", a), 2.0, true)
		for i in segs:                                                                  # folds: light and shade run along the cloth
			var sh := 0.90 + 0.20 * cos(float(i) / float(segs) * 5.0 - t * 7.5)
			c.draw_colored_polygon(PackedVector2Array([up[i], up[i + 1], dn[i + 1], dn[i]]), Color(col.r * sh, col.g * sh, col.b * sh, a))
		var tex: Texture2D = TBFlags.medal_of(g, n) if n > 0 else null
		if tex != null and w > h * 0.4: TBFlags.draw_medal(c, tex, top + Vector2(w * 0.46, h * 0.07 + fh * 0.5 + sin(2.3 - t * 7.5) * h * 0.02), fh * 0.33)

func _nation(n: int) -> Color:
	if n <= 0 or n >= g.N1: return TBTokens.c("brass_lt")
	var v: int = g.color[n]; var cap: int = g.capital_of[n]
	if map.lenses != null and map.lenses.mode == "political" and cap >= 0 and g.controller(cap) == n: v = map.lenses.color(cap)      # as the map paints it
	return Color8((v >> 16) & 255, (v >> 8) & 255, v & 255).lerp(TBTokens.c("cream"), 0.10).lightened(0.10)

func _built(c: CanvasItem, light: bool, at: Vector2, u: float, t: float, _k: float) -> void:
	if not light: _ground_dust(c, at + Vector2(0, u * 0.1), u * 0.8, t * 1.2, 10, 1.0); return
	_spot(c, "ring", at, u * (0.4 + 1.2 * minf(t / 0.7, 1.0)), _tk("brass_lt", 0.7 * (1.0 - minf(t / 0.7, 1.0))), 0.6)
	for i in 11:
		var p := at + Vector2(_r(-0.7, 0.7), _r(-0.3, 0.2)) * u; var b := _r(0.0, 0.5); var l := _life(t, b, 0.65)
		if l >= 0.0: _star(c, p - Vector2(0, u * 0.7 * l), 5.5 * sin(l * PI), _tk("fx_flash", 1.0 - l * 0.5))
func _star(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	_spot(c, "glow", p, r * 1.3, Color(col, col.a * 0.6)); var pts := PackedVector2Array()
	for i in 8: pts.append(p + Vector2.from_angle(i * PI * 0.25) * r * (1.25 if i % 2 == 0 else 0.26))
	if r > 0.8: c.draw_colored_polygon(pts, col)

func _dawn(c: CanvasItem, light: bool, at: Vector2, u: float, t: float, k: float) -> void:
	if not light: return
	var a := sin(minf(1.0, k * 1.15) * PI)
	_spot(c, "glow", at, u * 2.6, _tk("brass_lt", 0.55 * a))
	for i in 3:
		var l := _life(t, float(i) * 0.32, 1.2)
		if l >= 0.0: _spot(c, "ring", at, u * (0.5 + 3.0 * (1.0 - pow(1.0 - l, 2.0))), _tk("brass_lt", 0.6 * (1.0 - l)), 0.75)

## points along the great circle from province q to province p, as they lie on the screen (z > 0: in sight)
func _arc(q: int, p: int, n: int) -> PackedVector3Array:
	var out := PackedVector3Array(); var a: Vector3 = map.towns._unit[q]; var b: Vector3 = map.towns._unit[p]
	var th := a.angle_to(b)
	for i in n + 1:
		var s := float(i) / float(n); var v := a if th < 0.0005 else (a * sin((1.0 - s) * th) + b * sin(s * th)) / maxf(sin(th), 0.0005)
		out.append(map.project(rad_to_deg(atan2(v.x, v.z)), rad_to_deg(asin(clampf(v.y, -1.0, 1.0)))))
	return out
func _lifted(pts: PackedVector3Array, i: int, h: float) -> Vector2:
	var s := float(i) / float(pts.size() - 1); return Vector2(pts[i].x, pts[i].y - sin(s * PI) * h)

## war: a red streak from one capital to the other, a blow where it lands. Peace, pact, marriage: a line of light from both sides that meets half way under its sign.
func _treaty(c: CanvasItem, light: bool, f: Dictionary, u: float, t: float, k: float) -> void:
	var kind := String(f["k"]); var war := kind == "war"; var n := 40; var pts := _arc(int(f["q"]), int(f["p"]), n)
	var len := Vector2(pts[0].x, pts[0].y).distance_to(Vector2(pts[n].x, pts[n].y)); var h := minf(len * 0.22, 90.0)
	var tone: String = {"war": "fx_war", "peace": "fx_peace", "ally": "info_bar", "marriage": "fx_heart"}[kind]
	var fade := 1.0 - smoothstep(0.72, 1.0, k); var run := smoothstep(0.0, 0.42, k)
	for i in n:
		if pts[i].z <= 0.05 or pts[i + 1].z <= 0.05: continue
		var s := (float(i) + 0.5) / float(n); var on := s <= run if war else (s <= run * 0.5 or s >= 1.0 - run * 0.5)
		if not on: continue
		var lead := clampf(1.0 - (run - s) * 1.6, 0.25, 1.0) if war else 0.85
		var a := _lifted(pts, i, h); var b := _lifted(pts, i + 1, h)
		if light: c.draw_line(a, b, _tk(tone, 0.32 * fade * lead), 9.0, true)
		else: c.draw_line(a, b, _tk("bar_0", 0.5 * fade), 5.0, true); c.draw_line(a, b, _tk(tone, fade * lead), 2.4, true)
	var ends: Array = [[0, 0.0], [n, 0.42 if war else 0.0]]
	if light:
		for e in ends:
			if pts[e[0]].z <= 0.05: continue
			var p := Vector2(pts[e[0]].x, pts[e[0]].y)
			for i in 3:
				var l := _life(k, float(e[1]) + float(i) * 0.10, 0.42)
				if l >= 0.0: _spot(c, "ring", p, u * (0.4 + (2.6 if war else 1.6) * (1.0 - pow(1.0 - l, 2.0))), _tk(tone, 0.8 * (1.0 - l)), 0.7)
		var tip := int(run * n) if war else -1
		if tip >= 0 and run < 1.0 and pts[tip].z > 0.05: _spot(c, "glow", _lifted(pts, tip, h), 20.0, _tk("fx_flash", 0.95)); _spot(c, "glow", _lifted(pts, tip, h), 40.0, _tk(tone, 0.8))
		if war and k > 0.42 and pts[n].z > 0.05: _spot(c, "glow", Vector2(pts[n].x, pts[n].y), u * 2.6, _tk(tone, 0.8 * maxf(0.0, 1.0 - (k - 0.42) * 3.2)))
	var mi: int = n if war else n / 2
	if pts[mi].z <= 0.05: return
	var pop := smoothstep(0.42, 0.52, k); var seat := _lifted(pts, mi, h) - (Vector2(0, u * 0.9) if war else Vector2.ZERO)
	if pop <= 0.0: return
	var sc := pop * (1.0 + 0.30 * sin(clampf((k - 0.42) / 0.2, 0.0, 1.0) * PI))
	if light: _spot(c, "glow", seat, 44.0 * sc, _tk(tone, 0.55 * fade)); return
	c.draw_circle(seat, 19.0 * sc, _tk("bar_0", 0.92 * fade)); c.draw_arc(seat, 18.0 * sc, 0.0, TAU, 40, _tk(tone, fade), 2.0, true); c.draw_arc(seat, 15.0 * sc, 0.0, TAU, 36, _tk(tone, 0.35 * fade), 1.0, true)
	TBBzIcons.draw(c, {"war": "war", "peace": "star", "ally": "pact", "marriage": "heart"}[kind], seat, 21.0 * sc, _tk("cream", fade), 1.9)

## a march: dust where the column has passed; over water a white wake
func _march(c: CanvasItem, light: bool, f: Dictionary, u: float, t: float, k: float) -> void:
	if light: return
	var n := 22; var pts := _arc(int(f["q"]), int(f["p"]), n)
	for i in n:
		var s := float(i) / float(n); var j := _r(-0.12, 0.12) * u; var r := _r(0.13, 0.24) * u; var turn := _r(0.0, TAU)
		if pts[i].z <= 0.05: continue
		var l := _life(t, 0.62 * s, 0.85)
		if l < 0.0: continue
		var p := Vector2(pts[i].x, pts[i].y + j * 0.5)
		if map.pick_at(p) >= 0: _puff(c, p + Vector2(j, -u * 0.22 * l), minf(r, 13.0) * (0.7 + 1.3 * l), _tk("fx_dust", 0.60 * (1.0 - l) * minf(1.0, l * 8.0)), turn + l)
		else:
			var d := Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].y - pts[i].y).normalized(); var o := Vector2(-d.y, d.x) * (2.0 + 8.0 * l)
			c.draw_line(p + o, p + o + d * 7.0, _tk("fx_smoke", 0.75 * (1.0 - l)), 1.6, true); c.draw_line(p - o, p - o + d * 7.0, _tk("fx_smoke", 0.75 * (1.0 - l)), 1.6, true)
