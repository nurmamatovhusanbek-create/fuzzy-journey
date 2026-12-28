## The history tree screen (engine/path.gd). Time runs from left to right: five branches as rows, each opening into its fork, the nation's own in the middle, the last chapter at the right end.
## The chosen step's page stands beside the tree; on a phone held upright the tree is narrower and the page opens over it. Every step is a real button: pointer, touch, keyboard, screen reader.
class_name TBPathView
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T
static var _live: WeakRef = null                                   # the open screen, told when the state changes

const ROWS := ["crown", "war", "own", "gold", "mind"]
const TINT := {"crown": "state", "war": "war", "own": "envoy", "gold": "gold", "mind": "lore"}
const ICON := {
	"crown1": "annals", "crown2a": "decrees", "crown2b": "council", "crown3a": "supply", "crown3b": "terms", "war1": "recruit", "war2a": "attack", "war2b": "fortress", "war3a": "wars", "war3b": "settle",
	"gold1": "coin", "gold2a": "trade", "gold2b": "workshop", "gold3a": "market", "gold3b": "develop", "mind1": "library", "mind2a": "star", "mind2b": "research", "mind3a": "crown", "mind3b": "lamp",
	"legacy": "goals", "own1": "flag", "own2a": "host", "own2b": "pact", "own3": "crown"}
enum St { DONE, NOW, OPEN, FAR, SHUT }

static func state_of(g: TBGame, n: int, i: int) -> int:
	if TBPath.done(g, n, i): return St.DONE
	if TBPath.current(g, n) == i: return St.NOW
	if TBPath.shut(g, n, i): return St.SHUT
	if i == TBPath.LEGACY: return St.OPEN if TBPath.ends(g, n) >= TBPath.LEGACY_ENDS else St.FAR
	return St.OPEN if TBPath.reached(g, n, i) else St.FAR

static func name_of(g: TBGame, n: int, i: int) -> String: return String(TBPath.words(g, n, i, TBI18n.lang)[0])
static func line_of(g: TBGame, n: int, i: int) -> String: return String(TBPath.words(g, n, i, TBI18n.lang)[1])

## can the player begin anything right now (the mark on the dock)
static func idle(g: TBGame, n: int) -> bool:
	if TBPath.current(g, n) >= 0: return false
	for i in TBPath.NODES.size(): if bool(TBPath.can_start(g, n, i)["ok"]): return true
	return false

## the gains of a step as rows [text, figure, tone]
static func gains(g: TBGame, n: int, fx: Dictionary) -> Array:
	var out: Array = []
	for k in ["income", "levy", "combat", "research", "admin", "stab", "gold", "dp", "walls", "claims", "calm"]:
		if not fx.has(k) or float(fx[k]) == 0.0: continue
		var v: float = float(fx[k]); var fig := ""
		match k:
			"admin": fig = "−%d%%" % int(round(v * 100.0))
			"calm": fig = "−%d" % int(v)
			"claims": fig = "%d" % int(v)
			"gold": fig = "+%s" % K.fmt(v * g.labour(n))
			"stab", "dp", "walls": fig = "+%d" % int(v)
			_: fig = "+%d%%" % int(round(v * 100.0))
		out.append([String(T.call("pfx_" + k)), fig, 1])
	return out

## everything the finished steps give together
static func total(g: TBGame, n: int) -> Dictionary:
	return {"income": TBPath.income_mul(g, n) - 1.0, "levy": TBPath.levy_mul(g, n) - 1.0, "combat": TBPath.combat_mul(g, n) - 1.0, "research": TBPath.research_mul(g, n) - 1.0,
		"admin": 1.0 - TBPath.admin_mul(g, n), "stab": TBPath.stab_add(g, n)}

static func year_done(g: TBGame, n: int, i: int) -> String:
	for k in range(g.log.size() - 1, -1, -1):
		var e: Dictionary = g.log[k]
		if String(e.get("kind", "")) == "path" and int(e.get("a", 0)) == n and int(e.get("i", -1)) == i: return TBChron.year_text(g.start_year + (g.start_month + int(e["turn"]) * 6) / 12)
	return ""

# ---------------------------------------------------------------------------------------------------------------------------------------- one step
class Node_ extends Button:
	var i := 0
	var st := 0
	var nm := ""
	var sub := ""
	var tint := "ink"
	var sel := false
	var stacked := false                     # the medallion above its name (a narrow tree)
	var part := 0.0                          # of the work, 0..1
	var big := false
	func _init(k: int) -> void:
		i = k; flat = true; focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for s in ["normal", "hover", "pressed", "focus", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
		for sg in [mouse_entered, mouse_exited, focus_entered, focus_exited]: (sg as Signal).connect(queue_redraw)
	func med_d() -> float: return (66.0 if big else 42.0) if not stacked else (64.0 if big else 42.0)
	func med_c() -> Vector2: return Vector2(size.x * 0.5, 8.0 + med_d() * 0.5) if stacked else Vector2(8.0 + med_d() * 0.5, size.y * 0.5)
	func _draw() -> void:
		var ci := get_canvas_item()
		var ht: float = TBLife.follow(self, "hot", is_hovered()); var on: float = TBLife.follow(self, "on", sel, 0.14, 0.2)
		var live: bool = st == St.DONE or st == St.NOW or st == St.OPEN
		var w := size.x; var h := size.y
		if TBTokens.is_hc():
			draw_rect(Rect2(1, 1, w - 2, h - 2), TBTokens.c("paper_1")); draw_rect(Rect2(1, 1, w - 2, h - 2), TBTokens.c("ink_0") if sel else TBTokens.c("rule"), false, 3.0 if sel else 1.0)
		else:
			var fill: Color = TBTokens.with_a(TBTokens.BZ_BTN_A, clampf((0.55 if st == St.OPEN or st == St.NOW else (0.30 if st == St.DONE else 0.0)) + 0.25 * ht + 0.35 * on, 0.0, 1.0))
			var edge: Color = TBTokens.with_a(TBTokens.c("brass_lt"), clampf((0.42 if st == St.OPEN else (0.8 if st == St.NOW else (0.22 if st == St.DONE else 0.0))) + 0.3 * ht + 0.6 * on, 0.0, 1.0))
			if fill.a > 0.01 or edge.a > 0.01: TBBz.draw_well(ci, w, h, fill, edge)
		var c := med_c(); var d: float = med_d() * (1.0 + 0.05 * maxf(ht, on))
		TBBz.medallion(ci, c, d, TBTokens.enamel(tint if live else "ink"), maxf(0.7 * ht, on))
		var ic: String = TBPathView.ICON.get(String(TBPath.NODES[i]["id"]), "star")
		var gc: Color = TBTokens.ink_for(TBTokens.BZ_IVORY) if live else TBTokens.with_a(TBTokens.ink_for(TBTokens.BZ_DIM), 0.45 if st == St.SHUT else 0.8)
		var bl: Color = TBTokens.ink_for(TBTokens.c("brass_lt"))
		if not TBEmblem.draw(self, ic, c, d * 0.5, gc, true): TBBzIcons.draw(self, ic, c, d * 0.46, gc)
		if st == St.DONE:
			draw_arc(c, d * 0.5 + 3.0, 0.0, TAU, 48, TBTokens.with_a(bl, 0.85), 1.6, true)
			var k := c + Vector2(d * 0.36, d * 0.36)
			TBBz.medallion(ci, k, 17.0, TBTokens.enamel("people")); TBBzIcons.draw(self, "check", k, 10.0, TBTokens.ink_for(TBTokens.BZ_IVORY), 2.4)
		elif st == St.NOW:
			draw_arc(c, d * 0.5 + 4.0, 0.0, TAU, 48, TBTokens.with_a(TBTokens.c("brass"), 0.25), 3.0, true)
			draw_arc(c, d * 0.5 + 4.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, part), 48, bl, 3.0, true)
		var f: Font = K.cinzel(700); var fb: Font = K.alegreya(500)
		var tz: float = K.fsf(15.5 if big else 14.0) if not stacked else K.fsf(13.0)
		var sz: float = K.fsf(12.5)
		var col: Color = TBTokens.ink_for(TBTokens.BZ_IVORY) if live else TBTokens.with_a(TBTokens.ink_for(TBTokens.BZ_DIM), 0.6 if st == St.SHUT else 0.95)
		var scol: Color = TBTokens.ink_for(TBTokens.c("brass_lt")) if st == St.NOW else TBTokens.ink_for(TBTokens.BZ_DIM)
		if st == St.SHUT: scol = TBTokens.with_a(scol, 0.6)
		var x0: float = 4.0 if stacked else c.x + med_d() * 0.5 + 11.0
		var maxw: float = w - x0 - (4.0 if stacked else 8.0)
		var ls: Array = TBPathView.wrap2(f, nm, tz, maxw)
		var lh: float = tz * 1.05
		var tot: float = lh * float(ls.size()) + (sz * 1.12 if sub != "" else 0.0)
		var y: float = (c.y + med_d() * 0.5 + 7.0) if stacked else (h - tot) * 0.5
		var z: float = tz                                                 # both lines at one size
		for l0 in ls: z = minf(z, tz * maxw / maxf(1.0, TBBz.tw(f, l0, tz)))
		for l in ls:
			var lx: float = x0 + ((maxw - TBBz.tw(f, l, z)) * 0.5 if stacked else 0.0)
			TBBz.text(ci, f, Vector2(lx, y + tz * 0.86), l, z, col)
			y += lh
		if sub != "":
			var s2: float = sz
			var sl: Array = TBPathView.wrap2(fb, sub, sz, maxw) if stacked else [sub]
			for q0 in sl: s2 = minf(s2, sz * maxw / maxf(1.0, TBBz.tw(fb, q0, sz)))
			for q in sl:
				TBBz.text(ci, fb, Vector2(x0 + ((maxw - TBBz.tw(fb, q, s2)) * 0.5 if stacked else 0.0), y + sz), q, s2, scol); y += sz * 1.12
		if has_focus() and TBFrame.kbd_nav: draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), TBTokens.BZ_HI, false, 2.0)

## one line when it fits, else the two lines whose wider one is shortest
static func wrap2(f: Font, s: String, z: float, maxw: float) -> Array:
	if TBBz.tw(f, s, z) <= maxw: return [s]
	var best: Array = [s]; var bw := 1.0e9
	for i in range(1, s.length() - 1):
		if s[i] != " ": continue
		var a := s.substr(0, i); var b := s.substr(i + 1)
		var m := maxf(TBBz.tw(f, a, z), TBBz.tw(f, b, z))
		if m < bw: bw = m; best = [a, b]
	return best

# ---------------------------------------------------------------------------------------------------------------------------------------- the tree
class Tree_ extends Control:
	signal chosen(i: int)
	var g: TBGame
	var n := 0
	var sel := -1
	var nodes: Array = []
	var heads: Array = []
	var narrow := false
	var _k := 1.0                             # how far the lines have been drawn (the opening)
	const HEAD := 20.0                        # a narrow tree gives the branch its name on a line of its own; a wide one has room over the first step
	const IN := 10.0
	func _band() -> float: return _row_h() * 2.0 + 14.0 + (HEAD if narrow else 0.0)
	func _top() -> float: return 5.0 + (HEAD if narrow else 0.0)
	func _init(gg: TBGame, me: int) -> void:
		g = gg; n = me; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in TBPath.NODES.size():
			var b := Node_.new(i); b.tint = TBPathView.TINT[String(TBPath.NODES[i]["b"])] if i != TBPath.LEGACY else "gold"; b.big = i == TBPath.LEGACY
			b.pressed.connect(func(): chosen.emit(i))
			nodes.append(b); add_child(b)
		for r in TBPathView.ROWS:
			var l := K.caps(String(TBPathView.T.call("path_b_" + r, {"n": g.dname(n)})), 12, TBTokens.c("brass")); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; heads.append(l); add_child(l)
		resized.connect(_place)
		refresh()
	func _ready() -> void:
		if TBFx.on(TBFx.LIGHT): _k = 0.0; TBFx.run(self, 0.7, func(v: float): _k = v; queue_redraw())
	func refresh() -> void:
		for b in nodes:
			var i: int = b.i
			b.st = TBPathView.state_of(g, n, i); b.nm = TBPathView.name_of(g, n, i); b.sel = i == sel
			b.sub = ""
			match int(b.st):
				St.DONE: b.sub = TBPathView.year_done(g, n, i)
				St.NOW: b.sub = TBPathView.T.call("path_left", {"k": int(g.path_left[n])}); b.part = 1.0 - float(g.path_left[n]) / float(TBPath.turns(i))
				St.OPEN: b.sub = TBPathView.T.call("path_turns", {"k": TBPath.turns(i)})
				St.FAR: if i == TBPath.LEGACY: b.sub = TBPathView.T.call("path_n_ends", {"h": TBPath.ends(g, n), "n": TBPath.LEGACY_ENDS})
				St.SHUT: b.sub = TBPathView.T.call("path_closed")
			K.a11y(b, "%s. %s. %s" % [b.nm, b.sub, TBPathView.line_of(g, n, i)], "button")
			b.queue_redraw()
		queue_redraw()
	func pick(i: int) -> void:
		sel = i
		for b in nodes: b.sel = b.i == i; b.queue_redraw()
	func _row_h() -> float: return (118.0 if narrow else 54.0) * clampf(K.text_scale, 1.0, 2.0)
	func _place() -> void:
		var w := size.x
		if w < 40.0: return
		var nar: bool = w < 700.0
		if nar != narrow or custom_minimum_size.y == 0.0:
			narrow = nar
		var rh := _row_h(); var band := _band()
		var gap: float = 10.0 if narrow else 28.0
		var last_w: float = 0.0 if narrow else 156.0
		var cw: float = (w - last_w - (0.0 if narrow else 44.0) - IN * 2.0 - gap * 2.0) / 3.0
		for b in nodes:
			var nd: Dictionary = TBPath.NODES[b.i]
			b.stacked = narrow
			if b.i == TBPath.LEGACY:
				b.stacked = true
				if narrow: b.size = Vector2(minf(w, 260.0), 128.0 * clampf(K.text_scale, 1.0, 2.0)); b.position = Vector2((w - b.size.x) * 0.5, band * 5.0 + 6.0)
				else: b.size = Vector2(last_w, 132.0 * clampf(K.text_scale, 1.0, 2.0)); b.position = Vector2(w - last_w, band * 2.5 - b.size.y * 0.5 + 6.0)
				b.queue_redraw(); continue
			var r: int = TBPathView.ROWS.find(String(nd["b"])); var s: int = int(nd["s"])
			b.size = Vector2(cw, rh - 5.0)
			b.position = Vector2(IN + float(nd["t"]) * (cw + gap), band * float(r) + _top() + (rh * 0.5 if s < 0 else rh * float(s)) + 2.0)
			b.queue_redraw()
		for r in heads.size(): heads[r].position = Vector2(14.0, band * float(r) + 6.0); heads[r].size = heads[r].get_combined_minimum_size()
		var hh: float = band * 5.0 + ((142.0 * clampf(K.text_scale, 1.0, 2.0)) if narrow else 0.0)
		if absf(custom_minimum_size.y - hh) > 0.5: custom_minimum_size.y = hh
		queue_redraw()
	func _link(a: Node_, b: Node_, lit: bool, dead: bool, t: float) -> void:
		var p0 := a.position + Vector2(a.size.x, a.size.y * 0.5); var p1 := b.position + Vector2(0.0, b.size.y * 0.5)
		if narrow and b.big: p0 = a.position + Vector2(a.size.x * 0.5, a.size.y); p1 = b.position + Vector2(b.size.x * 0.5, 0.0)
		var col: Color = TBTokens.ink_for(TBTokens.c("brass_lt")) if lit else TBTokens.with_a(TBTokens.c("rule") if TBTokens.on_paper() else TBTokens.BZ_LO, 0.35 if dead else 0.9)
		var pts := PackedVector2Array()
		var m: float = maxf(14.0, (p1.x - p0.x) * 0.5)
		for k in 17:
			var u: float = float(k) / 16.0
			if u > t: break
			pts.append(p0.bezier_interpolate(p0 + Vector2(m, 0), p1 - Vector2(m, 0), p1, u))
		if pts.size() > 1: draw_polyline(pts, col, 2.6 if lit else 1.4, true)
	func _draw() -> void:
		var band := _band()
		var right: float = size.x if narrow else size.x - 156.0 - 30.0
		for r in 5:                                                       # a branch lies on its own strip of enamel
			var en: Array = TBTokens.enamel(TBPathView.TINT[TBPathView.ROWS[r]])
			if TBTokens.is_hc(): draw_rect(Rect2(0, band * float(r), right, band - 6.0), TBTokens.c("rule"), false, 1.0); continue
			TBBz.shift(get_canvas_item(), Vector2(0.0, band * float(r)))
			TBBz.draw_well(get_canvas_item(), right, band - 8.0, TBTokens.with_a(en[0] as Color, 0.34), TBTokens.with_a(en[1] as Color, 0.35))
			TBBz.unshift(get_canvas_item())
		for b in nodes:
			var tier: float = float(TBPath.NODES[b.i]["t"])
			for p in (TBPath.NODES[b.i]["pre"] as Array):
				var a: Node_ = nodes[int(p)]
				var lit: bool = a.st == St.DONE and (b.st == St.DONE or b.st == St.NOW)
				_link(a, b, lit, b.st == St.SHUT or a.st == St.SHUT, clampf(_k * 3.0 - (tier - 1.0), 0.0, 1.0))
		if not narrow:                                                    # the ends of the branches run into the last chapter
			var lg: Node_ = nodes[TBPath.LEGACY]
			for b in nodes:
				if int(TBPath.NODES[b.i]["t"]) == 2: _link(b, lg, b.st == St.DONE, b.st != St.DONE, clampf(_k * 3.0 - 2.0, 0.0, 1.0))

# ---------------------------------------------------------------------------------------------------------------------------------------- the page of a step
static func _rows(box: VBoxContainer, rows: Array) -> void:
	for r in rows:
		var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 10)
		var t := K.label(String(r[0]), 15, TBTokens.c("ink_1")); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size.x = 60
		line.add_child(t)
		var v := K.num(String(r[1]), 16, TBTokens.c("pos") if int(r[2]) > 0 else TBTokens.c("ink_0")); line.add_child(v)
		box.add_child(line)

static func detail(g: TBGame, n: int, i: int, on_cmd: Callable) -> VBoxContainer:
	var v := K.vbox(8); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nd: Dictionary = TBPath.NODES[i]; var st := state_of(g, n, i)
	var t := K.title(name_of(g, n, i), 22, TBTokens.c("ink_0")); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.custom_minimum_size.x = 60
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 14)
	var live: bool = st != St.FAR and st != St.SHUT
	var md := Medal_.new(String(ICON.get(String(nd["id"]), "star")), ("gold" if i == TBPath.LEGACY else String(TINT[String(nd["b"])])) if live else "ink")
	top.add_child(md); t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(t); v.add_child(top)
	v.add_child(K.para_bz("[i]%s[/i]" % line_of(g, n, i), 16.0, 1.32, TBTokens.ink_for(TBTokens.BZ_DIM)))
	v.add_child(_air(4)); v.add_child(K.caps(T.call("path_gives"), 12, TBTokens.c("brass")))
	_rows(v, gains(g, n, nd["fx"]))
	if st == St.DONE:
		var y := year_done(g, n, i)
		v.add_child(K.para_bz(T.call("path_done_y", {"y": y}) if y != "" else T.call("err_path_done"), 15.0, 1.3, TBTokens.ink_for(TBTokens.c("brass"))))
		return v
	if st == St.NOW:
		v.add_child(K.para_bz(T.call("path_left", {"k": int(g.path_left[n])}), 17.0, 1.3, TBTokens.ink_for(TBTokens.c("brass_lt"))))
		var bar := ProgressLine.new(1.0 - float(g.path_left[n]) / float(TBPath.turns(i))); v.add_child(bar)
		v.add_child(K.para_bz(T.call("path_drop_d"), 15.0, 1.3, TBTokens.ink_for(TBTokens.BZ_DIM)))
		var gb := K.button(T.call("path_drop"), func(): on_cmd.call({"cmd": "pathDrop"})); gb.name = "path_drop"; gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(gb)
		return v
	if st == St.SHUT:
		v.add_child(K.para_bz(T.call("err_path_shut"), 15.0, 1.3, TBTokens.ink_for(TBTokens.BZ_DIM)))
		return v
	var c := TBPath.can_start(g, n, i)
	v.add_child(_air(4)); v.add_child(K.caps(T.call("path_asks"), 12, TBTokens.c("brass")))
	var asks: Array = []
	var pre: Array = nd["pre"]
	if not pre.is_empty() and not TBPath.reached(g, n, i):
		var ns := PackedStringArray()
		for p in pre: ns.append(name_of(g, n, int(p)))
		asks.append([false, T.call("path_n_pre", {"x": (" / " if bool(nd.get("any", false)) else ", ").join(ns)})])
	for q in TBPath.needs(g, n, i): asks.append([bool(q["ok"]), T.call("path_n_" + String(q["key"]), {"h": int(q["have"]), "n": int(q["need"])})])
	asks.append([g.gold[n] >= float(c["gold"]), T.call("path_n_gold", {"n": K.fmt(float(c["gold"])), "h": K.fmt(g.gold[n])})])
	for a in asks:
		var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 8)
		var mk := Label.new(); mk.text = "✓" if a[0] else "✗"; mk.custom_minimum_size.x = 18; mk.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mk.add_theme_color_override("font_color", TBTokens.c("pos_bar") if a[0] else TBTokens.c("neg_bar"))
		var tx := K.label(String(a[1]), 15, TBTokens.c("ink_1") if a[0] else TBTokens.c("smoke")); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tx.custom_minimum_size.x = 60
		line.add_child(mk); line.add_child(tx); v.add_child(line)
	var r := TBPath.rival(i)
	if r >= 0: v.add_child(K.para_bz(T.call("path_fork", {"x": name_of(g, n, r)}), 15.0, 1.3, TBTokens.c("warn")))
	if String(c["reason"]) == "path_busy": v.add_child(K.para_bz(T.call("path_busy_d", {"x": name_of(g, n, TBPath.current(g, n)), "k": int(g.path_left[n])}), 15.0, 1.3, TBTokens.ink_for(TBTokens.BZ_DIM)))
	var go := K.button(T.call("path_start", {"k": TBPath.turns(i)}), func(): on_cmd.call({"cmd": "path", "i": i}), true); go.name = "path_go"
	go.disabled = not bool(c["ok"]); go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if go.disabled: go.tooltip_text = T.call("err_" + String(c["reason"]))
	v.add_child(_air(4)); v.add_child(go)
	return v

static func _air(h: float) -> Control:
	var c := Control.new(); c.custom_minimum_size.y = h; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

class Medal_ extends Control:
	var icon := ""
	var tint := "ink"
	func _init(ic: String, tn: String) -> void: icon = ic; tint = tn; custom_minimum_size = Vector2(60, 60); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		TBBz.medallion(get_canvas_item(), size * 0.5, 58.0, TBTokens.enamel(tint))
		if not TBEmblem.draw(self, icon, size * 0.5, 30.0, TBTokens.ink_for(TBTokens.BZ_IVORY), true): TBBzIcons.draw(self, icon, size * 0.5, 28.0, TBTokens.ink_for(TBTokens.BZ_IVORY))

class ProgressLine extends Control:
	var part := 0.0
	var _k := 1.0
	func _init(p: float) -> void: part = p; custom_minimum_size = Vector2(0, 10); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _ready() -> void:
		if TBFx.on(TBFx.LIGHT): _k = 0.0; TBFx.run(self, 0.45, func(v: float): _k = v; queue_redraw())
	func _draw() -> void:
		var ci := get_canvas_item()
		TBBz.poly(ci, TBBzParts.rrect(0, 2, size.x, 8, 3.0), TBTokens.BZ_TRACK)
		var w: float = size.x * clampf(part * _k, 0.0, 1.0)
		if w > 6.0: TBBz.poly(ci, TBBzParts.rrect(0, 2, w, 8, 3.0), TBTokens.c("brass_lt"))

# ---------------------------------------------------------------------------------------------------------------------------------------- the screen
class View extends BoxContainer:
	var g: TBGame
	var n := 0
	var tree: Tree_
	var side: VBoxContainer
	var side_sc: ScrollContainer
	var on_cmd: Callable
	var overlay: Control
	var dlg: TBPanel.Handle
	var sub_fn: Callable = Callable()
	var settle: Callable = Callable()
	func _init(gg: TBGame, me: int, cb: Callable, ov: Control, with_side: bool) -> void:
		g = gg; n = me; on_cmd = cb; overlay = ov; add_theme_constant_override("separation", 18); size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_EXPAND_FILL
		tree = Tree_.new(g, n)
		if with_side:
			var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.follow_focus = true; sc.scroll_deadzone = 12
			sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
			sc.add_child(tree); add_child(sc)
			side_sc = ScrollContainer.new(); side_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; side_sc.custom_minimum_size.x = 280; side_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; side_sc.scroll_deadzone = 12
			side = K.vbox(8); side.size_flags_horizontal = Control.SIZE_EXPAND_FILL; side_sc.add_child(side)
			var mc := MarginContainer.new(); mc.size_flags_vertical = Control.SIZE_EXPAND_FILL; mc.add_child(side_sc); add_child(mc)
			var clear := func() -> void:                                  # on a small screen the End Turn dial stands over the window's corner: the page ends above it, so its button is never under the dial
				if not is_instance_valid(mc) or not mc.is_inside_tree() or not TBPanel.seal_rect_fn.is_valid(): return
				var sr: Rect2 = TBPanel.seal_rect_fn.call(); var me_r := mc.get_global_rect()
				var over: bool = sr.size.x > 0.0 and me_r.intersects(sr)
				var m: int = int(clampf(me_r.end.y - sr.position.y + 8.0, 0.0, maxf(0.0, me_r.size.y - 160.0))) if over else 0
				if mc.get_theme_constant("margin_bottom") != m: mc.add_theme_constant_override("margin_bottom", m)
			mc.resized.connect(func(): clear.call_deferred())
			settle = clear
		else: add_child(tree)
		tree.chosen.connect(func(i: int): show_step(i, true))
	func first() -> int:
		if TBPath.current(g, n) >= 0: return TBPath.current(g, n)
		var spare := -1
		for r in ["own", "crown", "war", "gold", "mind"]:
			for i in TBPath.NODES.size():
				if String(TBPath.NODES[i]["b"]) != r: continue
				if bool(TBPath.can_start(g, n, i)["ok"]): return i
				if spare < 0 and TBPathView.state_of(g, n, i) == St.OPEN: spare = i
		return maxi(spare, 0)
	func show_step(i: int, asked: bool = false) -> void:
		tree.pick(i)
		if side != null:
			for c in side.get_children(): side.remove_child(c); c.queue_free()
			var page := TBPathView.detail(g, n, i, _send)
			side.add_child(page)
			var tt := TBPathView.gains(g, n, TBPathView.total(g, n))
			if not tt.is_empty():
				var gap := Control.new(); gap.custom_minimum_size.y = 10; side.add_child(gap)
				side.add_child(K.caps(TBPathView.T.call("path_sofar"), 12, TBTokens.c("brass"))); TBPathView._rows(side, tt)
			if asked and TBFx.on(TBFx.LIGHT): TBFx.tween(page, {"modulate:a": 1.0}, 0.16, TBFx.LIGHT, {"modulate:a": 0.0})
			side_sc.scroll_vertical = 0
		elif asked:
			dlg = TBPanel.open(overlay, TBPanel.Kind.DIALOG, TBPathView.name_of(g, n, i), TBPathView.ICON.get(String(TBPath.NODES[i]["id"]), "star"), {"w": 420, "classic": true, "backdrop_dismiss": true})
			var pg := TBPathView.detail(g, n, i, _send); (pg.get_child(0) as Control).visible = false
			dlg.body.add_child(pg)
	func _send(c: Dictionary) -> void:
		if dlg != null and dlg.is_open(): dlg.close()
		dlg = null
		on_cmd.call(c)
	func refresh() -> void:
		tree.refresh()
		if sub_fn.is_valid(): sub_fn.call()
		if side != null: show_step(tree.sel if tree.sel >= 0 else first())

static func sub_text(g: TBGame, me: int) -> String:
	var c := TBPath.current(g, me)
	return T.call("path_sub_now", {"x": name_of(g, me, c), "k": int(g.path_left[me])}) if c >= 0 else T.call("path_sub_idle")

static func open(parent: Control, g: TBGame, on_cmd: Callable) -> TBPanel.Handle:
	var me := g.human_id
	var vs: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size
	var wide: bool = vs.x >= 900.0 and not TBPanel.is_portrait(vs)
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, T.call("dk_path"), "path", {"w": 1240, "h": 730, "sub": sub_text(g, me), "scroll": not wide, "key": "path"})
	var v := View.new(g, me, on_cmd, parent, wide)
	h.body.add_child(v)
	if wide:                                                          # as tall as the tree where the screen has the room, else the tree scrolls beside its page
		h.body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var room := func(forced: bool) -> void:
			v.custom_minimum_size.y = 200.0 if forced else clampf(v.tree.custom_minimum_size.y, 200.0, maxf(200.0, TBPanel.avail_h(h) - (h.head.get_combined_minimum_size().y if h.head != null else 0.0) - 44.0))
		h.on_forced = room; room.call(false)
	_live = weakref(v)
	v.sub_fn = func() -> void: if h.is_open(): h.set_sub(sub_text(g, me))
	v.show_step(v.first())
	if v.settle.is_valid(): parent.get_tree().create_timer(0.35).timeout.connect(func(): if is_instance_valid(v): v.settle.call())       # once the window has slid into its place
	return h

## the state changed (an order, a turn): the open screen follows it
static func refresh_live() -> void:
	var v: Variant = _live.get_ref() if _live != null else null
	if v == null or not is_instance_valid(v) or not (v as Node).is_inside_tree() or (v as Node).is_queued_for_deletion(): return
	(v as View).refresh()
