## Pieces of the Nations screen that the demo draws with inline SVG: the relations bar, the stat cells and the big flag medal (docs/ui_variants/src/b_demo.html, nationBody).
class_name TBNationParts
extends RefCounted

## `#relsvg`: viewBox 440 x 52, a 9 unit track with graduated ticks below, the bar from the centre to the value, an ivory needle and the -100 / 0 / +100 labels.
class RelBar extends Control:
	var v := 0.0                         # -100..100
	var col := Color.WHITE
	func _init(value: float, c: Color) -> void:
		v = value; col = c
		custom_minimum_size = Vector2(0, 59); size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE   # the inline svg is 52 tall and sits on its baseline: 7 more units of line box
	var _k := 1.0
	func _ready() -> void: TBFx.run(self, 0.5, func(k: float): _k = 1.0 - pow(1.0 - k, 3.0); queue_redraw())
	func _draw() -> void:
		# the scale is as wide as the card: only a card narrower than the demo's 440 units shrinks it (type, ticks and stroke); a wider card stretches the scale itself, ticks and all
		var s: float = minf(size.x / 440.0, 1.0)
		var m: float = 20.0 * s
		var L: float = maxf(size.x - 2.0 * m, 40.0)                       # the scale's length
		var oy: float = (52.0 - 52.0 * s) * 0.5
		var X := func(u: float) -> float: return m + u / 400.0 * L           # u: 0..400 along the scale
		var P := func(u: float, y: float) -> Vector2: return Vector2(X.call(u), oy + y * s)
		var ci := get_canvas_item()
		var k: float = _k
		var y0: float = oy + 17.0 * s; var hh: float = 11.0 * s
		var x0_: float = X.call(0.0); var x1_: float = X.call(400.0); var xm: float = X.call(200.0)
		TBIns.tube(ci, Rect2(x0_, y0, x1_ - x0_, hh), 0.0, col)
		if not TBTokens.is_hc():                                               # the channel runs from enmity to friendship, dimly; the rod lights the part that is true
			for part in [[x0_, xm, TBTokens.with_a(TBTokens.BZ_BAD, 0.5), TBTokens.with_a(TBTokens.BZ_BAD, 0.0)], [xm, x1_, TBTokens.with_a(TBTokens.BZ_INFO, 0.0), TBTokens.with_a(TBTokens.BZ_INFO, 0.5)]]:
				var sh := Geometry2D.intersect_polygons(TBBzParts.rrect(x0_ + 0.8, y0 + 0.8, x1_ - 0.8, y0 + hh - 0.8, hh * 0.5), PackedVector2Array([Vector2(part[0], y0), Vector2(part[1], y0), Vector2(part[1], y0 + hh), Vector2(part[0], y0 + hh)]))
				for pg in sh:
					var cc := PackedColorArray()
					for q in pg: cc.append((part[2] as Color).lerp(part[3], clampf((q.x - part[0]) / (part[1] - part[0]), 0.0, 1.0)))
					TBBz.poly_g(ci, pg, cc)
		var vu: float = 200.0 + v * k / 100.0 * 200.0
		if absf(v) > 0.01:
			var xv: float = X.call(vu); var rod := PackedVector2Array([Vector2(minf(xm, xv), y0 + 1.0), Vector2(maxf(xm, xv), y0 + 1.0), Vector2(maxf(xm, xv), y0 + hh - 1.0), Vector2(minf(xm, xv), y0 + hh - 1.0)])
			if TBTokens.is_hc(): TBBz.poly(ci, rod, col)
			else: TBBz.poly_g(ci, rod, TBBz.vgrad(rod, y0, hh, col.lightened(0.3), col.darkened(0.45)))
		draw_rect(Rect2(xm - 0.5, y0 - 3.0, 1.0, hh + 6.0), TBTokens.BZ_DIM)
		var top_: Vector2 = P.call(vu, 14.0)
		TBBz.disc(ci, top_ + Vector2(0, 8.5 * s), 9.0 * s, top_, TBTokens.BZ_PRI_HA, TBTokens.BZ_LO, 18.0 * s)
		TBBz.disc(ci, top_ + Vector2(0, 8.5 * s), 5.6 * s, top_, col.lightened(0.2), col.darkened(0.35), 12.0 * s)
		var f: Font = TBKit.cinzel(500)
		var sz: float = 13.0 * s
		var dim: Color = TBTokens.BZ_DIM
		TBBz.text(ci, f, P.call(0.0, 51.0), "−100", sz, dim)
		TBBz.text(ci, f, Vector2(X.call(200.0) - TBBz.tw(f, "0", sz) * 0.5, oy + 51.0 * s), "0", sz, dim)
		TBBz.text(ci, f, Vector2(X.call(400.0) - TBBz.tw(f, "+100", sz), oy + 51.0 * s), "+100", sz, dim)

## the bordered cell: a brass icon, the figure (Alegreya 700 16, line height 1) over a small caps caption
class StatCell extends Control:
	var icon := ""
	var value := ""
	var cap := ""
	func _init(ic: String, val: String, c: String) -> void:
		icon = ic; value = val; cap = c
		size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, _h())
	func _h() -> float: return 62.0 * clampf(TBKit.text_scale * 0.85, 1.0, 2.0)                                # 1 + 7 padding, the 16 unit figure line, a caption line of the body's line height, 7 + 1
	func _draw() -> void:
		var ci := get_canvas_item()
		var w := size.x; var h := size.y
		TBBz.draw_well(ci, w, h, TBTokens.BZ_WELL, TBTokens.BZ_WELL_LINE)
		var d: float = 38.0 if w >= 116.0 else 0.0
		if d > 0.0: TBBz.icon_medal(self, icon, Vector2(10.0 + d * 0.5, h * 0.5), d)
		var x: float = 10.0 + d + (10.0 if d > 0.0 else 2.0)
		var room: float = w - x - 8.0; var zv: float = TBKit.fsf(19.0); var zc: float = TBKit.fsf(13.5)
		var gap: float = (zv + zc) * 0.32
		TBIns.say(ci, TBIns.fb(), x, h * 0.5 - gap * 0.86, value, zv, TBIns.ink(), 0.0, room)          # the pair stands on the cell's middle line, whatever the text size
		TBIns.say(ci, TBIns.fr(), x, h * 0.5 + gap * 1.02, cap, zc, TBIns.dim(), 0.0, room)

## flagMedal(code, size) as a control
class FlagMedal extends Control:
	var tex: Texture2D
	var d := 80.0
	func _init(t: Texture2D, diameter: float) -> void:
		tex = t; d = diameter
		custom_minimum_size = Vector2(d, d); size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		TBFlags.draw_flag_medal(self, tex, size * 0.5, d)
