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
## the game's shape: a rectangle whose corners are scooped out by a quarter circle of k units (the cartouche of an engraved map), from (x0, y0) to (x1, y1)
static func notch(x0: float, y0: float, x1: float, y1: float, k: float) -> PackedVector2Array: return scoop(x0, y0, x1, y1, k)

## the same shape `inset` units inside itself: the edges move in and the scoops grow round the same centres, so the line between the two is even all the way round
static func scoop(x0: float, y0: float, x1: float, y1: float, k: float, inset: float = 0.0) -> PackedVector2Array:
	var kk: float = minf(k, minf(x1 - x0, y1 - y0) * 0.5)
	var r: float = kk + inset
	var ax: float = x0 + inset; var ay: float = y0 + inset; var bx: float = x1 - inset; var by: float = y1 - inset
	if k <= 0.0 or r <= inset + 0.01: return PackedVector2Array([Vector2(ax, ay), Vector2(bx, ay), Vector2(bx, by), Vector2(ax, by)])
	var a0: float = asin(clampf(inset / r, -1.0, 1.0)) if inset > 0.0 else 0.0
	var n: int = clampi(ceili(r * 0.45), 2, 9)
	var out := PackedVector2Array()
	for q in 4:                                              # clockwise from the top left corner; each arc is walked so that the outline keeps turning the same way
		var c: Vector2 = [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)][q]
		var from: float = PI * 0.5 * (q + 1) - a0; var to: float = PI * 0.5 * q + a0
		for i in n + 1:
			var a: float = lerpf(from, to, float(i) / n)
			out.append(c + Vector2(cos(a), sin(a)) * r)
	return out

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
	if TBTokens.is_hc():
		var o := notch(0, 0, w, h, c)
		poly(ci, o, TBTokens.c("paper_0"))
		var closed := o.duplicate(); closed.append(o[0])
		RenderingServer.canvas_item_add_polyline(ci, closed, _pc(TBTokens.c("rule")), 4.0, false)
		unshift(ci)
		return
	if shadow: draw_shadow(ci, w, h)
	var top: Color = TBTokens.BZ_PLATE_TOP; var bot: Color = TBTokens.BZ_PLATE_BOT
	if rim.a > 0.0:                                          # a tinted plate (the war declaration): warmer ground
		top = top.lerp(rim.darkened(0.55), 0.34); bot = bot.lerp(rim.darkened(0.7), 0.26)
	var body := scoop(0, 0, w, h, c)
	poly_g(ci, body, vgrad(body, 0.0, h, top, bot))
	# the light: a wash over the first 120 units, brightest at the upper edge
	var lh: float = minf(120.0, h)
	var c2: float = minf(c, minf(w, h) * 0.5)
	var wash := PackedVector2Array([Vector2(c2, 1), Vector2(w - c2, 1), Vector2(w - 1, c2), Vector2(w - 1, lh), Vector2(1, lh), Vector2(1, c2)])
	if lh > c2 + 2.0: poly_g(ci, wash, vgrad(wash, 0.0, lh, TBTokens.BZ_WASH, TBTokens.with_a(TBTokens.BZ_WASH, 0.0)))
	var edge: Color = TBTokens.with_a(TBTokens.c("brass"), 0.62) if rim.a <= 0.0 else rim
	outline(ci, scoop(0, 0, w, h, c, 0.6), edge, 1.2)
	if minf(w, h) > 44.0: outline(ci, scoop(0, 0, w, h, c, 4.5), TBTokens.with_a(TBTokens.c("brass") if rim.a <= 0.0 else rim, 0.17), 1.0)
	unshift(ci)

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

## an enamel medallion: a disc of glass in a domain's colour, lit from above, in a brass collar. en = [deep, body, light] (TBTokens.enamel); lit 0..1 warms it (a pointer over it, the open screen)
static func medallion(ci: RID, c: Vector2, d: float, en: Array, lit: float = 0.0, collar: float = 1.0) -> void:
	var r: float = d * 0.5
	if TBTokens.is_hc():
		disc(ci, c, r, c, TBTokens.c("paper_1"), TBTokens.c("paper_1"), r)
		ring_stroke(ci, c, r + 2.0, 2.0, TBTokens.c("ink_0"))
		return
	var deep: Color = en[0]; var body: Color = en[1]
	if lit > 0.0: deep = deep.lerp(body, 0.45 * lit); body = body.lerp(en[2], 0.42 * lit)
	ring_stroke(ci, c + Vector2(0, d * 0.03 + 0.6), r + 3.2, 4.0, TBTokens.BZ_CAST)
	var bw: float = clampf(d * 0.045, 1.4, 3.2)
	disc(ci, c, r + bw * 0.6, c + Vector2(-r, -r) * 0.5, TBTokens.BZ_PRI_HA.lerp(Color.WHITE, 0.25 * lit), TBTokens.BZ_LO, d * 0.95)
	var fr: float = r - bw * 0.4
	disc(ci, c, fr, c + Vector2(0.0, -r * 0.45), body, deep, d * 0.86)
	ring_stroke(ci, c, fr, 1.0, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.45))
	glass(ci, c, fr, 0.26 + 0.14 * lit)

## the light on a glass disc: a crescent along its upper edge
static func glass(ci: RID, c: Vector2, r: float, alpha: float) -> void:
	var n := 14
	var pts := PackedVector2Array(); var cols := PackedColorArray(); var idx := PackedInt32Array()
	for i in n + 1:
		var a: float = deg_to_rad(lerpf(188.0, 330.0, float(i) / n)); var e := Vector2(cos(a), sin(a))
		var k: float = sin(PI * float(i) / n)
		pts.append(c + e * (r - 1.6)); cols.append(TBTokens.with_a(Color.WHITE, alpha * k))
		pts.append(c + e * (r - 1.6 - r * 0.42 * k)); cols.append(TBTokens.with_a(Color.WHITE, 0.0))
		if i < n: idx.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	RenderingServer.canvas_item_add_triangle_array(ci, idx, pts, cols)

## a brass collar w units wide round a disc of radius r, standing off the ground
static func collar(ci: RID, c: Vector2, r: float, w: float, lit: float = 0.0) -> void:
	ring_stroke(ci, c + Vector2(0, 1.8), r + w + 3.0, 4.5, TBTokens.BZ_CAST)
	disc(ci, c, r + w, c + Vector2(-r, -r) * 0.55, TBTokens.BZ_PRI_HA.lerp(Color.WHITE, 0.3 * lit), TBTokens.BZ_LO, r * 2.0)
	ring_stroke(ci, c, r + w * 0.55, 0.9, TBTokens.with_a(TBTokens.BZ_BRASS_Z, 0.7))
	ring_stroke(ci, c, r + 1.0, 1.6, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.75))

## an emblem on the enamel of its domain: the game's icon wherever an icon stands by itself (dock, hero line, window heads, rows)
static func icon_medal(item: CanvasItem, name: String, c: Vector2, d: float, lit: float = 0.0, off: bool = false) -> void:
	var ci := item.get_canvas_item()
	var en: Array = TBEmblem.enamel(name) if not off else TBTokens.enamel("ink")
	medallion(ci, c, d, en, lit)
	var ink: Color = TBTokens.BZ_IVORY.lerp(Color.WHITE, lit) if not TBTokens.is_hc() else TBTokens.c("ink_0")
	if off: ink = TBTokens.with_a(ink, 0.45)
	var z: float = roundf(d * 0.60)
	if TBEmblem.active() and TBEmblem.id_of(name) != "":
		if not TBTokens.is_hc(): TBEmblem.draw(item, name, c + Vector2(0, maxf(1.0, d * 0.026)), z, TBTokens.with_a(en[0].darkened(0.55), 0.75), true)
		if TBEmblem.draw(item, name, c, z, ink, true): return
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
	ring_stroke(ci, c + Vector2(0, 1.4), r + 2.6, 3.0, TBTokens.BZ_CAST)
	disc(ci, c, r, c + Vector2(0, -r * 0.8), TBTokens.BZ_BTN_A.lerp(TBTokens.BZ_BTN_HA, hot), TBTokens.BZ_BTN_B.lerp(TBTokens.BZ_BTN_HB, hot), d * 0.9)
	ring_stroke(ci, c, r + 0.8, 1.4, ring_col)

# ---- notched button plate ---------------------------------------------------------------------------------------------------------
enum V { SEC, PRI, DNG }

## colours of a button variant, hot 0..1: {tx, lo, a, b} (fill gradient a -> b)
static func btn_colors(variant: int, hot: float) -> Dictionary:
	var h: float = clampf(float(hot), 0.0, 1.0)
	match variant:
		V.PRI: return {"tx": TBTokens.BZ_PRI_TX, "lo": TBTokens.BZ_HI.lerp(Color.WHITE, 0.35 * h), "a": TBTokens.BZ_PRI_A.lerp(TBTokens.BZ_PRI_HA, h), "b": TBTokens.BZ_PRI_B.lerp(TBTokens.BZ_PRI_HB, h)}
		V.DNG: return {"tx": TBTokens.BZ_DNG_TX.lerp(TBTokens.BZ_WHITE, h), "lo": TBTokens.BZ_DNG_HA.lerp(TBTokens.BZ_DNG_LO_HOT, h), "a": TBTokens.BZ_DNG_A.lerp(TBTokens.BZ_DNG_HA, h), "b": TBTokens.BZ_DNG_B.lerp(TBTokens.BZ_DNG_HB, h)}
	return {"tx": TBTokens.BZ_IVORY.lerp(TBTokens.BZ_WHITE, h), "lo": TBTokens.with_a(TBTokens.BZ_BTN_LO, 0.75).lerp(TBTokens.c("brass_lt"), h), "a": TBTokens.BZ_BTN_A.lerp(TBTokens.BZ_BTN_HA, h), "b": TBTokens.BZ_BTN_B.lerp(TBTokens.BZ_BTN_HB, h)}

static func btn_colors_hc(variant: int, hot: bool) -> Dictionary:
	match variant:
		V.PRI: return {"tx": TBTokens.c("on_act"), "lo": TBTokens.c("act_rim"), "a": TBTokens.c("act_hover" if hot else "act"), "b": TBTokens.c("act_hover" if hot else "act")}
		V.DNG: return {"tx": TBTokens.c("on_wax"), "lo": TBTokens.c("wax_rim"), "a": TBTokens.c("wax_hover" if hot else "wax"), "b": TBTokens.c("wax_hover" if hot else "wax")}
	return {"tx": TBTokens.c("ink_0"), "lo": TBTokens.c("ink_0"), "a": TBTokens.c("paper_hover" if hot else "paper_1"), "b": TBTokens.c("paper_hover" if hot else "paper_1")}

## a button: a slab of lacquer, brass or red enamel. It stands off the panel (a cast shadow), light catches its upper half and the lower edge is in shade; hot 0..1 warms it, down 0..1 sinks it.
## off: a flat, pale slab, plainly not for pressing. sweep 0..1: a glint of light on its way across (0 = none)
static func draw_notch(ci: RID, w: float, h: float, variant: int, hot: float, down: float, off: bool, k: float = 6.0, sweep: float = 0.0) -> Dictionary:
	if TBTokens.is_hc():
		var hcol: Dictionary = btn_colors_hc(variant, hot > 0.5)
		var ha: Color = hcol["a"]; var hl: Color = hcol["lo"]
		if down > 0.5: ha = mul_rgb(ha, 0.85)
		if off: ha = dim(ha); hl = dim(hl)
		poly(ci, scoop(0, 0, w, h, k, 1.0), ha); outline(ci, scoop(0, 0, w, h, k, 1.0), hl, 2.0)
		return hcol
	var col: Dictionary = btn_colors(variant, hot)
	var lo: Color = col["lo"]; var a: Color = col["a"]; var b: Color = col["b"]
	var body := scoop(0, 0, w, h, k)
	if off:
		poly(ci, body, TBTokens.with_a(dim(b, 0.4, 1.0), 0.38)); outline(ci, scoop(0, 0, w, h, k, 0.5), TBTokens.with_a(dim(lo, 0.3, 1.0), 0.28), 1.0)
		return col
	if down < 0.99: poly(ci, scoop(-0.5, 1.5, w + 0.5, h + 2.5 * (1.0 - down) + 0.5, k), TBTokens.with_a(TBTokens.BZ_CAST, TBTokens.BZ_CAST.a * (1.0 - 0.7 * down)))
	if down > 0.0: a = a.lerp(mul_rgb(b, 0.92), 0.75 * down); b = b.lerp(mul_rgb(a, 1.0), 0.35 * down)
	poly_g(ci, body, vgrad(body, 0.0, h, a, b))
	var kk: float = minf(k, h * 0.5)
	if down < 0.6:                                          # the light on its upper half, and a bright upper lip
		var g := PackedVector2Array([Vector2(kk, 1), Vector2(w - kk, 1), Vector2(w - 1, kk), Vector2(w - 1, h * 0.48), Vector2(1, h * 0.48), Vector2(1, kk)])
		if h * 0.48 > kk + 1.0: poly_g(ci, g, vgrad(g, 0.0, h * 0.48, TBTokens.BZ_GLOSS, TBTokens.with_a(TBTokens.BZ_GLOSS, 0.02)))
		RenderingServer.canvas_item_add_rect(ci, Rect2(kk + 1.0, 1.4, maxf(0.0, w - 2.0 * kk - 2.0), 1.0), TBTokens.with_a(Color.WHITE, 0.20 + 0.12 * hot))
	RenderingServer.canvas_item_add_rect(ci, Rect2(kk + 1.0, h - 2.6, maxf(0.0, w - 2.0 * kk - 2.0), 1.6), TBTokens.BZ_BEVEL)
	if sweep > 0.0 and sweep < 1.0:
		var sx: float = lerpf(-h, w + h * 0.5, sweep); var bw: float = h * 0.8
		var band := PackedVector2Array([Vector2(sx + h * 0.35, 0), Vector2(sx + h * 0.35 + bw, 0), Vector2(sx + bw, h), Vector2(sx, h)])
		for pg in Geometry2D.intersect_polygons(body, band): poly(ci, pg, TBTokens.with_a(Color.WHITE, 0.22 * sin(PI * sweep)))
	outline(ci, scoop(0, 0, w, h, k, 0.6), lo, 1.2)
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
	var k := 8.0
	draw_plate(ci, Rect2(r.position, Vector2(w, h)), k, true, TBTokens.BZ_HI if heat > 0.98 else Color.TRANSPARENT)
	shift(ci, r.position.round())
	var body := scoop(0, 0, w, h, k, 1.2)
	var spill := PackedVector2Array([Vector2(cw, 1.5), Vector2(minf(cw + 120.0, w - k), 1.5), Vector2(minf(cw + 120.0, w - k), h - 1.5), Vector2(cw, h - 1.5)])
	var sc: Color = TBTokens.with_a(en[1], 0.30 + 0.14 * heat); var s0: Color = TBTokens.with_a(en[1], 0.0)
	poly_g(ci, spill, PackedColorArray([sc, s0, s0, sc]))
	if heat > 0.0: poly(ci, body, TBTokens.with_a(TBTokens.BZ_ROW_HOT, TBTokens.BZ_ROW_HOT.a * heat))
	var c := Vector2(cw * 0.5, h * 0.5)
	for cap in Geometry2D.intersect_polygons(body, PackedVector2Array([Vector2(0, 0), Vector2(cw, 0), Vector2(cw, h), Vector2(0, h)])):
		poly_g(ci, cap, vgrad(cap, 0.0, h, (en[1] as Color).lerp(en[2], 0.10 + 0.18 * heat), en[0]))
		for i in 20:                                                                      # engraved rays, as on the head of a window
			var a: float = TAU * (float(i) + 0.5) / 20.0; var e := Vector2(cos(a), sin(a))
			for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([c + e * 17.0, c + e * 80.0]), cap):
				RenderingServer.canvas_item_add_line(ci, seg[0], seg[1], TBTokens.with_a(en[2], 0.16), 1.0, true)
	var gl := PackedVector2Array([Vector2(k, 1.6), Vector2(cw, 1.6), Vector2(cw, h * 0.46), Vector2(1.6, h * 0.46), Vector2(1.6, k)])
	poly_g(ci, gl, vgrad(gl, 0.0, h * 0.46, TBTokens.with_a(Color.WHITE, 0.15), TBTokens.with_a(Color.WHITE, 0.02)))
	RenderingServer.canvas_item_add_rect(ci, Rect2(cw + 1.0, 1.5, 3.0, h - 3.0), TBTokens.BZ_BEVEL)
	RenderingServer.canvas_item_add_rect(ci, Rect2(cw - 0.5, 1.0, 1.5, h - 2.0), TBTokens.c("brass").lerp(TBTokens.BZ_HI, heat))
	if shine > 0.0 and shine < 1.0:
		var sx: float = lerpf(-h * 1.6, w + h * 0.4, shine)
		for pg in Geometry2D.intersect_polygons(body, PackedVector2Array([Vector2(sx + h * 0.5, 0), Vector2(sx + h * 1.5, 0), Vector2(sx + h, h), Vector2(sx, h)])): poly(ci, pg, TBTokens.with_a(Color.WHITE, 0.20 * sin(PI * shine)))
	outline(ci, scoop(0, 0, w, h, k, 0.6), edge if edge.a > 0.0 else TBTokens.with_a(TBTokens.c("brass"), 0.70).lerp(TBTokens.BZ_HI, heat), 1.2)
	unshift(ci)

## the light on a row of a list: a wash that comes from the left, brighter when the row is the chosen one, and a brass bar that grows at its left edge. heat 0..1 = the pointer, on 0..1 = chosen
static func row_light(ci: RID, w: float, h: float, heat: float, on: float) -> void:
	if heat <= 0.0 and on <= 0.0: return
	var p := scoop(0, 0, w, h, 5.0)
	var c0: Color = TBTokens.with_a(TBTokens.BZ_BTN_HA, 0.40 * heat).lerp(TBTokens.with_a(TBTokens.BZ_BTN_HA, 0.85), on)
	var cols := PackedColorArray()
	for v in p: cols.append(TBTokens.with_a(c0, c0.a * lerpf(1.0, 0.28, clampf(v.x / maxf(w, 1.0), 0.0, 1.0))))
	poly_g(ci, p, cols)
	var bh: float = (h - 12.0) * maxf(on, 0.45 * heat)
	RenderingServer.canvas_item_add_rect(ci, Rect2(0.0, (h - bh) * 0.5, 3.0, bh), TBTokens.with_a(TBTokens.c("brass_lt"), maxf(on, heat)))
	if on > 0.0: outline(ci, scoop(0, 0, w, h, 5.0, 0.5), TBTokens.with_a(TBTokens.BZ_BRASS, 0.5 * on), 1.0)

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
	func _wrap_w() -> float: return 0.0 if text == "" else minf(140.0, TBKit.cinzel(700).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(fsz())).x + 36.0)
	## a word wider than the button is set smaller, never broken in the middle ("Reform / a")
	func _fit_word() -> void:
		if not _native or size.x < 40.0: return
		var f: Font = TBKit.cinzel(700); var z: int = roundi(fsz()); var room: float = size.x - 28.0
		for wd in text.split(" ", false): z = mini(z, TBTitleParts.fit(f, wd, z, room))
		if z != get_theme_font_size("font_size"): add_theme_font_size_override("font_size", maxi(z, 9))
	func _go_native() -> void:
		_native = true
		if not resized.is_connected(_fit_word): resized.connect(_fit_word); _fit_word.call_deferred()
		custom_minimum_size = Vector2(_wrap_w(), _h())
		var f: Font = TBKit.cinzel(700)
		add_theme_font_override("font", f); add_theme_font_size_override("font_size", roundi(fsz()))
		var tx: Color = _col(false)["tx"]
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: add_theme_color_override(fc, tx)
		add_theme_color_override("font_disabled_color", TBBz.dim(tx))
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
	func fsz() -> float: return TBKit.fsf((14.0 if not small else 13.0) if _ph() else (15.0 if not small else 13.5))
	func _h() -> float:
		var base: float = (30.0 if small else 34.0) if _ph() else (29.0 if small else 36.0)
		var want: float = maxf(base, ceilf(fsz() + (14.0 if small else 18.0)))
		return maxf(want, float(TBKit.touch()) if TBKit.touch_large else 0.0)
	func _items() -> Dictionary:
		var f: Font = TBKit.cinzel(700)
		var s: float = fsz()
		var d := {"font": f, "size": s, "sp": TBKit.trk(s, 0.01), "gap": 6.0 if small else 8.0, "padx": 13.0 if _ph() else (12.0 if small else 18.0)}
		d["tw"] = maxf(0.0, TBBz.tw(f, text, s, d["sp"]) - (float(d["sp"]) if text != "" else 0.0))          # the letter-space after the last letter is not ink: leave it out so the writing is centred by what you see
		d["icon"] = (glyph_px * (0.75 if small and glyph_px >= 16.0 else 1.0)) if glyph != "" else 0.0
		var sf: float = TBKit.fsf(12.0)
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
		if off: tx = TBBz.dim(tx)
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
		bl += clampf(roundf(h * 0.5 - (bl + cap.get_center().y)), -1.0, 1.0)
		TBBz.text(ci, f, Vector2(x, bl), text, d["size"], tx, d["sp"])
		x += float(d["tw"]) + float(d["gap"])
		if sub != "":
			var sf: float = TBKit.fsf(12.0)
			var af: Font = TBKit.alegreya(700)
			TBBz.text(ci, af, Vector2(x, roundf(TBBz.baseline(af, sf, 0, h))), sub, sf, TBTokens.with_a(tx, tx.a * 0.6))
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
static func brass_disc(ci: RID, c: Vector2, r: float, n: int = 48) -> void:
	var a: Color = TBTokens.BZ_PRI_A; var b: Color = TBTokens.BZ_PRI_B; var z: Color = TBTokens.BZ_BRASS_Z
	var pts := PackedVector2Array(); var cols := PackedColorArray(); var idx := PackedInt32Array()
	pts.append(c); cols.append(b)
	for i in n:
		var ang: float = TAU * i / n
		var p: Vector2 = c + Vector2(cos(ang), sin(ang)) * r
		var t: float = clampf(((p.x - (c.x - r)) + (p.y - (c.y - r))) / (4.0 * r), 0.0, 1.0)
		pts.append(p); cols.append(a.lerp(b, t * 2.0) if t < 0.5 else b.lerp(z, (t - 0.5) * 2.0))
	for i in n:
		idx.append(0); idx.append(1 + i); idx.append(1 + (i + 1) % n)
	RenderingServer.canvas_item_add_triangle_array(ci, idx, pts, cols)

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

## a well sunk into the lacquer: its ground is darker, the upper edge throws a shadow into it and the lower edge catches the light; k = the scoop of its corners
static func draw_well(ci: RID, w: float, h: float, fill: Color, line: Color, k: float = 6.0) -> void:
	if w < 3.0 or h < 3.0: return
	if TBTokens.is_hc():
		poly(ci, scoop(0, 0, w, h, k), TBTokens.c("paper_1")); outline(ci, scoop(0, 0, w, h, k, 1.0), line, 2.0)
		return
	var p := scoop(0, 0, w, h, k)
	poly_g(ci, p, vgrad(p, 0.0, h, fill, fill.lerp(TBTokens.BZ_BTN_B, 0.26)))
	var kk: float = minf(k, minf(w, h) * 0.5); var sh: float = minf(9.0, h * 0.4)
	if sh > 2.0:
		var s := PackedVector2Array([Vector2(kk, 0), Vector2(w - kk, 0), Vector2(w - kk, sh), Vector2(kk, sh)])
		poly_g(ci, s, vgrad(s, 0.0, sh, TBTokens.BZ_BEVEL, TBTokens.with_a(TBTokens.BZ_BEVEL, 0.0)))
	outline(ci, scoop(0, 0, w, h, k, 0.5), line, 1.0)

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
			TBBz.shift(ci, r.position + Vector2(2, 2))
			TBBz.draw_notch(ci, r.size.x - 4.0, r.size.y - 5.0, V.PRI, 0.0, 0.0, false, 5.0)
			TBBz.unshift(ci)

class CellLight extends StyleBox:                  # the light on an option under the pointer
	var a := 0.4
	func _init(alpha: float = 0.4) -> void:
		a = alpha; content_margin_left = 7.0; content_margin_right = 7.0; content_margin_top = 4.0; content_margin_bottom = 4.0
	func _draw(ci: RID, rect: Rect2) -> void:
		if a <= 0.0: return
		var p := TBBz.scoop(rect.position.x + 2.0, rect.position.y + 2.0, rect.end.x - 2.0, rect.end.y - 2.0, 5.0)
		TBBz.poly(ci, p, TBTokens.with_a(TBTokens.BZ_BTN_HA, a))

## one option of a segmented control. The chosen one stands on the brass plate the track draws; in high contrast it is a plate of its own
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
	var c0: Color = btn_colors_hc(v, false)["tx"] if hc else (btn_colors(v, 0.0)["tx"] if on else TBTokens.BZ_DIM)
	var c1: Color = btn_colors_hc(v, true)["tx"] if hc else (btn_colors(v, 1.0)["tx"] if on else TBTokens.BZ_WHITE)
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
	var on_paper := true
	func _init(t: String) -> void:
		text = t; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER; size_flags_horizontal = Control.SIZE_SHRINK_END
		custom_minimum_size = Vector2(maxf(22.0, ceilf(TBBz.tw(TBKit.cinzel(700), t, _z()) + 13.0)), maxf(22.0, ceilf(_z() + 9.0)))
	func _z() -> float: return TBKit.fsf(12.0)
	func _draw() -> void:
		TBBz.draw_key(get_canvas_item(), Rect2(Vector2.ZERO, size), text, _z())
static func draw_key(ci: RID, r: Rect2, t: String, z: float) -> void:
	var f: Font = TBKit.cinzel(700); var w: float = tw(f, t, z)
	var hc: bool = TBTokens.is_hc()
	var o := scoop(r.position.x, r.position.y, r.end.x, r.end.y - 2.0, 3.5, 0.5)
	if hc: outline(ci, o, TBTokens.c("ink_0"), 1.5)
	else:
		poly(ci, scoop(r.position.x, r.position.y + 2.0, r.end.x, r.end.y, 3.5), TBTokens.BZ_CAST)
		poly_g(ci, o, vgrad(o, r.position.y, r.size.y, TBTokens.BZ_BTN_A, TBTokens.BZ_BTN_B))
		outline(ci, o, TBTokens.with_a(TBTokens.BZ_SCROLL, 0.9), 1.0)
	text(ci, f, Vector2(r.position.x + (r.size.x - w) * 0.5, baseline(f, z, r.position.y, r.size.y - 2.0)), t, z, TBTokens.BZ_IVORY if not hc else TBTokens.c("ink_0"))
