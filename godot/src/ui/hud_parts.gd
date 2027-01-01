## HUD building blocks (design/ux/hud.md, art bible 3 / 7.5): flat chamfered plates, resource chips, dock buttons, the End Turn
## plate, the lens legend, tooltips. Everything is drawn with primitives from TBTokens colours; no textures, no ornament.
class_name TBHudParts
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const BZ = preload("res://src/ui/bezel.gd")

## player text scale (100 / 125 / 150 / 175 %): every HUD font size goes through fs()
static var text_scale: float = 1.0
## Age-of-Civilizations HUD scale: every AoC part is designed in 1080p pixels ("R" units) and multiplied by u (set by the HUD layout, text scale included)
static var u: float = 0.667
static func R(px: float) -> float: return px * u
## a font size for an AoC part: R units through u, never below the 12 px caption floor
static func fr(px: float) -> int: return maxi(12, int(round(px * u)))
## panel opacity floor (88 - 100 %), the alpha of bar / rail / chip grounds
static var opacity: float = 0.86

## a font size through the text scale; never below the 12 px caption floor (A11Y-TXT-002)
static func fs(px: float) -> int: return maxi(12, int(round(px * text_scale)))
static func tk(token: String) -> Color: return TBTokens.c(token)

# ---- Bezel demo type. Sizes are the demo's design units (a unit is not a screen pixel, so no 12 px floor), CSS-style letter spacing, Cinzel / Alegreya / JetBrains Mono.
static var _fv: Dictionary = {}
## light text on a dark ground looks heavier in a browser (gamma / stem darkening) than FreeType draws it: a touch of embolden closes the gap
const EMBOLDEN := 0.12
## a demo font size through the player's text scale
static func fu(px: float) -> int: return maxi(6, int(px * text_scale + 0.4999))        # 10.5 -> 10: a half unit rounds down (a browser sets 10.5 px type a little narrower than 11)
## labels: the sans, bold or medium
static func fcz(heavy: bool = true) -> Font: return K.cinzel(700 if heavy else 500)
static func fal(w: int = 700, italic: bool = false) -> Font: return K.alegreya(w, italic)
static func fmono() -> Font:
	if not _fv.has("mono"): _fv["mono"] = K._font("jetbrains-mono-latin-400-normal", ["jetbrains-mono-cyrillic-400-normal"])
	return _fv["mono"]
## width of `s` with CSS letter-spacing `ls` px (it trails the last glyph too, as CSS does)
static func twl(font: Font, s: String, size: int, ls: float = 0.0) -> float:
	if ls == 0.0: return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var w: float = 0.0
	for i in s.length(): w += font.get_char_size(s.unicode_at(i), size).x + ls
	return w
## text on a baseline; align 0 left / 1 centre / 2 right of x. `halo` > 0 draws a dark outline of that radius under it (paint-order: stroke). Returns the width.
static func txtl(ci: CanvasItem, font: Font, x: float, base: float, s: String, size: int, col: Color, ls: float = 0.0, align: int = 0, halo: float = 0.0, halo_col: Color = Color.TRANSPARENT) -> float:
	var w: float = twl(font, s, size, ls)
	var x0: float = x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0))
	if halo <= 0.0 and TBTokens.is_hc(): halo = 1.6                                   # high contrast: the HUD's words sit on whatever map lies under them, so they carry a dark edge
	if halo > 0.0:
		var hc: Color = halo_col if halo_col.a > 0.0 else TBTokens.HALO
		if ls == 0.0: ci.draw_string_outline(font, Vector2(x0, base), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(ceil(halo * 2.0)), hc)
		else:
			var hx: float = x0
			for i in s.length():
				ci.draw_char_outline(font, Vector2(hx, base), s[i], size, int(ceil(halo * 2.0)), hc)
				hx += font.get_char_size(s.unicode_at(i), size).x + ls
	if ls == 0.0:
		ci.draw_string(font, Vector2(x0, base), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	else:
		var cx: float = x0
		for i in s.length():
			ci.draw_char(font, Vector2(cx, base), s[i], size, col)
			cx += font.get_char_size(s.unicode_at(i), size).x + ls
	return w
## the rail labels' text-shadow: 0 0 3px / 7px / 12px of the ground colour, as three growing dark outlines under the text
static func glow_text(ci: CanvasItem, font: Font, x: float, base: float, s: String, size: int, col: Color, ls: float = 0.0) -> void:
	var gc: Color = TBTokens.BZ_HALO
	var boost: float = 2.4 if TBTokens.is_hc() else 1.0                              # high contrast: the map may be pale under the words
	for pass_ in [[6, 0.16], [3, 0.30], [1, 0.55]]:
		var hx: float = x
		for i in s.length():
			ci.draw_char_outline(font, Vector2(hx, base), s[i], size, int(pass_[0]), Color(gc.r, gc.g, gc.b, minf(1.0, float(pass_[1]) * boost)))
			hx += font.get_char_size(s.unicode_at(i), size).x + ls
	txtl(ci, font, x, base, s, size, col, ls)
## keyboard focus on a rectangular demo control: `outline: 2px solid var(--hi)` (the caller grows the rect by the 3 unit offset)
## focus frame of a round control: a circle, never a square round it
static func focus_circle(ci: CanvasItem, c: Vector2, rad: float) -> void:
	if not TBFrame.kbd_nav: return
	ci.draw_arc(c, rad, 0.0, TAU, 48, tk("bar_0"), 4.0, true)
	ci.draw_arc(c, rad, 0.0, TAU, 48, tk("brass_lt"), 2.0, true)
static func focus_box(ci: CanvasItem, r: Rect2) -> void:
	if not TBFrame.kbd_nav: return
	ci.draw_rect(r, tk("brass_lt"), false, 2.0)
## a kit setting read defensively (the kit may not define it yet): TBKit.get-style access on the script
static func kit(setting: String, fallback: Variant) -> Variant:
	var sc: Script = K
	var v: Variant = sc.get(setting)
	return fallback if v == null else v
## pull the player's settings from the kit: text scale (100 / 125 / 150 / 200 %), called before every build / layout
static func sync_settings() -> void:
	text_scale = clampf(float(kit("text_scale", 1.0)), 1.0, 2.0)
## minimum hit area in logical px: 48 always, 56 with "large targets" (A11Y-TCH-001; never gated on the platform)
static func touch() -> float:
	return 56.0 if (bool(kit("large_targets", false)) or bool(kit("touch_large", false))) else 48.0
## on a phone the desktop layout's units are physically small (a 1000 unit stage on ~1000 px): the invisible hit area grows to ~7 mm (set by main from the screen's dpi and the pixels per unit;
## 0 = no growth, desktop), but never beyond 1.5 x the visible control so neighbours keep their own taps
static var touch_phys: float = 0.0
## colour with another alpha
static func al(c: Color, alpha: float) -> Color:
	c.a = alpha
	return c
## true when the player asked for reduced motion (A11Y-MOT-001) or TB_NOANIM is set (tests): every HUD tween, roll and pulse checks this
static func reduced_motion() -> bool: return bool(kit("reduce_motion", false)) or not TBMapView.animate

static var _f_body: Font
static var _f_body_b: Font
static var _f_for: int = -1
## Alegreya's word space is ~3 px at 12-14 px, which reads as no space on a dark ground: widen it by 2 (the sans needs none)
static func _fonts() -> void:
	var k: int = 1 if K.serif else 0
	if _f_for == k and _f_body != null: return
	_f_for = k
	var v := FontVariation.new(); v.base_font = K.body(); v.spacing_space = 2 if K.serif else 0; v.opentype_features = {"tnum": 1}; _f_body = v
	var vb := FontVariation.new(); vb.base_font = K.body_b(); vb.spacing_space = 2 if K.serif else 0; vb.opentype_features = {"tnum": 1}; _f_body_b = vb
static func body() -> Font:
	_fonts()
	return _f_body
static func body_i() -> Font: return K.body_i()
static func body_b() -> Font:
	_fonts()
	return _f_body_b


# ---------------------------------------------------------------- drawing helpers
## rectangle with every corner cut by `cut` px (the interface's one shape)
static func chamfer(r: Rect2, cut: float) -> PackedVector2Array:
	if TBFrame.bezel and cut > 0.0: cut = 5.0 if cut <= 3.0 else (6.0 if cut <= 6.0 else cut)
	var x0: float = r.position.x; var y0: float = r.position.y; var x1: float = r.end.x; var y1: float = r.end.y
	cut = clampf(cut, 0.0, maxf(0.0, minf(r.size.x, r.size.y) * 0.5 - 0.01))
	if cut < 0.5: return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	return TBBz.scoop(x0, y0, x1, y1, cut)

## flat plate: fill, optional 1-px border, optional bar on the left edge
static func plate(ci: CanvasItem, r: Rect2, fill: Color, border: Color = Color.TRANSPARENT, cut: float = 2.0, bar: Color = Color.TRANSPARENT, bar_w: float = 0.0, border_w: float = 1.0) -> void:
	if r.size.x < 1.0 or r.size.y < 1.0: return
	ci.draw_colored_polygon(chamfer(r, cut), fill)
	if border.a > 0.0:
		var line: PackedVector2Array = chamfer(r.grow(-border_w * 0.5), maxf(0.0, cut - border_w * 0.3))
		line.append(line[0])
		ci.draw_polyline(line, border, border_w, true)
	if bar_w > 0.0 and bar.a > 0.0:
		ci.draw_rect(Rect2(r.position.x, r.position.y + cut, bar_w, r.size.y - cut * 2.0), bar)

static func base(font: Font, size: int, cy: float) -> float:
	return cy + (font.get_ascent(size) - font.get_descent(size)) * 0.5

static func tw(font: Font, s: String, size: int) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## draw text at a baseline position, return its width
static func txt(ci: CanvasItem, font: Font, pos: Vector2, s: String, size: int, col: Color, max_w: float = -1.0) -> float:
	ci.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, max_w, size, col, TextServer.JUSTIFICATION_NONE)
	return tw(font, s, size) if max_w < 0.0 else minf(tw(font, s, size), max_w)


## one line that fits max_w: trailing "…" when it does not
static func fit(font: Font, s: String, size: int, max_w: float) -> String:
	if tw(font, s, size) <= max_w: return s
	var t := s
	while t.length() > 1 and tw(font, t + "…", size) > max_w: t = t.left(t.length() - 1)
	return t.strip_edges() + "…"

static func tri(ci: CanvasItem, c: Vector2, s: float, col: Color, up: bool = true, filled: bool = true, w: float = 1.5) -> void:
	var h: float = s * 0.5
	var d: float = -1.0 if up else 1.0
	var pts := PackedVector2Array([c + Vector2(0, d * h), c + Vector2(h * 0.95, -d * h * 0.8), c + Vector2(-h * 0.95, -d * h * 0.8)])
	if filled:
		ci.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, col, w, true)

static func diamond(ci: CanvasItem, c: Vector2, s: float, col: Color, filled: bool = true, w: float = 1.5) -> void:
	var h: float = s * 0.5
	var pts := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0)])
	if filled:
		ci.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, col, w, true)

static func tick(ci: CanvasItem, c: Vector2, s: float, col: Color, w: float = 2.0) -> void:
	var h: float = s * 0.5
	ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.8, 0.0), c + Vector2(-h * 0.2, h * 0.6), c + Vector2(h * 0.85, -h * 0.6)]), col, w, true)


static func chev(ci: CanvasItem, c: Vector2, s: float, col: Color, w: float = 2.0) -> void:
	var h: float = s * 0.5
	ci.draw_polyline(PackedVector2Array([c + Vector2(-h * 0.5, -h), c + Vector2(h * 0.5, 0.0), c + Vector2(-h * 0.5, h)]), col, w, true)

## hot-seat seat shapes: P1 square, P2 triangle, P3 circle, P4 diamond (never colour alone)
static func seat_shape(ci: CanvasItem, c: Vector2, s: float, idx: int, col: Color, filled: bool = true) -> void:
	match idx % 4:
		0:
			if filled: ci.draw_rect(Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), col)
			else: ci.draw_rect(Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), col, false, 1.5)
		1: tri(ci, c, s + 2.0, col, true, filled)
		2:
			if filled: ci.draw_circle(c, s * 0.5, col)
			else: ci.draw_arc(c, s * 0.5, 0.0, TAU, 20, col, 1.5, true)
		_: diamond(ci, c, s + 2.0, col, filled)

## TBGlyph plus the two bar-only icons ("menu" three lines, "dots" three dots)
static func icon(ci: CanvasItem, glyph: String, c: Vector2, px: float, col: Color, w: float) -> void:
	match glyph:
		"menu":
			for i in 3: ci.draw_line(c + Vector2(-px * 0.38, (i - 1) * px * 0.28), c + Vector2(px * 0.38, (i - 1) * px * 0.28), col, w)
		"dots":
			for i in 3: ci.draw_circle(c + Vector2((i - 1) * px * 0.32, 0), px * 0.09 + (0.6 if w > 2.0 else 0.0), col)
		_: TBGlyph.draw(ci, glyph, c, px, col, w)

static func focus_ring(ci: CanvasItem, r: Rect2) -> void:
	if not TBFrame.kbd_nav: return                   # a mouse click leaves no focus frame behind (the demo has none); keyboard / pad navigation shows it
	ci.draw_rect(r.grow(1.0), tk("bar_0"), false, 1.0)
	ci.draw_rect(r.grow(-1.0), tk("cream"), false, 2.0)

## lens id -> icon (TBGlyph is the only icon source)
static func lens_glyph(lens: String) -> String:
	match lens:
		"political": return "flag"
		"diplomatic": return "dove"
		"routes": return "routes"
		"economic": return "coins"
		"military": return "swords"
		"wars": return "skull"
		"stability": return "scales"
		"population": return "men"
		"growth": return "men"
		"levy": return "swords"
		"burden": return "swords"
		"institutions": return "annals"
		"buildings": return "develop"
		"governments": return "crown"
		"terrain": return "globe"
	return "globe"


# ---------------------------------------------------------------- styleboxes and small widgets
## a StyleBox drawing the flat plate (popovers, tooltips, toast rows, buttons)
class PlateBox extends StyleBox:
	var fill: Color = Color.TRANSPARENT
	var border: Color = Color.TRANSPARENT
	var cut: float = 4.0
	var bar: Color = Color.TRANSPARENT
	var bar_w: float = 0.0
	var elevation: int = 0               # 0 none, 1 one hard shadow 3 px down
	var border_w: float = 1.0
	func setup(f: Color, b: Color, c: float, pad_x: float, pad_y: float) -> PlateBox:
		fill = f; border = b; cut = c
		set_content_margin(SIDE_LEFT, pad_x); set_content_margin(SIDE_RIGHT, pad_x)
		set_content_margin(SIDE_TOP, pad_y); set_content_margin(SIDE_BOTTOM, pad_y)
		return self
	func _draw(ci: RID, r: Rect2) -> void:
		var body: Rect2 = Rect2(r.position, r.size - Vector2(0, 3.0 if elevation > 0 else 0.0))
		if body.size.x < 1.0 or body.size.y < 1.0: return
		if elevation > 0:
			RenderingServer.canvas_item_add_polygon(ci, TBHudParts.chamfer(Rect2(body.position + Vector2(0, 3.0), body.size), cut), PackedColorArray([TBHudParts.al(TBHudParts.tk("bar_0"), 0.26)]))
		RenderingServer.canvas_item_add_polygon(ci, TBHudParts.chamfer(body, cut), PackedColorArray([fill]))
		if border.a > 0.0:
			var line: PackedVector2Array = TBHudParts.chamfer(body.grow(-0.5), maxf(0.0, cut - 0.3))
			line.append(line[0])
			RenderingServer.canvas_item_add_polyline(ci, line, PackedColorArray([border]), border_w, true)
		if bar_w > 0.0 and bar.a > 0.0:
			RenderingServer.canvas_item_add_rect(ci, Rect2(body.position.x, body.position.y + cut, bar_w, body.size.y - cut * 2.0), bar)

## the demo's `plate()` (bezel_kit.js + bezel.css .pw/.plate/.pin): a drop shadow (0 14 22 black 60 %), a notched #7F6A33 hairline plate, a #1d1812 -> #13100c face with a
## 3 unit darker frame and a faint brass line 1 unit inside it. Tooltips, popovers and the gear menu.
class DemoBox extends StyleBox:
	var cut: float = 6.0
	var shadow: bool = true
	func setup(c: float, pad_x: float, pad_y_top: float, pad_y_bottom: float) -> DemoBox:
		cut = c
		set_content_margin(SIDE_LEFT, pad_x); set_content_margin(SIDE_RIGHT, pad_x)
		set_content_margin(SIDE_TOP, pad_y_top); set_content_margin(SIDE_BOTTOM, pad_y_bottom)
		return self
	func _draw(ci: RID, r: Rect2) -> void:
		if r.size.x < 4.0 or r.size.y < 4.0: return
		if not TBTokens.is_hc(): TBBz.draw_plate(ci, r, cut + 1.0, shadow); return
		if shadow:
			var n: int = 10
			for i in n:
				var g: float = 22.0 * 0.9 * (2.0 * float(i) / (n - 1) - 1.0) * 0.5
				RenderingServer.canvas_item_add_polygon(ci, TBBezel.notch(Rect2(r.position + Vector2(0, 14.0), r.size).grow(g), maxf(0.0, cut + g * 0.4)), PackedColorArray([TBTokens.with_a(Color.BLACK, 0.6 / n)]))
		var lo: Color = TBBezel.BRASS_LO if not TBTokens.is_hc() else TBTokens.c("rule_dark")
		RenderingServer.canvas_item_add_polygon(ci, TBBezel.notch(r, cut), PackedColorArray([lo]))
		var inner: Rect2 = r.grow(-1.0)
		var pts: PackedVector2Array = TBBezel.notch(inner, cut - 1.0)
		var cols := PackedColorArray()
		var ca: Color = TBTokens.BZ_PL_A if not TBTokens.is_hc() else TBTokens.c("bar_1")
		var cb: Color = TBTokens.BZ_PL_B if not TBTokens.is_hc() else TBTokens.c("bar_0")
		for q in pts: cols.append(ca.lerp(cb, clampf((q.y - inner.position.y) / maxf(1.0, inner.size.y), 0.0, 1.0)))
		RenderingServer.canvas_item_add_polygon(ci, pts, cols)
		var frame: PackedVector2Array = TBBezel.notch(inner.grow(-1.5), maxf(0.0, cut - 1.0 - 0.9))
		frame.append(frame[0])
		RenderingServer.canvas_item_add_polyline(ci, frame, PackedColorArray([cb]), 3.0, true)
		var hair: PackedVector2Array = TBBezel.notch(inner.grow(-3.5), maxf(0.0, cut - 1.0 - 2.1))
		hair.append(hair[0])
		RenderingServer.canvas_item_add_polyline(ci, hair, PackedColorArray([TBTokens.with_a(TBBezel.BRASS, 0.22)]), 1.0, true)

## the demo's plate as a popover / tooltip box
static func bar_box(pad_x: float = 12.0, pad_y: float = 8.0, cut: float = 6.0, elevated: bool = false) -> DemoBox:
	var b: DemoBox = DemoBox.new().setup(maxf(cut, 6.0), pad_x, pad_y, pad_y)
	b.shadow = elevated
	return b


## the demo's `.bt` button: a notched plate, Cinzel caps 11.5 letter-spaced .16em, 32 high. kind "primary" (brass face), "danger" (rust), anything else the dark plate with brass text
static func btn(text: String, kind: String, cb: Callable, dark: bool = true, px: int = 14) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 32)
	var fill: Color; var fill_h: Color; var edge: Color; var edge_h: Color; var ink: Color; var ink_h: Color
	if kind == "primary":
		fill = Color(TBTokens.BZ_G_A.lerp(TBTokens.BZ_G_B, 0.5)); fill_h = fill.lightened(0.08); edge = TBTokens.BZ_G_B; edge_h = TBTokens.BZ_HI; ink = tk("on_act"); ink_h = ink
	elif kind == "danger":
		fill = tk("wax_hover"); fill_h = tk("wax_hover").lightened(0.08); edge = tk("wax"); edge_h = tk("wax_rim"); ink = tk("on_wax"); ink_h = Color.WHITE
	else:
		fill = tk("bar_1"); fill_h = tk("bar_2"); edge = TBBezel.BRASS_LO; edge_h = TBBezel.BRASS; ink = tk("brass_lt"); ink_h = Color.WHITE
	if TBTokens.is_hc():
		edge = tk("rule_dark"); edge_h = tk("brass_lt"); ink = tk("cream") if kind != "primary" else tk("on_act"); ink_h = ink
	b.add_theme_stylebox_override("normal", PlateBox.new().setup(fill, edge, 6.0, 14, 6))
	b.add_theme_stylebox_override("hover", PlateBox.new().setup(fill_h, edge_h, 6.0, 14, 6))
	b.add_theme_stylebox_override("pressed", PlateBox.new().setup(fill.darkened(0.15), edge_h, 6.0, 14, 6))
	b.add_theme_stylebox_override("disabled", PlateBox.new().setup(al(fill, 0.5), edge, 6.0, 14, 6))
	b.add_theme_stylebox_override("focus", PlateBox.new().setup(Color.TRANSPARENT, tk("brass_lt"), 6.0, 14, 6))
	for k in ["font_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_hover_color", ink_h)
	var f := FontVariation.new(); f.base_font = fcz(true); f.spacing_glyph = 2; f.variation_embolden = EMBOLDEN
	b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", fu(11.5))
	if cb.is_valid(): b.pressed.connect(cb)
	return b

## tooltip / pinned popover content (the demo's #tip): the plate, a title (Cinzel 700 12.5, caps, --hi), a headline (Alegreya 15.5, --dim), figure rows (label ..... value, 14.5)
## and a key hint in JetBrains Mono 10.5. rows: [[label, value, tone]]; tone: "" | "pos" | "neg" | "sum" (a total: a rule above it)
## `.spark`: the last values as a brass polyline with a pale dot on the newest, 170 x 34
class Spark extends Control:
	var vals: Array = []
	func _init(v: Array) -> void:
		vals = v; custom_minimum_size = Vector2(170, 34); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if vals.size() < 2: return
		var mn: float = vals.min(); var mx: float = vals.max()
		var pts := PackedVector2Array()
		for i in vals.size():
			pts.append(Vector2(i * 170.0 / (vals.size() - 1), 34.0 - 3.0 - (float(vals[i]) - mn) / maxf(mx - mn, 1.0) * 28.0))
		draw_polyline(pts, TBTokens.BZ_BRASS, 1.6, true)
		draw_circle(pts[pts.size() - 1], 3.0, TBTokens.MAP_HI)

## `lead`: [[text, kind], ...] one line, kind big (Alegreya 700 20 ivory) | dim | pos | neg; `spark`: last values for the sparkline
static func tip_box(title: String, body: String, max_w: float = 320.0, rows: Array = [], hint: String = "", lead: Array = [], spark: Array = []) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_theme_stylebox_override("panel", DemoBox.new().setup(6.0, 15.0, 12.0, 11.0))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	var width: float = clampf(max_w, 190.0, 330.0 - 30.0)
	if max_w <= 190.0 and body != "":                                  # `#tip`: as wide as the text wants, 190 to 300 (the demo shrink-wraps)
		width = clampf(ceilf(fal(400).get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, fu(15.5)).x), 190.0, 300.0)
	var dim: Color = TBTokens.BZ_DIM if not TBTokens.is_hc() else tk("smoke")
	if title != "":
		var t := Label.new(); t.text = (title); t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_theme_font_override("font", K.titling(700)); t.add_theme_font_size_override("font_size", fu(17.0)); t.add_theme_color_override("font_color", tk("brass_lt"))
		if hint != "" and hint.length() <= 3:                               # the key that does the same: a key cap at the end of the title's line, not a line of its own
			var th := HBoxContainer.new(); th.add_theme_constant_override("separation", 12); th.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th.add_child(t); var kc := TBBz.KeyCap.new(hint); kc.on_paper = false; kc.size_flags_vertical = Control.SIZE_SHRINK_CENTER; th.add_child(kc); v.add_child(th); hint = ""
		else: v.add_child(t)
		if body != "" or not rows.is_empty() or not lead.is_empty(): v.add_child(TBBzParts.FadeRule.new(4.0))
	if not lead.is_empty():
		var lh := HBoxContainer.new(); lh.add_theme_constant_override("separation", 0); lh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for it in lead:
			var ll := Label.new(); ll.text = String(it[0]); ll.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var kind: String = String(it[1])
			ll.add_theme_font_override("font", fal(700 if kind != "dim" else 400)); ll.add_theme_font_size_override("font_size", fu(20.0 if kind == "big" else 15.5))
			ll.add_theme_color_override("font_color", tk("cream") if kind == "big" else (TBTokens.BZ_GOOD if kind == "pos" else (TBTokens.BZ_BAD_TXT if kind == "neg" else dim)))
			ll.size_flags_vertical = Control.SIZE_SHRINK_END
			lh.add_child(ll)
		var lm0 := MarginContainer.new(); lm0.add_theme_constant_override("margin_top", 5); lm0.mouse_filter = Control.MOUSE_FILTER_IGNORE; lm0.add_child(lh)
		v.add_child(lm0)
	if body != "":
		var b := Label.new(); b.text = body; b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_theme_font_override("font", fal(400)); b.add_theme_font_size_override("font_size", fu(15.5)); b.add_theme_color_override("font_color", dim)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(width, 0)
		var bm := MarginContainer.new(); bm.add_theme_constant_override("margin_top", 5); bm.mouse_filter = Control.MOUSE_FILTER_IGNORE; bm.add_child(b)
		v.add_child(bm)
	if not rows.is_empty():
		var g := VBoxContainer.new(); g.add_theme_constant_override("separation", 0); g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.custom_minimum_size = Vector2(width, 0)
		for r in rows:
			var tone: String = String(r[2]) if r.size() > 2 else ""
			var line := HBoxContainer.new(); line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var l := Label.new(); l.text = String(r[0]); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_theme_font_override("font", fal(400)); l.add_theme_font_size_override("font_size", fu(14.5)); l.add_theme_color_override("font_color", tk("cream") if tone == "sum" else dim)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = maxf(40.0, width - 30.0)        # a long line wraps inside the tip (at the tip's own width, so its height is right from the start)
			var vl := Label.new(); vl.text = String(r[1]); vl.mouse_filter = Control.MOUSE_FILTER_IGNORE; vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			vl.add_theme_font_override("font", fal(700)); vl.add_theme_font_size_override("font_size", fu(14.5))
			var vt: String = String(r[1]); var sgn: String = vt.left(1)               # the demo's rows(): a leading + is green, a leading − red, the rest cream
			vl.add_theme_color_override("font_color", TBTokens.BZ_GOOD if (tone == "pos" or sgn == "+") else (TBTokens.BZ_BAD_TXT if (tone == "neg" or sgn == "−") else tk("cream")))
			if tone == "sum":
				var rule := ColorRect.new(); rule.color = TBTokens.BZ_RULER; rule.custom_minimum_size = Vector2(0, 1); rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
				g.add_child(rule)
			var lm := MarginContainer.new(); lm.add_theme_constant_override("margin_top", 2); lm.add_theme_constant_override("margin_bottom", 2); lm.add_theme_constant_override("margin_right", 0); lm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(l); line.add_child(vl)
			lm.add_child(line); g.add_child(lm)
		var gm := MarginContainer.new(); gm.add_theme_constant_override("margin_top", 6); gm.mouse_filter = Control.MOUSE_FILTER_IGNORE; gm.add_child(g)
		v.add_child(gm)
	if spark.size() >= 2:
		var sm := MarginContainer.new(); sm.add_theme_constant_override("margin_top", 8); sm.mouse_filter = Control.MOUSE_FILTER_IGNORE; sm.add_child(Spark.new(spark)); v.add_child(sm)
		var cap := Label.new(); cap.text = TBI18n.T("tk_last8"); cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.add_theme_font_override("font", fcz(false)); cap.add_theme_font_size_override("font_size", fu(9.5)); cap.add_theme_color_override("font_color", TBTokens.BZ_DIM2)
		v.add_child(cap)
	if hint != "":
		var h := Label.new(); h.text = hint; h.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_theme_font_override("font", fmono()); h.add_theme_font_size_override("font_size", fu(10.5)); h.add_theme_color_override("font_color", TBTokens.BZ_DIM2 if not TBTokens.is_hc() else tk("smoke"))
		h.custom_minimum_size = Vector2(width, 0)
		var hm := MarginContainer.new(); hm.add_theme_constant_override("margin_top", 7); hm.mouse_filter = Control.MOUSE_FILTER_IGNORE; hm.add_child(h)
		v.add_child(hm)
	return pc

## the small point of a tooltip's plate that says what it is about: at x along the upper edge (up) or the lower one
static func pointer(c: Control, x: float, up: bool) -> void:
	if x < 16.0 or x > c.size.x - 16.0: return
	c.draw.connect(func():
		var y: float = 0.6 if up else c.size.y - 0.6
		var d: float = -8.0 if up else 8.0
		var fill: Color = (TBTokens.BZ_PLATE_TOP if up else TBTokens.BZ_PLATE_BOT) if not TBTokens.is_hc() else TBTokens.c("bar_0")
		var a := Vector2(x - 9.0, y); var b := Vector2(x, y + d); var e := Vector2(x + 9.0, y)
		c.draw_colored_polygon(PackedVector2Array([a + Vector2(0.6, -d * 0.12), b, e + Vector2(-0.6, -d * 0.12)]), fill)
		c.draw_polyline(PackedVector2Array([a, b, e]), TBTokens.with_a(TBTokens.c("brass"), 0.75) if not TBTokens.is_hc() else TBTokens.c("rule_dark"), 1.2, true))

# ---------------------------------------------------------------- interactive base
## a drawn control with hover / press / long-press / keyboard activation and tooltip hooks
class Hit extends Control:
	signal pressed
	signal tip_on
	signal tip_off
	var hover: bool = false
	var down: bool = false
	var a11y: String = ""
	var press_to: float = 0.955          # how far it gives under the finger (1 = not at all: the End Turn dial)
	func heat() -> float: return TBLife.follow(self, "hot", hover or (has_focus() and TBFrame.kbd_nav))
	var _long: bool = false
	var _gen: int = 0
	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func set_a11y(name: String) -> void:
		a11y = name; set_meta("a11y", name)
	## the hit area is at least 48 x 48 (56 with large targets) around the visual, on both axes (A11Y-TCH-001)
	func hit_rect() -> Rect2:
		var t: float = TBHudParts.touch()
		var tx: float = t; var ty: float = t
		if TBHudParts.touch_phys > t:                                                      # per axis, never beyond 1.5 x the visible control (the rail's buttons are 78 apart)
			tx = minf(TBHudParts.touch_phys, maxf(t, size.x * 1.5)); ty = minf(TBHudParts.touch_phys, maxf(t, size.y * 1.5))
		var ex := Vector2(maxf(2.0, (tx - size.x) * 0.5), maxf(2.0, (ty - size.y) * 0.5))
		return Rect2(-ex, size + ex * 2.0)
	func _has_point(p: Vector2) -> bool:
		return hit_rect().has_point(p)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if (e as InputEventMouseButton).pressed:
				down = true; _long = false; queue_redraw(); accept_event(); TBLife.press(self, true, press_to)
				_gen += 1; _arm(_gen)
			else:
				var was: bool = down
				down = false; queue_redraw(); TBLife.press(self, false)
				if was and not _long and hit_rect().has_point((e as InputEventMouseButton).position):
					tip_off.emit(); pressed.emit()
				accept_event()
		elif e.is_action_pressed("ui_accept"):
			pressed.emit(); accept_event()
	func _arm(g: int) -> void:
		await get_tree().create_timer(0.45).timeout
		if is_instance_valid(self) and down and g == _gen:
			_long = true; tip_on.emit()
	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER:
			hover = true; queue_redraw(); _gen += 1; _hover_tip(_gen)
		elif what == NOTIFICATION_MOUSE_EXIT:
			hover = false; down = false; queue_redraw(); _gen += 1; tip_off.emit(); TBLife.press(self, false)
		elif what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
			queue_redraw()
	func _hover_tip(g: int) -> void:
		await get_tree().create_timer(0.35).timeout
		if is_instance_valid(self) and hover and g == _gen and not down: tip_on.emit()

# ---------------------------------------------------------------- AoC drawing helpers
static var _sb: Dictionary = {}
static var _nb: Dictionary = {}
## Bezel mode: every rounded box becomes a notched plate (radius -> notch size)
static func _nbox(fill: Color, edge: Color, radius: float, bw: int) -> PlateBox:
	fill.a = snappedf(fill.a, 0.05); edge.a = snappedf(edge.a, 0.05)
	var key := "%s%s%d%d%d" % [fill.to_html(true), edge.to_html(true), int(radius), bw, TBTokens.sig()]
	if _nb.has(key): return _nb[key]
	if _nb.size() > 400: _nb.clear()
	var cut: float = 0.0 if radius <= 4.0 else (3.0 if radius <= 7.0 else (6.0 if radius <= 12.0 else (9.0 if radius < 16.0 else 12.0)))
	var b: PlateBox = PlateBox.new().setup(fill, edge, cut, 0, 0)
	b.border_w = float(maxi(bw, 1))
	_nb[key] = b
	return b
## cached StyleBoxFlat: fill, 1-px edge, corner radius
static func sbox(fill: Color, edge: Color, radius: float, bw: int = 1) -> StyleBox:
	if TBFrame.bezel: return _nbox(fill, edge, radius, bw)
	fill.a = snappedf(fill.a, 0.05); edge.a = snappedf(edge.a, 0.05)               # fading callers do not mint a new box every frame
	var key := "%s%s%d%d%d" % [fill.to_html(true), edge.to_html(true), int(radius), bw, TBTokens.sig()]
	if _sb.has(key): return _sb[key]
	if _sb.size() > 400: _sb.clear()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill; sb.border_color = edge
	sb.set_border_width_all(bw if edge.a > 0.0 else 0)
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true; sb.anti_aliasing_size = 0.8
	_sb[key] = sb
	return sb

# ---------------------------------------------------------------- Atlas Ledger primitives
static func sel_fill() -> Color: return TBTokens.INK_500 if not TBTokens.is_hc() else tk("bar_2")
## a thin card: ink-800, hairline, radius 16 (panels) / 10 (small cards) / pill
static func card_box(radius: float = 16.0, fill_a: float = 0.97) -> StyleBox:
	return sbox(al(tk("bar_0"), fill_a), tk("rule"), radius, 1)

# ---------------------------------------------------------------- the hero line
## a margin of the sheet: the world lies between two of them, as a chart lies between its margins. A plain band across the whole window whose inner edge is the graduated limb
## (TBBz.limb); `bottom` = the lower one (its limb is its upper edge). `mark` = where the brass pointer stands on the limb, in the band's units (the year on the top one).
class HeroPlate extends Control:
	const LIP := 9.0                     # how far a step stands out of the band
	var bottom := false
	var mark := Vector2.ZERO
	var steps: Array = []                # parts of the band that stand out towards the map (Vector2: from x, to x): the nation, the calendar, the maps to choose from
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	func set_mark(a: float, b: float) -> void:
		var v := Vector2(roundf(a), roundf(b))
		if v != mark: mark = v; queue_redraw()
	func set_steps(a: Array) -> void:
		if a != steps: steps = a; queue_redraw()
	## the edge towards the map, from left to right; every step goes back into the band through a hollow corner, as the windows have them
	func _edge() -> PackedVector2Array:
		var y: float = 0.0 if bottom else size.y; var s: float = -1.0 if bottom else 1.0; var out := PackedVector2Array(); var w: float = size.x
		out.append(Vector2(0, y + (s * LIP if not steps.is_empty() and steps[0].x <= 0.0 else 0.0)))
		for st in steps:
			if st.x > 0.0:
				for i in 7: var t: float = PI * 0.5 * i / 6.0; out.append(Vector2(st.x + sin(t) * LIP, y + s * LIP - s * cos(t) * LIP))
			if st.y < w:
				for i in 7: var t: float = PI * 0.5 * i / 6.0; out.append(Vector2(st.y - cos(t) * LIP, y + s * LIP - s * sin(t) * LIP))
		out.append(Vector2(w, y + (s * LIP if not steps.is_empty() and steps[-1].y >= w else 0.0)))
		return out
	static func _moved(p: PackedVector2Array, dy: float) -> PackedVector2Array:
		var o := PackedVector2Array(); for q in p: o.append(q + Vector2(0, dy))
		return o
	func _draw() -> void:
		var ci := get_canvas_item(); var w: float = size.x; var h: float = size.y
		if w < 20.0 or h < 12.0: return
		if TBTokens.is_hc():
			draw_rect(Rect2(0, 0, w, h), TBTokens.c("bar_0")); TBBz.limb(ci, 0.0, w, 0.0 if bottom else h - 1.0, 1.0 if bottom else -1.0, mark.x, mark.y); return
		var e := _edge(); var s: float = -1.0 if bottom else 1.0; var y1: float = h if bottom else 0.0
		var near := TBTokens.with_a(TBTokens.P_NIGHT, 0.55); var far := TBTokens.with_a(TBTokens.P_NIGHT, 0.0)
		for i in e.size() - 1:                                                 # the shade it throws on the world
			if e[i + 1].x - e[i].x > 0.01: draw_polygon(PackedVector2Array([e[i], e[i + 1], e[i + 1] + Vector2(0, 16.0 * s), e[i] + Vector2(0, 16.0 * s)]), PackedColorArray([near, near, far, far]))
		var body := e.duplicate(); body.append(Vector2(w, y1)); body.append(Vector2(0, y1))
		var top: Color = TBTokens.P_RAISED.lerp(TBTokens.P_HOVER, 0.35); var y0: float = -LIP if bottom else 0.0
		TBBz.poly_g(ci, body, TBBz.vgrad(body, y0, h + LIP, top, TBTokens.P_NIGHT.lerp(TBTokens.P_GROUND, 0.7)))
		TBBz.grain(ci, Rect2(0, 0, w, h), 0.8)
		for st in steps: TBBz.grain(ci, Rect2(st.x + (LIP if st.x > 0.0 else 0.0), -LIP if bottom else h, st.y - st.x - LIP * ((1.0 if st.x > 0.0 else 0.0) + (1.0 if st.y < w else 0.0)), LIP), 0.8)
		# the moulding: a dark line, the lit shoulder, the bronze, its shaded foot, and a fine line inside
		if steps.is_empty() and TBForge.rail(ci, 0.0, w, (h - 3.0) if not bottom else 3.0, s): return
		var m: Color = TBTokens.P_BRASS_LO.lerp(TBTokens.P_EDGE, 0.35); var hi: Color = m.lerp(TBTokens.P_BONE, 0.34); var lo: Color = TBBz.mul_rgb(m, 0.38)
		draw_polyline(_moved(e, s * 0.6), TBTokens.with_a(TBTokens.P_NIGHT, 0.9), 1.6, true)
		draw_polyline(_moved(e, -s * 1.0), hi if bottom else lo, 1.5, true); draw_polyline(_moved(e, -s * 2.6), TBBz.mul_rgb(m, 0.62), 1.8, true); draw_polyline(_moved(e, -s * 4.1), lo if bottom else hi, 1.1, true)
		draw_polyline(_moved(e, -s * 7.0), TBTokens.with_a(m, 0.30), 1.0, true)
		for st in steps:
			if st.x > 0.0: TBBz.rivet(ci, Vector2(st.x + LIP + 7.0, (0.0 if bottom else h) + s * (LIP - 9.5)), 2.4, m.lerp(TBTokens.P_BRASS, 0.4))
			if st.y < w: TBBz.rivet(ci, Vector2(st.y - LIP - 7.0, (0.0 if bottom else h) + s * (LIP - 9.5)), 2.4, m.lerp(TBTokens.P_BRASS, 0.4))
		if mark.y > mark.x: draw_rect(Rect2(mark.x, (h + LIP - 3.6) if not bottom else -LIP + 1.6, mark.y - mark.x, 2.0), TBTokens.c("brass_lt"))          # how much of the year is gone

# ---------------------------------------------------------------- resource gauge
## one figure of the hero line: an enamel medallion with the thing's emblem, ringed by a gauge arc; beside it the number, and under the number its name and how it changes.
## On a phone: a smaller medallion and the number.
class Chip extends Hit:
	var glyph: String = "coin"          # kept for callers; the demo's gauge shows its value, not an icon
	var value: String = ""
	var final_text: String = ""
	var suffix: String = ""
	var delta: int = 0
	var has_delta: bool = false
	var delta_on: bool = true
	var sub_text: String = ""           # replaces the delta (manpower: "43 %")
	var state: int = 0                  # 0 normal, 1 caution, 2 critical
	var compact: bool = false           # phone landscape: gauge radius 15, caption 8.5, no delta line
	var tight: bool = false
	var glyph_col: Color = Color.TRANSPARENT
	var val_col: Color = Color.TRANSPARENT
	var spark: Array = []               # kept for the tooltip
	var caption: String = ""
	var frac: float = -1.0              # 0..1 arc fill
	var delta_tone: int = 0             # 0 dim, 1 signed colour (the Treasury figure)
	var _shown: float = NAN
	var _target: float = 0.0
	var _fmt: Callable = Callable()
	var _t: float = 0.0
	var _floats: Array = []              # [{t, txt, pos}]: the change that just happened, rising over the gauge
	var _pulse: float = 1.0
	func _ready() -> void: set_process(false)
	## drop the remembered value and any rising figures: the next number shown is a fresh start (seat change, new game)
	func forget() -> void:
		_shown = NAN; _floats.clear()
	func _small() -> bool: return compact or tight
	func gr() -> float: return 12.0 if _small() else 22.0              # radius of the medallion
	func gbox() -> float: return 2.0 * (gr() + 5.0) if _small() else 2.0 * gr()
	func medal() -> float: return gbox()
	func fval() -> int: return TBHudParts.fu(15.0 if _small() else 23.0)
	func fcap() -> int: return TBHudParts.fu(14.0)
	func val_font() -> Font: return TBHudParts.fal(800)
	func cap_text() -> String: return caption
	func has_sub() -> bool: return (sub_text != "" or (delta_on and has_delta)) and not _small()
	func _tx() -> float: return gbox() + (4.0 if _small() else 13.0)
	func dtext() -> String:
		if sub_text != "": return sub_text
		return ("+%s" % K.fmt(float(delta))) if delta >= 0 else ("−%s" % K.fmt(float(-delta)))
	func desired_w() -> float:
		var w: float = TBHudParts.tw(val_font(), final_text if final_text != "" else value, fval())
		if _small(): return ceilf(_tx() + maxf(w, TBHudParts.tw(val_font(), "00", fval())) + 2.0)
		var w2: float = 0.0
		if caption != "": w2 = TBHudParts.tw(TBHudParts.fcz(false), caption, fcap())
		if has_sub(): w2 += 7.0 + TBHudParts.tw(TBHudParts.fal(700), dtext(), fcap())
		return ceilf(_tx() + maxf(maxf(w, w2), 40.0) + 12.0)
	func _line() -> Vector2:                                                    # the heights of the figure and of the line under it
		return Vector2(roundf(float(fval()) * 0.98), (roundf(float(fcap()) * 1.25) if caption != "" else 0.0))
	func desired_h() -> float:
		if _small(): return gbox()
		var l := _line()
		return ceilf(maxf(64.0, l.x + l.y + 18.0))
	func set_num(v: float, fmt: Callable) -> void:
		_fmt = fmt; final_text = fmt.call(v)
		if not is_nan(_shown) and not TBHudParts.reduced_motion() and absf(v - _target) >= 1.0 and v != _target:
			var by_: float = v - _target                                                  # two changes close together are one figure, not two on top of each other
			for fl in _floats: by_ += float(fl["v"])
			_floats = [] if absf(by_) < 1.0 else [{"t": 0.0, "v": by_, "txt": ("+" if by_ > 0.0 else "−") + K.fmt(absf(by_)), "pos": by_ > 0.0}]
			_pulse = 0.0
			set_process(true)
		if is_nan(_shown) or TBHudParts.reduced_motion():
			_shown = v; _target = v; value = final_text; set_process(state >= 1 and not TBHudParts.reduced_motion()); queue_redraw(); return
		if v != _target:
			_target = v; set_process(true)
		elif not is_processing():
			value = final_text
		queue_redraw()
	func _process(d: float) -> void:
		_t += d; _pulse += d
		for fl in _floats: fl["t"] = float(fl["t"]) + d
		_floats = _floats.filter(func(e): return float(e["t"]) < 1.3)
		if not is_nan(_shown) and _shown != _target:
			_shown += (_target - _shown) * (1.0 - exp(-9.0 * d))
			if absf(_target - _shown) < 0.5: _shown = _target
			value = _fmt.call(_shown)
		queue_redraw()
		if _shown == _target and state < 1 and _floats.is_empty() and _pulse > 0.5: set_process(false)
	func _draw() -> void:
		var sm: bool = _small()
		var c := Vector2(gbox() * 0.5, size.y * 0.5)
		var edge: Color = TBTokens.P_DIM
		if state == 2: edge = TBTokens.BZ_BAD
		elif state == 1: edge = TBHudParts.tk("warn_bar")
		var ht: float = heat()
		var k: float = 1.0 + 0.05 * ht
		if _pulse < 0.5 and not TBHudParts.reduced_motion(): k += 0.16 * sin(PI * clampf(_pulse / 0.5, 0.0, 1.0))
		if ht > 0.0 and not sm and not TBTokens.is_hc():                              # the cell lights up under the pointer
			draw_rect(Rect2(0, 6, size.x - 2.0, size.y - 12.0), TBTokens.with_a(TBTokens.P_BONE, 0.06 * ht))
		if k != 1.0: draw_set_transform(c, 0.0, Vector2(k, k)); c = Vector2.ZERO
		var d: float = gr() * 2.0
		TBBz.icon_medal(self, glyph, c, d * (1.0 if sm else 1.12), ht, false, true)
		if frac >= 0.0 and not TBForge.thing_on(TBEmblem.id_of(glyph)):                                                                 # how full the store is runs around the coin's edge
			var ar: float = gr() + 3.6 if sm else d * 0.56 + 2.2; var aw_: float = 2.0 if sm else 2.6
			TBBezel.arc_deg(self, c, ar, -150.0, 150.0, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.8), aw_ + 1.4)
			TBBezel.arc_deg(self, c, ar, -150.0, -150.0 + 300.0 * maxf(0.004, clampf(frac, 0.0, 1.0)), edge if state >= 1 or TBTokens.is_hc() else TBTokens.P_BRASS, aw_, true)
		if state >= 1:
			var pulse: float = 0.5 + 0.5 * sin(_t * 3.14) if not TBHudParts.reduced_motion() else 1.0
			if sm: draw_arc(c, gr() + 6.6, 0.0, TAU, 48, TBHudParts.al(edge, 0.30 + 0.45 * pulse), 1.6, true)
			else: TBBezel.arc_deg(self, c, d * 0.56 + 2.2, 158.0, 202.0, TBHudParts.al(edge, 0.45 + 0.55 * pulse), 2.6, true)
		if k != 1.0: draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var x: float = _tx()
		var fb: Font = val_font(); var z: int = fval()
		var vc: Color = val_col if val_col.a > 0.0 else TBHudParts.tk("cream")
		if state == 2: vc = TBTokens.BZ_NOTICE_BAD if not TBTokens.is_hc() else vc
		if ht > 0.0: vc = vc.lerp(Color.WHITE, ht)
		if sm:
			TBHudParts.txtl(self, fb, x, TBHudParts.base(fb, z, size.y * 0.5), value, z, vc, 0.0, 0, 1.4, TBTokens.BZ_HALO)
		else:
			var ci := get_canvas_item(); var half: float = float(fval()) * 0.40 if caption != "" else 0.0                     # the pair of lines stands on the coin's middle
			TBIns.say(ci, fb, x, size.y * 0.5 - half, value, float(z), vc)
			if caption != "":
				var cy: float = size.y * 0.5 + float(fval()) * 0.49; var cz: float = float(fcap())
				var cc: Color = TBTokens.BZ_DIM if not TBTokens.is_hc() else TBHudParts.tk("smoke")
				if state >= 1: cc = edge
				var cw: float = TBIns.say(ci, TBHudParts.fcz(false), x, cy, caption, cz, cc)
				if has_sub():
					var col: Color = TBTokens.BZ_IVORY if not TBTokens.is_hc() else TBHudParts.tk("smoke")
					if delta_tone == 1 and sub_text == "": col = TBTokens.BZ_GOOD if delta >= 0 else TBTokens.BZ_NOTICE_BAD
					TBIns.say(ci, TBHudParts.fal(700), x + cw + 7.0, cy, dtext(), cz, col)
		for fl in _floats:                                                       # the change drops out under the figure it belongs to and fades
			var kk: float = float(fl["t"]) / 1.3
			var fa: float = clampf(kk / 0.15, 0.0, 1.0) * (1.0 - clampf((kk - 0.15) / 0.85, 0.0, 1.0))
			var fz: int = TBHudParts.fu(14.0 if sm else 17.0)
			var fy: float = size.y + float(fz) * lerpf(0.55, 1.05, 1.0 - pow(1.0 - kk, 3.0))
			var fcol: Color = TBTokens.BZ_GOOD if bool(fl["pos"]) else TBTokens.BZ_BAD_TXT
			TBHudParts.txtl(self, TBHudParts.fal(800), _tx(), fy, String(fl["txt"]), fz, TBHudParts.al(fcol, fa), 0.0, 0, 2.0, TBTokens.with_a(TBTokens.HALO, fa))
		if has_focus(): TBHudParts.focus_box(self, Rect2(Vector2.ZERO, size).grow(1.0))

# ---------------------------------------------------------------- crest
## the nation: its flag under glass in a heavy brass collar, the name large, the ruler in italic beneath
class NationChip extends Hit:
	var flag: Texture2D
	var nation: String = ""
	var subtitle: String = ""
	var show_name: bool = true
	var seat: int = -1
	var seat_text: String = ""
	var badge: int = 0
	var rank_text: String = ""
	var compact: bool = false           # phone landscape: medallion 25, no name
	var max_name_w: float = 100000.0    # a name wider than this breaks into two lines (the bar sets it from the window width)
	func med() -> float: return 25.0 if compact else (30.0 if TBTokens.is_hc() else 40.0)
	func drop() -> float: return 0.0 if compact or TBTokens.is_hc() else 9.0                       # the crest hangs a little out of the bar; the name stays on the bar's own middle
	func medal() -> float: return 2.0 * med()
	func name_font() -> Font: return K.titling(800)
	func fname() -> int: return TBHudParts.fu(24.0)
	func fsub() -> int: return TBHudParts.fu(15.0)
	func name_text() -> String: return nation
	## the name on one line, or on two when it is wider than max_name_w and has a space to break at (the split that makes the wider line shortest)
	func name_lines() -> PackedStringArray:
		var nm: String = name_text()
		var f: Font = name_font(); var z: int = fname()
		if TBHudParts.twl(f, nm, z, 0.0) <= max_name_w or not nm.contains(" "): return PackedStringArray([nm])
		var words: PackedStringArray = nm.split(" ")
		var best_a := nm; var best_b := ""; var best_w := INF
		for i in range(1, words.size()):
			var a: String = " ".join(words.slice(0, i)); var b: String = " ".join(words.slice(i))
			var wd: float = maxf(TBHudParts.twl(f, a, z, 0.0), TBHudParts.twl(f, b, z, 0.0))
			if wd < best_w: best_w = wd; best_a = a; best_b = b
		return PackedStringArray([best_a, best_b])
	func name_w() -> float:
		var wmax := 0.0
		for ln in name_lines(): wmax = maxf(wmax, TBHudParts.twl(name_font(), ln, fname(), 0.0))
		return wmax
	func desired_w() -> float:
		var w: float = 2.0 * med() + 8.0
		if not show_name: return ceilf(w)
		var tn: float = name_w()
		var ts: float = TBHudParts.tw(TBHudParts.fal(400, true), subtitle, fsub()) if subtitle != "" else 0.0
		w = 2.0 * med() + (20.0 if TBTokens.is_hc() else 34.0) + maxf(tn, ts) + 6.0
		if seat >= 0: w += 34.0
		return ceilf(w)
	func _draw() -> void:
		var m: float = med()
		var c := Vector2(m + 4.0, m + 4.0)
		var ht: float = heat()
		var pr: float = m - 4.0
		if TBTokens.is_hc(): TBBz.medallion(get_canvas_item(), c, 2.0 * pr, TBTokens.enamel("ink"))
		elif not compact: pr = 35.0; TBBz.disc(get_canvas_item(), c, pr + 2.0, c, TBTokens.P_NIGHT, TBTokens.P_NIGHT, pr)
		else: TBBz.collar(get_canvas_item(), c, pr, 3.0 if compact else 5.0, ht)
		if flag != null:                                                    # the flag fills its circle (an era flag is pre-cropped on its main element: tools/flags/focus.json)
			var pts := PackedVector2Array(); var uvs := PackedVector2Array()
			var fs_: Vector2 = flag.get_size()
			var side: float = minf(fs_.x, fs_.y)
			for i in 64:
				var a: float = TAU * i / 64.0
				var d := Vector2(cos(a), sin(a))
				pts.append(c + d * pr)
				uvs.append((fs_ * 0.5 + d * side * 0.5 * (1.0 - 0.05 * ht)) / fs_)
			draw_colored_polygon(pts, Color.WHITE, uvs, flag)
			if not TBTokens.is_hc(): TBBz.glass(get_canvas_item(), c, pr, 0.30 + 0.16 * ht)
		if not compact and not TBTokens.is_hc(): var cl: float = 1.0 + 0.14 * ht; TBForge.piece(get_canvas_item(), "crest", c, 35.0 / 41.5, Color(cl, cl, cl))
		if show_name:
			var x: float = 2.0 * m + (20.0 if TBTokens.is_hc() else 34.0)
			var fb: Font = name_font()
			var fn: int = fname()
			var lines: PackedStringArray = name_lines()
			var lh: float = roundf(float(fn) * 1.04)
			var sh: float = roundf(float(fsub()) * 1.2) if subtitle != "" else 0.0
			var top: float = roundf(m + 4.0 - drop() - (lh * float(lines.size()) + sh) * 0.5)        # the block is centred on the medallion, one line or two
			for li in lines.size():
				TBHudParts.txtl(self, fb, x, top + float(li) * lh + roundf(lh * 0.82), lines[li], fn, TBTokens.c("cream").lerp(Color.WHITE, ht), 0.0, 0, 1.0, TBTokens.with_a(TBTokens.BZ_HALO, 0.55))
			if subtitle != "":
				var f2: Font = TBHudParts.fal(400, true)
				var z2: int = fsub()
				TBHudParts.txtl(self, f2, x, top + lh * float(lines.size()) + roundf(sh * 0.8), subtitle, z2, TBTokens.c("smoke"))
		if seat >= 0:
			var sx: float = size.x - 22.0
			TBHudParts.seat_shape(self, Vector2(sx, c.y - 6.0), 10.0, seat, TBHudParts.tk("brass_lt"))
			var fs2: Font = TBHudParts.fal(700)
			var zs: int = TBHudParts.fu(12.0)
			draw_string(fs2, Vector2(sx - TBHudParts.tw(fs2, seat_text, zs) * 0.5, c.y + 14.0), seat_text, HORIZONTAL_ALIGNMENT_LEFT, -1, zs, TBHudParts.tk("brass_lt"))
		if badge > 0: draw_circle(Vector2(c.x + m * 0.7, c.y - m * 0.7), 4.0, TBHudParts.tk("warn_bar"))
		if has_focus(): TBHudParts.focus_circle(self, Vector2(m + 4.0, m + 4.0), m + 2.0)

# ---------------------------------------------------------------- date medallion
## the calendar at the right end of the hero line: the year, the turn under it, and a brass line that fills as the year goes by
class DateText extends Control:
	var year: String = ""
	var turn_cap: String = ""
	var turn_no: int = 0
	var phase: float = 0.5               # share of the year gone
	var compact: bool = false            # phone landscape: smaller, the turn number only
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func medal() -> float: return 46.0 if compact else 64.0
	func _fy() -> Font: return K.titling(800)
	func desired_w() -> float:
		if compact: return 46.0
		return ceilf(maxf(maxf(TBHudParts.tw(_fy(), year, TBHudParts.fu(24.0)), TBHudParts.tw(TBHudParts.fcz(false), turn_cap, TBHudParts.fu(14.0))), 60.0))
	func _draw() -> void:
		var cx: float = size.x * 0.5
		if compact:
			var fb: Font = TBHudParts.fal(800); var z: int = TBHudParts.fu(16.0)
			if TBTokens.is_hc(): TBBz.bar_disc(get_canvas_item(), Vector2(cx, size.y * 0.5), 34.0)
			else: TBBz.medallion(get_canvas_item(), Vector2(cx, size.y * 0.5), 34.0, TBTokens.enamel("ink"))
			TBBezel.arc_deg(self, Vector2(cx, size.y * 0.5), 19.5, 0.0, minf(359.9, 360.0 * clampf(phase, 0.0, 1.0)), TBBezel.BRASS, 2.0)
			TBHudParts.txtl(self, fb, cx, TBHudParts.base(fb, z, size.y * 0.5), str(turn_no) if turn_no > 0 else "", z, TBTokens.c("cream"), 0.0, 1)
			return
		var z1: int = TBHudParts.fu(24.0); var z2: int = TBHudParts.fu(14.0)
		if not TBTokens.is_hc():                                                      # a small board of its own; along its foot the year runs by
			var fr_ := Rect2(-14.0, 2.0, size.x + 28.0, size.y - 6.0); TBForge.plate(get_canvas_item(), fr_, "card"); TBForge.nine(get_canvas_item(), "frame_s", fr_, 8.0, 14.0, 0.75, Color.WHITE, true)
			draw_rect(Rect2(-6.0, size.y - 11.0, (size.x + 12.0) * clampf(phase, 0.02, 1.0), 2.0), TBTokens.P_BRASS)
		var h1: float = roundf(float(z1) * 0.98); var h2: float = roundf(float(z2) * 1.2)
		var y: float = roundf((size.y - h1 - h2) * 0.5)
		TBHudParts.txtl(self, _fy(), cx, y + roundf(h1 * 0.84), year, z1, TBTokens.c("cream"), 0.0, 1)
		TBHudParts.txtl(self, TBHudParts.fcz(false), cx, y + h1 + roundf(h2 * 0.8), turn_cap, z2, TBTokens.c("smoke"), 0.0, 1)

# ---------------------------------------------------------------- lens tuner
## the map lenses: their names along the graduated limb of the lower margin, and one brass pointer that slides to the lens that is on
class ModeSwitch extends Hit:
	signal picked(id: String)
	var items: Array = []               # [[id, label]]
	var current: String = ""
	var compact: bool = false           # phone landscape: 380 x 38
	var _rects: Array = []
	var _over: int = -1
	func _init() -> void:
		super._init(); set_meta("no_tip", true); press_to = 1.0                 # its cells are lettered: a tooltip would only say the same
		mouse_exited.connect(func(): _over = -1; queue_redraw())
	var _px: float = -1.0                # where the pointer is, in cells (2.5: between the third and the fourth), eased toward the active lens (.4 s cubic-bezier(.3,1.4,.5,1))
	var _from: float = 0.0
	var _to: float = 0.0
	var _t: float = 1.0
	func plate_w() -> float: return size.x if size.x > 40.0 else (380.0 if compact else 560.0)       # the plate takes the width the HUD gives it (ten lenses on a desktop)
	func plate_h() -> float: return size.y if size.y > 20.0 else (40.0 if compact else 58.0)
	func fz() -> int: return TBHudParts.fu(11.0 if compact else 14.0)
	func _font(on: bool) -> Font: return TBHudParts.fcz(on)
	func _lab(i: int) -> String: return String(items[i][1])
	func desired_w() -> float: return plate_w()
	func set_current(id: String) -> void:
		var idx: int = -1
		for i in items.size():
			if String(items[i][0]) == id: idx = i
		current = id
		var tgt: float = float(idx) if idx >= 0 else _to
		if _px < 0.0 or TBHudParts.reduced_motion(): _px = tgt; _to = tgt; _from = tgt; _t = 1.0
		elif tgt != _to:
			_from = _px; _to = tgt; _t = 0.0; set_process(true)
		queue_redraw()
	func _process(d: float) -> void:
		_t = minf(1.0, _t + d / 0.4)
		var u: float = _t
		var e: float = _bez(u)
		_px = clampf(lerpf(_from, _to, e), 0.0, maxf(0.0, float(items.size() - 1))) if _t < 1.0 else _to          # the slide overshoots a little, but never off the scale: there the plate was lost
		queue_redraw()
		if _t >= 1.0: set_process(false)
	## cubic-bezier(.3, 1.4, .5, 1) solved for t by bisection
	static func _bez(x: float) -> float:
		var lo: float = 0.0; var hi: float = 1.0
		for _i in 18:
			var m: float = (lo + hi) * 0.5
			var bx: float = 3.0 * (1.0 - m) * (1.0 - m) * m * 0.3 + 3.0 * (1.0 - m) * m * m * 0.5 + m * m * m
			if bx < x: lo = m
			else: hi = m
		var t: float = (lo + hi) * 0.5
		return 3.0 * (1.0 - t) * (1.0 - t) * t * 1.4 + 3.0 * (1.0 - t) * t * t * 1.0 + t * t * t
	func _has_point(p: Vector2) -> bool: return Rect2(Vector2.ZERO, size).grow(2.0).has_point(p)
	func _cell_at(p: Vector2) -> int:
		for i in _rects.size(): if (_rects[i] as Rect2).has_point(p): return i
		return -1
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			var o: int = _cell_at((e as InputEventMouseMotion).position)
			if o != _over: _over = o; queue_redraw()
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var i: int = _cell_at((e as InputEventMouseButton).position)
			if i >= 0: picked.emit(String(items[i][0])); accept_event()
	var _zz := 0                         # the size the names are set in
	## one cell per name, as wide as the name needs, the air between them equal; all in one size, the largest that fits the bar
	func _measure(w: float, h: float) -> void:
		var f0: Font = _font(true); var n: int = items.size(); var room: float = w - 28.0; var air: float = 6.0 if compact else 18.0
		_zz = fz(); _rects.clear()
		var ws: Array = []; var sum := 0.0
		while true:
			ws.clear(); sum = 0.0
			for i in n: ws.append(TBHudParts.tw(f0, _lab(i), _zz)); sum += float(ws[i])
			if sum + air * float(n) <= room or _zz <= 8: break
			_zz -= 1
		var pad: float = (room - sum) / maxf(1.0, float(n)); var x := 14.0
		for i in n:
			_rects.append(Rect2(x, 0.0, float(ws[i]) + pad, h)); x += float(ws[i]) + pad
	## the band a cell has, under the moulding and over the screen's edge, and where its emblem and its name stand in it: {top, foot, ic (the emblem's size), iy (its middle), ly (the name's line)}
	func band() -> Dictionary:
		var h: float = plate_h(); var top: float = 3.0 if compact else (TBHudParts.HeroPlate.LIP + RAIL if not TBTokens.is_hc() else 6.0); var foot: float = h - (3.0 if compact else 2.0)
		var ly: float = foot - 6.0; var room: float = ly - roundf(float(_zz) * 0.74) - 2.0 - (top + 2.0)
		return {"top": top, "foot": foot, "ic": minf(30.0, room), "iy": top + 2.0 + room * 0.5, "ly": ly}
	const RAIL := 12.0                   # the bronze moulding along the bar's top edge, below the lip: nothing of a cell stands on it
	func _draw() -> void:
		var w: float = plate_w(); var h: float = plate_h(); var ci := get_canvas_item(); var hc: bool = TBTokens.is_hc()
		var n: int = items.size()
		var bd := band(); var top: float = bd["top"]; var foot: float = bd["foot"]
		if hc: TBBz.bar_plate(ci, Rect2(0, 0, w, h), 8.0)
		elif compact:
			TBBz.draw_plate(ci, Rect2(0, 0, w, h), 7.0, true)
		_measure(w, h)
		if current != "" and _px >= 0.0 and n > 0:                                      # the pointer: a brass index that slides along the scale and hangs over the lens that is on
			var a: Rect2 = _rects[clampi(int(floorf(_px)), 0, n - 1)]; var b: Rect2 = _rects[clampi(int(floorf(_px)) + 1, 0, n - 1)]; var fr: float = _px - floorf(_px)
			var px0: float = lerpf(a.position.x, b.position.x, fr); var cw: float = lerpf(a.size.x, b.size.x, fr); var cx0: float = px0 + cw * 0.5
			if hc: draw_rect(Rect2(px0 + 2.0, h - 6.0, cw - 4.0, 3.0), TBTokens.c("brass_lt"))
			else:
				if TBForge.nine(ci, "btn_hot", Rect2(roundf(px0 + 1.0), top, roundf(cw - 2.0), foot - top), 2.0, 9.0, 0.7): pass
				else:
					var pr := Rect2(roundf(px0 + 1.0), top, roundf(cw - 2.0), foot - top); var po := TBBz.scoop(0, 0, pr.size.x, pr.size.y, 6.0)          # a struck plaque that slides from map to map
					TBBz.shift(ci, pr.position)
					TBBz.poly_g(ci, po, TBBz.vgrad(po, 0.0, pr.size.y, TBTokens.P_HOVER.lerp(TBTokens.P_BRASS_LO, 0.42), TBTokens.P_RAISED))
					TBBz.bevel(ci, TBBz.scoop(0, 0, pr.size.x, pr.size.y, 6.0, 0.6), TBTokens.P_BRASS_HI, TBTokens.P_BRASS_LO, 1.3)
					TBBz.unshift(ci)
		var zz: int = _zz
		for i in n:
			var cx: float = (_rects[i] as Rect2).get_center().x
			var on: bool = String(items[i][0]) == current
			var ht: float = TBLife.follow(self, "c%d" % i, i == _over and not on)
			var lit: float = TBLife.follow(self, "o%d" % i, on, 0.18, 0.2)
			var gc: Color = TBTokens.c("smoke").lerp(TBTokens.c("cream"), maxf(ht, lit))
			if compact:
				if not TBEmblem.draw(self, TBHudParts.lens_glyph(String(items[i][0])), Vector2(cx, 15.0), 16.0, gc, true): TBGlyph.draw_ic(self, TBHudParts.lens_glyph(String(items[i][0])), Vector2(cx, 15.0), 16.0, gc)
				TBHudParts.txtl(self, _font(on), cx, h - 7.0, _lab(i), zz, gc, 0.0, 1)
			else:                                                                    # the emblem of the map over its name, one tone for all: quiet until it is the chosen one
				var ig: Color = TBTokens.c("smoke").lerp(TBTokens.c("cream"), 0.55 * ht).lerp(TBTokens.c("brass_lt"), lit); var bn := band(); var ly: float = bn["ly"]; var ip: float = float(bn["ic"]) * (0.94 + 0.06 * maxf(ht, lit)); var iy: float = bn["iy"]
				if TBForge.thing_on(TBEmblem.id_of(TBHudParts.lens_glyph(String(items[i][0])))): ig = TBTokens.P_BONE.darkened(0.16 * (1.0 - maxf(ht, lit)))
				if not TBEmblem.draw(self, TBHudParts.lens_glyph(String(items[i][0])), Vector2(cx, iy), ip, ig, true): TBGlyph.draw_ic(self, TBHudParts.lens_glyph(String(items[i][0])), Vector2(cx, iy), ip, ig)
				TBHudParts.txtl(self, _font(on), cx, ly, _lab(i), zz, gc, 0.0, 1)
		if has_focus(): TBHudParts.focus_box(self, Rect2(0, 0, w, h).grow(3.0))

# ---------------------------------------------------------------- dock / lens / menu icon button
## round medallion with the demo's icon inside. A rail item (edge 0, `row`): the Cinzel label sits to its right on a pill that lights on hover.
## `framed`: a bare medallion standing on the map (gear, zoom, more lenses). edge 1 / 2: the portrait tab bar (label beneath).
class IconBtn extends Hit:
	var glyph: String = "gear"
	var label: String = ""
	var active: bool = false
	var badge: int = 0
	var badge_crit: bool = false
	var edge: int = 0                   # 0 rail (vertical list), 1 / 2 tab bar
	var sq: float = 40.0
	var icon_px: float = 24.0
	var show_label: bool = true
	var hint: String = ""               # hotkey text (menus)
	var framed: bool = false            # stands alone on the map: a small round key
	var bare: bool = false              # framed, but on a margin: the icon alone
	var ticks_n: int = 24               # ring ticks of a framed medallion (the zoom buttons have none)
	var compact: bool = false           # phone landscape: rail icon 20, no label
	var dia: float = 52.0               # the medallion's diameter in a rail row (railD)
	## the game's glyph names -> the demo's icon names
	static func demo_icon(g: String) -> String:
		match g:
			"globe": return "nations"
			"coins": return "treasury"
			"scales": return "decrees"
			"lamp": return "council"
			"book": return "annals"
			"trophy": return "goals"
			"gear", "menu": return "settings"
		return g
	func _lab() -> String: return label
	var tile: bool = false              # a cell of the command board: the thing, and its name under it
	static func tile_h() -> float: return 46.0 + roundf(float(TBHudParts.fu(14.0)) * 1.3)
	func _draw_tile(ic: String) -> void:
		var ci := get_canvas_item(); var ht: float = heat(); var lit: float = TBLife.follow(self, "on", active, 0.16, 0.24); var f: Font = TBHudParts.fcz(true); var z: int = TBHudParts.fu(14.0)
		if lit > 0.0: TBForge.nine(ci, "btn_hot", Rect2(1, 1, size.x - 2.0, size.y - 2.0), 2.0, 9.0, 0.9, TBTokens.with_a(Color.WHITE, lit))
		elif ht > 0.0: TBForge.nine(ci, "btn_sec", Rect2(1, 1, size.x - 2.0, size.y - 2.0), 2.0, 9.0, 0.9, TBTokens.with_a(Color.WHITE, ht))
		var lh: float = roundf(float(z) * 1.25); var room: float = size.y - lh - 5.0; var d: float = minf(46.0, room - 3.0); var c := Vector2(size.x * 0.5, 3.0 + room * 0.5 + (1.0 if down else 0.0))
		TBBz.icon_medal(self, ic, c, d, maxf(ht, lit), false, true)
		TBHudParts.txtl(self, f, size.x * 0.5, size.y - 5.0 - lh * 0.24, TBHudParts.fit(f, _lab(), z, size.x - 6.0), z, TBTokens.c("smoke").lerp(TBTokens.c("cream"), 0.45 + 0.55 * maxf(ht, lit)), 0.0, 1)
		if badge > 0:                                                                  # what waits there, on a wax seal
			var bc := c + Vector2(d * 0.50, -d * 0.34); var fbm: Font = K.mono_b(); var s4: String = str(mini(badge, 99))
			TBBz.disc(ci, bc, 9.5, bc - Vector2(3, 4), TBTokens.P_RED, TBTokens.P_RED_LO, 13.0); TBBz.ring_stroke(ci, bc, 10.0, 1.2, TBTokens.P_BRASS_HI)
			draw_string(fbm, Vector2(bc.x - TBHudParts.tw(fbm, s4, 12) * 0.5, TBHudParts.base(fbm, 12, bc.y)), s4, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TBTokens.P_BONE)
		if has_focus(): TBHudParts.focus_box(self, Rect2(Vector2.ZERO, size).grow(-1.0))
	## width of a rail row: the medallion, 14 gap, the label, 16 padding
	func row_w() -> float:
		var lw: float = TBHudParts.tw(TBHudParts.fcz(true), _lab(), TBHudParts.fu(17.0)) if (show_label and label != "") else 0.0
		return dia + ((12.0 + lw + 20.0) if lw > 0.0 else 0.0)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var ic: String = demo_icon(glyph)
		if tile and edge == 0 and not framed: _draw_tile(ic); return
		if edge > 0:
			_draw_tab(r, ic)
			return
		if framed:
			var d: float = minf(size.x, size.y)
			var c := Vector2(size.x * 0.5, size.y * 0.5)
			var ht: float = heat()
			var ring: Color = TBTokens.with_a(TBTokens.BZ_BRASS, 0.8).lerp(TBTokens.c("brass_lt"), maxf(ht, 1.0 if active else 0.0))
			if TBTokens.is_hc(): TBBz.bar_disc(get_canvas_item(), c, d - 6.0, maxf(ht, 0.7 if active else 0.0))
			elif not bare: TBBz.round_btn(get_canvas_item(), c, d - 6.0, ring, maxf(ht, 0.7 if active else 0.0))
			var col: Color = TBHudParts.tk("cream").lerp(TBTokens.c("brass_lt"), 1.0 if active else ht)
			var spin: float = 0.0
			if ic == "settings" and TBFx.on(TBFx.LIGHT): spin = ht * PI / 6.0                 # the gear turns by a tooth
			if ic == "plus" or ic == "minus":                                              # the zoom buttons: a 12-box + / -
				var s: float = d * 0.46; var u: float = s / 12.0
				var o: Vector2 = c - Vector2(s, s) * 0.5
				draw_line(o + Vector2(1, 6) * u, o + Vector2(11, 6) * u, col, 1.8 * u)
				draw_circle(o + Vector2(1, 6) * u, 0.9 * u, col); draw_circle(o + Vector2(11, 6) * u, 0.9 * u, col)
				if ic == "plus":
					draw_line(o + Vector2(6, 1) * u, o + Vector2(6, 11) * u, col, 1.8 * u)
					draw_circle(o + Vector2(6, 1) * u, 0.9 * u, col); draw_circle(o + Vector2(6, 11) * u, 0.9 * u, col)
			else:
				if spin != 0.0: draw_set_transform(c, spin, Vector2.ONE); c = Vector2.ZERO
				if not TBEmblem.draw(self, ic, c, icon_px * (1.35 if ic == "settings" and bare else 1.0), col, true): TBBzIcons.draw(self, ic, c, icon_px, col)
				if spin != 0.0: draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if has_focus(): TBHudParts.focus_circle(self, r.get_center(), minf(r.size.x, r.size.y) * 0.5 + 3.0)
			return
		# rail row
		var D: float = dia
		var row: bool = show_label and label != ""
		var c2 := Vector2(D * 0.5, size.y * 0.5)
		var ht2: float = heat()
		var lit: float = TBLife.follow(self, "on", active, 0.16, 0.24)
		var g: float = maxf(ht2, lit)
		var ci := get_canvas_item()
		if row:                                                                           # the name on a slip of lacquer that comes out from behind the medallion
			var f: Font = TBHudParts.fcz(true); var z: int = TBHudParts.fu(17.0)
			var ph_: float = maxf(34.0, float(z) + 14.0)
			var x1: float = size.x - 6.0 + 6.0 * g; var y0: float = roundf((size.y - ph_) * 0.5)
			if TBTokens.is_hc(): TBBz.bar_plate(ci, Rect2(D * 0.5, y0, x1 - D * 0.5, ph_), 6.0)
			else:
				if g > 0.0:                                                          # a light from the left, only under the pointer or on the open screen
					var b0: Color = TBTokens.with_a(TBTokens.P_NIGHT, 0.75 * g); var b1: Color = TBTokens.with_a(TBTokens.P_NIGHT, 0.0)
					draw_polygon(PackedVector2Array([Vector2(0, y0 - 4.0), Vector2(size.x + 24.0, y0 - 4.0), Vector2(size.x + 24.0, y0 + ph_ + 4.0), Vector2(0, y0 + ph_ + 4.0)]), PackedColorArray([b0, b1, b1, b0]))
			var lc: Color = TBTokens.c("cream").lerp(Color.WHITE, g)
			TBHudParts.txtl(self, f, D + 4.0 + 3.0 * g, TBHudParts.base(f, z, size.y * 0.5), _lab(), z, lc, 0.0, 0, 2.0, TBTokens.with_a(TBTokens.P_NIGHT, 0.7))
		var mk: float = 1.0 + 0.09 * ht2 + 0.04 * lit
		if mk != 1.0: draw_set_transform(c2, 0.0, Vector2(mk, mk))
		TBBz.icon_medal(self, ic, c2 if mk == 1.0 else Vector2.ZERO, D - 6.0, g, false, true)
		if mk != 1.0: draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if lit > 0.0 and not TBTokens.is_hc():                                                 # the same brass index as on the lens scale: it stands on the arc and points at the open screen
			TBBz.poly(ci, PackedVector2Array([Vector2(-5.0, c2.y - 7.0 * lit), Vector2(4.0, c2.y), Vector2(-5.0, c2.y + 7.0 * lit)]), TBTokens.c("brass"))
		if badge > 0:
			var bc: Vector2 = c2 + Vector2(D * 0.30, -D * 0.28)
			draw_circle(bc, 8.0, TBTokens.BZ_BAD if badge_crit else TBTokens.c("cream"))
			var fbm: Font = K.mono_b()
			var s4: String = str(mini(badge, 99))
			draw_string(fbm, Vector2(bc.x - TBHudParts.tw(fbm, s4, 12) * 0.5, TBHudParts.base(fbm, 12, bc.y)), s4, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TBHudParts.tk("table"))
		if has_focus(): TBHudParts.focus_circle(self, c2, D * 0.5 + 3.0)
	## the portrait tab bar item: medallion with the label beneath (the layout the phone had before the demo's landscape one)
	func _draw_tab(r: Rect2, ic: String) -> void:
		var oy: float = 1.0 if down else 0.0
		var labelled: bool = show_label and label != ""
		var d: float = (minf(size.x, size.y) - 2.0) if not labelled else minf(size.x - 6.0, size.y * 0.62)
		d = maxf(d, 24.0)
		var R: float = d * 0.5
		var c: Vector2 = Vector2(size.x * 0.5, R + 2.0 + oy) if labelled else Vector2(size.x * 0.5, size.y * 0.5 + oy)
		var lit: float = TBLife.follow(self, "on", active, 0.16, 0.24)
		TBBz.icon_medal(self, ic, c, 2.0 * R - 5.0, maxf(heat(), lit), false, true)
		if lit > 0.0: draw_rect(Rect2(c.x - R * lit, 0.0, 2.0 * R * lit, 2.0), TBHudParts.tk("brass"))
		if labelled:
			var f2: Font = TBHudParts.fcz(active)
			var z2: int = TBHudParts.fs(13.0)
			var s3: String = TBHudParts.fit(f2, _lab(), z2, size.x - 2.0)
			draw_string(f2, Vector2((size.x - TBHudParts.tw(f2, s3, z2)) * 0.5, size.y - 4.0 + oy), s3, HORIZONTAL_ALIGNMENT_LEFT, -1, z2, TBHudParts.tk("cream") if active else TBHudParts.tk("smoke"))
		if badge > 0:
			var bc: Vector2 = c + Vector2(R * 0.78, -R * 0.78)
			draw_circle(bc, 8.0, TBHudParts.tk("neg_bar") if badge_crit else TBHudParts.tk("brass_lt"))
			var fb: Font = K.mono_b()
			var s4: String = str(mini(badge, 99))
			draw_string(fb, Vector2(bc.x - TBHudParts.tw(fb, s4, 12) * 0.5, TBHudParts.base(fb, 12, bc.y)), s4, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TBHudParts.tk("table"))
		if has_focus(): TBHudParts.focus_ring(self, r)

# ---------------------------------------------------------------- surfaces
## the ground behind the portrait tab bar, and the rail's graduated ruler (renderRail): a shallow arc of hairline with a tick every 8 units,
## brass every 5th, bulging toward the map and zero at both ends
class Surface extends Control:
	var kind: String = "card"           # card (the rail ruler) | bottom (phone tab bar)
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		match kind:
			"bottom":
				draw_rect(Rect2(Vector2.ZERO, size), TBHudParts.al(TBHudParts.tk("bar_0"), 0.98))
				draw_rect(Rect2(0, 0, size.x, 1.0), TBHudParts.tk("rule"))
				TBBezel.ruler_h(self, 8.0, size.x - 8.0, 1.0, 8.0, 5, TBHudParts.al(TBHudParts.tk("rule"), 0.8), 3.0)
			"board":                                                                     # the command board: leather in a bronze rail, let into the left edge of the screen
				var ci := get_canvas_item(); var b := Rect2(-14.0, 0.0, size.x + 14.0, size.y)
				TBBz.shift(ci, b.position); TBBz.draw_shadow(ci, b.size.x, b.size.y, 6.0, 0.8); TBBz.unshift(ci)
				draw_polygon(PackedVector2Array([b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]), PackedColorArray([TBTokens.P_RAISED, TBTokens.P_RAISED.lerp(TBTokens.P_HOVER, 0.3), TBTokens.P_GROUND, TBTokens.P_NIGHT]))
				TBBz.grain(ci, Rect2(0, 0, size.x, size.y), 0.9)
				if cells > 1:
					for q in range(1, cells): var y0: float = 7.0 + (size.y - 14.0) * q / cells; draw_rect(Rect2(6.0, y0, size.x - 18.0, 1.0), TBTokens.with_a(TBTokens.P_NIGHT, 0.8)); draw_rect(Rect2(6.0, y0 + 1.0, size.x - 18.0, 1.0), TBTokens.with_a(TBTokens.P_EDGE, 0.35))
				TBForge.nine(ci, "frame_s", b.grow(1.0), 8.0, 14.0, 1.15, Color.WHITE, true)
			_:
				var tot: float = size.y
				var ar: float = ruler_r
				var pts := PackedVector2Array()
				var n: int = int(floor(tot / 6.0))
				for q in n + 1:
					var y: float = minf(tot, q * 6.0)
					pts.append(Vector2(9.5 + arc_dx(y, tot, ar), y))
				draw_polyline(pts, TBTokens.BZ_RULER if not TBTokens.is_hc() else TBHudParts.tk("rule_dark"), 1.0, false)
				var maj := PackedVector2Array(); var mnr := PackedVector2Array()
				for q in int(floor(tot / 8.0)) + 1:
					var o: float = 9.5 + arc_dx(q * 8.0, tot, ar)
					var l: float = 6.5 if q % 5 == 0 else 3.5
					if q % 5 == 0: maj.append(Vector2(o - l, q * 8.0)); maj.append(Vector2(o, q * 8.0))
					else: mnr.append(Vector2(o - l, q * 8.0)); mnr.append(Vector2(o, q * 8.0))
				for i2 in range(0, mnr.size() - 1, 2): draw_line(mnr[i2], mnr[i2 + 1], TBTokens.with_a(TBTokens.P_DIM, 0.45), 1.0, false)
				for i3 in range(0, maj.size() - 1, 2): draw_line(maj[i3], maj[i3 + 1], TBTokens.P_DIM, 1.0, false)

	var ruler_r: float = 560.0
	var cells: int = 0                  # how many cells the command board has
	## how far right a rail point `y` (in a rail `h` tall) sits: a shallow circle bulging toward the map, zero at both ends
	static func arc_dx(y: float, h: float, ar: float = 560.0) -> float:
		var half: float = h * 0.5
		var t: float = clampf(y - half, -half, half)
		return sqrt(ar * ar - t * t) - sqrt(ar * ar - half * half)

# ---------------------------------------------------------------- End Turn seal
## the one wax object (art bible 7.5): an 80 px circle (72 compact / portrait) drawn by TBFrame.seal (wax grain + one brass ring), the
## chevrons glyph and, when it fits, the caption inside. States: idle / hint (ring runs down) / busy (sweeping arc, static ring with
## reduced motion) / waiting (multiplayer) / seat (hot-seat, "Pass to P2") / over (wax at 40 %). A long caption moves to the SealNote chip.
class Seal extends Hit:
	enum S { IDLE, HINT, BUSY, WAIT, SEAT, OVER }
	func _init() -> void:
		super._init(); press_to = 1.0
	var state: int = S.IDLE
	var caption: String = ""
	var sub: String = ""
	var caption_inside: bool = true         # false: the caption is too long for the label under the button; the SealNote chip shows it
	var sub_inside: bool = false
	var attention: int = 0                  # unresolved crisis alerts: count badge + a gentle glow
	var pulse: bool = false                 # first-run attention pulse
	var hint_left: float = 0.0              # 0..1 remaining of the 3 s confirm window
	var compact: bool = false
	var narrow: bool = false
	var u: float = 1.0                      # drawing scale: shapes are drawn in the 72 unit design and scaled as vectors, text is drawn at u times its size (crisp)
	var turn_no: int = 0                    # the number inside the circle
	var year_phase: float = 0.5             # how far through the year (two turns a year: 0.5, then 1.0); the red arc and the hand
	var seat_text: String = ""              # hot-seat: "P2" replaces the number
	var _t: float = 0.0
	var _pulses: int = 0
	func _ready() -> void: set_process(false)
	## 72 px circle (64 on phones); the label sits under it
	func diameter() -> float: return 64.0 if (compact or narrow) else 72.0
	## what the still picture of the dial has to hold (src/ui/bake.gd): the label under it is wider than the dial, in Russian by more than the picture's own margin
	func _bake_rect() -> Rect2:
		var out: float = maxf(0.0, caption_half_px() - size.x * 0.5) + 24.0
		return Rect2(Vector2(-out, 0.0), size + Vector2(out * 2.0, 0.0))
	func _enter_tree() -> void: set_meta("bake_rect", _bake_rect)
	func width_px() -> float: return diameter()
	func height_px() -> float: return diameter() + 22.0
	func caption_text() -> String: return caption
	## half the width the label under the dial takes (px): at a large text size it is wider than the dial, and the dial must stand that far from the screen's edge
	func caption_half_px() -> float:
		if not caption_inside or caption == "": return 0.0
		var cap: String = caption.to_upper() if TBI18n.lang != "ru" else caption
		return (TBHudParts.tw(K.dial_face(700), cap, TBHudParts.fs(10.0 if (compact or narrow) else 13.0)) + 4.0 * float(cap.length() - 1)) * 0.5
	func _animated() -> bool: return not TBHudParts.reduced_motion()
	func fits_inside(text: String) -> bool: return TBHudParts.tw(K.body_b(), text, TBHudParts.fs(12.0)) <= 104.0
	func sub_fits(_text: String) -> bool: return false
	func _one_line() -> bool: return true
	func _sync() -> void:
		set_process(_animated() and (state == S.BUSY or state == S.HINT or attention > 0 or (pulse and _pulses < 3)))
		queue_redraw()
	func set_state(s: int) -> void: state = s; _sync()
	func set_pulse(p: bool) -> void: pulse = p; _pulses = 0; _sync()
	func _centre() -> Vector2: return Vector2(size.x / u * 0.5, diameter() * 0.5)   # in the unscaled design space
	func _has_point(pp: Vector2) -> bool:
		var p: Vector2 = pp / u
		var c: Vector2 = _centre()
		var rr: float = maxf(diameter() * 0.5 + 4.0, TBHudParts.touch() * 0.5)
		return (p - c).length() <= rr or Rect2(Vector2(c.x - width_px() * 0.5, diameter()), Vector2(width_px(), 22.0)).has_point(p)
	func _process(d: float) -> void:
		_t += d
		if state == S.HINT: hint_left = maxf(0.0, hint_left - d / 3.0)
		queue_redraw()
		if state != S.BUSY and state != S.HINT and attention <= 0 and not (pulse and _pulses < 3): set_process(false)
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(u, u))
		var c: Vector2 = _centre()
		var rad: float = diameter() * 0.5
		var dead: bool = state == S.BUSY or state == S.WAIT or state == S.OVER
		var oy: float = 1.0 if (down and not dead) else 0.0
		var brass: Color = TBTokens.DIAL_HI if not TBTokens.is_hc() else TBHudParts.tk("brass_lt")
		var on: Color = TBTokens.DIAL_INK if not TBTokens.is_hc() else TBHudParts.tk("cream")
		var face: Color = (TBTokens.DIAL_HOT if (hover and not dead) else TBTokens.DIAL_FACE) if not TBTokens.is_hc() else (TBHudParts.tk("bar_2") if (hover and not dead) else TBHudParts.tk("bar_0"))
		if state == S.OVER: on = TBHudParts.tk("ink_off")
		# attention: a slow 2 s glow ring
		if attention > 0 and state == S.IDLE:
			var k: float = 0.5 + 0.5 * sin(_t * TAU / 2.0) if _animated() else 0.6
			draw_arc(c, rad + 4.0 + 4.0 * k, 0.0, TAU, 48, TBHudParts.al(brass, 0.25 + 0.25 * k), 3.0, true)
		var cc: Vector2 = c + Vector2(0, oy)
		# the demo's dial (renderChrono): drawn in screen units from its radius R = rad * u, so the band, ticks, arc and text keep the demo's sizes at any scale
		var R: float = rad * u
		var cs: Vector2 = cc * u
		var ph: bool = compact or narrow
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(cs, R + 3.0, TBTokens.with_a(TBTokens.DIAL_SHADOW, 0.5))
		BZ.grad_disc(self, cs, R, [[0.0, TBTokens.BZ_G_A], [0.5, TBTokens.BZ_G_B], [1.0, TBTokens.BZ_G_C]], 64)
		draw_circle(cs, R - 5.0, face)
		draw_arc(cs, R - 6.0, 0.0, TAU, 96, TBTokens.BZ_DIAL_RING, 0.6, true)
		BZ.ticks(self, cs, R - 6.0, 60, 5.0, 5, TBTokens.DIAL_BRASS, 0.8, 0.0, TAU, true)
		draw_arc(cs, R - 1.5, deg_to_rad(-70.0 - 90.0), deg_to_rad(25.0 - 90.0), 24, TBTokens.with_a(TBTokens.BZ_DIAL_SPEC, 0.55), 1.4, true)
		draw_arc(cs, R - 1.5, deg_to_rad(110.0 - 90.0), deg_to_rad(205.0 - 90.0), 24, TBTokens.with_a(Color.BLACK, 0.35), 1.6, true)
		var fc: float = R - 11.0
		TBBz.disc(get_canvas_item(), cs, fc, cs + Vector2(-0.2 * fc, -0.3 * fc), TBTokens.DIAL_FACE_A, TBTokens.DIAL_FACE, 1.6 * fc, 64)
		BZ.ticks(self, cs, R - 13.0, 60, 5.0, 5, TBTokens.BZ_DIAL_TICK, 0.8, 0.0, TAU, true)
		var arc_r: float = R - 19.0
		var aw_: float = 3.0 if ph else 4.0
		if state == S.HINT:
			var left: float = hint_left if _animated() else 1.0
			draw_arc(cs, arc_r, -PI * 0.5, -PI * 0.5 + TAU * left, 48, brass, aw_, true)
		elif state == S.BUSY or state == S.WAIT:
			var a0: float = _t * TAU / 1.1 if _animated() else 0.0
			draw_arc(cs, arc_r, a0, a0 + deg_to_rad(250.0 if not _animated() else 110.0), 32, brass, aw_, true)
		elif state != S.OVER:
			draw_arc(cs, arc_r, -PI * 0.5, -PI * 0.5 + deg_to_rad(300.0 if attention > 0 else 220.0), 48, TBTokens.DIAL_RED, aw_, true)
		# the hand: the demo's red pointer at 12 o'clock (it turns a full circle while the turn resolves)
		var ha: float = (_t * TAU / 1.6) if (state == S.BUSY and _animated()) else 0.0
		var rot := Transform2D(ha, cs)
		var tri := PackedVector2Array([rot * Vector2(0.0, -R + 14.0), rot * Vector2(-6.0, -R + 2.0), rot * Vector2(6.0, -R + 2.0)])
		draw_colored_polygon(tri, TBTokens.DIAL_RED)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), TBTokens.DIAL_FACE, 1.0, true)
		# content: the turn number (Cinzel 700, r .52; .62 on a phone), TURN above it (Cinzel 9.5, tracking 3.5, brass); chevrons / seat while seats pass
		var fb: Font = K.dial_face(700)
		var z: int = TBHudParts.fs(R * (0.62 if ph else 0.52))
		if state == S.HINT:
			TBHudParts.chev(self, Vector2(cs.x - 3.0, cs.y), 16.0, on, 2.2); TBHudParts.chev(self, Vector2(cs.x + 6.0, cs.y), 16.0, on, 2.2)
		elif state == S.SEAT:
			var tt: String = seat_text if seat_text != "" else "›"
			TBHudParts.txtl(self, fb, cs.x, TBHudParts.base(fb, z, cs.y + R * 0.17 - float(z) * 0.3), tt, z, on, 0.0, 1)
		else:
			var tt2: String = str(turn_no) if turn_no > 0 else ""
			if tt2 != "":
				var cap_room: bool = float(z) <= (0.41 * R - 3.0) / 0.7                          # at a large text size the number is too tall for the word above it: the label under the dial names the dial
				if not ph and cap_room:
					var cf: Font = K.dial_face(500)
					var tw_: String = TBI18n.T("aoc_turn", {"k": ""}).replace(":", "").strip_edges()                  # the word for "turn" in the language in use
					if TBI18n.lang != "ru": tw_ = tw_.to_upper()
					TBHudParts.txtl(self, cf, cs.x, cs.y - R * 0.24, tw_, TBHudParts.fs(9.5), brass, 3.5 if tw_.length() <= 4 else 1.6, 1)      # a longer word (NAVBAT) is tracked tighter to stay inside the ring
				var nw: float = TBHudParts.tw(fb, tt2, z)                                    # a long number (turn 1000+) shrinks to stay inside the red arc
				if nw > (R - 24.0) * 1.5: z = maxi(10, int(floorf(float(z) * (R - 24.0) * 1.5 / nw)))
				TBHudParts.txtl(self, fb, cs.x, cs.y + (R * 0.17 if (ph or cap_room) else float(z) * 0.35), tt2, z, on, 0.0, 1)
			else:
				TBHudParts.chev(self, Vector2(cs.x - 3.0, cs.y), 18.0, on, 2.4); TBHudParts.chev(self, Vector2(cs.x + 7.0, cs.y), 18.0, on, 2.4)
		# END TURN under the circle: Cinzel 700 13 (phone 10), tracking 4, ivory on a dark halo
		var cap: String = (caption.to_upper() if TBI18n.lang != "ru" else caption) if caption_inside else ""
		if cap != "":
			var f: Font = K.dial_face(700)
			var cz: int = TBHudParts.fs(10.0 if ph else 13.0); var trk_ := 4.0; var capx: float = cs.x
			if narrow:                                                             # an upright phone: a long word (Russian) is tracked closer and stands a little to the left rather than leaving the screen
				var room_r: float = get_viewport_rect().size.x - 8.0 - global_position.x - cs.x
				if (TBHudParts.tw(f, cap, cz) + trk_ * cap.length()) * 0.5 > room_r: trk_ = 1.5
				capx -= maxf(0.0, (TBHudParts.tw(f, cap, cz) + trk_ * cap.length()) * 0.5 - room_r)
			TBHudParts.txtl(self, f, capx, cs.y + R + (14.0 if ph else 22.0), cap, cz, on if state != S.OVER else TBHudParts.tk("ink_off"), trk_, 1, 2.0, TBTokens.DIAL_SHADOW)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(u, u))
		if attention > 0 and state == S.IDLE:
			var bc := Vector2(c.x + rad * 0.72, c.y - rad * 0.72)
			draw_circle(bc, 10.0, TBHudParts.tk("neg_bar"))
			var fm: Font = K.mono_b()
			var s: String = str(mini(attention, 9))
			var bz: int = int(round(12.0 * u))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_string(fm, Vector2(bc.x * u - TBHudParts.tw(fm, s, bz) * 0.5, TBHudParts.base(fm, bz, bc.y * u)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, bz, TBHudParts.tk("table"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(u, u))
		if has_focus():
			draw_arc(c, rad + 4.0, 0.0, TAU, 48, TBHudParts.tk("cream"), 2.0, true)

## the label chip that belongs to the seal: the moves / turn / pending summary (and the caption when it does not fit the disc).
## It never truncates: it wraps. Sits above the seal, right-aligned.
class SealNote extends Control:
	var head: String = ""
	var body: String = ""
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func is_empty() -> bool: return head == "" and body == ""
	func _fh() -> int: return TBHudParts.fs(14.0)
	func _fb() -> int: return TBHudParts.fs(13.0)
	## chip size for a maximum width
	func measure(max_w: float) -> Vector2:
		var fh: Font = TBHudParts.body_b()
		var fb: Font = TBHudParts.body()
		var inner: float = max_w - 20.0
		var w: float = 0.0
		var h: float = 12.0
		if head != "":
			var hs: Vector2 = fh.get_multiline_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, inner, _fh(), -1, TextServer.BREAK_WORD_BOUND)
			w = maxf(w, hs.x); h += hs.y
		if body != "":
			var bs: Vector2 = fb.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, inner, _fb(), -1, TextServer.BREAK_WORD_BOUND)
			w = maxf(w, bs.x); h += bs.y
		return Vector2(ceilf(minf(max_w, w + 20.0)), ceilf(h))
	func _draw() -> void:
		draw_style_box(TBHudParts.sbox(TBHudParts.al(TBHudParts.tk("bar_0"), 0.96), TBHudParts.tk("rule"), 10.0, 1), Rect2(Vector2.ZERO, size))
		var fh: Font = TBHudParts.body_b()
		var fb: Font = TBHudParts.body()
		var inner: float = size.x - 20.0
		var y: float = 6.0
		if head != "":
			draw_multiline_string(fh, Vector2(10.0, y + fh.get_ascent(_fh())), head, HORIZONTAL_ALIGNMENT_LEFT, inner, _fh(), -1, TBHudParts.tk("cream"), TextServer.BREAK_WORD_BOUND)
			y += fh.get_multiline_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, inner, _fh(), -1, TextServer.BREAK_WORD_BOUND).y
		if body != "":
			draw_multiline_string(fb, Vector2(10.0, y + fb.get_ascent(_fb())), body, HORIZONTAL_ALIGNMENT_LEFT, inner, _fb(), -1, TBHudParts.tk("smoke"), TextServer.BREAK_WORD_BOUND)

# ---------------------------------------------------------------- legend
## colour key for the active map lens: gradient bar for ramps, swatches + words for categories
class Legend extends Control:
	const D = preload("res://src/engine/data.gd")
	var items: Array = []          # [[rgb, label]]
	var ramp: Array = []           # rgb stops
	var lo: String = ""
	var hi: String = ""
	var heading: String = ""
	var framed: bool = true        # false when embedded in a popover
	var width: float = 210.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	func has_key() -> bool: return not (ramp.is_empty() and items.is_empty())
	func setup(lens: String) -> void:
		items = []; ramp = []; heading = ""
		var T: Callable = TBI18n.T
		var L = TBLenses
		match lens:
			"economic", "institutions": ramp = L.ECON_RAMP
			"military": ramp = L.ARMY_RAMP
			"population", "growth": ramp = L.POP_RAMP
			"levy", "burden": ramp = L.ARMY_RAMP
			"stability": ramp = L.STAB_RAMP
			"diplomatic":
				items = [[L.SELF_COL, T.call("leg_self")], [L.REL_COL[0], T.call("rel_peace")], [L.REL_COL[1], T.call("rel_war")], [L.REL_COL[2], T.call("rel_nap")], [L.REL_COL[3], T.call("rel_ally")], [L.REL_COL[4], T.call("rel_marriage")]]
			"governments":
				for i in 10: items.append([L.REGIME_COL[i], T.call("g_" + D.REGIME_ID[i])])
			"terrain":
				for i in L.TERRAIN_COL.size(): items.append([L.TERRAIN_COL[i], T.call("t_" + D.TERRAIN_ID[i])])
			"buildings":
				for i in range(1, L.BUILD_COL.size()): items.append([L.BUILD_COL[i], T.call("b_" + D.BUILDINGS[i - 1]["id"])])
		lo = T.call("leg_low"); hi = T.call("leg_high")
		heading = T.call("lens_" + lens)
		visible = has_key()
		custom_minimum_size = Vector2(width, height_needed())
		queue_redraw()
	func height_needed() -> float:
		var f12: float = float(TBHudParts.fs(12.0))
		var pad: float = 10.0 if framed else 0.0
		var top: float = pad + 2.0 + f12 + 8.0                                 # the heading, as _draw lays it out
		if not ramp.is_empty(): return top + 12.0 + 4.0 + f12 + 6.0 + pad          # the bar, its ticks and the low / high words
		return top + ceilf(items.size() / 2.0) * (f12 + 7.0) + pad
	func _draw() -> void:
		var pad: float = 10.0 if framed else 0.0
		if framed: TBHudParts.plate(self, Rect2(Vector2.ZERO, size), TBHudParts.al(TBHudParts.tk("bar_0"), TBHudParts.opacity), TBHudParts.tk("rule_dark"), 4.0)
		var f12: int = TBHudParts.fs(12.0)
		var fh: Font = TBHudParts.body_b()
		var y: float = pad + 2.0
		TBHudParts.txt(self, fh, Vector2(pad, y + fh.get_ascent(f12)), TBHudParts.fit(fh, heading, f12, size.x - pad * 2.0), f12, TBHudParts.tk("brass_lt"))
		y += f12 + 8.0
		var fm: Font = TBHudParts.body()
		if not ramp.is_empty():
			var x0: float = pad; var x1: float = size.x - pad
			var n: int = ramp.size() - 1
			for i in n:
				var a: Color = Color.hex((int(ramp[i]) << 8) | 0xFF); var b: Color = Color.hex((int(ramp[i + 1]) << 8) | 0xFF)
				var xa: float = x0 + (x1 - x0) * i / n; var xb: float = x0 + (x1 - x0) * (i + 1) / n
				draw_polygon(PackedVector2Array([Vector2(xa, y), Vector2(xb, y), Vector2(xb, y + 12), Vector2(xa, y + 12)]), PackedColorArray([a, b, b, a]))
			for t in 3: draw_rect(Rect2(x0 + (x1 - x0) * (t + 1) * 0.25 - 0.5, y + 12.0, 1.0, 3.0), TBHudParts.tk("smoke"))
			draw_rect(Rect2(x0, y, x1 - x0, 12.0), TBHudParts.tk("rule_dark"), false, 1.0)
			var yb: float = y + 12.0 + 4.0 + fm.get_ascent(f12)
			draw_string(fm, Vector2(x0, yb), lo, HORIZONTAL_ALIGNMENT_LEFT, -1, f12, TBHudParts.tk("smoke"))
			draw_string(fm, Vector2(x1 - TBHudParts.tw(fm, hi, f12), yb), hi, HORIZONTAL_ALIGNMENT_LEFT, -1, f12, TBHudParts.tk("smoke"))
		else:
			var colw: float = (size.x - pad * 2.0) * 0.5
			var rh: float = f12 + 7.0
			for i in items.size():
				var cx: float = pad + (i % 2) * colw; var cy: float = y + (i / 2) * rh
				draw_rect(Rect2(cx, cy + 1.0, 12, 12), Color.hex((int(items[i][0]) << 8) | 0xFF))
				draw_rect(Rect2(cx, cy + 1.0, 12, 12), TBHudParts.tk("rule_dark"), false, 1.0)
				var s: String = TBHudParts.fit(fm, String(items[i][1]), f12, colw - 20.0)
				draw_string(fm, Vector2(cx + 17.0, cy + 1.0 + fm.get_ascent(f12) - 1.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, f12, TBHudParts.tk("cream"))

# ---------------------------------------------------------------- hot-seat round strip (zone G)
## Round 4:  [] P1 ended   /\ P2 playing   () P3 waiting   <> P4 waiting
class SeatStrip extends Control:
	var round_text: String = ""
	var seats: Array = []                # [{"i": seat index, "tag": "P1", "state": 0 ended / 1 playing / 2 waiting, "word": "..."}]
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func desired_w() -> float:
		var f: Font = TBHudParts.body_b()
		var f12: int = TBHudParts.fs(12.0)
		var w: float = 12.0 + TBHudParts.tw(f, round_text, f12) + 12.0
		for s in seats: w += 10.0 + 4.0 + TBHudParts.tw(f, "%s %s" % [s["tag"], s["word"]], f12) + 14.0
		return ceilf(w)
	func _draw() -> void:
		TBHudParts.plate(self, Rect2(Vector2.ZERO, size), TBHudParts.al(TBHudParts.tk("bar_1"), TBHudParts.opacity), Color.TRANSPARENT, 2.0)
		var f: Font = TBHudParts.body_b()
		var f12: int = TBHudParts.fs(12.0)
		var cy: float = size.y * 0.5
		var x: float = 12.0
		x += TBHudParts.txt(self, f, Vector2(x, TBHudParts.base(f, f12, cy)), round_text, f12, TBHudParts.tk("smoke")) + 12.0
		for s in seats:
			var st: int = int(s["state"])
			var col: Color = TBHudParts.tk("brass_lt") if st == 1 else (TBHudParts.tk("cream") if st == 0 else TBHudParts.tk("smoke"))
			TBHudParts.seat_shape(self, Vector2(x + 5.0, cy), 10.0, int(s["i"]), col, st != 2)
			x += 14.0
			x += TBHudParts.txt(self, f, Vector2(x, TBHudParts.base(f, f12, cy)), "%s %s" % [s["tag"], s["word"]], f12, col) + 14.0
