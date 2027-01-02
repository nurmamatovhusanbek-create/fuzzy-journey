## The history tree screen (engine/path.gd). Time runs from left to right: five branches as rows, each opening into its fork, the nation's own in the middle, the last chapter at the right end.
## The chosen step's page stands beside the tree; on a phone held upright the tree is narrower and the page opens over it. Every step is a real button: pointer, touch, keyboard, screen reader.
class_name TBPathView
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T
static var _live: WeakRef = null                                   # the open screen, told when the state changes

const ROWS := ["crown", "war", "own", "gold", "mind"]
## the thing that stands for a step: before 1500 | 1500-1850 | after (the same step is a post road, a staff of clerks or a state plan); no thing twice in one tree
static var ICON: Dictionary = {
	"crown1": ["annals", "nations", "people"], "crown2a": ["decrees", "decrees", "decrees"], "crown2b": ["council", "council", "council"], "crown3a": ["routes", "envoys", "annals"], "crown3b": ["terms", "terms", "heart"],
	"war1": ["recruit", "recruit", "recruit"], "war2a": ["attack", "spread", "routes"], "war2b": ["fortify", "fortress", "fortress"], "war3a": ["wars", "wars", "wars"], "war3b": ["settle", "muster", "watchtower"],
	"gold1": ["coin", "treasury", "invest"], "gold2a": ["trade", "colonize", "port"], "gold2b": ["farm", "workshop", "workshop"], "gold3a": ["market", "market", "nations"], "gold3b": ["granary", "settings", "build"],
	"mind1": ["library", "library", "library"], "mind2a": ["star", "bell", "star"], "mind2b": ["lamp", "research", "research"], "mind3a": ["build", "happy", "general"], "mind3b": ["nations", "lamp", "clock"],
	"legacy": ["goals", "goals", "goals"], "own1": ["flag", "flag", "flag"], "own2a": ["host", "host", "host"], "own2b": ["pact", "pact", "pact"], "own3": ["crown", "crown", "crown"]}
static func icon_of(g: TBGame, i: int) -> String: return String((ICON[String(TBPath.NODES[i]["id"])] as Array)["ABC".find(TBPath.age_of(g.start_year))])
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
	var icon_id := "star"
	var st := 0
	var nm := ""
	var sub := ""
	var sel := false
	var stacked := false                     # the medallion above its name (a narrow tree)
	var part := 0.0                          # of the work, 0..1
	var big := false
	var pic: Texture2D                       # the last chapter: its card is a painting
	var on_pic := false                      # the card lies on the painting of its branch: its ground is closed
	var root := false                        # the first step of a branch: the painting is its card, its name stands at the foot
	func _init(k: int) -> void:
		i = k; flat = true; focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for s in ["normal", "hover", "pressed", "focus", "disabled"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
		for sg in [mouse_entered, mouse_exited, focus_entered, focus_exited]: (sg as Signal).connect(queue_redraw)
	func med_d() -> float: return (66.0 if big else 42.0) if not stacked else (64.0 if big else 42.0)
	## the height at which a line meets this card: the middle of a lying card, the middle of the medallion of a standing one
	func port_y() -> float: return position.y + (med_c().y if stacked else size.y * 0.5)
	func med_c() -> Vector2: return Vector2(size.x * 0.5, size.y * 0.5 if tall() else 8.0 + med_d() * 0.5) if stacked else Vector2(8.0 + med_d() * 0.5, size.y * 0.5 if not root else size.y - 8.0 - med_d() * 0.5)
	func tall() -> bool: return big and size.y > 200.0 * clampf(K.text_scale, 1.0, 2.0)
	func _draw() -> void:
		var ci := get_canvas_item()
		var ht: float = TBLife.follow(self, "hot", is_hovered()); var on: float = TBLife.follow(self, "on", sel, 0.14, 0.2)
		var live: bool = st == St.DONE or st == St.NOW or st == St.OPEN
		var w := size.x; var h := size.y
		if TBTokens.is_hc():
			draw_rect(Rect2(1, 1, w - 2, h - 2), TBTokens.c("paper_1")); draw_rect(Rect2(1, 1, w - 2, h - 2), TBTokens.c("ink_0") if sel else TBTokens.c("rule"), false, 3.0 if sel else 1.0)
		else:
			var fill: Color = TBTokens.with_a(TBTokens.BZ_BTN_A, clampf((0.60 if st == St.OPEN or st == St.NOW else (0.42 if st == St.DONE else (0.26 if st == St.FAR else 0.14))) + 0.25 * ht + 0.35 * on, 0.0, 1.0))
			var edge: Color = TBTokens.P_EDGE.lerp(TBTokens.c("brass"), clampf((1.0 if st == St.NOW else 0.0) + 0.3 * ht + on, 0.0, 1.0)) if live else TBTokens.with_a(TBTokens.BZ_WELL_LINE, 0.9 if st == St.FAR else 0.45).lerp(TBTokens.c("brass_lt"), clampf(0.45 * ht + 0.85 * on, 0.0, 1.0))
			if root and on_pic:
				var fo := TBBz.scoop(0, 0, w, h, 7.0)
				TBScenes.veil(self, fo, Rect2(0, h * 0.36, w, h * 0.34), TBTokens.P_NIGHT, 0.0, 0.80); TBScenes.veil(self, fo, Rect2(0, h * 0.70, w, h * 0.30), TBTokens.P_NIGHT, 0.80, 0.92)
				TBPic.rim(ci, Rect2(0, 0, w, h), 7.0, clampf((1.0 if st == St.NOW else 0.0) + 0.4 * ht + on, 0.0, 1.0))
			elif on_pic:
				fill = TBTokens.with_a(TBTokens.P_NIGHT.lerp(TBTokens.P_HOVER, clampf((0.55 if live else 0.12) + 0.3 * ht + 0.35 * on, 0.0, 1.0)), 1.0)
				TBBz.poly_g(ci, TBBz.scoop(1, 1, w - 1.0, h - 1.0, 6.0), Tree_._flat(TBBz.scoop(1, 1, w - 1.0, h - 1.0, 6.0).size(), TBTokens.P_NIGHT))
			if not (root and on_pic): TBBz.draw_well(ci, w, h, fill, edge)
			if pic != null and w > 40.0 and h > 40.0:                                                    # the last chapter is a painting, brighter the nearer it is
				var o := TBBz.scoop(2.0, 2.0, w - 2.0, h - 2.0, 6.0); var b: float = 1.0 if live else 0.72 + 0.2 * ht
				TBScenes.cover_shape(self, Rect2(2, 2, w - 4.0, h - 4.0), o, pic, TBTokens.P_NIGHT.lerp(Color.WHITE, b))
				TBScenes.veil(self, o, Rect2(2, h * 0.30, w - 4.0, h * 0.32), TBTokens.P_NIGHT, 0.0, 0.80); TBScenes.veil(self, o, Rect2(2, h * 0.62, w - 4.0, h * 0.38 - 2.0), TBTokens.P_NIGHT, 0.80, 0.94)
				TBPic.rim(ci, Rect2(0, 0, w, h), 7.0, maxf(on, 0.4 * ht))
		var c := med_c(); var d: float = med_d() * (1.0 + 0.05 * maxf(ht, on))
		var ic: String = icon_id
		var gc: Color = TBTokens.ink_for(TBTokens.BZ_IVORY) if live else TBTokens.with_a(TBTokens.ink_for(TBTokens.BZ_DIM), 0.62 if st == St.SHUT else 0.95)
		var bl: Color = TBTokens.ink_for(TBTokens.c("brass_lt"))
		if (st == St.NOW or st == St.DONE) and not TBTokens.is_hc(): gc = bl                          # brass: where you are and where you have been
		if not TBTokens.is_hc() and live: TBBz.coin(ci, c, d, maxf(ht, on)); d *= 0.9                    # a step that can be taken, or has been, is a struck coin
		if not TBEmblem.on_plate(self, ic, c, d * (0.98 if live else 1.0), gc): TBBzIcons.draw(self, ic, c, d * 0.56, gc)
		if st == St.DONE:
			var k := c + Vector2(d * 0.36, d * 0.36)
			draw_circle(k, 8.0, TBTokens.P_NIGHT if not TBTokens.is_hc() else TBTokens.c("paper_0")); TBBzIcons.draw(self, "check", k, 11.0, bl, 2.4)
		elif st == St.NOW:
			draw_arc(c, d * 0.5 + 4.0, 0.0, TAU, 48, TBTokens.with_a(TBTokens.c("brass"), 0.25), 3.0, true)
			draw_arc(c, d * 0.5 + 4.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.02, part), 48, bl, 3.0, true)
		var f: Font = K.cinzel(700); var fb: Font = K.alegreya(500)
		var tz: float = K.fsf(15.5 if big else 14.0) if not stacked else K.fsf(13.0)
		var sz: float = K.fsf(12.5)
		var col: Color = TBTokens.ink_for(TBTokens.BZ_IVORY) if live else TBTokens.with_a(TBTokens.ink_for(TBTokens.BZ_DIM), 0.8 if st == St.SHUT else 1.0)
		var scol: Color = TBTokens.ink_for(TBTokens.c("brass_lt")) if st == St.NOW else TBTokens.ink_for(TBTokens.BZ_DIM)
		if st == St.SHUT: scol = TBTokens.with_a(scol, 0.8)
		var x0: float = 4.0 if stacked else c.x + med_d() * 0.5 + 11.0
		var maxw: float = w - x0 - (4.0 if stacked else 8.0)
		var ls: Array = TBPathView.wrap2(f, nm, tz, maxw)
		var lh: float = tz * 1.05
		var room: float = h - 10.0 if not root else maxf(med_d() + 8.0, h * 0.58)
		if not stacked and lh * float(ls.size()) + (sz * 1.12 if sub != "" else 0.0) > room:          # three lines never touch the card's edges
			var q1: float = room / (lh * float(ls.size()) + sz * 1.12); lh *= q1; sz *= maxf(q1, 0.9)
			tz *= maxf(q1, 0.9)
		var tot: float = lh * float(ls.size()) + (sz * 1.12 if sub != "" else 0.0)
		var y: float = (c.y + med_d() * 0.5 + 7.0) if stacked else (c.y - tot * 0.5 if not root else minf(c.y - tot * 0.5, h - 7.0 - tot))          # on a painting the name stands at the foot, however large the type
		var z: float = tz                                                 # both lines at one size
		for l0 in ls: z = minf(z, tz * maxw / maxf(1.0, TBBz.tw(f, l0, tz)))
		for l in ls:
			var lx: float = x0 + ((maxw - TBBz.tw(f, l, z)) * 0.5 if stacked else 0.0)
			TBBz.text(ci, f, Vector2(lx, y + tz * 0.86), l, z, col)
			y += lh
		if sub != "":
			var s2: float = sz
			var sl: Array = TBPathView.wrap2(fb, sub, sz, maxw) if stacked and TBBz.tw(fb, sub, sz) * 0.85 > maxw else [sub]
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
	var pics: Array = [null, null, null, null, null]        # a painting behind every branch; it comes to light from left to right as the branch is walked
	const HEAD := 20.0                        # a narrow tree gives the branch its name on a line of its own; a wide one has room over the first step
	const IN := 10.0
	const LAST_W := 156.0                     # the last chapter's card (a wide tree)
	const BUS := 42.0                         # between the branches and the last chapter: the lamps' line and the main line
	const OUT := 24.0                         # inside a branch, right of its last steps: where its two ends join
	func _band() -> float: return _row_h() * 2.0 + 11.0 + (HEAD if narrow else 0.0)
	func _top() -> float: return 3.5 + (HEAD if narrow else 0.0)
	func _init(gg: TBGame, me: int) -> void:
		g = gg; n = me; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in TBPath.NODES.size():
			var b := Node_.new(i); b.big = i == TBPath.LEGACY; b.icon_id = TBPathView.icon_of(gg, i)
			b.pressed.connect(func(): chosen.emit(i))
			nodes.append(b); add_child(b)
		for r in TBPathView.ROWS:
			var l := K.caps(String(TBPathView.T.call("path_b_" + r, {"n": g.dname(n)})), 14, TBTokens.c("ink_0")); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; heads.append(l); add_child(l)
		resized.connect(_place)
		refresh()
	func _ready() -> void:
		if TBFx.on(TBFx.LIGHT): _k = 0.0; TBFx.run(self, 0.7, func(v: float): _k = v; queue_redraw())
		_load.call_deferred()
	## the paintings come one to a frame, so the window opens at once
	func _load() -> void:
		var keys: Array = TBPathView.lanes(g, n)
		for r in keys.size():
			if String(keys[r]) == "": continue
			var t: Texture2D = TBScenes.small(keys[r]) if K.narrow() else TBScenes.art(keys[r])
			if r < 5: pics[r] = t
			else: nodes[TBPath.LEGACY].pic = t; nodes[TBPath.LEGACY].queue_redraw()
			for b in nodes: b.on_pic = b.i != TBPath.LEGACY and pics[TBPathView.ROWS.find(String(TBPath.NODES[b.i]["b"]))] != null; b.queue_redraw()
			queue_redraw(); await get_tree().process_frame
			if not is_inside_tree(): return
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
	func _row_h() -> float: return (128.0 if narrow else 57.0) * clampf(K.text_scale, 1.0, 2.0)
	func _place() -> void:
		var w := size.x
		if w < 40.0: return
		var nar: bool = w < 700.0
		if nar != narrow or custom_minimum_size.y == 0.0:
			narrow = nar
		var rh := _row_h(); var band := _band()
		var gap: float = 16.0 if narrow else 32.0
		var last_w: float = 0.0 if narrow else LAST_W
		var cw: float = floorf((w - IN - gap * 2.0 - (OUT if narrow else last_w + BUS + OUT)) / 3.0)
		for b in nodes:
			var nd: Dictionary = TBPath.NODES[b.i]
			b.stacked = narrow
			if b.i == TBPath.LEGACY:
				b.stacked = true
				if narrow: b.size = Vector2(minf(w, 260.0), 128.0 * clampf(K.text_scale, 1.0, 2.0)); b.position = Vector2((w - b.size.x) * 0.5, band * 5.0 + 18.0)
				else: b.size = Vector2(last_w, (132.0 if TBTokens.is_hc() else 336.0) * clampf(K.text_scale, 1.0, 1.35 if not TBTokens.is_hc() else 2.0)); b.position = Vector2(w - last_w, (band * 2.0 + _top() + rh + 2.0 - 2.5) - b.med_c().y)        # its medallion stands level with the middle branch
				b.queue_redraw(); continue
			var r: int = TBPathView.ROWS.find(String(nd["b"])); var s: int = int(nd["s"])
			b.root = not narrow and int(nd["t"]) == 0 and not TBTokens.is_hc()
			if b.root: b.position = Vector2(0, roundf(band * float(r)) - 3.0); b.size = Vector2(cw + IN, roundf(band) - 5.0); b.queue_redraw(); continue
			b.size = Vector2(cw, rh - 5.0)
			b.position = Vector2(IN + float(nd["t"]) * (cw + gap), band * float(r) + _top() + (rh * 0.5 if s < 0 else rh * float(s)) + 2.0)
			b.queue_redraw()
		for r in heads.size(): heads[r].position = Vector2(14.0, band * float(r) + 6.0); _fit_head(heads[r], (cw + IN - 22.0) if not narrow else w - 40.0); heads[r].size = heads[r].get_combined_minimum_size()
		var hh: float = band * 5.0 + ((154.0 * clampf(K.text_scale, 1.0, 2.0)) if narrow else 0.0)
		if absf(custom_minimum_size.y - hh) > 0.5: custom_minimum_size.y = hh
		queue_redraw()
	## the name of a branch stays on its first card: a long one ("The road of the Timurid Empire") is set smaller, never under 12
	func _fit_head(l: Label, room: float) -> void:
		if not (l is TBBz.TLabel): return
		var t: TBBz.TLabel = l; t.px = 14.0
		var have := t.exact_w()
		if have > room: t.px = maxf(12.0, 14.0 * room / have)
		t._key = ""; t.refit()
	# ---- the lines: laid on a grid, never freehand. Straight runs on the centres of the cards, right angles with one radius, one line for what is shared.
	## p0 -> along to x -> up or down -> along to p1, the two corners rounded
	static func elbow(p0: Vector2, x: float, p1: Vector2, rad: float = 7.0) -> PackedVector2Array:
		if absf(p1.y - p0.y) < 0.75: return PackedVector2Array([p0, p1])
		return round_path([p0, Vector2(x, p0.y), Vector2(x, p1.y), p1], rad)
	static func round_path(pts: Array, rad: float) -> PackedVector2Array:
		var out := PackedVector2Array([pts[0]])
		for i in range(1, pts.size() - 1):
			var a: Vector2 = pts[i - 1]; var b: Vector2 = pts[i]; var c: Vector2 = pts[i + 1]
			var q: float = minf(rad, minf(a.distance_to(b), b.distance_to(c)) * 0.5)
			if q < 0.5 or absf((b - a).normalized().dot((c - b).normalized())) > 0.999: out.append(b); continue
			var s0: Vector2 = b + (a - b).normalized() * q; var s1: Vector2 = b + (c - b).normalized() * q
			for k in 7:
				var u: float = float(k) / 6.0
				out.append(s0.lerp(b, u).lerp(b.lerp(s1, u), u))
		out.append(pts[pts.size() - 1])
		return out
	## the first t of a line's length (the tree draws itself once when it opens)
	static func cut(pts: PackedVector2Array, t: float) -> PackedVector2Array:
		if t >= 1.0: return pts
		var out := PackedVector2Array()
		if t <= 0.0: return out
		var tot := 0.0
		for i in range(1, pts.size()): tot += pts[i].distance_to(pts[i - 1])
		var left: float = tot * t
		out.append(pts[0])
		for i in range(1, pts.size()):
			var d: float = pts[i].distance_to(pts[i - 1])
			if d >= left: out.append(pts[i - 1].lerp(pts[i], left / maxf(d, 0.001))); break
			out.append(pts[i]); left -= d
		return out
	enum Ln { SHUT, FAR, NEXT, LIT }
	func _line(pts: PackedVector2Array, kind: int) -> void:
		if pts.size() < 2: return
		if TBTokens.is_hc():
			draw_polyline(pts, TBTokens.with_a(TBTokens.c("ink_0"), 0.35 if kind == Ln.SHUT else 1.0), 4.0 if kind == Ln.LIT else (2.0 if kind == Ln.NEXT else 1.0), true); return
		match kind:
			Ln.SHUT: draw_polyline(pts, TBTokens.with_a(TBTokens.BZ_WELL_LINE, 0.55), 1.5, true)
			Ln.FAR:
				draw_polyline(pts, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.45), 5.0, true)
				draw_polyline(pts, TBTokens.BZ_SCROLL, 2.0, true)
			Ln.NEXT:
				draw_polyline(pts, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.45), 5.0, true)
				draw_polyline(pts, TBTokens.c("brass"), 2.0, true)
			Ln.LIT:
				draw_polyline(pts, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.5), 6.5, true)
				draw_polyline(pts, TBTokens.BZ_LO, 4.5, true)
				draw_polyline(pts, TBTokens.c("brass_lt"), 2.5, true)
	func _dot(c: Vector2, rad: float, kind: int) -> void:
		if TBTokens.is_hc(): draw_circle(c, rad, TBTokens.with_a(TBTokens.c("ink_0"), 0.35 if kind == Ln.SHUT else 1.0)); return
		draw_circle(c, rad + 1.5, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.6))
		draw_circle(c, rad, [TBTokens.BZ_WELL_LINE, TBTokens.BZ_SCROLL, TBTokens.c("brass"), TBTokens.c("brass_lt")][kind])
	## the lamp at the end of a branch: a stone in a brass collar, dark until the branch is finished
	func _lamp(c: Vector2, lit: bool) -> void:
		var q := func(d: float) -> PackedVector2Array: return PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)])
		if TBTokens.is_hc():
			draw_colored_polygon(q.call(8.0), TBTokens.c("ink_0"))
			if not lit: draw_colored_polygon(q.call(5.5), TBTokens.c("paper_0"))
			return
		draw_colored_polygon(q.call(8.0), TBTokens.c("brass") if lit else TBTokens.P_EDGE); draw_colored_polygon(q.call(6.5), TBTokens.c("brass_lt") if lit else TBTokens.P_NIGHT)
	func _kind(a: Node_, b: Node_) -> int:
		if a.st == St.SHUT or b.st == St.SHUT: return Ln.SHUT
		if a.st == St.DONE and (b.st == St.DONE or b.st == St.NOW): return Ln.LIT
		return Ln.NEXT if a.st == St.DONE else Ln.FAR
	## the painting of a branch: whole at its first step, dim at its end, and light as far as the branch has been walked
	func _lane(r: int, q: Rect2) -> void:
		if pics[r] == null or TBTokens.is_hc() or q.size.x < 60.0 or q.size.y < 30.0: return
		var got := 0; var near := 0.0
		for b in nodes:
			if String(TBPath.NODES[b.i]["b"]) != TBPathView.ROWS[r]: continue
			if b.st == St.DONE: got = maxi(got, int(TBPath.NODES[b.i]["t"]) + 1)
			if b.sel or b.st == St.NOW: near = 0.12
		var al: Array = [1.0, 1.0, 0.24, 0.07, 0.0]
		var part: float = 1.0 if got >= 3 else 0.72                                 # a finished branch shows its painting whole
		for k in 5: if got >= 3 or (got > 0 and k <= mini(got + 1, 3)): al[k] = 1.0                      # one step done: light to the fork; two: past it; three: the whole
		for k in 4: al[k] = minf(1.0, float(al[k]) + near)
		var ed0: float = 0.44 if narrow else clampf((nodes[0] as Node_).size.x / maxf(1.0, q.size.x * part), 0.2, 0.7)          # where the first card ends
		var o := TBBz.scoop(q.position.x, q.position.y, q.end.x, q.end.y, 7.0)
		TBBz.poly_g(get_canvas_item(), o, _flat(o.size(), TBTokens.P_NIGHT))
		TBScenes.fade_x(self, Rect2(q.position, Vector2(q.size.x * part, q.size.y)), o, pics[r], [0.0, ed0, ed0 + 0.03, 0.75, 1.0], al)
		var cap: float = 24.0 * clampf(K.text_scale, 1.0, 2.0)                               # the name of the branch reads on any painting: dark behind its line, and thinning out under it
		TBScenes.veil(self, o, Rect2(q.position, Vector2(q.size.x * part, cap)), TBTokens.P_NIGHT, 0.88, 0.70); TBScenes.veil(self, o, Rect2(q.position + Vector2(0, cap), Vector2(q.size.x * part, 26.0)), TBTokens.P_NIGHT, 0.70, 0.0)
		TBPic.rim(get_canvas_item(), q, 7.0)
	static func _flat(k: int, c: Color) -> PackedColorArray:
		var a := PackedColorArray(); a.resize(k); a.fill(c); return a
	func _draw() -> void:
		var band := _band()
		var right: float = size.x if narrow else size.x - LAST_W - BUS
		for r in 5: _lane(r, Rect2(0, roundf(band * float(r)) - 3.0, right - 14.0, roundf(band) - 5.0))
		for r in range(1, 5):                                             # a hairline between the branches
			draw_rect(Rect2(0, roundf(band * float(r)) - 5.0, right - 14.0, 1.0), TBTokens.P_LINE if not TBTokens.is_hc() else TBTokens.c("rule"))
		# gather first, then draw from the quietest to the brightest, so where lines share a run the brighter one is the one seen
		var ls: Array = []; var dots: Array = []; var lamps: Array = []
		for b in nodes:
			for p in (TBPath.NODES[b.i]["pre"] as Array):
				var a: Node_ = nodes[int(p)]
				var x0: float = a.position.x + a.size.x; var x1: float = b.position.x; var xm: float = roundf((x0 + x1) * 0.5)
				var kd := _kind(a, b); var t: float = clampf(_k * 3.0 - float(TBPath.NODES[a.i]["t"]), 0.0, 1.0)
				var p0 := Vector2(x0, a.port_y()); var p1 := Vector2(x1, b.port_y())
				ls.append([kd, elbow(p0, xm, p1), t])
				if t >= 1.0:
					dots.append([p1, 3.0, kd])
					if absf(p1.y - p0.y) <= 0.75 or b.i == TBPath.OWN0 + 3: dots.append([p0, 3.0, Ln.LIT if a.st == St.DONE else kd])
					if absf(p1.y - p0.y) > 0.75: dots.append([Vector2(xm, (p0 if b.i != TBPath.OWN0 + 3 else p1).y), 3.5, Ln.LIT if a.st == St.DONE else Ln.FAR])
		var lg: Node_ = nodes[TBPath.LEGACY]
		var t2: float = clampf(_k * 3.0 - 2.0, 0.0, 1.0)
		var goal := Vector2(lg.position.x, lg.port_y()) if not narrow else Vector2(lg.position.x + lg.size.x * 0.5, lg.position.y)
		for r in 5:
			var ends: Array = nodes.filter(func(b: Node_) -> bool: return String(TBPath.NODES[b.i]["b"]) == TBPathView.ROWS[r] and int(TBPath.NODES[b.i]["t"]) == 2)
			var fin := false
			for b in ends: fin = fin or b.st == St.DONE
			var ym := 0.0
			for b in ends: ym += b.port_y() / float(ends.size())
			var ce: float = ends[0].position.x + ends[0].size.x
			if narrow:                                                    # one line down the right side, into the last chapter below
				var xb: float = size.x - 10.0
				for b in ends:
					var kd2: int = Ln.LIT if b.st == St.DONE else (Ln.SHUT if b.st == St.SHUT else Ln.FAR)
					if kd2 != Ln.SHUT: ls.append([kd2, round_path([Vector2(ce, b.port_y()), Vector2(xb, b.port_y()), Vector2(xb, goal.y - 9.0), Vector2(goal.x, goal.y - 9.0), goal], 7.0), t2])
					if t2 >= 1.0: dots.append([Vector2(ce, b.port_y()), 3.0, kd2])
				continue
			var lamp := Vector2(right - 0.5, ym); var xe: float = ce + roundf(OUT * 0.5); var xb2: float = right + roundf(BUS * 0.5) + 2.0
			for b in ends:
				var kd3: int = Ln.LIT if b.st == St.DONE else (Ln.SHUT if b.st == St.SHUT else Ln.FAR)
				ls.append([kd3, elbow(Vector2(ce, b.port_y()), xe, lamp), t2])
				if t2 >= 1.0: dots.append([Vector2(ce, b.port_y()), 3.0, kd3])
			ls.append([Ln.LIT if fin else Ln.FAR, elbow(lamp, xb2, goal), t2])
			if t2 >= 1.0: lamps.append([lamp, fin])
		if t2 >= 1.0: dots.append([goal, 3.5, Ln.LIT if lg.st != St.FAR else Ln.FAR])
		ls.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
		for l in ls: _line(cut(l[1], float(l[2])), int(l[0]))
		dots.sort_custom(func(a: Array, b: Array) -> bool: return int(a[2]) < int(b[2]))
		for d in dots: _dot(d[0], float(d[1]), int(d[2]))
		for l in lamps: _lamp(l[0], bool(l[1]))

# ---------------------------------------------------------------------------------------------------------------------------------------- the page of a step
static func _rows(box: VBoxContainer, rows: Array) -> void:
	for r in rows:
		var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 10)
		var t := K.label(String(r[0]), 15, TBTokens.c("ink_1")); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size.x = 60
		line.add_child(t)
		var v := K.num(String(r[1]), 16, TBTokens.c("pos") if int(r[2]) > 0 else TBTokens.c("ink_0")); line.add_child(v)
		box.add_child(line)

static var PIC: Dictionary = {"crown": "court", "war": "war", "gold": "trade", "mind": "learn", "own": "pact", "legacy": "triumph"}

## the paintings of the five branches and the last chapter: one of its kind for each, in the land and age of the player, none twice
static func lanes(g: TBGame, n: int) -> Array:
	if g == null or TBTokens.is_hc(): return []
	var out: Array = []; var used := {}
	for r in ROWS + ["legacy"]:
		var key := TBScenes.choose(PIC[r], TBScenes.age_at(g, n), TBScenes.way(g, n), 3, used, TBScenes.seat(g, n), g.year); used[key] = true; out.append(key)
	return out

static func detail(g: TBGame, n: int, i: int, on_cmd: Callable) -> VBoxContainer:
	var v := K.vbox(8); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nd: Dictionary = TBPath.NODES[i]; var st := state_of(g, n, i)
	var t := K.title(name_of(g, n, i), 22, TBTokens.c("ink_0")); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.custom_minimum_size.x = 60
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 14)
	var live: bool = st != St.FAR and st != St.SHUT
	var md := Medal_.new(icon_of(g, i))
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var kind := "triumph"
	for k in PIC: if String(nd["id"]).begins_with(String(k)): kind = PIC[k]
	var pics: Array = []                                                                      # the step, painted: its emblem and its name stand on the picture; never one that hangs in the tree
	if not K.narrow() and not TBTokens.is_hc() and K.text_scale < 1.4:
		var used := {}
		for k in lanes(g, n): used[k] = true
		for kk in [kind, "triumph", "court", "industry", "voyage", "learn"]:                     # an age with few paintings of this kind takes a near one rather than none
			var key := TBScenes.choose(kk, TBScenes.age_at(g, n), TBScenes.way(g, n), i * 13 + 5, used, TBScenes.seat(g, n), g.year)
			if key != "": pics = [TBScenes.small(key)]; break
	if pics.is_empty() or pics[0] == null: top.add_child(md); top.add_child(t); v.add_child(top)
	else:
		var hd := TBPic.Head.new(pics[0], 128.0); hd.name = "path_pic"; top.size_flags_vertical = Control.SIZE_SHRINK_END; hd.add_child(top); top.add_child(md); top.add_child(t); v.add_child(hd)
	v.add_child(K.para_bz("[i]%s[/i]" % line_of(g, n, i), 16.0, 1.32, TBTokens.ink_for(TBTokens.BZ_DIM)))
	v.add_child(_air(4)); v.add_child(K.caps(T.call("path_gives"), 12, TBTokens.c("ink_1")))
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
	v.add_child(_air(4)); v.add_child(K.caps(T.call("path_asks"), 12, TBTokens.c("ink_1")))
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
		var tx := K.label(String(a[1]), 15, TBTokens.c("ink_1") if a[0] else TBTokens.ink_for(TBTokens.BZ_DIM)); tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tx.custom_minimum_size.x = 60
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
	func _init(ic: String) -> void: icon = ic; custom_minimum_size = Vector2(48, 48); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if not TBTokens.is_hc(): TBBz.icon_medal(self, icon, size * 0.5, 48.0, 0.0); return
		if not TBEmblem.draw(self, icon, size * 0.5, 44.0, TBTokens.ink_for(TBTokens.BZ_IVORY), true): TBBzIcons.draw(self, icon, size * 0.5, 40.0, TBTokens.ink_for(TBTokens.BZ_IVORY))

class ProgressLine extends Control:
	var part := 0.0
	var _k := 1.0
	func _init(p: float) -> void: part = p; custom_minimum_size = Vector2(0, 12); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _ready() -> void:
		if TBFx.on(TBFx.LIGHT): _k = 0.0; TBFx.run(self, 0.45, func(v: float): _k = v; queue_redraw())
	func _draw() -> void:
		TBIns.tube(get_canvas_item(), Rect2(1.0, 2.0, size.x - 2.0, 7.0), part * _k, TBTokens.c("brass_lt"))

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
			var tm := MarginContainer.new(); tm.add_theme_constant_override("margin_right", 12); tm.size_flags_horizontal = Control.SIZE_EXPAND_FILL        # the last box stands clear of the scrollbar
			tm.add_child(tree); sc.add_child(tm); sc.add_child(TBPanel.EdgeFade.new()); add_child(sc)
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
				side.add_child(K.caps(TBPathView.T.call("path_sofar"), 12, TBTokens.c("ink_1"))); TBPathView._rows(side, tt)
			if asked and TBFx.on(TBFx.LIGHT): TBFx.tween(page, {"modulate:a": 1.0}, 0.16, TBFx.LIGHT, {"modulate:a": 0.0})
			side_sc.scroll_vertical = 0
		elif asked:
			dlg = TBPanel.open(overlay, TBPanel.Kind.DIALOG, TBPathView.name_of(g, n, i), TBPathView.icon_of(g, i), {"w": 420, "classic": true, "backdrop_dismiss": true})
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
	if v.settle.is_valid():
		var late := v.create_tween(); late.tween_interval(0.35); late.tween_callback(v.settle)       # once the window has slid into its place
	return h

## the state changed (an order, a turn): the open screen follows it
static func refresh_live() -> void:
	var v: Variant = _live.get_ref() if _live != null else null
	if v == null or not is_instance_valid(v) or not (v as Node).is_inside_tree() or (v as Node).is_queued_for_deletion(): return
	(v as View).refresh()
