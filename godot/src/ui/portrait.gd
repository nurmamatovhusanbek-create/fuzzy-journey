## A ruler's likeness. Those the ages begin with have their real portrait where one is free to use (data/portraits, tools/art/portraits.txt), hung upright in a thin frame; anyone else is a cameo cut in bone on a dark disc, inside the same graduated ring as every other instrument of the game (docs/DESIGN_SYSTEM.md). A profile looking right;
## what the head wears follows the age and the land (a turban in Samarkand, a crown in medieval Paris, a bicorne under Napoleon, a plain coat today), the beard and the hair come
## from the ruler's name, so the same ruler always looks the same, and the hair pales with age.
class_name TBPortrait
extends Control

enum { BARE, LAUREL, CROWN, TURBAN, FUR, PLUMES, BICORNE, CAP, SCARF, TALL, SPIRE, QUEUE }
## the head and neck, clockwise from the back of the collar (units: the disc's radius; the curve runs smoothly through the points)
const HEAD := [[-0.30, 0.46], [-0.25, 0.26], [-0.27, 0.10], [-0.37, -0.06], [-0.41, -0.28], [-0.32, -0.52], [-0.08, -0.65], [0.14, -0.60], [0.26, -0.46], [0.285, -0.33], [0.275, -0.265], [0.33, -0.17],
	[0.405, -0.075], [0.385, -0.04], [0.315, -0.02], [0.335, 0.025], [0.305, 0.05], [0.325, 0.085], [0.285, 0.125], [0.305, 0.19], [0.24, 0.255], [0.08, 0.225], [0.02, 0.31], [0.06, 0.48]]
const HAIR := [[-0.34, 0.10], [-0.42, -0.08], [-0.44, -0.30], [-0.34, -0.55], [-0.08, -0.69], [0.15, -0.63], [0.24, -0.50], [0.10, -0.47], [-0.02, -0.38], [-0.05, -0.22], [-0.10, -0.12], [-0.17, -0.04], [-0.20, 0.10]]
const BUST := [[-1.1, 1.2], [-0.96, 0.82], [-0.70, 0.62], [-0.30, 0.47], [-0.10, 0.52], [0.06, 0.46], [0.34, 0.56], [0.66, 0.74], [0.90, 1.0], [0.95, 1.2]]

var _wear := BARE
var _age := 40
var _beard := 0
var _suit := false

# ---------------------------------------------------------------------------------------------------------------- the real portraits
static var _who: Dictionary = {}                   # "era/nation" -> {n the English name, f file}
static var _kept: Dictionary = {}

static func _card(g: TBGame, n: int) -> Dictionary:
	if g == null or n <= 0 or g.r_name[n] == "" or TBTokens.is_hc(): return {}
	if _who.is_empty():
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://data/portraits.json"))
		_who = j if j is Dictionary and not (j as Dictionary).is_empty() else {"": {}}
	var d: Dictionary = _who.get("%s/%s" % [g.era_id, g.nat_code[n].to_lower()], _who.get("%s/%s" % [g.era_id, g.nat_name[n].to_lower()], {}))
	return d if not d.is_empty() and TBRulers.is_he(String(g.r_name[n]), String(d["n"])) else {}

## the portrait of the one who rules `n` now; null when there is none
static func likeness(g: TBGame, n: int) -> Texture2D:
	var d := _card(g, n)
	if d.is_empty(): return null
	var f := String(d["f"])
	if _kept.has(f): return _kept[f]
	var raw := FileAccess.get_file_as_bytes("res://data/portraits/%s.pic" % f); var img := Image.new()
	if raw.is_empty() or img.load_webp_from_buffer(raw) != OK: return null
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_kept[f] = tex
	if _kept.size() > 24: _kept.erase(_kept.keys()[0])
	return tex

## the portrait in its frame: a dark mount, a thin bright edge, the picture a little deeper at the foot
static func hang(ci: CanvasItem, r: Rect2, tex: Texture2D, edge: Color = Color.TRANSPARENT) -> void:
	var rid := ci.get_canvas_item(); var o := r.grow(5.0); var k: float = clampf(r.size.x * 0.13, 5.0, 13.0); var m: Color = edge if edge.a > 0.0 else TBTokens.P_BRASS_LO.lerp(TBTokens.P_DIM, 0.35)
	TBBz.shift(rid, o.position)
	TBBz.poly(rid, TBBz.scoop(0, 3.0, o.size.x, o.size.y + 3.0, k), TBTokens.with_a(TBTokens.P_NIGHT, 0.6))
	var f := TBBz.scoop(0, 0, o.size.x, o.size.y, k); TBBz.poly_g(rid, f, TBBz.vgrad(f, 0.0, o.size.y, TBBz.mul_rgb(m, 0.72), TBBz.mul_rgb(m, 0.36)))          # the moulded frame
	TBBz.bevel(rid, TBBz.scoop(0, 0, o.size.x, o.size.y, k, 0.7), m.lerp(TBTokens.P_BONE, 0.45), TBBz.mul_rgb(m, 0.4), 1.4)
	TBBz.unshift(rid)
	var inner := TBBz.scoop(r.position.x - 1.0, r.position.y - 1.0, r.end.x + 1.0, r.end.y + 1.0, k)
	TBScenes.cover_shape(ci, r.grow(1.0), inner, tex, Color.WHITE, 0.0)
	TBScenes.veil(ci, inner, Rect2(r.position.x - 2.0, r.position.y + r.size.y * 0.55, r.size.x + 4.0, r.size.y * 0.45 + 2.0), TBTokens.P_NIGHT, 0.0, 0.42)
	TBBz.shift(rid, r.position)
	TBBz.bevel(rid, TBBz.scoop(-1.0, -1.0, r.size.x + 1.0, r.size.y + 1.0, k), TBTokens.with_a(TBTokens.P_NIGHT, 0.95), m.lerp(TBTokens.P_BONE, 0.25), 1.4)
	TBBz.unshift(rid)

var _tex: Texture2D

func setup(g: TBGame, n: int, px: float = 48.0) -> TBPortrait:
	_tex = likeness(g, n)
	custom_minimum_size = Vector2(px, px) if _tex == null else Vector2(px * 1.16, px * 1.46)
	if _tex != null:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		TBKit.a11y(self, TBRulers.display_name(g, n), "image")
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_age = TBRulers.age(g, n) if g.r_name[n] != "" else 40
	var rng := RandomNumberGenerator.new(); rng.seed = hash(String(g.r_name[n]) + str(g.r_num[n]) + str(n))
	_beard = rng.randi() % 3
	var cap: int = maxi(0, g.capital_of[n])
	var land := TBScenes.land(g.world, cap, g.year)
	if TBScenes.SETTLED.has(land) and not (g.year < int(TBScenes.SETTLED[land]) or TBScenes.free_people(g, n)): land = "europe"          # settlers dress as at home
	dress(land, g.year, g.regime[n])
	return self

## what is worn in a land at a time under a government
func dress(land: String, year: int, regime: int) -> void:
	_suit = year >= 1840 and not (land in ["steppe", "mesoam", "samerica", "namerica", "farwest", "oceania", "polar"] and year < 1920)
	if year >= 1900:
		_wear = SCARF if land in ["arab", "egypt", "maghreb"] and regime in [1, 2] else (CAP if regime in [6, 7] else BARE)
	else:
		match land:
			"arab", "egypt", "maghreb", "persia", "turan", "india": _wear = TURBAN if year >= 640 else (SPIRE if land == "india" else CROWN)
			"steppe", "rus", "polar": _wear = FUR if year < 1700 or land != "rus" else (BARE if year >= 1830 else QUEUE)
			"china", "korea": _wear = FUR if year >= 1200 and year < 1368 else TALL
			"japan": _wear = TALL if year < 1868 else BARE
			"seasia": _wear = SPIRE
			"mesoam", "samerica", "namerica", "farwest", "oceania", "africa": _wear = PLUMES
			_:
				if year < 500: _wear = LAUREL
				elif year < 1550: _wear = LAUREL if regime == 3 else CROWN
				elif year < 1790: _wear = QUEUE
				elif year < 1830: _wear = BICORNE if regime in [2, 4] else QUEUE
				else: _wear = BARE
	if _wear in [TURBAN, SCARF, FUR]: _beard = maxi(_beard, 1)
	if _wear in [BICORNE, QUEUE]: _beard = 0
	queue_redraw()

var _c := Vector2.ZERO
var _r := 1.0
var _disc := PackedVector2Array()

func _curve(pts: Array, closed := true) -> PackedVector2Array:
	var out := PackedVector2Array(); var n := pts.size()
	for i in (n if closed else n - 1):
		var a: Array = pts[(i - 1 + n) % n] if closed or i > 0 else pts[0]
		var b: Array = pts[i]; var c: Array = pts[(i + 1) % n]
		var d: Array = pts[(i + 2) % n] if closed or i + 2 < n else pts[n - 1]
		for k in 4: out.append(_c + Vector2(b[0], b[1]).cubic_interpolate(Vector2(c[0], c[1]), Vector2(a[0], a[1]), Vector2(d[0], d[1]), k / 4.0) * _r)
	if not closed: out.append(_c + Vector2(pts[n - 1][0], pts[n - 1][1]) * _r)
	return out

## a filled shape, kept inside the disc, with an even edge
func _shape(pts: Array, col: Color, smooth := true) -> void:
	var p := PackedVector2Array()
	if smooth: p = _curve(pts)
	else:
		for v in pts: p.append(_c + Vector2(v[0], v[1]) * _r)
	for q in Geometry2D.intersect_polygons(p, _disc):
		if q.size() < 3 or Geometry2D.triangulate_polygon(q).is_empty(): continue
		draw_colored_polygon(q, col)
		var e: PackedVector2Array = q.duplicate(); e.append(q[0]); draw_polyline(e, col, 1.0, true)

func _cut(pts: Array, col: Color, w: float) -> void: draw_polyline(_curve(pts, false), col, maxf(1.0, w * _r), true)

func _draw() -> void:
	var s := minf(size.x, size.y)
	if s < 12.0: return
	if _tex != null: hang(self, Rect2(Vector2.ZERO, size).grow(-4.0), _tex); return
	var hc := TBTokens.is_hc()
	_c = size * 0.5; _r = s * 0.5 - 3.0
	var night: Color = TBTokens.c("paper_0") if hc else TBTokens.P_NIGHT
	var bone: Color = TBTokens.c("ink_0") if hc else TBTokens.P_BONE
	var mid: Color = TBTokens.c("ink_1") if hc else TBTokens.P_DIM
	var dark: Color = TBTokens.c("ink_1") if hc else TBTokens.P_EDGE
	draw_circle(_c, _r + 2.0, night, true, -1.0, true)
	draw_arc(_c, _r + 2.0, 0.0, TAU, 72, TBTokens.c("rule") if hc else TBTokens.P_EDGE, 1.0, true)
	_disc = PackedVector2Array()
	for i in 56: _disc.append(_c + Vector2.from_angle(TAU * i / 56.0) * (_r - 1.0))
	var hair: Color = dark.lerp(mid, clampf((_age - 38) / 30.0, 0.0, 1.0))
	if _wear == QUEUE or _wear == BICORNE: hair = mid if _wear == QUEUE else dark
	if _wear == SCARF: _shape([[-0.42, -0.30], [-0.10, -0.68], [0.22, -0.52], [0.10, -0.30], [0.0, 0.10], [0.02, 0.62], [-0.62, 0.74], [-0.56, 0.2]], mid)
	_shape(BUST, dark if _suit else mid)
	_shape(HEAD, bone)
	if not _wear in [TURBAN, SCARF]: _shape(HAIR, hair)
	else: _shape([[-0.38, 0.06], [-0.44, -0.2], [-0.36, -0.44], [-0.10, -0.40], [-0.12, -0.16], [-0.22, 0.02]], hair)
	if _wear == QUEUE: _shape([[-0.34, 0.0], [-0.44, 0.14], [-0.50, 0.44], [-0.42, 0.58], [-0.36, 0.40], [-0.24, 0.10]], hair)
	if _beard == 1: _shape([[0.02, 0.02], [0.14, 0.09], [0.26, 0.095], [0.33, 0.16], [0.25, 0.31], [0.10, 0.29], [-0.06, 0.14]], hair)
	elif _beard == 2: _shape([[-0.02, -0.04], [0.12, 0.09], [0.27, 0.095], [0.35, 0.20], [0.29, 0.50], [0.17, 0.66], [0.04, 0.44], [-0.10, 0.18]], hair)
	if _beard > 0: _cut([[0.20, 0.015], [0.29, 0.0], [0.33, 0.02]], hair, 0.045)
	# the burin's lines: brow, eye, wing of the nose, ear, the edge of the jaw
	_cut([[0.13, -0.315], [0.20, -0.345], [0.275, -0.325]], night, 0.04)
	_cut([[0.155, -0.235], [0.205, -0.265], [0.25, -0.235], [0.20, -0.22]], night, 0.032)
	_cut([[0.315, -0.075], [0.29, -0.05], [0.30, -0.025]], night, 0.025)
	if not _wear in [SCARF]: _cut([[-0.06, -0.20], [-0.13, -0.24], [-0.16, -0.14], [-0.11, -0.04], [-0.07, -0.06]], night, 0.034)
	if _beard == 0: _cut([[-0.08, 0.06], [0.02, 0.17], [0.12, 0.215]], night, 0.022)
	if _age > 50: _cut([[0.25, -0.06], [0.235, 0.02]], night, 0.022)
	_headwear(bone, mid, dark, night)
	_coat(bone, mid, dark, night)

func _headwear(bone: Color, mid: Color, dark: Color, night: Color) -> void:
	match _wear:
		LAUREL:
			for i in 8:
				var a := lerpf(PI * 1.02, PI * 1.86, i / 7.0); var at := Vector2(cos(a) * 0.40 - 0.06, sin(a) * 0.40 - 0.24); var d := Vector2.from_angle(a + PI * 0.5 - 0.5) * 0.13; var w := d.orthogonal() * 0.34
				_shape([[at.x - d.x * 0.3, at.y - d.y * 0.3], [at.x + d.x * 0.4 + w.x, at.y + d.y * 0.4 + w.y], [at.x + d.x * 1.2, at.y + d.y * 1.2], [at.x + d.x * 0.4 - w.x, at.y + d.y * 0.4 - w.y]], bone)
			_cut([[-0.45, -0.10], [-0.54, 0.02], [-0.50, 0.16]], bone, 0.04)
		CROWN:
			_shape([[-0.45, -0.36], [-0.50, -0.72], [-0.33, -0.58], [-0.22, -0.84], [-0.06, -0.64], [0.10, -0.86], [0.17, -0.62], [0.34, -0.72], [0.28, -0.40], [-0.08, -0.47]], bone, false)
			_cut([[-0.44, -0.44], [-0.08, -0.55], [0.28, -0.48]], night, 0.035)
			for q in [[-0.50, -0.75], [-0.22, -0.87], [0.10, -0.89], [0.34, -0.75]]: draw_circle(_c + Vector2(q[0], q[1]) * _r, maxf(1.2, 0.04 * _r), bone, true, -1.0, true)
		TURBAN:
			_shape([[-0.46, -0.30], [-0.58, -0.52], [-0.44, -0.78], [-0.10, -0.90], [0.24, -0.80], [0.40, -0.56], [0.32, -0.38], [0.10, -0.40], [-0.16, -0.34]], bone)
			_cut([[-0.50, -0.42], [-0.20, -0.52], [0.14, -0.66], [0.30, -0.74]], night, 0.03)
			_cut([[-0.55, -0.58], [-0.24, -0.68], [0.06, -0.85]], night, 0.03)
			_cut([[-0.32, -0.36], [0.06, -0.50], [0.37, -0.58]], night, 0.03)
			_shape([[0.22, -0.72], [0.18, -0.92], [0.30, -1.02], [0.29, -0.86]], mid)
		FUR:
			_shape([[-0.42, -0.50], [-0.34, -0.78], [-0.08, -0.93], [0.18, -0.80], [0.27, -0.54]], mid)
			_shape([[-0.50, -0.30], [-0.50, -0.54], [-0.10, -0.62], [0.30, -0.56], [0.36, -0.40], [0.26, -0.34], [-0.08, -0.40], [-0.34, -0.26]], dark)
			for i in 7: _cut([[-0.42 + i * 0.12, -0.50 - sin(i * 0.5) * 0.05], [-0.45 + i * 0.12, -0.40 - sin(i * 0.5) * 0.04]], night, 0.02)
		PLUMES:
			for i in 7:
				var a := lerpf(PI * 1.08, PI * 1.72, i / 6.0); var o := Vector2(-0.07, -0.42); var t := Vector2.from_angle(a); var w := t.orthogonal() * 0.055
				var e := o + t * 0.55
				_shape([[o.x + t.x * 0.2, o.y + t.y * 0.2], [o.x + t.x * 0.42 + w.x, o.y + t.y * 0.42 + w.y], [e.x, e.y], [o.x + t.x * 0.42 - w.x, o.y + t.y * 0.42 - w.y]], bone if i % 2 == 0 else mid)
			_shape([[-0.45, -0.34], [-0.42, -0.48], [-0.08, -0.58], [0.27, -0.50], [0.29, -0.40], [-0.08, -0.46]], bone)
		BICORNE:
			_shape([[-0.60, -0.40], [-0.46, -0.66], [-0.14, -0.92], [0.12, -0.88], [0.38, -0.60], [0.54, -0.40], [0.26, -0.47], [-0.10, -0.52], [-0.38, -0.42]], dark)
			_cut([[-0.57, -0.42], [-0.36, -0.46], [-0.08, -0.56], [0.24, -0.51], [0.50, -0.42]], bone, 0.03)
			draw_circle(_c + Vector2(0.10, -0.68) * _r, maxf(1.5, 0.07 * _r), bone, true, -1.0, true)
		CAP:
			_shape([[-0.42, -0.44], [-0.50, -0.70], [-0.12, -0.84], [0.30, -0.72], [0.28, -0.48]], dark)
			_shape([[-0.42, -0.36], [-0.42, -0.50], [-0.04, -0.57], [0.28, -0.52], [0.30, -0.42], [-0.06, -0.46]], mid)
			_shape([[0.20, -0.46], [0.32, -0.44], [0.48, -0.34], [0.30, -0.375]], bone)
			draw_circle(_c + Vector2(0.18, -0.63) * _r, maxf(1.2, 0.045 * _r), bone, true, -1.0, true)
		SCARF:
			_cut([[-0.41, -0.34], [-0.12, -0.48], [0.24, -0.45]], dark, 0.075)
		TALL:
			_shape([[-0.42, -0.42], [-0.36, -0.70], [-0.30, -0.94], [0.04, -0.92], [0.08, -0.70], [0.27, -0.50], [-0.08, -0.52]], dark)
			_cut([[-0.42, -0.45], [-0.08, -0.55], [0.26, -0.50]], bone, 0.035)
			_cut([[-0.36, -0.66], [-0.62, -0.60], [-0.72, -0.44]], mid, 0.05)
		SPIRE:
			_shape([[-0.42, -0.42], [-0.36, -0.60], [-0.20, -0.68], [-0.14, -0.84], [-0.08, -0.99], [-0.02, -0.84], [0.06, -0.68], [0.22, -0.60], [0.28, -0.44], [-0.08, -0.50]], bone)
			_cut([[-0.38, -0.53], [-0.08, -0.60], [0.25, -0.54]], night, 0.03); _cut([[-0.24, -0.70], [-0.08, -0.73], [0.09, -0.70]], night, 0.026)

func _coat(bone: Color, mid: Color, _dark: Color, night: Color) -> void:
	if _suit:
		_shape([[-0.24, 0.46], [0.06, 0.42], [0.16, 0.54], [0.10, 0.96], [-0.06, 0.70]], bone, false)
		_shape([[0.03, 0.52], [0.11, 0.54], [0.13, 0.98], [0.05, 0.84]], night, false)
	elif _wear in [BICORNE, QUEUE]:
		_shape([[-0.30, 0.38], [0.10, 0.36], [0.16, 0.54], [-0.10, 0.60], [-0.34, 0.52]], bone)
		_cut([[0.12, 0.58], [0.22, 0.78], [0.26, 1.0]], night, 0.03)
	else:
		_cut([[-0.34, 0.50], [-0.06, 0.66], [0.30, 0.58]], night, 0.035)
		_cut([[-0.52, 0.56], [-0.10, 0.80], [0.46, 0.66]], night, 0.025)
