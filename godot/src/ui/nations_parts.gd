## Pieces of the Nations screen that the demo draws with inline SVG: the relations bar, the stat cells and the big flag medal (docs/ui_variants/src/b_demo.html, nationBody).
class_name TBNationParts
extends RefCounted

## `#relsvg`: viewBox 440 x 52, a 9 unit track with graduated ticks below, the bar from the centre to the value, an ivory needle and the -100 / 0 / +100 labels.
class RelBar extends Control:
	var v := 0.0                         # -100..100
	var col := Color.WHITE
	var flag: Texture2D
	func _init(value: float, c: Color, tex: Texture2D = null) -> void:
		v = value; col = c; flag = tex
		custom_minimum_size = Vector2(0, _h()); size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _h() -> float: return 38.0 + TBIns.grow(18.0)
	var _k := 1.0
	func _ready() -> void: TBFx.run(self, 0.6, func(k: float): _k = 1.0 - pow(1.0 - k, 3.0); queue_redraw())
	func _draw() -> void:
		var ci := get_canvas_item(); var hc: bool = TBTokens.is_hc(); var m := 26.0; var cy := 18.0; var hh := 9.0
		var x0: float = m; var x1: float = size.x - m; var xm: float = (x0 + x1) * 0.5; var L: float = x1 - x0; var y0: float = cy - hh * 0.5; var xv: float = xm + v * _k / 100.0 * L * 0.5
		TBIns.tube(ci, Rect2(x0, y0, L, hh), 0.0, col)
		if not hc:                                               # the hollow is dyed: red at the end of enmity, blue at the end of friendship; the metal lies from the middle to where things stand
			for part in [[x0, xm, TBTokens.with_a(TBTokens.P_RED, 0.38), TBTokens.with_a(TBTokens.P_RED, 0.0)], [xm, x1, TBTokens.with_a(TBTokens.P_SLATE, 0.0), TBTokens.with_a(TBTokens.P_SLATE, 0.26)]]:
				var sh := Geometry2D.intersect_polygons(TBBzParts.rrect(x0 + 0.8, y0 + 0.8, x1 - 0.8, y0 + hh - 0.8, hh * 0.5), PackedVector2Array([Vector2(part[0], y0), Vector2(part[1], y0), Vector2(part[1], y0 + hh), Vector2(part[0], y0 + hh)]))
				for pg in sh:
					var cc := PackedColorArray()
					for q in pg: cc.append((part[2] as Color).lerp(part[3], clampf((q.x - part[0]) / (part[1] - part[0]), 0.0, 1.0)))
					TBBz.poly_g(ci, pg, cc)
		if absf(xv - xm) > 1.0:
			var rr := Rect2(minf(xm, xv), y0, absf(xv - xm), hh)
			if hc: RenderingServer.canvas_item_add_rect(ci, rr, col)
			else: TBForge.rod(ci, rr, col)
		draw_rect(Rect2(xm - 0.75, y0 - 4.0, 1.5, hh + 8.0), TBTokens.P_BONE if not hc else TBTokens.c("ink_0"))
		if flag != null: TBFlags.draw_flag_medal(self, flag, Vector2(xv, cy), 32.0)
		else: TBBz.coin(ci, Vector2(xv, cy), 26.0); TBBz.disc(ci, Vector2(xv, cy), 8.0, Vector2(xv - 3.0, cy - 4.0), col.lightened(0.3), col.darkened(0.3), 14.0)
		var ty: float = y0 + hh + 11.0 + TBIns.grow(8.0); var z: float = TBKit.fsf(13.0)
		TBIns.say(ci, TBIns.fr(), x0, ty, "−100", z, TBIns.dim(), 0.5 if x0 > TBBz.tw(TBIns.fr(), "−100", z) * 0.5 else 0.0); TBIns.say(ci, TBIns.fr(), xm, ty, "0", z, TBIns.dim(), 0.5); TBIns.say(ci, TBIns.fr(), x1, ty, "+100", z, TBIns.dim(), 0.5 if x0 > TBBz.tw(TBIns.fr(), "+100", z) * 0.5 else 1.0)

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
