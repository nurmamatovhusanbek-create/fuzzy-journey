## The instruments: how the game shows a figure. A number is never only a row of text: it lies in a channel, stands on a dial, flows, sits in a chamber or is weighed against another
## (docs/DESIGN_SYSTEM.md section 6). All of them share one light (upper left), one channel, one bezel and one moving start: they fill once when they appear and then draw nothing.
class_name TBIns
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")

static func fb() -> Font: return TBKit.alegreya(700)
static func fr() -> Font: return TBKit.alegreya(500)
static func ease3(k: float) -> float: return 1.0 - pow(1.0 - k, 3.0)
static func ink() -> Color: return TBTokens.c("ink_0")
static func dim() -> Color: return TBTokens.BZ_DIM if not TBTokens.is_hc() else TBTokens.c("ink_1")
static func gold() -> Color: return TBTokens.P_BRASS if not TBTokens.is_hc() else TBTokens.c("ink_0")
static func red() -> Color: return TBTokens.P_RED if not TBTokens.is_hc() else TBTokens.c("neg")
static func green() -> Color: return TBTokens.P_GAIN if not TBTokens.is_hc() else TBTokens.c("pos")

## text whose capitals stand exactly on the middle line `cy`; align 0 left, 0.5 centre, 1 right of x; `room` > 0 sets it smaller until it fits
## a height or width that grows with the text, for anything that is not a type size (fsf() steps to the type scale, which ends at 25)
static func grow(px: float) -> float: return px * maxf(1.0, K.text_scale)
static func say(ci: RID, f: Font, x: float, cy: float, s: String, z: float, col: Color, align: float = 0.0, room: float = -1.0) -> float:
	if s == "": return 0.0
	var w: float = TBBz.tw(f, s, z)
	if room > 0.0 and w > room: z = maxf(z * room / w, z * 0.62); w = TBBz.tw(f, s, z)
	var ib: Rect2 = TBKit.ink_box(f, maxi(8, roundi(z)), "H")
	TBBz.text(ci, f, Vector2(x - w * align, cy - (ib.position.y + ib.size.y * 0.5)), s, z, col)
	return w

static var _num: RegEx
## a figure on its way: the first number in the text at the part `k` of its value, written the way it will stand ("47.0k" -> "23.5k", "+12%" -> "+6%")
static func roll(s: String, k: float) -> String:
	if k >= 1.0 or s == "": return s
	if _num == null: _num = RegEx.create_from_string("\\d+(?:\\.\\d+)?")
	var m := _num.search(s)
	if m == null: return s
	var t: String = m.get_string(); var dot: int = t.find(".")
	return s.substr(0, m.get_start()) + String.num(float(t) * k, 0 if dot < 0 else t.length() - dot - 1).pad_decimals(0 if dot < 0 else t.length() - dot - 1) + s.substr(m.get_end())

## the channel every bar lies in: cut into the surface, dark at the top edge, light on the lower lip, filled with a rounded rod of metal whose end glows
static func tube(ci: RID, r: Rect2, frac: float, col: Color, mark: float = -1.0, lit: float = 1.0) -> void:
	var x0 := r.position.x; var y0 := r.position.y; var x1 := r.end.x; var y1 := r.end.y; var rad: float = r.size.y * 0.5
	var f: float = clampf(frac, 0.0, 1.0)
	if TBTokens.is_hc():
		TBBz.poly(ci, TBBzParts.rrect(x0, y0, x1, y1, rad), TBTokens.c("paper_2"))
		if f > 0.0: TBBz.poly(ci, TBBzParts.rrect(x0, y0, maxf(x0 + r.size.x * f, x0 + r.size.y), y1, rad), col)
		TBBz.outline(ci, TBBzParts.rrect(x0, y0, x1, y1, rad), TBTokens.c("ink_1"), 1.0)
	else:
		TBForge.channel(ci, r)
		if f > 0.0:
			var xf: float = maxf(x0 + r.size.x * f, x0 + r.size.y)
			TBForge.rod(ci, Rect2(x0, y0, xf - x0, r.size.y), col)
			if r.size.y >= 6.0: TBForge.piece(ci, "collar", Vector2(minf(xf, x1 - 1.0), y0 + r.size.y * 0.5), (r.size.y + 5.0) / 31.0)          # the turned end of the rod: where the figure stands
	if mark >= 0.0: goal_mark(ci, x0 + r.size.x * clampf(mark, 0.0, 1.0), y0, r.size.y)

## where the bar has to reach: a small brass peg through the channel
static func goal_mark(ci: RID, x: float, y0: float, h: float) -> void:
	var c: Color = TBTokens.P_BONE if not TBTokens.is_hc() else TBTokens.c("ink_0")
	RenderingServer.canvas_item_add_rect(ci, Rect2(x - 1.5, y0 - 3.0, 3.0, h + 6.0), TBTokens.with_a(TBTokens.P_NIGHT, 0.8) if not TBTokens.is_hc() else TBTokens.c("paper_1"))
	RenderingServer.canvas_item_add_rect(ci, Rect2(x - 0.75, y0 - 3.0, 1.5, h + 6.0), c)

## the ring of a dial: bronze turned on a lathe, lit from the upper left, and its dark face
static func bezel(ci: RID, c: Vector2, r: float) -> void:
	if TBTokens.is_hc():
		TBBz.disc(ci, c, r, c, TBTokens.c("paper_1"), TBTokens.c("paper_1"), r); TBBz.ring_stroke(ci, c, r + 1.0, 2.0, TBTokens.c("ink_0")); return
	if TBForge.piece(ci, "dial", c, r / 58.0): return
	TBBz.disc(ci, c + Vector2(0, 2.0), r + 5.0, c, TBTokens.with_a(TBTokens.P_NIGHT, 0.75), TBTokens.with_a(TBTokens.P_NIGHT, 0.0), r + 5.0)
	TBBz.disc(ci, c, r, c - Vector2(r, r) * 0.7, TBTokens.P_BRASS_LO.lerp(TBTokens.P_BRASS, 0.35), TBTokens.P_LINE.darkened(0.35), r * 1.7)
	TBBz.disc(ci, c, r - 3.0, c + Vector2(r, r) * 0.68, TBTokens.P_EDGE.darkened(0.2), TBTokens.P_NIGHT.darkened(0.3), r * 1.5)
	TBBz.disc(ci, c, r - 4.5, c - Vector2(0, r) * 0.4, TBTokens.P_RAISED.darkened(0.15), TBTokens.P_NIGHT, r * 1.25)

## an arc of the dial from f0 to f1 (0..1 of the 270 degrees), its colour growing toward the end
static func arc(ci: RID, c: Vector2, r: float, f0: float, f1: float, w: float, c0: Color, c1: Color, a0: float = -225.0, span: float = 270.0) -> void:
	if f1 <= f0: return
	var n: int = maxi(3, int(72.0 * (f1 - f0)))
	var pts := PackedVector2Array(); var cols := PackedColorArray()
	for i in n + 1:
		var t: float = float(i) / n; var a: float = deg_to_rad(a0 + span * lerpf(f0, f1, t))
		pts.append(c + Vector2(cos(a), sin(a)) * r); cols.append(c0.lerp(c1, t))
	RenderingServer.canvas_item_add_polyline(ci, pts, cols, TBBz.aaw(w), true)

## a band of colour between two uprights, bent like a stream; k 0..1 = how far it has run
static func stream(ci: RID, x0: float, a0: float, b0: float, x1: float, a1: float, b1: float, c0: Color, c1: Color, k: float = 1.0) -> void:
	var n := 26
	var last: int = ceili(n * clampf(k, 0.0, 1.0))
	if last < 1: return
	var pts := PackedVector2Array(); var cols := PackedColorArray(); var idx := PackedInt32Array(); var up := PackedVector2Array(); var lo := PackedVector2Array(); var upc := PackedColorArray(); var loc := PackedColorArray()
	for i in last + 1:
		var t: float = minf(float(i) / n, k); var s: float = t * t * (3.0 - 2.0 * t)
		var x: float = lerpf(x0, x1, t); var cc: Color = c0.lerp(c1, t)
		var ya: float = lerpf(a0, a1, s); var yb: float = lerpf(b0, b1, s)
		pts.append(Vector2(x, ya)); pts.append(Vector2(x, yb)); cols.append(cc.lightened(0.10)); cols.append(cc.darkened(0.30))
		up.append(Vector2(x, ya)); lo.append(Vector2(x, yb)); upc.append(TBTokens.with_a(cc.lightened(0.45), cc.a)); loc.append(TBTokens.with_a(cc.darkened(0.5), cc.a))
		if i > 0: var q: int = i * 2; idx.append_array(PackedInt32Array([q - 2, q, q - 1, q - 1, q, q + 1]))
	RenderingServer.canvas_item_add_triangle_array(ci, idx, pts, cols)
	RenderingServer.canvas_item_add_polyline(ci, up, upc, TBBz.aaw(1.2), true); RenderingServer.canvas_item_add_polyline(ci, lo, loc, TBBz.aaw(1.2), true)

# =====================================================================================================================================================
## A figure that is a part of something: its name, the figure at the right end of the same line, the channel under both. `icon` stands before them as a coin.
class Bar extends Control:
	var icon := ""; var cap := ""; var fig := ""; var frac := 0.0; var col := Color.WHITE; var mark := -1.0
	var _k := 1.0
	func _init(ic: String, caption: String, figure: String, f: float, c: Color = Color.TRANSPARENT, goal: float = -1.0) -> void:
		icon = ic; cap = caption; fig = figure; frac = f; col = c if c.a > 0.0 else TBIns.gold(); mark = goal
		mouse_filter = Control.MOUSE_FILTER_PASS; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(120, maxf(40.0, 24.0 + TBKit.fsf(16.0)))
		TBKit.a11y(self, "%s: %s" % [caption, figure], "img")
	func _ready() -> void: TBFx.run(self, 0.6, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func put(figure: String, f: float, c: Color, goal: float = -1.0) -> void:
		fig = figure; frac = f; col = c; mark = goal; queue_redraw()
	func _draw() -> void:
		var ci := get_canvas_item(); var x := 0.0; var h: float = size.y
		if icon != "":
			var d: float = minf(34.0, h - 4.0)
			TBBz.icon_medal(self, icon, Vector2(d * 0.5 + 1.0, h * 0.5), d); x = d + 12.0
		var z: float = TBKit.fsf(15.0); var zf: float = TBKit.fsf(16.0)
		var th := 8.0; var ty: float = h - 5.0 - th; var cy: float = (ty - 1.0) * 0.5 + 1.0
		var fw: float = TBIns.say(ci, TBIns.fb(), size.x, cy, TBIns.roll(fig, _k), zf, TBIns.ink(), 1.0, (size.x - x) * 0.6)
		TBIns.say(ci, TBIns.fr(), x, cy, cap, z, TBIns.dim(), 0.0, size.x - x - fw - 10.0)
		TBIns.tube(ci, Rect2(x, ty, size.x - x, th), frac * _k, col, mark)

# =====================================================================================================================================================
## What you ask of a beaten enemy, on one balance: the figure asked at the left, what they would accept at the right; in the channel under both the rod is what you ask, the peg is
## where they stop signing, and the channel ends at the most your war score can buy.
class Demand extends Control:
	var cap := ""; var limit := ""; var ask := 0.0; var lim := 0.0; var bud := 1.0; var bad := false
	var _from := 0.0; var _k := 1.0
	func _init(caption: String, limit_caption: String) -> void:
		cap = caption; limit = limit_caption
		mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(200, TBKit.fsf(30.0) + 34.0)
	func put(points: float, accepted: float, most: float, over: bool) -> void:
		if not is_equal_approx(points, ask): _from = lerpf(_from, ask, _k); _k = 0.0
		ask = points; lim = accepted; bud = most; bad = over
		TBKit.a11y(self, "%s %d, %s %d" % [cap, ceili(ask), limit, floori(lim)], "img")
		if _k < 1.0: TBFx.run(self, 0.28, func(k: float): _k = TBIns.ease3(k); queue_redraw())
		queue_redraw()
	func _draw() -> void:
		var ci := get_canvas_item(); var w: float = size.x; var h: float = size.y
		var th := 12.0; var ty: float = h - th - 6.0; var cy: float = (ty - 6.0) * 0.5
		var ink: Color = TBIns.red() if bad else TBIns.ink()
		var now: float = lerpf(_from, ask, _k)
		var d: float = minf(40.0, ty - 8.0)
		TBBz.icon_medal(self, "scales", Vector2(d * 0.5 + 1.0, cy), d)
		var x: float = d + 12.0; var half: float = (w - x) * 0.5 - 8.0
		var fw: float = TBIns.say(ci, TBIns.fb(), x, cy, "%d" % ceili(now - 0.0001), TBKit.fsf(30.0), ink, 0.0, half * 0.4)
		TBIns.say(ci, TBIns.fr(), x + fw + 8.0, cy, cap, TBKit.fsf(15.0), TBIns.dim(), 0.0, half - fw - 8.0)
		var rw: float = TBIns.say(ci, TBIns.fb(), w, cy, "%d" % floori(lim), TBKit.fsf(22.0), TBIns.gold(), 1.0, half * 0.4)
		TBIns.say(ci, TBIns.fr(), w - rw - 8.0, cy, limit, TBKit.fsf(15.0), TBIns.dim(), 1.0, half - rw - 8.0)
		var full: float = maxf(maxf(bud, lim), 1.0) * 1.06
		TBIns.tube(ci, Rect2(0, ty, w, th), now / full, TBIns.red() if bad else TBIns.gold(), lim / full)

# =====================================================================================================================================================
## Where you stand in the world: every country is a grain on one rail, from nothing at the left to the strongest at the right; your flag stands at your place, the leader's at the end.
class Standing extends Control:
	var g: TBGame; var me := 0; var vals: Dictionary; var icon := ""; var cap := ""; var fig := ""; var rank := 0
	var _k := 1.0; var _top := 0; var _max := 1.0; var _lcol := 156.0; var _hov := -1
	func _init(game: TBGame, who: int, ic: String, caption: String, figure: String, place: int, values: Dictionary) -> void:
		g = game; me = who; icon = ic; cap = caption; fig = figure; rank = place; vals = values
		mouse_filter = Control.MOUSE_FILTER_PASS; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(220, maxf(52.0, TBIns.grow(36.0) + 12.0))
		for n in vals:
			if float(vals[n]) > _max or _top == 0: _max = maxf(float(vals[n]), 0.001); _top = n
		TBKit.a11y(self, "%s: %s, #%d" % [caption, figure, place], "img")
		mouse_exited.connect(func(): if _hov >= 0: _hov = -1; queue_redraw())
	func _ready() -> void: TBFx.run(self, 0.7, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _at(n: int) -> float:
		var x0: float = _lcol + 20.0; var x1: float = size.x - 58.0 * maxf(1.0, K.text_scale * 0.8)
		return lerpf(x0, x1, sqrt(clampf(float(vals[n]) / _max, 0.0, 1.0)))
	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouseMotion): return
		var best := -1; var bd := 9.0
		for n in vals:
			var d: float = absf(_at(n) - e.position.x)
			if d < bd or (d <= bd and n == me): bd = d; best = n
		if best != _hov: _hov = best; queue_redraw()
	func _get_tooltip(_p: Vector2) -> String: return "" if _hov < 0 else "%s: %s" % [g.dname(_hov), K.fmt(float(vals[_hov])) if float(vals[_hov]) >= 20.0 else "%.1f" % float(vals[_hov]) if fmod(float(vals[_hov]), 1.0) > 0.01 else str(int(vals[_hov]))]
	func _draw() -> void:
		var ci := get_canvas_item(); var h: float = size.y; var cy: float = h * 0.5
		var hc: bool = TBTokens.is_hc()
		_lcol = minf(160.0 * maxf(1.0, K.text_scale * 0.85), size.x * 0.42)
		TBBz.icon_medal(self, icon, Vector2(18.0, cy), 34.0)
		var gap: float = TBIns.grow(10.0)
		TBIns.say(ci, TBIns.fr(), 46.0, cy - gap, cap, TBKit.fsf(14.0), TBIns.dim(), 0.0, _lcol - 46.0)
		TBIns.say(ci, TBIns.fb(), 46.0, cy + gap, fig, TBKit.fsf(18.0), TBIns.ink(), 0.0, _lcol - 46.0)
		var x0: float = _lcol + 10.0; var x1: float = _at(_top)
		TBIns.tube(ci, Rect2(x0, cy - 2.5, x1 + 12.0 - x0, 5.0), 0.0, TBIns.gold())
		var xm: float = lerpf(x0, _at(me), _k)
		if not hc and xm > x0 + 4.0:
			var glow := PackedVector2Array([Vector2(x0 + 2.0, cy - 1.5), Vector2(xm, cy - 1.5), Vector2(xm, cy + 1.5), Vector2(x0 + 2.0, cy + 1.5)])
			TBBz.poly_g(ci, glow, PackedColorArray([TBTokens.with_a(TBTokens.P_BRASS, 0.12), TBTokens.P_BRASS_HI, TBTokens.P_BRASS_HI, TBTokens.with_a(TBTokens.P_BRASS, 0.12)]))
		for n in vals:                                                     # the world
			if n == me: continue
			var a: float = clampf(_k * 1.6 - 0.6 * (_at(n) / maxf(1.0, size.x)), 0.0, 1.0)
			draw_circle(Vector2(_at(n), cy), 3.6 if n == _hov else 2.6, TBTokens.with_a(TBTokens.P_BONE if not hc else TBTokens.c("ink_1"), (0.95 if n == _hov else 0.42) * a), true, -1.0, true)
		if _top != me: TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, _top), Vector2(_at(_top), cy), 20.0)
		if not hc: TBBzParts.soft_disc(ci, Vector2(xm, cy), 9.0, 7.0, TBTokens.with_a(TBTokens.P_BRASS_HI, 0.30))
		TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, me), Vector2(xm, cy), 28.0)
		TBIns.say(ci, TBIns.fb(), size.x, cy, "#%d" % rank, TBKit.fsf(18.0), TBIns.gold() if rank <= 3 and not hc else TBIns.ink(), 1.0)

# =====================================================================================================================================================
## The turn's gold as it lies in the chest: coins on edge in two troughs of one scale. Above, what comes in, one run of coins for each source; below, the same gold again: first the coins
## that go out (copper red), then those that stay (gold). At a loss the coins that are missing above are ghosts, taken from the treasury. A run lifts under the pointer and says its share.
class River extends Control:
	const LOSS := 1
	const KEPT := 2
	var src: Array = []; var dst: Array = []                                   # [[label, amount, kind, icon], ...]
	var net := 0.0; var caption := ""
	var _from: Dictionary = {}; var _k := 1.0; var _run := 1.0; var low := false; var _hov := -1; var _hit: Array = []
	func _init(small: bool = false) -> void:
		low = small; mouse_filter = Control.MOUSE_FILTER_PASS; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_exited.connect(func(): if _hov >= 0: _hov = -1; queue_redraw())
	## the figures of a nation's turn (TBGame.income): the two sides always weigh the same, so a turn at a loss draws on the treasury
	func from_income(g: TBGame, n: int) -> void:
		var t := TBI18n.T
		var inc := g.income(n)
		var trade: float = float(TBTrade.income(g, n)); var mods: float = float(inc["gold"]) - float(inc["tax"]) - float(inc["production"]) - trade
		var s: Array = [[t.call("bud_taxes"), float(inc["tax"]), 0, "tax"], [t.call("bud_provinces"), float(inc["production"]), 0, "flag"]]; var d: Array = []
		if trade > 0.5: s.append([t.call("trade"), trade, 0, "trade"])
		if mods > 0.5: s.append([t.call("bud_mods"), mods, 0, "scroll"])
		d.append([t.call("tkr_upkeep"), float(inc["upkeep"]), LOSS, "army"]); d.append([t.call("tkr_admin"), float(inc["admin"]), LOSS, "council"])
		if mods < -0.5: d.append([t.call("bud_mods"), -mods, LOSS, "scroll"])
		var infl: float = maxf(0.0, g.gold[n] * g.infl)
		var nt: float = float(inc["net"])
		if infl >= 1.0: d.append([t.call("infl_row"), infl, LOSS, "warn"])
		var left: float = nt - (infl if infl >= 1.0 else 0.0)
		if left >= 0.5: d.append([t.call("riv_kept"), left, KEPT, "treasury"])
		elif left <= -0.5: s.append([t.call("riv_drawn"), -left, LOSS, "treasury"])
		feed(s, d, nt, t.call("bud_per_turn"))
	func feed(s: Array, d: Array, n: float, c: String) -> void:
		var first: bool = src.is_empty()
		_from = {}
		for a in src: _from["s" + String(a[0])] = float(a[1])
		for a in dst: _from["d" + String(a[0])] = float(a[1])
		src = s; dst = d; net = n; caption = c
		for a in src + dst: if a.size() < 4: a.append("")
		custom_minimum_size = Vector2(240 if TBKit.narrow() else 300, _high())
		TBKit.a11y(self, "%s %s" % [K.signed(n), c], "img")
		if first:
			TBFx.run.call_deferred(self, 1.1, func(k: float): _run = k; queue_redraw())
			if TBFx.on(): _run = 0.0
		else: _k = 0.0; TBFx.run(self, 0.35, func(k: float): _k = TBIns.ease3(k); queue_redraw())
		queue_redraw()
	func _zn() -> float: return TBKit.fsf(13.0 if low else 15.0)
	func _zf() -> float: return TBKit.fsf(16.0 if low else 19.0)
	func _words() -> float: return (_zn() + _zf()) * 1.16                                       # name over figure
	func _th() -> float: return (26.0 if low else 36.0) * clampf(K.text_scale, 1.0, 1.4)          # the coins
	func _high() -> float: return ceilf(_words() * 2.0 + _th() * 2.0 + (44.0 if low else 56.0))
	func _amt(side: String, a: Array) -> float: return lerpf(float(_from.get(side + String(a[0]), 0.0 if not _from.is_empty() else float(a[1]))), float(a[1]), _k)
	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouseMotion): return
		var at := -1
		for i in _hit.size(): if (_hit[i][0] as Rect2).grow(3.0).has_point(e.position): at = i
		if at != _hov: _hov = at; queue_redraw()
	func _get_tooltip(_p: Vector2) -> String: return "" if _hov < 0 or _hov >= _hit.size() else "%s: %s · %d%%" % [_hit[_hov][1], _hit[_hov][2], roundi(float(_hit[_hov][3]) * 100.0)]
	func _draw() -> void:
		var ci := get_canvas_item(); var w: float = size.x; var th: float = _th(); var pad := 5.0; var inner: float = w - pad * 2.0
		var sums: Array = [0.001, 0.001]
		for side in 2:
			for a in (src if side == 0 else dst): sums[side] += _amt("s" if side == 0 else "d", a)
		var tot: float = maxf(sums[0], sums[1]); var y0: float = _words() + 10.0 + pad; var ys: Array = [y0 + th * 0.5, y0 + th * 1.5 + pad * 2.0 + (6.0 if low else 10.0)]
		_hit = []; var least: float = th * 0.72
		for side in 2:
			var list: Array = src if side == 0 else dst; var key: String = "s" if side == 0 else "d"; var y: float = ys[side]; var lens := PackedFloat32Array(); var short := 0.0; var wide := 0.0
			for a in list: lens.append(inner * _amt(key, a) / tot)
			for l in lens: short += maxf(0.0, least - l); wide += maxf(0.0, l - least)                    # even the smallest run holds one whole coin: the longer ones give way
			for i in lens.size(): lens[i] = least if lens[i] <= least else lens[i] - short * (lens[i] - least) / maxf(wide, 0.001)
			TBForge.channel(ci, Rect2(0.0, y - th * 0.5 - pad, w, th + pad * 2.0)) if TBForge.on() else draw_rect(Rect2(0.0, y - th * 0.5 - pad, w, th + pad * 2.0), TBTokens.c("paper_2"))
			var labels: Array = []; var x: float = pad; var count := 0
			for i in list.size():
				var a: Array = list[i]; var kind: int = int(a[2]); var r := Rect2(x, y - th * 0.5, lens[i], th); var v: float = _amt(key, a); var id: int = _hit.size(); var minus: bool = kind == LOSS
				var hot: float = TBLife.follow(self, "r%d" % id, id == _hov); var fig: String = K.signed(-v if minus else v)
				if TBTokens.is_hc(): draw_rect(r.grow_individual(-1.0, 0.0, -1.0, 0.0), TBTokens.c("neg") if minus else (TBTokens.c("pos") if kind == KEPT else TBTokens.c("ink_0")))
				else: count += _coins(ci, "mint_red" if kind == LOSS and side == 1 else "mint", r, count, clampf(_run * 1.45 - 0.45 * side, 0.0, 1.0), hot, 0.42 if side == 0 and minus else (1.0 if _hov < 0 or id == _hov else 0.62))
				labels.append([r.get_center().x, String(a[0]), fig, TBTokens.c("neg") if minus else (TBTokens.c("pos") if kind == KEPT else TBIns.ink()), String(a[3]), 1.0 if _hov < 0 or id == _hov else 0.55])
				_hit.append([r, String(a[0]), fig, v / maxf(float(sums[side]), 0.001)]); x += lens[i]
			_name(ci, labels, w, float(ys[0]) - th * 0.5 - pad - 6.0 - _words() * 0.5 if side == 0 else float(ys[1]) + th * 0.5 + pad + 7.0 + _words() * 0.5)
	## a run of coins on edge in `r`; `before`: how many lie in the trough already (they fall in one after another), returns how many it laid
	func _coins(ci: RID, id: String, r: Rect2, before: int, run: float, hot: float, a: float) -> int:
		var s: float = r.size.y / 30.0; var half: float = 10.4 * s; var span: float = r.size.x - half * 2.0 - 3.0; var n: int = maxi(1, roundi(span / (4.7 * s)) + 1); var step: float = span / (n - 1) if n > 1 else 0.0
		var u := TBForge._ui(id)
		if u.is_empty(): TBForge.rod(ci, r.grow_individual(-1.0, 0.0, -1.0, 0.0), TBIns.gold() if id == "mint" else TBIns.red()); return 1
		var t: RID = (u[0] as Texture2D).get_rid(); var z: Vector2 = (u[0] as Texture2D).get_size() / float(u[1]) * s; var x0: float = r.position.x + half + 1.0 if n > 1 else r.get_center().x; var head: float = run * (r.size.x / (4.7 * s) * (size.x / maxf(r.size.x, 1.0)) + 14.0)
		var lit: Color = Color.WHITE.lerp(TBTokens.CAST_LIT, hot)
		for i in n:
			var k: float = 1.0 if run >= 1.0 else TBIns.ease3(clampf((head - float(before + i)) / 14.0, 0.0, 1.0))
			if k <= 0.0: break
			var c := Vector2(x0 + step * i, r.get_center().y - (1.0 - k) * 18.0 - hot * 3.0)
			RenderingServer.canvas_item_add_texture_rect(ci, Rect2(c - z * 0.5, z), t, false, TBTokens.with_a(lit, a * k))
		return n
	## the names over or under a trough: each in the middle of its run, pushed aside only as far as its neighbours need; the thing that stands for it beside it where all have room
	func _name(ci: RID, labels: Array, w: float, cy: float) -> void:
		if labels.is_empty(): return
		var ws: Array = []; var xs: Array = []; var ic: float = _words() * 0.78; var need := 0.0; var words: Array = []; var all := 0.0
		for l in labels: words.append(maxf(TBBz.tw(TBIns.fr(), l[1], _zn()), TBBz.tw(TBIns.fb(), l[2], _zf()))); all += float(words[words.size() - 1]); need += float(words[words.size() - 1]) + ic + 24.0
		var fit: float = minf(1.0, (w - 9.0 * (labels.size() - 1)) / maxf(all, 1.0))                     # too long together: all of them a little smaller, none of them tiny
		for i in words.size(): words[i] = float(words[i]) * fit
		if need > w or low: ic = 0.0
		for v in words: ws.append(float(v) + (ic + 7.0 if ic > 0.0 else 0.0))
		var at := 0.0
		for i in labels.size(): xs.append(maxf(float(labels[i][0]) - float(ws[i]) * 0.5, at)); at = float(xs[i]) + float(ws[i]) + 9.0
		at = w
		for i in range(labels.size() - 1, -1, -1): xs[i] = minf(float(xs[i]), at - float(ws[i])); at = float(xs[i]) - 9.0
		for i in labels.size():
			var x: float = float(xs[i]); var l: Array = labels[i]; var dim_: float = l[5]
			if ic > 0.0: TBEmblem.draw(self, String(l[4]), Vector2(x + ic * 0.5, cy), ic, TBTokens.with_a(TBIns.ink(), dim_), true)
			var tx: float = x + (ic + 7.0 if ic > 0.0 else float(words[i]) * 0.5); var al: float = 0.0 if ic > 0.0 else 0.5
			TBIns.say(ci, TBIns.fr(), tx, cy - _zf() * 0.52, l[1], _zn(), TBTokens.with_a(TBIns.dim(), dim_), al, words[i])
			TBIns.say(ci, TBIns.fb(), tx, cy + _zn() * 0.62, l[2], _zf(), TBTokens.with_a(l[3], dim_), al, words[i])

# =====================================================================================================================================================
## The estates in their chamber: a hundred seats in a half circle, shared out by weight; a loyal order sits in bright brass, a sullen one in the dark, an angry one in red.
class Chamber extends Control:
	const SEATS := 96
	var parts: Array = []                                                      # [{w: share 0..1, l: loyalty 0..1, low: bool, icon, name, tip}]
	var fig := ""; var cap := ""
	var _k := 1.0; var _hov := -1; var _seat_at: Array = []
	func _init(p: Array, figure: String, caption: String) -> void:
		parts = p; fig = figure; cap = caption; mouse_filter = Control.MOUSE_FILTER_PASS; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(260, 176.0)
		TBKit.a11y(self, "%s %s" % [figure, caption], "img")
		mouse_exited.connect(func(): if _hov >= 0: _hov = -1; queue_redraw())
	func _ready() -> void: TBFx.run(self, 0.9, func(k: float): _k = k; queue_redraw())
	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouseMotion): return
		var hit := -1
		for s in _seat_at:
			if (s[0] as Vector2).distance_to(e.position) < 9.0: hit = int(s[1]); break
		if hit != _hov: _hov = hit; queue_redraw()
	func _get_tooltip(_p: Vector2) -> String: return "" if _hov < 0 else String(parts[_hov]["tip"])
	func _draw() -> void:
		var ci := get_canvas_item(); var hc: bool = TBTokens.is_hc()
		var c := Vector2(size.x * 0.5, size.y - 16.0); var rows := 5; var r0 := 62.0; var dr := 16.0
		var seats: Array = []                                                  # [angle, radius], ordered from the left wall to the right one
		var len_sum := 0.0
		for i in rows: len_sum += r0 + dr * i
		for i in rows:
			var r: float = r0 + dr * i; var n: int = roundi(SEATS * r / len_sum)
			for j in n: seats.append([PI + PI * (0.02 + 0.96 * float(j) / maxf(1.0, n - 1)), r])
		seats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if absf(a[0] - b[0]) > 0.0001 else a[1] < b[1])
		_seat_at = []
		var acc := 0.0; var who := 0; var w_sum := 0.0
		for p in parts: w_sum += float(p["w"])
		var mids: Array = []; var start_a: float = PI
		for p in parts:
			mids.append(start_a + PI * float(p["w"]) / maxf(0.001, w_sum) * 0.5); start_a += PI * float(p["w"]) / maxf(0.001, w_sum)
		if not hc: TBBz.disc(ci, c, r0 - 12.0, c - Vector2(0, 30), TBTokens.P_RAISED, TBTokens.with_a(TBTokens.P_GROUND, 0.0), r0)
		for i in seats.size():
			while who < parts.size() - 1 and float(i) + 0.5 > (acc + float(parts[who]["w"])) / w_sum * seats.size(): acc += float(parts[who]["w"]); who += 1
			var pop: float = clampf(_k * 2.2 - 1.2 * float(i) / seats.size(), 0.0, 1.0)
			if pop <= 0.0: continue
			var at: Vector2 = c + Vector2(cos(seats[i][0]), sin(seats[i][0])) * float(seats[i][1])
			var p2: Dictionary = parts[who]; var l: float = float(p2["l"])
			var col: Color = TBTokens.P_RED if bool(p2["low"]) else TBTokens.P_EDGE.lerp(TBTokens.P_BRASS_HI, clampf((l - 0.3) / 0.6, 0.0, 1.0))
			if hc: col = TBTokens.c("neg") if bool(p2["low"]) else TBTokens.c("ink_0")
			if _hov >= 0 and _hov != who: col = TBTokens.with_a(col, 0.35)
			var rr: float = 5.4 * TBIns.ease3(pop)
			if hc: draw_circle(at, rr, col, true, -1.0, true)
			else: TBBz.disc(ci, at + Vector2(0, 1.2), rr + 1.0, at, TBTokens.with_a(TBTokens.P_NIGHT, 0.6 * col.a), TBTokens.with_a(TBTokens.P_NIGHT, 0.0), rr + 1.4, 14); TBBz.disc(ci, at, rr, at - Vector2(rr, rr) * 0.5, TBTokens.with_a(col.lightened(0.28), col.a), TBTokens.with_a(col.darkened(0.42), col.a), rr * 1.7, 16)
			_seat_at.append([at, who])
		for i in parts.size():
			var m: Vector2 = c + Vector2(cos(mids[i]), sin(mids[i]) ) * (r0 + dr * rows + 12.0)
			TBBz.icon_medal(self, String(parts[i]["icon"]), m, 30.0, 1.0 if _hov == i else 0.0)
		TBIns.say(ci, TBIns.fb(), c.x, c.y - 20.0, fig, TBKit.fsf(24.0), TBIns.ink(), 0.5)
		TBIns.say(ci, TBIns.fr(), c.x, c.y + 2.0, cap, TBKit.fsf(13.0), TBIns.dim(), 0.5, 100.0)

# =====================================================================================================================================================
## You against them, line by line: your bar grows to the left of the middle in brass, theirs to the right in bone; the longer one is the stronger one.
class Duel extends Control:
	var g: TBGame; var a := 0; var b := 0; var rows: Array = []               # [[name, mine, theirs, my text, their text], ...]
	var _k := 1.0
	func _init(game: TBGame, me: int, foe: int, items: Array) -> void:
		g = game; a = me; b = foe; rows = items; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(240, _head() + _rh() * rows.size())
		var sp := PackedStringArray()
		for r in rows: sp.append("%s: %s / %s" % [r[0], r[3], r[4]])
		TBKit.a11y(self, ", ".join(sp), "img")
	func _head() -> float: return TBIns.grow(46.0)
	func _rh() -> float: return TBIns.grow(30.0)
	func _ready() -> void: TBFx.run(self, 0.7, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _draw() -> void:
		var ci := get_canvas_item(); var w: float = size.x; var hc: bool = TBTokens.is_hc()
		var mid := 72.0; var fw := 44.0
		for r in rows: mid = maxf(mid, TBBz.tw(TBIns.fr(), String(r[0]), TBKit.fsf(15.0)) + 26.0); fw = maxf(fw, maxf(TBBz.tw(TBKit.titling(700), String(r[3]), TBKit.fsf(20.0)), TBBz.tw(TBKit.titling(700), String(r[4]), TBKit.fsf(20.0))) + 4.0)
		mid = minf(mid, w * 0.34); fw = minf(fw, w * 0.2)
		var L: float = (w - mid) * 0.5 - fw - 14.0; var hy: float = _head() * 0.5 - 4.0; var fd: float = 34.0
		TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, a), Vector2(fd * 0.5, hy), fd); TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, b), Vector2(w - fd * 0.5, hy), fd)
		if w >= 420.0:                                                                  # on a screen held upright the two flags speak for themselves
			TBIns.say(ci, TBKit.titling(700), fd + 11.0, hy, g.dname(a), TBKit.fsf(20.0), TBTokens.P_BRASS_HI if not hc else TBIns.ink(), 0.0, w * 0.5 - fd - 42.0); TBIns.say(ci, TBKit.titling(700), w - fd - 11.0, hy, g.dname(b), TBKit.fsf(20.0), TBIns.ink(), 1.0, w * 0.5 - fd - 42.0)
		for i in rows.size():
			var r: Array = rows[i]; var cy: float = _head() + _rh() * (i + 0.5)
			var top: float = maxf(maxf(float(r[1]), float(r[2])), 0.001); var win: bool = float(r[1]) >= float(r[2]); var tie: bool = is_equal_approx(float(r[1]), float(r[2]))
			TBIns.say(ci, TBIns.fr(), w * 0.5, cy, String(r[0]), TBKit.fsf(15.0), TBIns.ink(), 0.5, mid - 20.0)
			var th := 9.0; var xl: float = (w - mid) * 0.5; var xr: float = (w + mid) * 0.5
			ci_flip(ci, xl, cy, L, th, float(r[1]) / top * _k, TBIns.gold() if win or hc else TBTokens.P_BRASS_LO.lerp(TBTokens.P_BRASS, 0.45))
			TBIns.tube(ci, Rect2(xr, cy - th * 0.5, L, th), float(r[2]) / top * _k, (TBTokens.P_SLATE if not win or tie else TBTokens.P_OFF) if not hc else TBTokens.c("ink_1"))
			TBIns.say(ci, TBKit.titling(700), xl - L - 14.0, cy, TBIns.roll(String(r[3]), _k), TBKit.fsf(20.0), (TBTokens.P_BRASS_HI if not hc else TBIns.ink()) if win else TBIns.dim(), 1.0, fw); TBIns.say(ci, TBKit.titling(700), xr + L + 14.0, cy, TBIns.roll(String(r[4]), _k), TBKit.fsf(20.0), TBIns.ink() if not win or tie else TBIns.dim(), 0.0, fw)
	func ci_flip(ci: RID, x: float, cy: float, L: float, th: float, f: float, col: Color) -> void:          # the same channel, filled from its right end
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(x, cy - th * 0.5)))
		TBIns.tube(ci, Rect2(0, 0, L, th), f, col)
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)

# =====================================================================================================================================================
## Why a sum is what it is: every reason pushes left (against) or right (for) from one middle line, as far as it weighs; the last line is the verdict against what it needs.
class Reasons extends Control:
	var rows: Array = []                                                       # [[text, points (signed), figure text], ...]
	var _k := 1.0; var _m := 1.0; var got := 0.0; var need := -1.0; var last := ""
	func _init(items: Array, score: float = 0.0, needed: float = -1.0, verdict: String = "") -> void:      # score, needed: the sum of the reasons and what it takes, drawn as a channel with a peg
		rows = items; got = score; need = needed; last = verdict; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for r in rows: _m = maxf(_m, absf(float(r[1])))
		custom_minimum_size = Vector2(240, _rh() * rows.size() + 4.0 + (_rh() + 10.0 if last != "" else 0.0))
		var sp := PackedStringArray()
		for r in rows: sp.append("%s %s" % [r[0], r[2]])
		if last != "": sp.append("%s %d / %d" % [last, roundi(got), roundi(need)])
		TBKit.a11y(self, ", ".join(sp), "img")
	func _rh() -> float: return maxf(26.0, TBKit.fsf(15.0) + 11.0)
	func _ready() -> void: TBFx.run(self, 0.6, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _draw() -> void:
		var ci := get_canvas_item(); var w: float = size.x
		var fw: float = TBIns.grow(40.0 if last == "" else 62.0); var bw: float = clampf(w * 0.34, 80.0, 220.0); var tw_: float = w - bw - fw - 14.0
		var xm: float = tw_ + 10.0 + bw * 0.5; var H: float = _rh() * rows.size()
		RenderingServer.canvas_item_add_rect(ci, Rect2(xm - 0.5, 2.0, 1.0, H), TBTokens.P_EDGE if not TBTokens.is_hc() else TBTokens.c("ink_1"))
		if last != "":
			var ly: float = H + 8.0 + _rh() * 0.5; var ok: bool = got >= need; var top: float = maxf(maxf(got, need) * 1.15, 1.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(0.0, H + 4.0, w, 1.0), TBTokens.with_a(TBTokens.P_LINE, 0.8))
			TBIns.say(ci, TBIns.fb(), 0.0, ly, last, TBKit.fsf(15.0), TBIns.ink(), 0.0, tw_)
			TBIns.tube(ci, Rect2(tw_ + 10.0, ly - 5.0, bw, 10.0), maxf(got, 0.0) / top * _k, TBIns.green() if ok else TBIns.red(), need / top)
			TBIns.say(ci, TBIns.fb(), w, ly, ("%d / %d" % [roundi(got), roundi(need)]).replace("-", "−"), TBKit.fsf(15.5), TBTokens.c("pos") if ok else TBTokens.c("neg"), 1.0, fw)
		for i in rows.size():
			var r: Array = rows[i]; var cy: float = 2.0 + _rh() * (i + 0.5); var v: float = float(r[1])
			TBIns.say(ci, TBIns.fr(), 0.0, cy, String(r[0]), TBKit.fsf(15.0), TBIns.dim(), 0.0, tw_)
			var L: float = maxf(bw * 0.5 * absf(v) / _m, 9.0) * _k; var th := 9.0
			var col: Color = TBIns.green() if v > 0.0 else TBIns.red()
			if absf(v) > 0.0:
				var bar := TBBzParts.rrect(xm if v > 0.0 else xm - L, cy - th * 0.5, xm + L if v > 0.0 else xm, cy + th * 0.5, 2.5)
				if TBTokens.is_hc(): TBBz.poly(ci, bar, col)
				else: TBBz.poly_g(ci, bar, TBBz.vgrad(bar, cy - th * 0.5, th, col.lightened(0.18), col.darkened(0.45)))
			TBIns.say(ci, TBIns.fb(), w, cy, String(r[2]), TBKit.fsf(15.5), TBTokens.c("pos") if v > 0.0 else (TBTokens.c("neg") if v < 0.0 else TBIns.ink()), 1.0, fw)

# =====================================================================================================================================================
## A figure out of a few: struck studs, filled up to it (a ruler's skill, a building's level).
class Studs extends Control:
	var n := 0; var most := 6; var icon := ""; var cap := ""
	func _init(ic: String, caption: String, value: int, of: int) -> void:
		icon = ic; cap = caption; n = value; most = of; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(110, maxf(46.0, TBIns.grow(28.0) + 14.0)); TBKit.a11y(self, "%s %d / %d" % [caption, value, of], "img")
	func _draw() -> void:
		var ci := get_canvas_item(); var cy: float = size.y * 0.5; var hc: bool = TBTokens.is_hc()
		TBBz.icon_medal(self, icon, Vector2(18, cy), 34.0)
		TBIns.say(ci, TBIns.fr(), 46.0, cy - TBIns.grow(9.5), cap, TBKit.fsf(14.0), TBIns.dim(), 0.0, size.x - 48.0)
		var step: float = minf(15.0, (size.x - 50.0) / most)
		for i in most:
			var at := Vector2(51.0 + step * i, cy + TBIns.grow(9.5)); var on: bool = i < n
			if hc: TBBz.ring_stroke(ci, at, 5.0, 1.5, TBTokens.c("ink_0"))
			if on: TBBz.disc(ci, at, 4.6, at - Vector2(2.5, 2.5), TBTokens.P_BRASS_HI.lightened(0.2) if not hc else TBTokens.c("ink_0"), TBTokens.P_BRASS_LO if not hc else TBTokens.c("ink_0"), 8.0, 16)
			elif not hc: TBBz.disc(ci, at, 4.6, at + Vector2(1.5, 3.0), TBTokens.P_LINE, TBTokens.P_NIGHT.darkened(0.4), 7.0, 16)

# =====================================================================================================================================================
## the emblem that stands for what a caption names ("Gold", "Army upkeep", "People (the capital)"), found by the caption itself so that it works in every language; "" = none
const SIGNS := {"gold": "gold", "fx_gold": "gold", "bud_taxes": "tax", "budget_tax": "tax", "trade": "trade", "cap_trade": "trade", "bud_provinces": "flag", "lands": "flag", "realm_upkeep": "army", "realm_admin": "council", "total_army": "army", "cap_army": "army",
	"army": "army", "tech": "research", "research": "research", "stability": "scales", "happiness": "happy", "manpower": "people", "hud_cap_man": "people", "govt": "council", "dp": "envoys", "mp": "move", "infamy": "infamy", "doctrine": "scroll",
	"spy_guard": "spy", "general": "general", "levy": "recruit", "dev": "develop", "econ": "coins", "terrain": "terrain", "supply": "supply", "ins_defense": "shield", "invest_econ": "invest", "invest_dev": "develop", "attrition": "grave",
	"grudge": "torch", "war_fx_env": "envoys", "war_fx_grudge": "torch", "war_fx_inf": "infamy", "war_score": "war", "cb": "scroll", "aim_label": "goals", "acc_cost": "envoys", "acc_chance": "scales", "income_net": "gold", "realm_people": "people",
	"vc_domination": "nations", "vc_conquest": "war", "vc_economic": "coins", "vc_technological": "research", "vc_diplomatic": "pact", "vc_diplomatic_a": "pact", "supply_line": "routes", "invest_limit": "warn", "resistance": "warn",
	"br_hold_you": "army", "br_hold_foe": "army", "br_left": "army", "br_claimed": "flag", "ev_defy_war": "war", "tag_province": "flag",
	"fx_mp": "move", "fx_dp": "envoys", "fx_stability": "scales", "fx_happy": "happy", "fx_infamy": "infamy", "fx_intel": "spy", "fx_army_pct": "army", "fx_army": "army", "fx_pop_pct": "people", "fx_pop": "people", "fx_dev": "develop",
	"fx_combat": "attack", "rtr_pious_d": "scales", "rtr_beloved_d": "happy"}
static var _signs := {}; static var _signs_l := ""
static func sign_of(caption: String) -> String:
	if _signs_l != TBI18n.lang:
		_signs_l = TBI18n.lang; _signs = {}
		for k in SIGNS:
			if not TBI18n.has_key(k): continue
			var w: String = String(TBI18n.T(k)).to_lower()                        # "war with {a}", "armies {d}%": the words without the blanks
			while w.contains("{") and w.contains("}"): w = w.substr(0, w.find("{")) + w.substr(w.find("}") + 1)
			w = w.replace("%", "").replace("  ", " ").strip_edges()
			if w != "": _signs[w] = SIGNS[k]
	var c := caption.to_lower()
	for cut in [" (", " · ", ":"]:
		var i := c.find(cut)
		if i > 0: c = c.substr(0, i)
	return String(_signs.get(c.replace("%", "").strip_edges(), ""))

## what an event effect touches, from its words: the longest caption that occurs in them
static func sign_in(text: String) -> String:
	var s := sign_of(text)
	if s != "": return s
	var t := text.to_lower(); var best := 0; var br := t.find(" (")
	if br > 0: t = t.substr(0, br)                                              # the words in brackets say where, not what
	for k in _signs:
		if String(k).length() > best and String(k).length() > 3 and t.contains(k): best = String(k).length(); s = _signs[k]
	return s

# =====================================================================================================================================================
## What a choice brings: each effect a coin with its figure beside it and its name under the figure; they flow in a row and wrap.
class Gains extends Control:
	var items: Array = []                                                      # [[caption, figure, tone -1 0 1, icon], ...]
	var low := false; var mid := false
	var _at: Array = []; var _wfor := -1.0; var _row_end := {}
	func _init(list: Array, small: bool = false, centred: bool = false) -> void:
		items = list; low = small; mid = centred; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for it in items:
			while it.size() < 4: it.append("")
			if String(it[3]) == "": it[3] = TBIns.sign_in(String(it[0]))
			if String(it[1]) in ["✓", "✕"]: it[1] = ""
		custom_minimum_size = Vector2(120.0, _lay(100000.0))
		var sp := PackedStringArray()
		for it in items: sp.append("%s %s" % [it[0], it[1]])
		TBKit.a11y(self, ", ".join(sp), "img")
		resized.connect(_fit)
	func _d() -> float: return 28.0 if low else 32.0
	func _zf() -> float: return TBKit.fsf(16.0 if low else 18.0)
	func _zc() -> float: return TBKit.fsf(13.0 if low else 14.0)
	func _fit() -> void:
		if size.x < 40.0 or absf(size.x - _wfor) < 0.5: return
		_wfor = size.x
		var h: float = _lay(size.x)
		if absf(h - custom_minimum_size.y) > 0.5: custom_minimum_size.y = h
		queue_redraw()
	func _wrap(s: String, room: float) -> Array:
		var out: Array = []; var cur := ""
		for wd in s.split(" ", false):
			var t: String = wd if cur == "" else cur + " " + wd
			if cur != "" and TBBz.tw(TBIns.fr(), t, _zc()) > room: out.append(cur); cur = wd
			else: cur = t
		if cur != "": out.append(cur)
		return out
	func _lay(w: float) -> float:                                               # places every effect, returns the height they take
		_at = []; _row_end = {}; var x := 0.0; var y := 0.0; var rowh := 0.0; var tx: float = _d() + 9.0; var gap := 22.0
		for it in items:
			var fw: float = TBBz.tw(TBIns.fb(), String(it[1]), _zf()); var cw: float = TBBz.tw(TBIns.fr(), String(it[0]), _zc())
			var need: float = tx + maxf(fw, cw)
			var ls: Array = [String(it[0])]
			if x > 0.0 and x + need > w: x = 0.0; y += rowh + 8.0; rowh = 0.0
			if need > w: ls = _wrap(String(it[0]), w - tx); need = w
			var lines: float = (_zf() * 1.12 if String(it[1]) != "" else 0.0) + _zc() * 1.24 * ls.size()
			var hh: float = maxf(_d() + 2.0, lines)
			_at.append([Vector2(x, y), hh, ls, lines]); rowh = maxf(rowh, hh); x += need + gap
			if not _at.is_empty(): _row_end[roundi(y)] = x - gap
		if mid and w < 90000.0:                                                  # each row stands in the middle of the window
			for a in _at: (a as Array)[0] = Vector2(a[0].x + maxf(0.0, (w - float(_row_end[roundi(a[0].y)])) * 0.5), a[0].y)
		return ceilf(y + rowh)
	func _draw() -> void:
		if _at.size() != items.size(): _lay(size.x)
		var ci := get_canvas_item(); var d: float = _d()
		for i in items.size():
			var it: Array = items[i]; var p: Vector2 = _at[i][0]; var hh: float = _at[i][1]; var ls: Array = _at[i][2]; var tone: int = int(it[2])
			var one: bool = float(_at[i][3]) <= d + 6.0
			var cy: float = p.y + (hh * 0.5 if one else d * 0.5 + 1.0)
			var col: Color = TBTokens.c("pos") if tone > 0 else (TBTokens.c("neg") if tone < 0 else TBIns.ink())
			if String(it[3]) != "": TBBz.icon_medal(self, String(it[3]), Vector2(p.x + d * 0.5, cy), d)
			else: TBBz.disc(ci, Vector2(p.x + d * 0.5, cy), 4.0, Vector2(p.x + d * 0.5 - 1.0, cy - 1.0), col, col.darkened(0.3), 6.0, 20)
			var y: float = p.y + (hh - float(_at[i][3])) * 0.5; var x: float = p.x + d + 9.0
			if String(it[1]) != "": TBIns.say(ci, TBIns.fb(), x, y + _zf() * 0.56, String(it[1]), _zf(), col); y += _zf() * 1.12
			for l in ls: TBIns.say(ci, TBIns.fr(), x, y + _zc() * 0.62, String(l), _zc(), TBIns.dim() if String(it[1]) != "" else TBIns.ink()); y += _zc() * 1.24

# =====================================================================================================================================================
## The realm over time: you as a field of brass, the strongest others as thin bone lines, every line ending in its flag. The pointer moves a hair line that reads every value of that turn.
class Tale extends Control:
	var g: TBGame; var me := 0; var ids: Array = []; var key := "p"
	var _k := 1.0; var _hx := -1.0
	func _init(game: TBGame, who: int) -> void:
		g = game; me = who; mouse_filter = Control.MOUSE_FILTER_PASS; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(260, 190.0)
		mouse_exited.connect(func(): _hx = -1.0; queue_redraw())
	func _ready() -> void: _go()
	func _go() -> void: TBFx.run(self, 0.8, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func show_key(k: String) -> void:
		key = k; _go(); queue_redraw()
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion: _hx = e.position.x; queue_redraw()
	func _pick() -> void:                                                       # you and the four that stand highest at the last sample
		var last: Dictionary = g.stats[g.stats.size() - 1]; var ns: PackedInt32Array = last["n"]; var arr: Array = []
		for i in ns.size():
			if ns[i] != me and g.alive[ns[i]] != 0: arr.append([float(last[key][i]), ns[i]])
		arr.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		ids = []
		for a in arr.slice(0, 4): ids.append(a[1])
		ids.append(me)
	func _draw() -> void:
		var ci := get_canvas_item(); var hc: bool = TBTokens.is_hc()
		var z: float = TBKit.fsf(12.0); var pl: float = TBIns.grow(38.0); var pr := 34.0; var pt := 12.0; var pb: float = z + 12.0
		var r := Rect2(pl, pt, size.x - pl - pr, size.y - pt - pb)
		TBBz.draw_well(ci, size.x, size.y, TBTokens.BZ_WELL, TBTokens.BZ_WELL_LINE)
		if g.stats.size() < 2:
			TBIns.say(ci, TBIns.fr(), size.x * 0.5, size.y * 0.5, TBI18n.T("rl_soon"), TBKit.fsf(15.0), TBIns.dim(), 0.5, size.x - 40.0); return
		_pick()
		var sr := {}; var x0 := 1e18; var x1 := -1e18; var ym := 1.0
		for n in ids:
			sr[n] = TBStats.series(g, n, key)
			for p in sr[n]: x0 = minf(x0, p[0]); x1 = maxf(x1, p[0]); ym = maxf(ym, p[1])
		if x1 <= x0: x1 = x0 + 1.0
		var top: float = TBStatChart.nice(ym)
		for i in 3:
			var y: float = roundf(r.end.y - r.size.y * i * 0.5) + 0.5
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), TBTokens.with_a(TBTokens.P_EDGE if not hc else TBTokens.c("ink_1"), 0.9 if i == 0 else 0.35), 1.0)
			TBIns.say(ci, TBIns.fr(), r.position.x - 7.0, y, K.fmt(top * i * 0.5) if key != "k" else "%.1f" % (top * i * 0.5), z, TBIns.dim(), 1.0)
		var at := func(p: Array) -> Vector2: return Vector2(r.position.x + (p[0] - x0) / (x1 - x0) * r.size.x, r.end.y - p[1] / top * r.size.y)
		var ends: Array = []
		for n in ids:
			var pts := PackedVector2Array()
			for p in sr[n]:
				var q: Vector2 = at.call(p)
				if q.x <= r.position.x + r.size.x * _k + 0.5: pts.append(q)
			if pts.is_empty(): continue
			var mine: bool = n == me
			if pts.size() >= 2:
				if mine and not hc:                                                   # your land under the line, lit at the top and gone at the foot
					var v := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
					for i in pts.size():
						v.append(pts[i]); v.append(Vector2(pts[i].x, r.end.y)); var h: float = (r.end.y - pts[i].y) / r.size.y
						c.append(TBTokens.with_a(TBTokens.P_BRASS, 0.12 + 0.34 * h)); c.append(TBTokens.with_a(TBTokens.P_BRASS, 0.02))
						if i > 0: var b: int = i * 2; ix.append_array(PackedInt32Array([b - 2, b, b - 1, b - 1, b, b + 1]))
					RenderingServer.canvas_item_add_triangle_array(ci, ix, v, c)
				if mine: draw_polyline(pts, TBTokens.with_a(TBTokens.P_NIGHT, 0.7), 5.0, true)
				draw_polyline(pts, TBIns.gold().lightened(0.12) if mine else TBTokens.with_a(TBTokens.P_BONE if not hc else TBTokens.c("ink_1"), 0.42), 2.4 if mine else 1.4, true)
			ends.append([n, pts[pts.size() - 1]])
		ends.sort_custom(func(a: Array, b: Array) -> bool: return a[1].y < b[1].y)      # flags at the ends, pushed apart so that none covers another
		var last_y := -100.0
		var ys: Array = []
		for e in ends: last_y = maxf(e[1].y, last_y + 19.0); ys.append(last_y)
		var over: float = maxf(0.0, last_y - (size.y - 12.0))
		for i in ends.size():
			var mine2: bool = ends[i][0] == me
			TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, ends[i][0]), Vector2(ends[i][1].x + 16.0, maxf(12.0, float(ys[i]) - over)), 22.0 if mine2 else 17.0)
		for i in 3:
			var t: float = lerpf(x0, x1, i * 0.5); var tx: float = r.position.x + r.size.x * i * 0.5
			TBIns.say(ci, TBIns.fr(), tx, size.y - 4.0 - z * 0.5, _year(t), z, TBIns.dim(), i * 0.5)
		if _hx > r.position.x - 4.0 and _hx < r.end.x + 6.0:
			var best: Array = sr[me][0]
			for p in sr[me]:
				if absf(at.call(p).x - _hx) < absf(at.call(best).x - _hx): best = p
			var hx: float = at.call(best).x
			draw_line(Vector2(hx, r.position.y), Vector2(hx, r.end.y), TBTokens.with_a(TBIns.ink(), 0.5), 1.0)
			var lines: Array = []
			for n in ids:
				for p in sr[n]:
					if p[0] == best[0]: lines.append([p[1], n]); draw_circle(at.call(p), 3.6 if n == me else 2.6, TBIns.gold() if n == me else TBIns.ink(), true, -1.0, true)
			lines.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
			var lh: float = TBKit.fsf(14.0) + 7.0; var bw := 0.0; var zl: float = TBKit.fsf(13.5)
			for l in lines: bw = maxf(bw, 54.0 + TBBz.tw(TBIns.fr(), g.dname(l[1]), zl) + TBBz.tw(TBIns.fb(), _fig(l[0]), zl))
			bw = maxf(bw, TBBz.tw(TBIns.fb(), _year(best[0]), zl) + 24.0)
			var bh: float = lh * (lines.size() + 1) + 10.0
			var bx: float = hx + 12.0 if hx + 12.0 + bw < size.x else hx - 12.0 - bw; var by: float = clampf(size.y * 0.5 - bh * 0.5, 2.0, maxf(2.0, size.y - bh - 2.0))
			TBBz.poly(ci, TBBz.scoop(bx, by, bx + bw, by + bh, 5.0), TBTokens.with_a(TBTokens.P_NIGHT, 0.95) if not hc else TBTokens.c("paper_0")); TBBz.outline(ci, TBBz.scoop(bx, by, bx + bw, by + bh, 5.0), TBTokens.P_LINE, 1.0)
			TBIns.say(ci, TBIns.fb(), bx + 12.0, by + 5.0 + lh * 0.5, _year(best[0]), zl, TBIns.gold())
			for i in lines.size():
				var cy: float = by + 5.0 + lh * (i + 1.5)
				TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, lines[i][1]), Vector2(bx + 18.0, cy), 15.0)
				TBIns.say(ci, TBIns.fr(), bx + 31.0, cy, g.dname(lines[i][1]), zl, TBIns.ink() if lines[i][1] == me else TBIns.dim())
				TBIns.say(ci, TBIns.fb(), bx + bw - 11.0, cy, _fig(lines[i][0]), zl, TBIns.ink(), 1.0)
	func _fig(v: float) -> String: return "%.1f" % v if key == "k" else K.fmt(v)
	func _year(t: float) -> String:
		for s in g.stats:
			if float(s["t"]) >= t - 0.5: return TBI18n.year(int(s["y"]))
		return TBI18n.year(g.year)

# =====================================================================================================================================================
## a bare channel of a given height, for a line that already has its words
class Thin extends Control:
	var frac := 0.0; var col := Color.WHITE; var mark := -1.0; var _k := 1.0
	func _init(f: float, c: Color = Color.TRANSPARENT, high: float = 6.0, goal: float = -1.0) -> void:
		frac = f; col = c if c.a > 0.0 else TBIns.gold(); mark = goal; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_SHRINK_CENTER
		custom_minimum_size = Vector2(40, high + 4.0)
	func _ready() -> void: TBFx.run(self, 0.6, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _draw() -> void: TBIns.tube(get_canvas_item(), Rect2(1.0, 2.0, size.x - 2.0, size.y - 4.0), frac * _k, col, mark)

# =====================================================================================================================================================
## Facts that are no part of anything: a sign, the figure, its name under it, in even columns without lines.
class Facts extends Control:
	var items: Array = []; var cols := 3                                       # [[caption, figure, tone, icon], ...]
	var _wfor := -1.0; var _n := 3; var _k := 1.0
	func _ready() -> void: TBFx.run(self, 0.6, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _init(list: Array, columns: int = 3) -> void:
		items = list; cols = columns; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for it in items:
			while it.size() < 4: it.append("")
			if String(it[3]) == "": it[3] = TBIns.sign_of(String(it[0]))
			if String(it[3]) == "": it[3] = "info"
		_n = cols; custom_minimum_size = Vector2(120, _rh() * ceili(float(items.size()) / _n))
		var sp := PackedStringArray()
		for it in items: sp.append("%s: %s" % [it[0], it[1]])
		TBKit.a11y(self, ", ".join(sp), "img"); resized.connect(_fit)
	func _rh() -> float: return maxf(46.0, TBIns.grow(31.0) + 14.0)
	func _fit() -> void:
		if size.x < 40.0 or absf(size.x - _wfor) < 0.5: return
		_wfor = size.x; var n: int = clampi(int(size.x / (118.0 * maxf(1.0, K.text_scale * 0.85))), 1, cols)
		var need := 0.0                                                          # as many columns as the longest entry leaves room for
		for it in items: need = maxf(need, maxf(TBBz.tw(TBIns.fb(), String(it[1]), TBKit.fsf(17.0)), TBBz.tw(TBIns.fr(), String(it[0]), TBKit.fsf(13.0))))
		while n > 1 and (need + 50.0) * 0.96 > size.x / n: n -= 1
		if n != _n: _n = n; custom_minimum_size.y = _rh() * ceili(float(items.size()) / _n)
		queue_redraw()
	func _draw() -> void:
		var ci := get_canvas_item(); var cw: float = size.x / _n; var g: float = TBIns.grow(9.4)
		for i in items.size():
			var it: Array = items[i]; var x: float = cw * (i % _n); var cy: float = _rh() * (floorf(float(i) / _n) + 0.5); var tone: int = int(it[2])
			TBBz.icon_medal(self, String(it[3]), Vector2(x + 17.0, cy), 32.0)
			TBIns.say(ci, TBIns.fb(), x + 42.0, cy - g * 0.92, TBIns.roll(String(it[1]), _k), TBKit.fsf(17.0), TBTokens.c("pos") if tone > 0 else (TBTokens.c("neg") if tone < 0 else TBIns.ink()), 0.0, cw - 50.0)
			TBIns.say(ci, TBIns.fr(), x + 42.0, cy + g, String(it[0]), TBKit.fsf(13.0), TBIns.dim(), 0.0, cw - 50.0)
