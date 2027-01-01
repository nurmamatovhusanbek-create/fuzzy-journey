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
## what a figure is among the states of the world (StatCell): key: its past in TBStats (p provinces, a army, g gold, "" none); `vals`: nation -> figure
static func against(g: TBGame, n: int, key: String, vals: Variant, rank: int = 0) -> Dictionary:
	var top := 0.001
	for m in g.N1: if g.alive[m] != 0 and (vals is not Dictionary or vals.has(m)): top = maxf(top, float(vals[m]))
	return {"frac": clampf(float(vals[n]) / top, 0.0, 1.0), "place": "#%d" % rank if rank > 0 else "", "series": TBStats.series(g, n, key) if key != "" else []}

class StatCell extends Control:
	var icon := ""
	var value := ""
	var cap := ""
	var frac := -1.0                     # 0..1: against the strongest state of the world (a channel along the foot of the cell)
	var place := ""                      # "#4": the place in the world
	var line := PackedFloat32Array()     # how the figure went, turn by turn: a field of brass behind it
	var _k := 1.0; var _hot := false
	func _init(ic: String, val: String, c: String, more: Dictionary = {}) -> void:
		icon = ic; value = val; cap = c; frac = float(more.get("frac", -1.0)); place = String(more.get("place", ""))
		for p in more.get("series", []): line.append(float(p[1]))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_PASS
		custom_minimum_size = Vector2(0, _h())
		TBKit.a11y(self, ("%s: %s %s" % [c, val, place]).strip_edges(), "img")
		mouse_entered.connect(func(): _hot = true; queue_redraw()); mouse_exited.connect(func(): _hot = false; queue_redraw())
	func _ready() -> void: TBFx.run(self, 0.7, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _h() -> float: return (76.0 if frac >= 0.0 else 66.0) * clampf(TBKit.text_scale * 0.85, 1.0, 2.0)
	func _draw() -> void:
		var ci := get_canvas_item(); var w := size.x; var h := size.y; var hc: bool = TBTokens.is_hc(); var hot: float = TBLife.follow(self, "hot", _hot)
		TBBz.draw_well(ci, w, h, TBTokens.BZ_WELL, TBTokens.BZ_WELL_LINE)
		if line.size() >= 2 and not hc:                                                     # the past of the figure
			var top := 0.0001; var v := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var edge := PackedVector2Array(); var x0: float = w * 0.34
			for q in line: top = maxf(top, q)
			for i in line.size():
				var px: float = lerpf(x0, w - 7.0, float(i) / (line.size() - 1)); var py: float = h - 6.0 - (h - 22.0) * line[i] / top * _k; var f: float = float(i) / (line.size() - 1)
				edge.append(Vector2(px, py)); v.append(Vector2(px, py)); v.append(Vector2(px, h - 5.0)); c.append(TBTokens.with_a(TBTokens.P_BRASS, 0.20 * f)); c.append(TBTokens.with_a(TBTokens.P_BRASS, 0.0))
				if i > 0: var b: int = i * 2; ix.append_array(PackedInt32Array([b - 2, b, b - 1, b - 1, b, b + 1]))
			RenderingServer.canvas_item_add_triangle_array(ci, ix, v, c); draw_polyline(edge, TBTokens.with_a(TBTokens.P_BRASS, 0.42), 1.4, true)
		if hot > 0.0 and not hc: TBForge.plate(ci, Rect2(0, 0, w, h), "card_on", TBTokens.with_a(Color.WHITE, hot))
		var foot: float = 12.0 if frac >= 0.0 else 0.0; var cy: float = (h - foot) * 0.5 + (1.0 if foot > 0.0 else 0.0)
		var d: float = 46.0 if w >= 150.0 else (34.0 if w >= 116.0 else 0.0)
		if d > 0.0: TBBz.icon_medal(self, icon, Vector2(10.0 + d * 0.5, cy), d * (1.0 + 0.08 * hot), hot)
		var x: float = 10.0 + d + (11.0 if d > 0.0 else 2.0)
		var zv: float = TBKit.fsf(22.0 if d > 40.0 else 19.0); var zc: float = TBKit.fsf(14.0); var gap: float = (zv + zc) * 0.32; var pw := 0.0
		if place != "" and w >= 130.0: pw = TBIns.say(ci, TBKit.titling(700), w - 11.0, cy - gap * 0.86, place, TBKit.fsf(17.0), TBTokens.P_BRASS_HI if not hc else TBIns.ink(), 1.0) + 8.0
		var room: float = w - x - 9.0
		TBIns.say(ci, TBIns.fb(), x, cy - gap * 0.86, TBIns.roll(value, _k), zv, TBIns.ink(), 0.0, room - pw)          # the pair stands on the middle line, whatever the text size
		TBIns.say(ci, TBIns.fr(), x, cy + gap * 1.02, cap, zc, TBIns.dim(), 0.0, room)
		if frac >= 0.0: TBIns.tube(ci, Rect2(11.0, h - 14.0, w - 22.0, 6.0), frac * _k, TBIns.gold())

## flagMedal(code, size) as a control
class FlagMedal extends Control:
	var tex: Texture2D
	var d := 80.0
	func _init(t: Texture2D, diameter: float) -> void:
		tex = t; d = diameter
		custom_minimum_size = Vector2(d, d); size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		TBFlags.draw_flag_medal(self, tex, size * 0.5, d)
