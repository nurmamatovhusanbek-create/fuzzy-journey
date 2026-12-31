## Bezel drawing primitives of the UI kit, ported from the HTML demo (docs/ui_variants/src/bezel.css, b_demo.html, bezel_kit.js).
## One logical unit = one demo design unit, so every number here is the demo's number (a 32 unit button, a 1 unit brass hairline, a 22 unit blur).
##   plate    the notched panel: soft drop shadow, 1 unit lo hairline, vertical gradient, 3 unit dark inset, faint brass line at 4 units (.plate / .pin)
##   notch    button plate: 1 unit rim + fill, notch 6 (.bt), states normal / hover / pressed / disabled, variants secondary / primary / danger
##   text     exact fractional font sizes and letter-spacing: drawn at 4x and scaled back (Godot font sizes are integers)
##   disc     radial-gradient discs (ring icons, steppers, slider thumbs)
## All colours come from TBTokens. In high contrast the gradients, shadows and brass lines are dropped (flat paper plate with a 2 unit border).
class_name TBBz
extends RefCounted

const K4 := 2                              # text is rasterised at 4x and drawn at 1/4 so sizes and spacing can be fractional
const SH_SIGMA := 11.0                     # drop-shadow(0 14px 22px rgba(0,0,0,.6)): a 22 px blur is a sigma of 11
const SH_DY := 14.0
const SH_ALPHA := 0.6
const SH_M := 36                           # nine-patch margin of the shadow texture (> 3 sigma)

# ---- small helpers ---------------------------------------------------------------------------------------------------------------
## the game's shape: a plain sheet with square corners. (The scooped cartouche corners are gone: the only round things are the dial, the globe and the flags; `k` is kept for the callers.)
static func notch(x0: float, y0: float, x1: float, y1: float, k: float) -> PackedVector2Array: return scoop(x0, y0, x1, y1, k)

## the same shape `inset` units inside itself: the edges move in and the scoops grow round the same centres, so the line between the two is even all the way round
static func scoop(x0: float, y0: float, x1: float, y1: float, k: float, inset: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array(); var w: float = x1 - x0; var h: float = y1 - y0
	var rad: float = minf(k + inset, minf(w, h) * 0.34)
	if k < 1.0 or rad < 1.0 or TBTokens.is_hc(): return PackedVector2Array([Vector2(x0 + inset, y0 + inset), Vector2(x1 - inset, y0 + inset), Vector2(x1 - inset, y1 - inset), Vector2(x0 + inset, y1 - inset)])
	var a: float = asin(clampf(inset / rad, -0.9, 0.9)); var n: int = clampi(int(rad * 0.8), 3, 12)      # the arc ends where it meets the edge that has moved in
	for q in 4:                                                                                          # upper left, upper right, lower right, lower left: each a hollow round its own corner
		var c := Vector2(x0 if q == 0 or q == 3 else x1, y0 if q < 2 else y1); var from: float = PI * 0.5 * (q + 1)
		for i in n + 1:
			var t: float = lerpf(from - a, from - PI * 0.5 + a, float(i) / n)
			out.append(c + Vector2(cos(t), sin(t)) * rad)
	return out

## a line round a closed shape that catches the light from the upper left: `hi` where it faces the light, `lo` where it turns away. The relief of everything that is made of metal here
static func bevel(ci: RID, pts: PackedVector2Array, hi: Color, lo: Color, w: float = 1.0) -> void:
	var n: int = pts.size(); if n < 3: return
	var seg := PackedVector2Array(); var cols := PackedColorArray(); seg.resize(n * 2); cols.resize(n)
	for i in n:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[(i + 1) % n]; var d := (b - a).normalized()
		seg[i * 2] = a; seg[i * 2 + 1] = b
		cols[i] = lo.lerp(hi, clampf(0.5 + 0.62 * (d.x * 0.88 - d.y * 0.47), 0.0, 1.0))                     # the shape runs clockwise: its outward side is (d.y, -d.x)
	RenderingServer.canvas_item_add_multiline(ci, seg, cols, w, true)

## the grain of the surfaces (tools/art/build_grain.py): one tile, laid over a dark sheet
static var _grain: ImageTexture
static func grain(ci: RID, r: Rect2, k: float = 1.0) -> void:
	if _grain == null:
		var img := Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://data/grain.pic")) != OK: img = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		_grain = ImageTexture.create_from_image(img)
	RenderingServer.canvas_item_add_texture_rect(ci, r, _grain.get_rid(), true, TBTokens.with_a(Color.WHITE, k))

## a struck coin of dark bronze: what an emblem stands on. Its rim is the same width all the way round (only its light turns), so whatever stands on it stands in the middle.
## lit 0..1 = the pointer or the chosen one, whose rim is brass
static func coin(ci: RID, c: Vector2, d: float, lit: float = 0.0, k: float = 1.0) -> void:
	if TBForge.coin(ci, c, d, "", TBTokens.with_a(Color.WHITE, k)):
		if lit > 0.01: TBForge.coin(ci, c, d, "on", TBTokens.with_a(Color.WHITE, k * minf(lit, 1.0)))
		return
	var r: float = d * 0.5; var rim: float = clampf(d * 0.062, 1.6, 3.2)
	disc(ci, c + Vector2(0, 1.5), r + 1.0, c, TBTokens.with_a(TBTokens.P_NIGHT, 0.6 * k), TBTokens.with_a(TBTokens.P_NIGHT, 0.0), r + 2.5, 32)
	var hi: Color = TBTokens.P_DIM.lerp(TBTokens.P_BRASS_HI, 0.45 + 0.55 * lit); var lo: Color = TBTokens.P_EDGE.lerp(TBTokens.P_BRASS, 0.12 + 0.55 * lit)
	var n: int = 48 if d < 60.0 else 72; var pts := PackedVector2Array(); var cols := PackedColorArray()
	for i in n + 1:
		var v := Vector2.from_angle(TAU * i / n)
		pts.append(c + v * (r - rim * 0.5)); cols.append(TBTokens.with_a(lo.lerp(hi, clampf(0.5 - 0.5 * (v.x * 0.45 + v.y * 0.89), 0.0, 1.0)), k))
	disc(ci, c, r - rim * 0.6, c - Vector2(0, r * 0.35), TBTokens.with_a(TBTokens.P_LINE.lerp(TBTokens.P_BRASS_LO, 0.22 + 0.45 * lit), k), TBTokens.with_a(TBTokens.P_GROUND, k), d * 0.80, n)
	RenderingServer.canvas_item_add_polyline(ci, pts, cols, aaw(rim), true)
	ring_stroke(ci, c, r - rim + 0.2, 1.0, TBTokens.with_a(TBTokens.P_NIGHT, 0.75 * k))                 # the groove inside the rim

## a rivet: the small boss in the hollow of a corner
static func rivet(ci: RID, c: Vector2, r: float, col: Color) -> void:
	disc(ci, c, r, c - Vector2(r, r) * 0.45, col.lerp(TBTokens.P_BONE, 0.35), mul_rgb(col, 0.34), r * 1.9, 14)

## the moulding of a window: bevelled bronze round the sheet, a fine engraved line inside it, a rivet in every hollow
static func moulding(ci: RID, w: float, h: float, k: float, rim: Color = Color.TRANSPARENT) -> void:
	var m: Color = rim if rim.a > 0.0 else TBTokens.P_BRASS_LO.lerp(TBTokens.P_EDGE, 0.35)
	var hi: Color = m.lerp(TBTokens.P_BONE, 0.34); var lo: Color = mul_rgb(m, 0.38)
	outline(ci, scoop(0, 0, w, h, k, -0.5), TBTokens.with_a(TBTokens.P_NIGHT, 0.9), 1.6)
	bevel(ci, scoop(0, 0, w, h, k, 1.0), hi, lo, 1.5)
	outline(ci, scoop(0, 0, w, h, k, 2.5), mul_rgb(m, 0.62), 1.8)
	bevel(ci, scoop(0, 0, w, h, k, 3.9), lo, mul_rgb(hi, 0.72), 1.1)
	if k >= 10.0:
		outline(ci, scoop(0, 0, w, h, k, 7.0), TBTokens.with_a(m, 0.34), 1.0)
		var q: float = k * 0.30
		for c in [Vector2(q, q), Vector2(w - q, q), Vector2(w - q, h - q), Vector2(q, h - q)]: rivet(ci, c, k * 0.27, m.lerp(TBTokens.P_BRASS, 0.4))

static func _pc(col: Color) -> PackedColorArray:
	return PackedColorArray([col])

## vertex colours for a vertical gradient a (at y0) -> b (at y0 + h)
static func vgrad(pts: PackedVector2Array, y0: float, h: float, a: Color, b: Color) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(pts.size())
	for i in pts.size(): out[i] = a.lerp(b, clampf((pts[i].y - y0) / maxf(h, 1.0), 0.0, 1.0))
	return out

static func poly(ci: RID, pts: PackedVector2Array, col: Color) -> void:
	if col.a <= 0.0: return
	RenderingServer.canvas_item_add_polygon(ci, pts, _pc(col))

static func poly_g(ci: RID, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	RenderingServer.canvas_item_add_polygon(ci, pts, cols)


static var _off := Vector2.ZERO            # the active shift(): TBBz.text() draws with its own scaled transform, so it adds this origin itself
static func shift(ci: RID, off: Vector2) -> void:
	_off = off
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D(0.0, off))

static func unshift(ci: RID) -> void:
	_off = Vector2.ZERO
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)

## the demo's .dis / .bt.off: opacity .4 and saturate(.3 or .4), applied to a colour
static func dim(col: Color, sat: float = 0.4, alpha: float = 0.4) -> Color:
	var l: float = 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b
	return Color(l + (col.r - l) * sat, l + (col.g - l) * sat, l + (col.b - l) * sat, col.a * alpha)

static func mul_rgb(col: Color, k: float) -> Color:
	return Color(col.r * k, col.g * k, col.b * k, col.a)

# ---- drop shadow -----------------------------------------------------------------------------------------------------------------
static var _shadow: ImageTexture

static func _erf(x: float) -> float:
	var s: float = signf(x)
	x = absf(x)
	var t: float = 1.0 / (1.0 + 0.3275911 * x)
	var y: float = 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x)
	return s * y

static func _phi(z: float) -> float:
	return 0.5 * (1.0 + _erf(z / 1.41421356))

## a rectangle blurred by a gaussian of sigma SH_SIGMA: nine-patch source (corners keep their size, the saturated middle stretches)
static func shadow_tex() -> ImageTexture:
	if _shadow != null: return _shadow
	var m: int = SH_M
	var l: int = 2 * m
	var t: int = l + 2 * m
	var prof := PackedFloat32Array()
	prof.resize(t)
	for i in t:
		var p: float = float(i) + 0.5
		prof[i] = _phi((p - m) / SH_SIGMA) - _phi((p - m - l) / SH_SIGMA)
	var img := Image.create(t, t, false, Image.FORMAT_RGBA8)
	for y in t:
		for x in t: img.set_pixel(x, y, TBTokens.with_a(Color.BLACK, SH_ALPHA * prof[x] * prof[y]))
	_shadow = ImageTexture.create_from_image(img)
	return _shadow

static func draw_shadow(ci: RID, w: float, h: float, dy: float = SH_DY, k: float = 1.0) -> void:
	var m: float = float(SH_M)
	var t: float = float(4 * SH_M)
	RenderingServer.canvas_item_add_nine_patch(ci, Rect2(-m, dy - m, w + 2.0 * m, h + 2.0 * m), Rect2(0, 0, t, t), shadow_tex().get_rid(), Vector2(m, m), Vector2(m, m),
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, TBTokens.with_a(Color.WHITE, k))

# ---- plate -----------------------------------------------------------------------------------------------------------------------
## a panel: a sheet of sea-ink lacquer with scooped corners. Soft shadow, a brass edge, light falling on the upper part, and an engraved line inside the edge that follows the corners.
## rect is the outer box; c = 12 for windows, 8 / 6 for tags and tooltips. rim = another edge colour (a war declaration), which also warms the ground.
## high contrast only: a plate and a disc of the HUD. Its words and icons are light in both high-contrast modes, so the ground under them is the dark bar, never paper
static func bar_plate(ci: RID, rect: Rect2, c: float = 8.0) -> void:
	shift(ci, rect.position.round())
	var o := scoop(0, 0, roundf(rect.size.x), roundf(rect.size.y), c)
	poly(ci, o, TBTokens.c("bar_0")); outline(ci, o, TBTokens.c("rule_dark"), 2.0)
	unshift(ci)

static func bar_disc(ci: RID, c: Vector2, d: float, hot: float = 0.0) -> void:
	var col: Color = TBTokens.c("bar_1").lerp(TBTokens.c("bar_2"), hot)
	disc(ci, c, d * 0.5, c, col, col, d * 0.5)
	ring_stroke(ci, c, d * 0.5 + 1.0, 2.0, TBTokens.c("rule_dark").lerp(TBTokens.c("brass_lt"), hot))

static func draw_plate(ci: RID, rect: Rect2, c: float = 12.0, shadow: bool = true, rim: Color = Color.TRANSPARENT) -> void:
	var w: float = roundf(rect.size.x); var h: float = roundf(rect.size.y)
	if w < 4.0 or h < 4.0: return
	shift(ci, rect.position.round())
	var o := scoop(0, 0, w, h, c)
	if TBTokens.is_hc():
		poly(ci, o, TBTokens.c("paper_0"))
		var closed := o.duplicate(); closed.append(o[0])
		RenderingServer.canvas_item_add_polyline(ci, closed, _pc(TBTokens.c("rule")), 4.0, false)
		unshift(ci)
		return
	if shadow: draw_shadow(ci, w, h, 8.0, 0.8)
	poly_g(ci, o, vgrad(o, 0.0, h, TBTokens.with_a(TBTokens.P_GROUND.lerp(TBTokens.P_RAISED, 0.55), 0.985), TBTokens.with_a(TBTokens.P_GROUND.lerp(TBTokens.P_NIGHT, 0.35), 0.985)))
	if c >= 10.0:
		grain(ci, Rect2(c + 2.0, 2.0, w - 2.0 * c - 4.0, h - 4.0)); grain(ci, Rect2(2.0, c + 2.0, c, h - 2.0 * c - 4.0)); grain(ci, Rect2(w - c - 2.0, c + 2.0, c, h - 2.0 * c - 4.0))
		if not TBForge.nine(ci, "frame", Rect2(-5, -5, w + 10, h + 10), 14.0, 58.0, clampf(minf(w, h) / 420.0, 0.62, 0.92), Color.WHITE if rim.a <= 0.0 else TBTokens.WAR_CAST, true): moulding(ci, w, h, c, rim)
	else:
		var m: Color = rim if rim.a > 0.0 else TBTokens.P_EDGE
		if rim.a <= 0.0 and TBForge.nine(ci, "frame_s", Rect2(-1.5, -1.5, w + 3, h + 3), 8.0, 14.0, 0.8, Color.WHITE, true): unshift(ci); return
		bevel(ci, scoop(0, 0, w, h, c, 0.7), m.lerp(TBTokens.P_BONE, 0.18), mul_rgb(m, 0.5), 1.3)
	unshift(ci)

## one crisp hairline inside the edge of a w x h sheet
static func frame(ci: RID, w: float, h: float, col: Color) -> void:
	for r in [Rect2(0, 0, w, 1), Rect2(0, h - 1, w, 1), Rect2(0, 1, 1, h - 2), Rect2(w - 1, 1, 1, h - 2)]: RenderingServer.canvas_item_add_rect(ci, r, col)

## THE SIGNATURE: a graduated limb, the scale round the End Turn dial laid out straight. It stands where a surface meets the world (the top band, the head of a window, the lens scale) and nowhere else.
## A line at y, a short tick every 8 units, a longer one every fifth, growing up (dir -1) or down (1); `a`..`b` is where the brass pointer stands on it (none when b <= a).
static func limb(ci: RID, x0: float, x1: float, y: float, dir: float = -1.0, a: float = 0.0, b: float = 0.0, k: float = 1.0) -> void:
	var ln: Color = TBTokens.with_a(TBTokens.P_EDGE, k) if not TBTokens.is_hc() else TBTokens.c("rule")
	RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y, x1 - x0, 1.0), ln)
	var n: int = int((x1 - x0) / 8.0)
	for i in n + 1:
		var l: float = 7.0 if i % 5 == 0 else 3.0
		RenderingServer.canvas_item_add_rect(ci, Rect2(roundf(x0 + i * 8.0), y - l if dir < 0.0 else y + 1.0, 1.0, l), ln if i % 5 == 0 else TBTokens.with_a(ln, ln.a * 0.6))
	if b > a: RenderingServer.canvas_item_add_rect(ci, Rect2(a, y - 1.0, b - a, 2.0), TBTokens.c("brass"))

static func outline(ci: RID, pts: PackedVector2Array, col: Color, w: float = 1.0) -> void:
	var closed := pts.duplicate(); closed.append(pts[0])
	RenderingServer.canvas_item_add_polyline(ci, closed, _pc(col), w, true)

class Plate extends StyleBox:
	var cut := 12.0
	var shadow := true
	var rim := Color.TRANSPARENT                                           # another edge colour (the war declaration is rust); transparent = the brass rule
	func _init(c: float = 12.0, sh: bool = true, rim_col: Color = Color.TRANSPARENT) -> void:
		cut = c; shadow = sh; rim = rim_col
		content_margin_left = 1.0; content_margin_right = 1.0          # the pin's 1 unit side margin
	func _draw(ci: RID, rect: Rect2) -> void:
		TBBz.draw_plate(ci, rect, cut, shadow, rim)

static func plate_box(c: float = 12.0, shadow: bool = true, rim: Color = Color.TRANSPARENT) -> StyleBox:
	return Plate.new(c, shadow, rim)

# ---- text ------------------------------------------------------------------------------------------------------------------------
## Godot font sizes are integers and letter-spacing is an integer, the demo's are fractional (11.5, .16em). So a string is shaped once at K4 times its size
## (kerning and fallbacks included), then each glyph is placed with an exact fractional pen and drawn at 1/K4 scale.
static var _shaped := {}
static var _bold := {}
## Chromium's text is a little heavier than Godot's at the same size (gamma, LCD filtering); a touch of outline embolden evens the weight out (units of stroke)
static var emb: float = 0.10 if OS.get_environment("TB_EMB") == "" else float(OS.get_environment("TB_EMB"))
static func _bf(base: Font, ksize: int) -> Font:
	if emb <= 0.0: return base
	var key := "%d|%d" % [base.get_instance_id(), ksize]
	if _bold.has(key): return _bold[key]
	var v := FontVariation.new()
	v.base_font = base; v.variation_embolden = emb * K4 * 24.0 / float(ksize)
	_bold[key] = v
	return v

static func _glyphs(base: Font, s: String, ksize: int) -> Array:
	var key := "%d|%d|%s" % [base.get_instance_id(), ksize, s]
	if _shaped.has(key): return _shaped[key]
	if _shaped.size() > 800: _shaped.clear()
	var tl := TextLine.new()
	tl.add_string(s, _bf(base, ksize), ksize)
	var out: Array = TextServerManager.get_primary_interface().shaped_text_get_glyphs(tl.get_rid()).duplicate(true)
	_shaped[key] = out
	return out

## width of a string in units: shaped advances plus the letter-spacing after every glyph (CSS also trails the last one)
static func tw(base: Font, s: String, size: float, spacing_px: float = 0.0) -> float:
	if s == "": return 0.0
	var gl := _glyphs(base, s, roundi(size * K4))
	var w := 0.0
	var n := 0
	for g in gl:
		var rep: int = maxi(int(g.get("repeat", 1)), 1)
		w += float(g["advance"]) * rep
		if float(g["advance"]) > 0.0: n += rep
	return w / K4 + n * spacing_px

static var _met := {}
## ascent / descent per 1000 of the font's OWN face (Font.get_ascent() takes the maximum over the fallbacks, which would make Cinzel as tall as Alegreya SC)
static func _metrics(base: Font) -> Vector2:
	var id: int = base.get_instance_id()
	if _met.has(id): return _met[id]
	var rids: Array[RID] = base.get_rids()
	var ts := TextServerManager.get_primary_interface()
	var v := Vector2(ts.font_get_ascent(rids[0], 1000), ts.font_get_descent(rids[0], 1000)) if not rids.is_empty() else Vector2(base.get_ascent(1000), base.get_descent(1000))
	_met[id] = v
	return v
static func ascent(base: Font, size: float) -> float: return _metrics(base).x * size / 1000.0
static func descent(base: Font, size: float) -> float: return _metrics(base).y * size / 1000.0

## text with its baseline-left corner at p (units, in the item's own space)
static func text(ci: RID, base: Font, p: Vector2, s: String, size: float, col: Color, spacing_px: float = 0.0) -> void:
	if s == "": return
	var ks: int = roundi(size * K4)
	var gl := _glyphs(base, s, ks)
	var ts := TextServerManager.get_primary_interface()
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D(Vector2(1.0 / K4, 0.0), Vector2(0.0, 1.0 / K4), p + _off))
	var pen := 0.0
	for g in gl:
		var rep: int = maxi(int(g.get("repeat", 1)), 1)
		for r in rep:
			if int(g["index"]) != 0 or float(g["advance"]) > 0.0:
				ts.font_draw_glyph(g["font_rid"], ci, int(g["font_size"]), Vector2(pen, 0.0) + Vector2(g["offset"]), int(g["index"]), col)
			pen += float(g["advance"]) + (spacing_px * K4 if float(g["advance"]) > 0.0 else 0.0)
	RenderingServer.canvas_item_add_set_transform(ci, Transform2D(0.0, _off))

## baseline y that centres a line box of `line` units (CSS line-height) in [top, top + h], the way Chromium lays out a flex row:
## ascent and descent are rounded, the half-leading is added to the ascent and floored, the result is snapped to a whole unit
static func baseline(base: Font, size: float, top: float, h: float, line: float = -1.0) -> float:
	var a: float = roundf(ascent(base, size)); var d: float = roundf(descent(base, size))
	var lh: float = line if line > 0.0 else a + d
	return roundf(top + (h - lh) * 0.5 + floorf(a + (lh - (a + d)) * 0.5))

# ---- discs and rings -------------------------------------------------------------------------------------------------------------
## filled circle with a radial gradient c0 (at `hot`) -> c1 (at distance rmax from hot); a triangle fan from the hot point
static func disc(ci: RID, c: Vector2, r: float, hot: Vector2, c0: Color, c1: Color, rmax: float, n: int = 48) -> void:
	var pts := PackedVector2Array(); var cols := PackedColorArray(); var idx := PackedInt32Array()
	pts.append(hot); cols.append(c0)
	for i in n:
		var a: float = TAU * i / n
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * r
		pts.append(p); cols.append(c0.lerp(c1, clampf(p.distance_to(hot) / rmax, 0.0, 1.0)))
	for i in n:
		idx.append(0); idx.append(1 + i); idx.append(1 + (i + 1) % n)
	RenderingServer.canvas_item_add_triangle_array(ci, idx, pts, cols)
	RenderingServer.canvas_item_add_polyline(ci, _closed_circle(c, r - 0.5, n), PackedColorArray([cols[1]]), 1.0, true)

static func _closed_circle(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var a: float = TAU * i / n
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

## width of an antialiased line that looks like a `w` unit stroke: Godot feathers a line by about half a unit on each side
static func aaw(w: float) -> float: return maxf(w - 0.55, 0.35) if w < 4.0 else w - 0.45
## colour of a hairline thinner than one unit: coverage becomes opacity (a 0.7 unit stroke is a 1 unit line at .7)
static func thin(col: Color, w: float) -> Color: return TBTokens.with_a(col, col.a * w) if w < 1.0 else col

## ring (stroke) of width w whose outer edge is at radius r_out
static func ring_stroke(ci: RID, c: Vector2, r_out: float, w: float, col: Color) -> void:
	RenderingServer.canvas_item_add_polyline(ci, _closed_circle(c, r_out - w * 0.5, 64), PackedColorArray([thin(col, w)]), aaw(w), true)

## a flat disc of one of the three materials (TBTokens.ENAMEL) with a hairline ring; lit 0..1 = a pointer over it, the open screen. For flags, count marks and the things on the map; an icon in a window stands on no disc (icon_medal)
static func medallion(ci: RID, c: Vector2, d: float, en: Array, lit: float = 0.0, _collar: float = 1.0) -> void:
	var r: float = d * 0.5
	if TBTokens.is_hc():
		disc(ci, c, r, c, TBTokens.c("paper_1"), TBTokens.c("paper_1"), r)
		ring_stroke(ci, c, r + 2.0, 2.0, TBTokens.c("ink_0"))
		return
	if d >= 18.0:                                                             # a coin: dark, red for war, gold for what is yours to press
		var red: bool = (en[1] as Color).s > 0.4 and ((en[1] as Color).h < 0.06 or (en[1] as Color).h > 0.95); var gold: bool = not red and (en[1] as Color).get_luminance() > 0.35
		if TBForge.coin(ci, c, d, "red" if red else ("gold" if gold else "")):
			if lit > 0.0 and not red and not gold: TBForge.coin(ci, c, d, "on", TBTokens.with_a(Color.WHITE, minf(lit, 1.0)))
			return
	var body: Color = (en[1] as Color).lerp(TBTokens.P_HOVER if en[1] == TBTokens.P_RAISED else en[2], 0.8 * lit)
	disc(ci, c, r, c, body, body, r)
	ring_stroke(ci, c, r + 0.5, 1.2, (TBTokens.P_EDGE if en[1] == TBTokens.P_RAISED else (en[2] as Color)).lerp(TBTokens.P_BRASS_HI, lit))

## (the crescent of light on a glass disc: gone with the glass; kept for the callers)
static func glass(_ci: RID, _c: Vector2, _r: float, _alpha: float) -> void: pass

## the setting of a flag: a dark gap and one thin ring
static func collar(ci: RID, c: Vector2, r: float, _w: float, lit: float = 0.0) -> void:
	ring_stroke(ci, c, r + 3.5, 3.5, TBTokens.P_NIGHT)
	ring_stroke(ci, c, r + 4.2, 1.2, TBTokens.P_DIM.lerp(TBTokens.P_BRASS_HI, lit))

## an icon: engraved in bone, on no coin and in no colour of its own; it turns brass when it is the one chosen. d = the room it is given
## `night`: the icon stands on a surface that is black in every skin (the margins of the HUD, the title screen), so high contrast light must not print it in black
static func icon_medal(item: CanvasItem, name: String, c: Vector2, d: float, lit: float = 0.0, off: bool = false, night: bool = false) -> void:
	var oid := TBEmblem.id_of(name)
	if d >= 18.0 and TBForge.thing_on(oid):                                  # the thing itself, modelled and lit; it stands on nothing. Under the pointer it comes nearer and brighter
		var b: float = 1.0 + 0.22 * lit; var kc := Color(b, b, b) if not off else TBTokens.CAST_OFF
		TBForge.thing(item.get_canvas_item(), oid, c, d * (1.12 + 0.05 * lit), kc); return
	var ink: Color = TBTokens.P_BONE.lerp(TBTokens.P_BRASS_HI, lit) if night or not TBTokens.is_hc() else TBTokens.c("ink_0")
	if off: ink = TBTokens.with_a(ink, 0.45)
	var z: float = roundf(d * 0.66)
	if d >= 26.0 and not TBTokens.is_hc():
		coin(item.get_canvas_item(), c, d, lit, 0.5 if off else 1.0); z = roundf(d * 0.56)
		if TBEmblem.on_plate(item, name, c, d - 4.0, ink): return
	if TBEmblem.active() and TBEmblem.id_of(name) != "" and TBEmblem.draw(item, name, c, z, ink, true): return
	TBGlyph.draw_ic(item, name, c, z, ink)

## the medallion without a domain (dark lacquer glass)
static func ring_face(ci: RID, c: Vector2, d: float, _hot_k: bool = true) -> void: medallion(ci, c, d, TBTokens.enamel("ink"))

## a round key (close, back, steppers): dark glass, a brass line; hot 0..1
static func round_btn(ci: RID, c: Vector2, d: float, ring_col: Color, hot: float = 0.0) -> void:
	var r: float = d * 0.5
	if TBTokens.is_hc():
		disc(ci, c, r, c, TBTokens.c("paper_1"), TBTokens.c("paper_1"), r)
		ring_stroke(ci, c, r + 2.0, 2.0, TBTokens.c("ink_0"))
		return
	if d >= 18.0: coin(ci, c, d, hot, ring_col.a); return
	var f: Color = TBTokens.with_a(TBTokens.P_GROUND.lerp(TBTokens.P_HOVER, hot), 0.94)
	disc(ci, c, r, c, f, f, r)
	ring_stroke(ci, c, r + 0.5, 1.2, TBTokens.P_EDGE.lerp(ring_col, hot))

# ---- notched button plate ---------------------------------------------------------------------------------------------------------
enum V { SEC, PRI, DNG }

## colours of a button variant, hot 0..1: {tx, lo, a, b} (fill gradient a -> b)
static func btn_colors(variant: int, hot: float) -> Dictionary:
	var h: float = clampf(float(hot), 0.0, 1.0); var a: Color; var lo: Color; var tx: Color = TBTokens.P_BONE
	match variant:
		V.PRI: a = TBTokens.P_BRASS.lerp(TBTokens.P_BRASS_HI, h); lo = a; tx = TBTokens.P_NIGHT
		V.DNG: a = TBTokens.with_a(TBTokens.P_RED_LO, 0.55).lerp(TBTokens.c("wax"), h); lo = TBTokens.P_RED; tx = TBTokens.P_BONE
		_: a = TBTokens.P_RAISED.lerp(TBTokens.P_HOVER, h); lo = TBTokens.P_EDGE.lerp(TBTokens.P_DIM, h)
	return {"tx": tx, "lo": lo, "a": a, "b": a}

static func btn_colors_hc(variant: int, hot: bool) -> Dictionary:
	match variant:
		V.PRI: return {"tx": TBTokens.c("on_act"), "lo": TBTokens.c("act_rim"), "a": TBTokens.c("act_hover" if hot else "act"), "b": TBTokens.c("act_hover" if hot else "act")}
		V.DNG: return {"tx": TBTokens.c("on_wax"), "lo": TBTokens.c("wax_rim"), "a": TBTokens.c("wax_hover" if hot else "wax"), "b": TBTokens.c("wax_hover" if hot else "wax")}
	return {"tx": TBTokens.c("ink_0"), "lo": TBTokens.c("ink_0"), "a": TBTokens.c("paper_hover" if hot else "paper_1"), "b": TBTokens.c("paper_hover" if hot else "paper_1")}

## a button: a flat plate and a hairline. Brass = the one thing to press in this window; red outline = cannot be taken back; everything else is quiet. hot 0..1 lifts it, down 0..1 sinks it, off = plainly not for pressing.
## sweep 0..1: a glint of light on its way across the main button (0 = none)
static func draw_notch(ci: RID, w: float, h: float, variant: int, hot: float, down: float, off: bool, k: float = 6.0, sweep: float = 0.0) -> Dictionary:
	if TBTokens.is_hc():
		var hcol: Dictionary = btn_colors_hc(variant, hot > 0.5)
		var ha: Color = hcol["a"]; var hl: Color = hcol["lo"]
		if down > 0.5: ha = mul_rgb(ha, 0.85)
		if off: ha = dim(ha); hl = dim(hl)
		poly(ci, scoop(0, 0, w, h, k, 1.0), ha); outline(ci, scoop(0, 0, w, h, k, 1.0), hl, 2.0)
		return hcol
	var col: Dictionary = btn_colors(variant, hot)
	if off: TBForge.plate(ci, Rect2(0, 0, w, h), "btn_off"); return col
	var kind: String = ["btn_sec", "btn_pri", "btn_dng"][clampi(variant, 0, 2)]
	var lum: float = (1.0 + 0.16 * hot) * (1.0 - 0.22 * down)                       # the pointer brings light on to the plate, the press takes it off
	TBForge.plate(ci, Rect2(0, 0, w, h), kind, Color(lum, lum, lum * (1.0 - 0.03 * hot)))
	if variant == V.SEC and hot > 0.0: TBForge.plate(ci, Rect2(0, 0, w, h), "btn_hot", TBTokens.with_a(Color.WHITE, 0.9 * hot * (1.0 - 0.4 * down)))          # its frame turns to gold
	if sweep > 0.0 and sweep < 1.0:
		var sx: float = lerpf(-h, w + h * 0.5, sweep); var bw: float = h * 0.8
		var band := PackedVector2Array([Vector2(sx + h * 0.35, 0), Vector2(sx + h * 0.35 + bw, 0), Vector2(sx + bw, h), Vector2(sx, h)])
		for pg in Geometry2D.intersect_polygons(scoop(0, 0, w, h, k + 1.0), band): poly(ci, pg, TBTokens.with_a(Color.WHITE, 0.16 * sin(PI * sweep)))
	return col

## keyboard focus ring of a notched control: 2 unit ring 3 units outside the plate (outline: 2px solid var(--hi); outline-offset: 3px)
static func draw_notch_focus(ci: RID, w: float, h: float, k: float = 6.0) -> void:
	var d: float = 4.0                                           # 3 offset + half of the 2 unit stroke
	var o := notch(-d, -d, w + d, h + d, k + 0.5858 * d)
	var closed := o.duplicate(); closed.append(o[0])
	RenderingServer.canvas_item_add_polyline(ci, closed, _pc(TBTokens.c("brass_lt") if not TBTokens.is_hc() else TBTokens.c("ink_0")), 2.0, true)

## a despatch (every notice of the game): a lacquer slip with an enamel end piece `cw` wide that carries the emblem; the enamel's colour spills a little on to the lacquer.
## heat 0..1 = the pointer, shine 0..1 = the light that runs over it once when it arrives, edge = another edge colour (transparent = brass)
static func despatch(ci: RID, r: Rect2, en: Array, cw: float, heat: float = 0.0, shine: float = 0.0, edge: Color = Color.TRANSPARENT) -> void:
	var w: float = roundf(r.size.x); var h: float = roundf(r.size.y)
	if w < cw + 8.0 or h < 12.0: return
	if TBTokens.is_hc():
		bar_plate(ci, r, 8.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position + Vector2(cw, 6.0), Vector2(1.0, h - 12.0)), TBTokens.c("rule_dark"))
		return
	draw_plate(ci, Rect2(r.position, Vector2(w, h)), 8.0, true, edge if edge.a > 0.0 else TBTokens.P_LINE.lerp(TBTokens.P_DIM, heat))
	shift(ci, r.position.round())
	if heat > 0.0: RenderingServer.canvas_item_add_rect(ci, Rect2(1, 1, w - 2, h - 2), TBTokens.with_a(TBTokens.P_BONE, 0.05 * heat))
	RenderingServer.canvas_item_add_rect(ci, Rect2(0, 0, 3.0, h), en[1] if en[1] != TBTokens.P_RAISED else TBTokens.P_EDGE)            # what it is about: red = harm, brass = yours to answer, plain = news
	if shine > 0.0 and shine < 1.0:
		var sx: float = lerpf(-h * 1.6, w + h * 0.4, shine)
		for pg in Geometry2D.intersect_polygons(scoop(0, 0, w, h, 0.0), PackedVector2Array([Vector2(sx + h * 0.5, 0), Vector2(sx + h * 1.5, 0), Vector2(sx + h, h), Vector2(sx, h)])): poly(ci, pg, TBTokens.with_a(Color.WHITE, 0.08 * sin(PI * shine)))
	unshift(ci)

## the light on a row of a list: a wash that comes from the left, brighter when the row is the chosen one, and a brass bar that grows at its left edge. heat 0..1 = the pointer, on 0..1 = chosen
static func row_light(ci: RID, w: float, h: float, heat: float, on: float) -> void:
	if heat <= 0.0 and on <= 0.0: return
	RenderingServer.canvas_item_add_rect(ci, Rect2(0, 0, w, h), TBTokens.with_a(TBTokens.P_BONE, 0.045 * heat + 0.075 * on))
	if on > 0.0: RenderingServer.canvas_item_add_rect(ci, Rect2(0.0, h * 0.5 * (1.0 - on), 3.0, h * on), TBTokens.c("brass"))

class Notch extends StyleBox:
	var variant := 0
	var hot := false
	var pressed := false
	var off := false
	var k := 6.0
	func _init(v: int = 0, hot_: bool = false, pressed_: bool = false, off_: bool = false, notch_: float = 6.0) -> void:
		variant = v; hot = hot_; pressed = pressed_; off = off_; k = notch_
	func _draw(ci: RID, rect: Rect2) -> void:
		TBBz.shift(ci, rect.position.round() + (Vector2(0, 1) if pressed else Vector2.ZERO))
		TBBz.draw_notch(ci, roundf(rect.size.x), roundf(rect.size.y), variant, 1.0 if hot else 0.0, 1.0 if pressed else 0.0, off, k)
		TBBz.unshift(ci)

# ---- button control ----------------------------------------------------------------------------------------------------------------
## `.bt`: 32 units tall (28 small), padding 14 (11), gap 7 (6), Cinzel 700 11.5 (10.5) tracked .16em, notch 6. Text is drawn here at its exact fractional size.
## Optional demo icon before the label, a dim `sub` (Alegreya 12 at .6) and a keycap after it. The hit area is the plate plus 5 units (.bt::after{inset:-5px}).
## Long labels that must wrap (autowrap_mode set by the caller) fall back to the theme's own text.
class Btn extends Button:
	var variant := 0
	var small := false
	var glyph := ""                  # demo icon id (or an old glyph name) drawn before the label
	var glyph_px := 18.0
	var sub := ""
	var kbd := ""
	var preview_state := ""          # "hover" / "pressed" / "focus": freezes a state for specimen sheets and tests
	var hold := 0.0                  # hold-to-confirm progress 0..1: a white .28 wash grows from the left (.bt .fill)
	var _key := ""
	var _native := false
	var legacy := false              # title screen: behave as a plain themed Button
	func _init(txt: String = "", v: int = 0, sm: bool = false) -> void:
		variant = v; small = sm; text = txt
		focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		_hide_native()
		_refit()
		mouse_entered.connect(func(): if variant != 0 and not disabled: TBLife.flash(self, "glint", 0.55, TBFx.FULL))
	func make_legacy() -> void:
		legacy = true
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: remove_theme_stylebox_override(st)
		remove_theme_font_size_override("font_size")
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]: remove_theme_color_override(fc)
		custom_minimum_size = Vector2(96, TBKit.touch())
		size_flags_vertical = Control.SIZE_FILL
	func _hide_native() -> void:
		add_theme_font_size_override("font_size", 1)
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(fc, Color.TRANSPARENT)
	## the least width of a button whose words may wrap: its own words up to 140 units (with no width of its own it shrank to a tall empty strip)
	func _wrap_w() -> float: return 0.0 if text == "" else minf(140.0, face().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(fsz())).x + 36.0)
	## a word wider than the button is set smaller, never broken in the middle ("Reform / a")
	func _fit_word() -> void:
		if not _native or size.x < 40.0: return
		var f: Font = face(); var z: int = roundi(fsz()); var room: float = size.x - 28.0
		for wd in text.split(" ", false): z = mini(z, TBTitleParts.fit(f, wd, z, room))
		if z != get_theme_font_size("font_size"): add_theme_font_size_override("font_size", maxi(z, 9))
	func _go_native() -> void:
		_native = true
		if not resized.is_connected(_fit_word): resized.connect(_fit_word); _fit_word.call_deferred()
		custom_minimum_size = Vector2(_wrap_w(), _h())
		var f: Font = face()
		add_theme_font_override("font", f); add_theme_font_size_override("font_size", roundi(fsz()))
		var tx: Color = _col(false)["tx"]
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: add_theme_color_override(fc, tx)
		add_theme_color_override("font_disabled_color", TBTokens.P_OFF if not TBTokens.is_hc() else TBBz.dim(tx))
		var states := {"normal": [false, false, false], "hover": [true, false, false], "pressed": [true, true, false], "hover_pressed": [true, true, false], "disabled": [false, false, true]}
		for st in states:
			var a: Array = states[st]
			var sb := TBBz.Notch.new(variant, a[0], a[1], a[2])
			sb.content_margin_left = 14.0; sb.content_margin_right = 14.0; sb.content_margin_top = 4.0; sb.content_margin_bottom = 4.0
			add_theme_stylebox_override(st, sb)
		queue_redraw()
	func _col(hot: bool) -> Dictionary:
		return TBBz.btn_colors_hc(variant, hot) if TBTokens.is_hc() else TBBz.btn_colors(variant, 1.0 if hot else 0.0)
	func _ph() -> bool: return TBKit.is_phone(self)
	var big := false:                # the one or two buttons a whole screen ends in
		set(v):
			big = v
			if is_node_ready() or text != "": _refit()
	func face() -> Font: return TBKit.titling(700) if not small and not TBKit.narrow() else TBKit.cinzel(700)          # a button that matters is lettered like a title
	func fsz() -> float: return TBKit.fsf(20.0 if big else ((15.0 if not small else 13.0) if _ph() else (15.5 if not small else 14.0)))
	func _h() -> float:
		var base: float = (30.0 if small else 36.0) if _ph() else (31.0 if small else 40.0)
		if big: base = 42.0 if _ph() else 50.0
		var want: float = maxf(base, ceilf(fsz() + (14.0 if small else 20.0)))
		return maxf(want, float(TBKit.touch()) if TBKit.touch_large else 0.0)
	func _items() -> Dictionary:
		var f: Font = face()
		var s: float = fsz()
		var d := {"font": f, "size": s, "sp": TBKit.trk(s, 0.01), "gap": 6.0 if small else 8.0, "padx": 13.0 if _ph() else (13.0 if small else (34.0 if big else 17.0))}
		d["tw"] = maxf(0.0, TBBz.tw(f, text, s, d["sp"]) - (float(d["sp"]) if text != "" else 0.0))          # the letter-space after the last letter is not ink: leave it out so the writing is centred by what you see
		d["icon"] = (glyph_px * (0.75 if small and glyph_px >= 16.0 else 1.0)) if glyph != "" else 0.0
		var sf: float = TBKit.fsf(12.0 if small else 14.0)
		d["sub_w"] = TBBz.tw(TBKit.alegreya(700), sub, sf, 0.0) if sub != "" else 0.0
		var kf: float = TBKit.fsf(10.5)
		d["kbd_w"] = (TBBz.tw(TBKit.jbm(), kbd, kf, 0.0) + 10.0) if kbd != "" else 0.0
		var n := 0
		var total := 0.0
		for k in ["icon", "tw", "sub_w", "kbd_w"]:
			if float(d[k]) > 0.0:
				n += 1; total += float(d[k])
		d["content"] = total + float(maxi(n - 1, 0)) * float(d["gap"])
		return d
	func _mk_key() -> String:
		return "%s|%s|%s|%s|%d|%f|%d" % [text, glyph, sub, kbd, int(small), TBKit.text_scale, int(_ph())]
	func _refit() -> void:
		var d := _items()
		_key = _mk_key()
		var minw: float = float(d["content"]) + 2.0 * float(d["padx"])
		custom_minimum_size = Vector2(minw if not _native else maxf(custom_minimum_size.x, _wrap_w()), _h())
	func _enter_tree() -> void:
		if autowrap_mode != TextServer.AUTOWRAP_OFF and not _native and not legacy: _go_native()       # callers set wrapping before adding the button: switch before the first layout
	func _has_point(p: Vector2) -> bool:
		return Rect2(-5.0, -5.0, size.x + 10.0, size.y + 10.0).has_point(p)
	func _draw() -> void:
		if legacy: return
		if _mk_key() != _key: _refit()
		if autowrap_mode != TextServer.AUTOWRAP_OFF and not _native:
			_go_native.call_deferred()
			return
		var ci := get_canvas_item()
		var mode := get_draw_mode()
		if preview_state == "hover": mode = BaseButton.DRAW_HOVER
		elif preview_state == "pressed": mode = BaseButton.DRAW_PRESSED
		var off: bool = disabled
		var hot: bool = (mode == BaseButton.DRAW_HOVER or mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED) and not off
		var prs: bool = (mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED) and not off
		var w: float = roundf(size.x)
		var h: float = roundf(size.y)
		if _native:
			if has_focus() and TBFrame.kbd_nav: TBBz.draw_notch_focus(ci, w, h)
			return                                                   # the theme styleboxes draw the plate and the text
		var heat: float = (1.0 if hot else 0.0) if preview_state != "" else TBLife.follow(self, "hot", hot or (has_focus() and TBFrame.kbd_nav and not off))
		var down: float = (1.0 if prs else 0.0) if preview_state != "" else TBLife.follow(self, "down", prs, 0.04, 0.16)
		var dy := Vector2(0, 1.5 * down)
		TBBz.shift(ci, dy)
		var col: Dictionary = TBBz.draw_notch(ci, w, h, variant, heat, down, off, 6.0, TBLife.value(self, "glint"))
		if hold > 0.0 and not off:
			var clip := Geometry2D.intersect_polygons(TBBz.scoop(0, 0, w, h, 6.0, 1.0), PackedVector2Array([Vector2(0, 0), Vector2(w * hold, 0), Vector2(w * hold, h), Vector2(0, h)]))
			for pg in clip: TBBz.poly(ci, pg, TBTokens.with_a(Color.WHITE, 0.28))
		var d := _items()
		var tx: Color = col["tx"]
		if off: tx = TBTokens.P_OFF if not TBTokens.is_hc() else TBBz.dim(tx)            # switched off: still legible, plainly not to be pressed
		var x: float = (w - float(d["content"])) * 0.5
		var nud := Vector2.ZERO
		if float(d["icon"]) > 0.0:                  # the artwork does not fill its box: centre what you see, not the box
			var ib: Rect2 = TBGlyph.ink_box(glyph); var isz: float = float(d["icon"])
			if text == "": nud = (Vector2(0.5, 0.5) - ib.get_center()) * isz                              # a plate with only an icon: the ink in the middle
			else: x -= ib.position.x * isz * 0.5                                                          # icon then words: icon ink + words in the middle
		if float(d["icon"]) > 0.0:
			TBBz.unshift(ci)
			var ip: Vector2 = Vector2(x + float(d["icon"]) * 0.5, h * 0.5 + dy.y) + nud
			if variant == 0 or not TBEmblem.draw(self, glyph, ip, float(d["icon"]), tx, true): TBGlyph.draw_ic(self, glyph, ip, float(d["icon"]), tx)      # on brass and on red enamel the icon is cut in the colour of the words
			TBBz.shift(ci, dy)
			x += float(d["icon"]) + float(d["gap"])
		var f: Font = d["font"]
		var bl: float = TBBz.baseline(f, d["size"], 0, h, d["size"])
		var cap: Rect2 = TBKit.ink_box(f, int(roundf(float(d["size"]))), "H")          # the capitals are what is read: their middle is the plate's middle (the line box leaves them a pixel high)
		bl = roundf((h * 0.5 - cap.get_center().y) * 2.0) * 0.5
		TBBz.text(ci, f, Vector2(x, bl), text, d["size"], tx, d["sp"])
		x += float(d["tw"]) + float(d["gap"])
		if sub != "":
			var sf: float = TBKit.fsf(12.0 if small else 14.0)
			var af: Font = TBKit.alegreya(700)
			TBBz.text(ci, af, Vector2(x, roundf(TBBz.baseline(af, sf, 0, h))), sub, sf, TBTokens.with_a(tx, tx.a * 0.72))
			x += float(d["sub_w"]) + float(d["gap"])
		if kbd != "":
			var kf: float = TBKit.fsf(10.5)
			var jf: Font = TBKit.jbm()
			var kw: float = float(d["kbd_w"])
			var kh: float = ceilf(kf * 1.32) + 2.0
			var kc: Color = TBTokens.with_a(tx, tx.a * 0.7)
			_outline(ci, Rect2(x + 0.5, (h - kh) * 0.5 + 0.5, kw - 1.0, kh - 1.0), kc)
			TBBz.text(ci, jf, Vector2(x + 5.0, roundf(TBBz.baseline(jf, kf, (h - kh) * 0.5 + 1.0, kh - 2.0))), kbd, kf, kc)
		TBBz.unshift(ci)
		if (has_focus() and TBFrame.kbd_nav) or preview_state == "focus": TBBz.draw_notch_focus(ci, w, h)
	func _outline(ci: RID, r: Rect2, c: Color) -> void:
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position])
		RenderingServer.canvas_item_add_polyline(ci, pts, PackedColorArray([c]), 1.0, false)

# ---- tracked text label --------------------------------------------------------------------------------------------------------------
## A Label (so every caller keeps working: .text, alignment, colour overrides, size flags) whose text is drawn by TBBz.text at the demo's exact fractional size and
## letter-spacing. The native text is hidden (visible_characters = 0, font size 1); the label's minimum size is the exact text width x the CSS line box.
## Wrapping (autowrap_mode) falls back to the native Label so long text still wraps.
class TLabel extends Label:
	var face: Font
	var px := 12.0                   # size in units at text scale 1
	var em := 0.0                    # letter-spacing in em
	var lh := 0.0                    # CSS line-height in units (0 = the font's own line)
	var upper := false               # text-transform: uppercase (not for Cyrillic / Readable fonts)
	var base_y := -1.0               # fixed baseline (units from the label's top) for rows that align several faces on one baseline
	var _key := ""
	var _lastw := -1.0
	var wrap_ok := false              # wrap onto several lines (native text) only when the single line does not fit
	var _native := false
	func _init(f: Font, size_px: float, spacing_em: float, line_h: float = 0.0, caps: bool = false) -> void:
		# what used to be small tracked capitals is now a word in sentence case, set larger: read at a glance, and it leaves capitals to the map
		face = f; px = size_px * 1.2 if caps else size_px; em = minf(spacing_em, 0.02); upper = false
		lh = maxf(line_h, px) if line_h > 0.0 else line_h
		visible_characters = 0
		add_theme_font_size_override("font_size", 1)
		add_theme_font_override("font", TBKit.body())
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _t() -> String:
		return text
	func fsz() -> float: return TBKit.fsf(px)
	func spacing() -> float: return TBKit.trk(fsz(), em)
	func line_h() -> float:
		if lh > 0.0: return lh * TBKit.text_scale
		return roundf(TBBz.ascent(face, fsz())) + roundf(TBBz.descent(face, fsz()))
	func exact_w() -> float: return TBBz.tw(face, _t(), fsz(), spacing())
	func _mk() -> String: return "%s|%f|%d" % [text, TBKit.text_scale, int(upper)]
	func refit() -> void:
		_key = _mk()
		if autowrap_mode != TextServer.AUTOWRAP_OFF:
			_to_native(); return
		var w: float = exact_w()
		var cur: float = custom_minimum_size.x
		var nx: float = w if (_lastw < 0.0 or is_equal_approx(cur, _lastw)) else cur
		if (text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING or clip_text) and (_lastw < 0.0 or is_equal_approx(cur, _lastw)): nx = 0.0         # a trimming label may shrink below its text
		_lastw = w if nx > 0.0 or w <= 0.0 else w
		custom_minimum_size = Vector2(nx, line_h())
	## the surface this label sits on: the nearest flat panel / row fill above it, else the paper of the card (TBPanel marks it), else transparent (not in a card)
	func _surface() -> Color:
		var n: Node = get_parent()
		while n != null:
			if n.has_meta("tb_dark"): return TBTokens.BZ_WELL
			var fill: Variant = null
			if n is PanelContainer:
				var sb: StyleBox = (n as PanelContainer).get_theme_stylebox("panel")
				if sb is StyleBoxFlat: fill = (sb as StyleBoxFlat).bg_color
			elif n is Control:
				fill = n.get("fill")
			if fill is Color and (fill as Color).a > 0.5: return fill
			if n.has_meta("tb_paper"): return TBTokens.c("paper_0")
			n = n.get_parent()
		return Color.TRANSPARENT
	## high contrast light: a label on paper draws a Bezel text colour as the ink that is meant for paper; a dark well inside a paper card keeps its own colours
	func _on_paper() -> bool:
		if not TBTokens.on_paper(): return false
		var sf: Color = _surface()
		return sf.a > 0.5 and TBTokens.luminance(sf) > 0.35
	func _ink() -> Color:
		var col: Color = get_theme_color("font_color")
		return TBTokens.ink_for(col) if _on_paper() else col
	func _enter_tree() -> void:
		if autowrap_mode != TextServer.AUTOWRAP_OFF and not _native: _to_native()
	func _to_native() -> void:
		if _native: return
		_native = true
		if upper: text = _t()
		visible_characters = -1                                              # after the text: assigning the text can reset it to 0 (the label then draws nothing)
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap_ok else autowrap_mode
		if wrap_ok: size_flags_vertical = Control.SIZE_FILL                 # a wrapped label takes its whole height: centred in a one-line slot, the first lines would spill above it
		if _on_paper(): add_theme_color_override("font_color", _ink())
		var base: Font = TBBz.fvar_int(face, spacing())
		add_theme_font_override("font", base); add_theme_font_size_override("font_size", roundi(fsz()))
		custom_minimum_size.y = 0.0
		if autowrap_mode != TextServer.AUTOWRAP_OFF and not resized.is_connected(fit_longest_word):
			resized.connect(fit_longest_word); fit_longest_word.call_deferred()      # every wrapped label: a word wider than the room is set smaller, not broken
	## the longest word must fit the room the label has (a wrapped label breaks a word that is too wide in the middle): the type is set smaller one unit at a time, never below 9
	func fit_longest_word() -> void:
		var room: float = size.x
		if room < 60.0 or has_meta("fitting"): return
		set_meta("fitting", true)
		var base: float = float(get_meta("px0")) if has_meta("px0") else px
		set_meta("px0", base)
		var words: PackedStringArray = _t().replace("-", " ").split(" ", false)
		var p2: float = base
		while p2 > 9.0:
			var worst := 0.0
			var z: float = TBKit.fsf(p2)
			var nf: Font = get_theme_font("font")                      # the font the engine draws with (its letter spacing is rounded to whole pixels), measured as it is
			for wd in words: worst = maxf(worst, nf.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(z)).x)
			if worst <= room - 2.0: break
			p2 -= 1.0
		if absf(p2 - px) > 0.1:
			px = p2
			add_theme_font_size_override("font_size", roundi(TBKit.fsf(p2)))
		remove_meta("fitting")
	func _draw() -> void:
		if _native: return
		if _mk() != _key: refit()
		if (text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING or clip_text) and is_equal_approx(custom_minimum_size.x, _lastw) and _lastw > 0.0:
			custom_minimum_size.x = 0.0; _lastw = 0.0                      # trimming was set after construction: let it shrink
		if autowrap_mode != TextServer.AUTOWRAP_OFF:
			_to_native(); queue_redraw.call_deferred(); return
		var s: String = _t()
		if s == "": return
		if wrap_ok and autowrap_mode == TextServer.AUTOWRAP_OFF and size.x >= 40.0 and exact_w() > size.x + 0.5:
			_to_native(); queue_redraw.call_deferred(); return
		var f := face
		var z: float = fsz(); var sp: float = spacing()
		var avail: float = size.x
		var w: float = TBBz.tw(f, s, z, sp)
		if w > avail + 0.5 and (text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING or clip_text):
			var t := s
			while t.length() > 1 and TBBz.tw(f, t + "…", z, sp) > avail: t = t.substr(0, t.length() - 1)
			s = t + "…"; w = TBBz.tw(f, s, z, sp)
		var x := 0.0
		if horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: x = (avail - w) * 0.5
		elif horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: x = avail - w
		var bl: float = base_y if base_y >= 0.0 else TBBz.baseline(f, z, 0.0, size.y, line_h())
		TBBz.text(get_canvas_item(), f, Vector2(x, bl), s, z, _ink(), sp)

static var _fvi := {}
## integer-spaced face for native text (wrapping fallbacks)
static func fvar_int(base: Font, spacing_px: float) -> Font:
	var sp: int = roundi(spacing_px)
	if sp == 0: return base
	var key := "%d:%d" % [base.get_instance_id(), sp]
	if _fvi.has(key): return _fvi[key]
	var v := FontVariation.new()
	v.base_font = base; v.spacing_glyph = sp
	_fvi[key] = v
	return v

# ---- ticks, brass disc, focus ring at a rect ---------------------------------------------------------------------------------------
## tickMarks() of the demo kit for a full circle: n marks starting at the top, every `major`-th 1.7x longer, drawn inwards from radius r
static func ticks(ci: RID, c: Vector2, r: float, n: int, len_px: float, major: int, col: Color, w: float = 1.0) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a: float = deg_to_rad(360.0 * i / n)
		var l: float = len_px * (1.7 if i % major == 0 else 1.0)
		pts.append(c + Vector2(sin(a), -cos(a)) * r); pts.append(c + Vector2(sin(a), -cos(a)) * (r - l))
	RenderingServer.canvas_item_add_multiline(ci, pts, PackedColorArray([thin(col, w)]), aaw(w), true)

## tickMarks() over an arc: a0 / span in degrees from the top, clockwise; n + 1 marks
static func ticks_arc(ci: RID, c: Vector2, r: float, n: int, len_px: float, major: int, col: Color, w: float, a0: float, span: float) -> void:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a: float = deg_to_rad(a0 + span * i / n)
		var l: float = len_px * (1.7 if i % major == 0 else 1.0)
		pts.append(c + Vector2(sin(a), -cos(a)) * r); pts.append(c + Vector2(sin(a), -cos(a)) * (r - l))
	RenderingServer.canvas_item_add_multiline(ci, pts, PackedColorArray([thin(col, w)]), aaw(w), true)

## gBrass: the diagonal brass gradient (#EBCF85 -> #B38F3E -> #6F5A27) of a disc; the colour is affine in position so a fan from the centre is exact
static func brass_disc(ci: RID, c: Vector2, r: float, _n: int = 48) -> void:
	disc(ci, c, r, c, TBTokens.P_NIGHT, TBTokens.P_NIGHT, r); ring_stroke(ci, c, r - 0.5, 1.2, TBTokens.P_DIM)

static func draw_notch_focus_at(ci: RID, r: Rect2, k: float = 6.0) -> void:
	shift(ci, r.position)
	draw_notch_focus(ci, r.size.x, r.size.y, k)
	unshift(ci)

# ---- engraved well (cards) ---------------------------------------------------------------------------------------------------------
## `background:#100d0a; box-shadow:inset 0 0 0 1px <line>`: the square card of the decrees / goals / event screens; high contrast: paper plate with a 2 unit rule
class Well extends StyleBox:
	var line := Color.TRANSPARENT
	var fill := Color.TRANSPARENT
	func _init(line_col: Color, pad_x: float = 12.0, pad_y: float = 10.0, fill_col: Color = Color.TRANSPARENT) -> void:
		line = line_col; fill = fill_col if fill_col.a > 0.0 else TBTokens.BZ_WELL
		content_margin_left = pad_x; content_margin_right = pad_x; content_margin_top = pad_y; content_margin_bottom = pad_y
	func _draw(ci: RID, rect: Rect2) -> void:
		TBBz.shift(ci, rect.position.round())
		TBBz.draw_well(ci, roundf(rect.size.x), roundf(rect.size.y), fill, line)
		TBBz.unshift(ci)

## a well: a darker field on the surface, with no frame of its own (boxes inside boxes were half of the noise)
static func draw_well(ci: RID, w: float, h: float, fill: Color, line: Color, k: float = 6.0) -> void:
	if w < 3.0 or h < 3.0: return
	if TBTokens.is_hc():
		poly(ci, scoop(0, 0, w, h, k), TBTokens.c("paper_1")); outline(ci, scoop(0, 0, w, h, k, 1.0), line, 2.0)
		return
	var o := scoop(0, 0, w, h, k)
	poly(ci, o, TBTokens.with_a(fill, fill.a * 0.66))
	var sd: float = minf(9.0, h * 0.4); var z0 := TBTokens.with_a(TBTokens.P_NIGHT, 0.55); var z1 := TBTokens.with_a(TBTokens.P_NIGHT, 0.0); var kk: float = minf(k, minf(w, h) * 0.34)      # a tray let into the sheet: the upper edge throws its shade inside
	poly_g(ci, PackedVector2Array([Vector2(kk, 0), Vector2(w - kk, 0), Vector2(w - kk * 0.4, sd), Vector2(kk * 0.4, sd)]), PackedColorArray([z0, z0, z1, z1]))
	bevel(ci, scoop(0, 0, w, h, k, 0.5), TBTokens.with_a(TBTokens.P_NIGHT, 0.85), TBTokens.with_a(TBTokens.P_EDGE, 0.75), 1.1)
	if line != TBTokens.BZ_WELL_LINE and line.a > 0.0: outline(ci, scoop(0, 0, w, h, k, 0.6), line, 1.3)            # an edge only where it says something (chosen, armed, harmful): depth alone parts the rest

static func well_box(line_col: Color, pad_x: float = 12.0, pad_y: float = 10.0) -> StyleBox:
	return Well.new(line_col, pad_x, pad_y)

## a hairline: a little over one unit, so it never falls between two pixels when the window is scaled down
static var hair_w := 1.2

class HairBox extends StyleBox:                   # the line between two rows (HSeparator)
	var col := Color.WHITE
	func _init(c: Color) -> void: col = c; content_margin_top = 0.5; content_margin_bottom = 0.5
	func _draw(ci: RID, rect: Rect2) -> void: RenderingServer.canvas_item_add_rect(ci, Rect2(rect.position.x, roundf(rect.get_center().y - 0.5), rect.size.x, TBBz.hair_w), col)

## ---- a choice of a few: one recessed track with the options side by side in it and a brass plate that slides to the chosen one (Segmented, Seg)
class Track extends RefCounted:
	var r := Rect2()                         # where the plate is now, in the host's units
	var _to := Rect2()
	var _tw: Tween
	var _fresh := true
	## the plate belongs under this cell; it slides there when the choice changed, and is simply there when the control was only laid out again
	func go(host: Control, to: Rect2, slide: bool) -> void:
		if to.is_equal_approx(_to) and not _fresh: return
		_to = to
		if _tw != null and _tw.is_valid(): _tw.kill()
		if _fresh or not slide or not TBFx.on(TBFx.LIGHT) or not host.is_inside_tree(): _fresh = false; r = to; host.queue_redraw(); return
		var from := r
		_tw = TBFx.run(host, 0.20, func(t: float): var e: float = 1.0 - pow(1.0 - t, 3.0); r = Rect2(from.position.lerp(to.position, e), from.size.lerp(to.size, e)); host.queue_redraw(), func(): r = to; host.queue_redraw())
	## cells: their rectangles in the host's units; on: the index of the chosen one (-1 = none)
	func draw(ci: RID, area: Rect2, cells: Array, on: int) -> void:
		if TBTokens.is_hc(): return
		TBBz.shift(ci, area.position)
		TBBz.draw_well(ci, area.size.x, area.size.y, TBTokens.BZ_TRACK_BG, TBTokens.BZ_WELL_LINE, 6.0)
		TBBz.unshift(ci)
		for i in cells.size() - 1:                       # a hairline between two options, none beside the plate
			var a: Rect2 = cells[i]; var b: Rect2 = cells[i + 1]
			if i == on or i + 1 == on or absf(a.position.y - b.position.y) > 1.0: continue
			RenderingServer.canvas_item_add_rect(ci, Rect2(roundf((a.end.x + b.position.x) * 0.5), a.position.y + a.size.y * 0.28, TBBz.hair_w, a.size.y * 0.44), TBTokens.with_a(TBTokens.BZ_SCROLL, 0.55))
		if on >= 0 and r.size.x > 4.0:
			if TBForge.nine(ci, "btn_hot", r.grow(-2.0), 2.0, 9.0, 0.7): return
			TBBz.shift(ci, r.position + Vector2(2, 2))
			var pw: float = r.size.x - 4.0; var ph: float = r.size.y - 4.0; var po := TBBz.scoop(0, 0, pw, ph, 5.0)
			TBBz.poly_g(ci, po, TBBz.vgrad(po, 0.0, ph, TBTokens.P_HOVER.lerp(TBTokens.P_BRASS_LO, 0.35), TBTokens.P_RAISED))
			TBBz.bevel(ci, TBBz.scoop(0, 0, pw, ph, 5.0, 0.6), TBTokens.P_BRASS_HI, TBTokens.P_BRASS_LO, 1.3)
			TBBz.unshift(ci)

class CellLight extends StyleBox:                  # the light on an option under the pointer
	var a := 0.4
	func _init(alpha: float = 0.4) -> void:
		a = alpha; content_margin_left = 7.0; content_margin_right = 7.0; content_margin_top = 4.0; content_margin_bottom = 4.0
	func _draw(ci: RID, rect: Rect2) -> void:
		if a <= 0.0: return
		var p := TBBz.scoop(rect.position.x + 2.0, rect.position.y + 2.0, rect.end.x - 2.0, rect.end.y - 2.0, 5.0)
		TBBz.poly(ci, p, TBTokens.with_a(TBTokens.BZ_BTN_HA, a))

## one option of a segmented control. The chosen one stands on the lit plate with the brass pointer under it that the track draws; in high contrast it is a plate of its own
static func style_cell(b: Button, on: bool) -> void:
	var hc: bool = TBTokens.is_hc()
	var v: int = V.PRI if on else V.SEC
	var sts := {"normal": [false, false], "hover": [true, false], "pressed": [true, true], "hover_pressed": [true, true]}
	for st in sts:
		var sb: StyleBox
		if hc: sb = Notch.new(v, sts[st][0], sts[st][1], false)
		else: sb = CellLight.new(0.0 if on or st == "normal" else (0.38 if st == "hover" else 0.62))
		sb.content_margin_left = 7.0; sb.content_margin_right = 7.0; sb.content_margin_top = 4.0; sb.content_margin_bottom = 4.0 if hc else 5.0
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", TBKit._empty)
	var c0: Color = btn_colors_hc(v, false)["tx"] if hc else (TBTokens.P_BONE if on else TBTokens.P_DIM)
	var c1: Color = btn_colors_hc(v, true)["tx"] if hc else TBTokens.BZ_WHITE
	for fc in ["font_color", "font_focus_color"]: b.add_theme_color_override(fc, c0)
	for fc in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(fc, c1)
	b.add_theme_font_override("font", TBKit.cinzel(700)); b.add_theme_font_size_override("font_size", roundi(TBKit.fsf(13.5)))
	if not b.has_meta("raw"):
		b.set_meta("raw", b.text); b.text = TBKit._cap(b.text)
	if not b.has_meta("kbd_ring"):
		b.set_meta("kbd_ring", true)
		b.draw.connect(func(): if b.has_focus() and TBFrame.kbd_nav: TBBz.draw_notch_focus(b.get_canvas_item(), b.size.x, b.size.y))
	b.tooltip_text = ""
	TBKit.a11y(b, String(b.get_meta("raw")), "option", TBI18n.T("a11y_selected") if on else "")
	b.queue_redraw()

## a key of the keyboard: a small engraved cap
class KeyCap extends Control:
	var text := ""
	var on_paper := true                 # high contrast: dark ink; false on a dark tooltip
	func _init(t: String) -> void:
		text = t; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER; size_flags_horizontal = Control.SIZE_SHRINK_END
		custom_minimum_size = Vector2(maxf(22.0, ceilf(TBBz.tw(TBKit.cinzel(700), t, _z()) + 13.0)), maxf(22.0, ceilf(_z() + 9.0)))
	func _z() -> float: return TBKit.fsf(12.0)
	func _draw() -> void:
		TBBz.draw_key(get_canvas_item(), Rect2(Vector2.ZERO, size), text, _z(), on_paper)
static func draw_key(ci: RID, r: Rect2, t: String, z: float, paper: bool = true) -> void:
	var f: Font = TBKit.cinzel(700); var w: float = tw(f, t, z)
	var hc: bool = TBTokens.is_hc()
	var o := scoop(r.position.x, r.position.y, r.end.x, r.end.y - 2.0, 3.5, 0.5)
	var hk: Color = TBTokens.c("ink_0" if paper else "cream")
	if hc: outline(ci, o, hk, 1.5)
	else:
		outline(ci, o, TBTokens.with_a(TBTokens.BZ_SCROLL, 0.9), 1.0)
	text(ci, f, Vector2(r.position.x + (r.size.x - w) * 0.5, baseline(f, z, r.position.y, r.size.y - 2.0)), t, z, TBTokens.BZ_IVORY if not hc else hk)
