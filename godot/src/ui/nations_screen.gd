## Nations: ONE master-detail screen (modal-system.md 5.7): searchable list with filters on the left, the selected nation's card
## (ruler, facts, relations, diplomacy and intel actions) on the right; tab 2 = Rankings (chart + table). Portrait: list page, then detail page.
## Pick mode (new game): the same screen with tier filters and a "Play as X" footer. The UI never mutates the game: actions go through on_cmd.
class_name TBNationsScreen
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const D = preload("res://src/engine/data.gd")
static var T: Callable = TBI18n.T
## per-session memory: only the filter / sort / tab are remembered between openings
## the open (non-pick) window's way to bring itself up to date: main calls refresh_live() after a command or a turn, so the card never shows old figures
static var live_refresh := Callable()
static func refresh_live() -> void:
	if live_refresh.is_valid(): live_refresh.call()

static var mem := {"filter": "all", "sort": "prov", "tab": "list", "metric": "p", "table": false}

# ---- data ---------------------------------------------------------------------------------------------------------------------------------
## provinces, army and ranks of every living nation (one pass over the provinces)
static func compute(g: TBGame) -> Dictionary:
	var prov := PackedInt32Array(); prov.resize(g.N1)
	var army := PackedInt32Array(); army.resize(g.N1)
	for p in g.P:
		var o: int = g.owner[p]
		if o > 0: prov[o] += 1
		var c: int = g.controller(p)
		if c > 0: army[c] += g.army[p]
	var ids: Array = []
	for n in range(1, g.N1):
		if g.alive[n] != 0 and n != g.rebel and prov[n] > 0: ids.append(n)
	var rank_p := {}; var rank_a := {}; var rank_t := {}
	var by_p := ids.duplicate(); by_p.sort_custom(func(a: int, b: int) -> bool: return prov[a] > prov[b] if prov[a] != prov[b] else a < b)
	for i in by_p.size(): rank_p[by_p[i]] = i + 1
	var by_a := ids.duplicate(); by_a.sort_custom(func(a: int, b: int) -> bool: return army[a] > army[b] if army[a] != army[b] else a < b)
	for i in by_a.size(): rank_a[by_a[i]] = i + 1
	var by_t := ids.duplicate(); by_t.sort_custom(func(a: int, b: int) -> bool: return g.tech_level[a] > g.tech_level[b] if g.tech_level[a] != g.tech_level[b] else a < b)
	for i in by_t.size(): rank_t[by_t[i]] = i + 1
	return {"ids": ids, "prov": prov, "army": army, "rank_p": rank_p, "rank_a": rank_a, "rank_t": rank_t, "by_p": by_p}

## nations sharing a land border with n -> number of border links
## the tooltip of the trade request (rules >= 3): its cost in envoys, gold and people, and, when the court's willingness is held down by your means, which ingredient is the weakest
static func _trade_tip(g: TBGame, me: int, n: int, cost: int) -> String:
	var v: int = TBTrade.yield_of(g, me, n)
	var tip: String = TBI18n.T("ask_tip_trade", {"c": cost, "g": TBTrade.fee_gold(v, g, me), "m": TBTrade.fee_men(v, g)})
	var mm: Dictionary = TBTrade.means(g, me, v)
	if float(mm["m"]) < 0.7:
		var weak := "inc"
		for k in ["gold", "men"]: if float(mm[k]) < float(mm[weak]): weak = k
		tip += "\n" + TBI18n.T("trade_weak_" + weak)
	return tip

static func land_neighbours(g: TBGame, n: int) -> Dictionary:
	var shared := {}
	for p in g.owned(n):
		for e in range(g.nb_off[p], g.nb_off[p + 1]):
			var o: int = g.owner[g.nb[e]]
			if o != 0 and o != n and g.nb_sea[e] == 0: shared[o] = int(shared.get(o, 0)) + 1
	return shared

## start difficulty proposal (nation-pick.md): threat = land neighbours with army >= 1.3 x yours
static func start_rating(g: TBGame, n: int, st: Dictionary) -> Dictionary:
	var threat := 0
	var mine: int = st["army"][n]
	for o in land_neighbours(g, n):
		if float(st["army"][o]) >= 1.3 * float(maxi(1, mine)): threat += 1
	var rank: int = st["rank_p"].get(n, 999)
	var id := "balanced"
	if rank <= 8 and threat <= 1: id = "easy"
	elif rank > 40 or threat >= 3: id = "hard"
	var wars := TBBlocs.ahead(g, n, 5).size()                          # a war already written on the calendar is no easy start
	if wars >= 3: id = "hard"
	elif wars >= 1 and id == "easy": id = "balanced"
	return {"id": id, "threat": threat, "rank": rank, "wars": wars}

static func rating_chip(r: Dictionary) -> Control:
	var id: String = r["id"]
	var tone: String = {"easy": "pos", "balanced": "info", "hard": "warn"}[id]
	var glyph_id: String = {"easy": "check", "balanced": "diamond", "hard": "warning"}[id]          # a rating, not a delta: no up / down triangles
	return K.chip(T.call("sr_" + id), glyph_id, tone)

static func rating_reason(r: Dictionary) -> String:
	var id: String = r["id"]
	var k: int = r["threat"]
	if int(r.get("wars", 0)) >= 1: return T.call("sr_r_wars")
	if id == "easy": return T.call("sr_r_easy")
	if id == "hard":
		if int(r["rank"]) > 40: return T.call("sr_r_small") + ((", " + T.call("sr_r_threat", {"k": k})) if k > 0 else "")
		return T.call("sr_r_threat", {"k": k})
	return T.call("sr_r_threat", {"k": k}) if k > 0 else T.call("sr_r_even")

static func tier_of(rank: int) -> String:
	return "powers" if rank <= 8 else ("regional" if rank <= 40 else "minor")


static func row_h(portrait: bool = false) -> int:
	return 62                                                     # natRow: 46 unit ring + 8 unit padding above and below

## how warmly nation n sees `me`, -100..100 (the demo's `rel`): the state of relations, tempered by grudges, infamy and trade
static func opinion(g: TBGame, me: int, n: int) -> int:
	if me <= 0 or n == me: return 0
	var r := g.get_rel(me, n)
	var v := 0.0
	match r:
		1: v = -70.0
		3: v = 70.0
		4: v = 55.0
		2: v = 28.0
	v -= minf(60.0, float(g.grudge[n * g.N1 + me]) * 1.5)
	v -= maxf(0.0, g.infamy[me] - 10.0) * 0.6
	if TBTrade.has(g, me, n): v += 10.0
	return clampi(int(roundf(v)), -100, 100)

static func rel_color(v: int) -> Color:
	if v <= -60: return TBTokens.BZ_BAD
	if v < -20: return TBTokens.BZ_REL_WARM
	if v < 20: return TBTokens.BZ_DIM
	if v < 60: return TBTokens.BZ_GOOD
	return TBTokens.BZ_INFO

## the line under a nation's name: the state of relations, else how they feel
static func rel_text(g: TBGame, me: int, n: int, op: int) -> String:
	if n == me: return T.call("you")
	match g.get_rel(me, n):
		1: return T.call("rel_war")
		3: return T.call("rel_ally")
		4: return T.call("rel_marriage")
		2: return T.call("rel_nap")
	if op <= -30: return T.call("op_hostile")
	if op < -8: return T.call("op_wary")
	if op >= 35: return T.call("op_friendly")
	return T.call("op_neutral")

# ---- list row (natRow) ----------------------------------------------------------------------------------------------------------------------
class NationRow extends Button:
	var n := 0
	var rank := 0
	var nm := ""
	var figure := ""
	var cap_text := ""
	var rel := -1                        # state of relations with the player (-1 none)
	var op := 0                          # -100..100 disposition (the ring's arc)
	var st_text := ""
	var me := false
	var seat := ""
	var tex: Texture2D
	var selected := false:
		set(v): selected = v; queue_redraw()
	var _hover := false
	signal hovered(n: int)               # the pointer is on this row (n) or has left it (-1): the window lights the country's border on the map without opening anything over it
	func _init(nation: int, name_text: String, flag: Texture2D, cb: Callable) -> void:
		n = nation; nm = name_text; tex = flag
		flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(0, TBNationsScreen.row_h())
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		pressed.connect(cb)
		mouse_entered.connect(func(): _hover = true; queue_redraw(); hovered.emit(n))
		mouse_exited.connect(func(): _hover = false; queue_redraw(); hovered.emit(-1))
	func set_figure(t: String, c: String = "") -> void:
		figure = t; cap_text = c; queue_redraw()
	func _draw() -> void:
		var ci := get_canvas_item()
		var w := size.x; var h := size.y
		if TBTokens.is_hc():
			if selected: draw_rect(Rect2(0, 0, w, h), TBTokens.c("paper_2")); draw_rect(Rect2(0, 0, 4, h), TBTokens.c("ink_0"))
			elif _hover: draw_rect(Rect2(0, 0, w, h), TBTokens.c("paper_hover"))
		else: TBBz.row_light(ci, w, h, TBLife.follow(self, "hot", _hover or has_focus()), TBLife.follow(self, "on", selected, 0.16, 0.2))
		var cy: float = h * 0.5
		var rc := Vector2(10.0 + 23.0, cy)
		var k: float = 46.0 / 52.0
		# the ring: a 270 degree track, the disposition arc over it, the flag medal inside
		var a0: float = -PI * 0.75 - PI * 0.5
		var a1: float = PI * 0.75 - PI * 0.5
		var col: Color = TBTokens.BZ_TRACK if not TBTokens.is_hc() else TBTokens.c("rule")
		draw_arc(rc, 24.5 * k, a0, a1, 48, col, 3.0 * k, true)
		var fr: float = clampf(float(op + 100) / 200.0, 0.0, 1.0)
		if fr > 0.005 and rel != -2: draw_arc(rc, 24.5 * k, a0, a0 + (a1 - a0) * fr, maxi(8, int(48 * fr)), TBTokens.BZ_GOOD if me else TBNationsScreen.rel_color(op), 3.0 * k, true)
		if tex != null: TBFlags.draw_flag_medal(self, tex, rc, 34.0)
		# the text block: name (Cinzel 700 12.5, tracked .09em), the relation line (Alegreya italic 14), the army figure at the right
		var x0: float = 10.0 + 46.0 + 14.0
		var fn: Font = TBKit.cinzel(700); var fi: Font = TBKit.alegreya(400, true); var fb: Font = TBKit.alegreya(700)
		var nsz := 17.0; var isz := 15.5
		var fcap: Font = TBKit.cinzel(500); var csz := 13.0
		var fw: float = TBBz.tw(fb, figure, 18.0)
		var cw: float = TBBz.tw(fcap, cap_text, csz)
		var rw: float = maxf(fw, cw)
		var maxw: float = w - x0 - 10.0 - rw - 12.0
		var up: String = nm + ((" · " + seat) if seat != "" else "")
		while up.length() > 3 and TBBz.tw(fn, up, nsz) > maxw: up = up.substr(0, up.length() - 2)
		if up.length() < (nm + ((" · " + seat) if seat != "" else "")).length() and TBBz.tw(fn, up, nsz) <= maxw: up += "…"
		var h1: float = roundf(TBBz.ascent(fn, nsz)) + roundf(TBBz.descent(fn, nsz))
		var h2: float = roundf(TBBz.ascent(fi, isz)) + roundf(TBBz.descent(fi, isz))
		var top: float = roundf((h - (h1 + h2)) * 0.5)
		TBBz.text(ci, fn, Vector2(x0, top + roundf(TBBz.ascent(fn, nsz))), up, nsz, TBTokens.ink_for(TBTokens.c("brass_lt")) if me else TBTokens.c("ink_0"))
		var tc: Color = TBTokens.ink_for(TBNationsScreen.rel_color(op) if rel != 3 and rel != 4 else TBTokens.BZ_INFO)        # a list row is paper in high contrast light
		if rel == 1: tc = TBTokens.BZ_BAD
		if me: tc = TBTokens.ink_for(TBTokens.c("brass_lt"))
		TBBz.text(ci, fi, Vector2(x0, top + h1 + roundf(TBBz.ascent(fi, isz))), st_text, isz, tc)
		var fh: float = roundf(TBBz.ascent(fb, 18.0)) + roundf(TBBz.descent(fb, 18.0))
		var ch: float = roundf(TBBz.ascent(fcap, csz)) + roundf(TBBz.descent(fcap, csz))
		var t2: float = roundf((h - (fh + ch)) * 0.5)
		TBBz.text(ci, fb, Vector2(w - 10.0 - fw, t2 + roundf(TBBz.ascent(fb, 18.0))), figure, 18.0, TBTokens.c("ink_0"))
		TBBz.text(ci, fcap, Vector2(w - 10.0 - cw, t2 + fh + roundf(TBBz.ascent(fcap, csz))), cap_text, csz, TBTokens.c("ink_1"))
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 0, 2), Rect2(0, 0, w, h))

# ---- the screen ---------------------------------------------------------------------------------------------------------------------------
## opts: select (nation), filter, tab, pick (bool), taken (Array of nation ids), seats (Dictionary n -> "P1"), on_cmd, on_goto, on_play(n), play_as_hint
static func open(parent: Control, g: TBGame, opts: Dictionary = {}) -> TBPanel.Handle:
	var me: int = g.human_id
	var pick: bool = bool(opts.get("pick", false))
	var on_cmd: Callable = opts.get("on_cmd", Callable())
	var on_goto: Callable = opts.get("on_goto", Callable())
	var on_hover: Callable = opts.get("on_hover", Callable())               # a row hovered: that country's border lights up on the map (-1: back to what was pinned)
	var on_fly: Callable = opts.get("on_fly", Callable())                   # a country name pressed: the map turns to that country (the window stays)
	var on_play: Callable = opts.get("on_play", Callable())
	var taken: Array = opts.get("taken", [])
	var seats: Dictionary = opts.get("seats", {})
	var vs: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size
	var portrait: bool = vs.y > vs.x                              # a portrait window: list page, then detail page with a Back arrow (a phone in landscape keeps both columns, like the demo)
	var S := {"sel": int(opts.get("select", -1)), "filter": String(opts.get("filter", mem["filter"] if not pick else "all")), "sort": String(mem["sort"]), "q": "", "tab": String(opts.get("tab", mem["tab"])), "detail": false}
	if pick and S["filter"] in ["near", "war", "ally"]: S["filter"] = "all"
	if not pick and S["filter"] in ["powers", "regional", "minor"]: S["filter"] = "all"
	var ph0: bool = K.is_phone(parent)
	var sub_t: String = T.call("nat_courts") + ((" · %d" % g.year) if not pick else "")
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, T.call("nations"), "nations", {"art": TBScenes.head("pact", g, 6), "scroll": false, "w": 740 if ph0 else 900, "h": 690, "sub": sub_t})
	var st := compute(g)
	var rows := {}
	var names_l := {}
	var near: Dictionary = land_neighbours(g, me) if (me > 0 and not pick) else {}
	var ui := {}                                                 # widgets shared between closures
	K.let_go(h.body, ui)
	# ---- header chip: the player's own standing
	var body := h.body
	var content := K.vbox(0); content.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not ph0 and not portrait: content.custom_minimum_size = Vector2(0, 470)             # min-height:470px
	body.add_child(content)
	# =========================================================================================================================================
	var build_list := func() -> void:
		for c in content.get_children(): c.queue_free()
		rows.clear()
		var split := BoxContainer.new(); split.vertical = false
		split.add_theme_constant_override("separation", 0)
		split.size_flags_vertical = Control.SIZE_EXPAND_FILL; split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(split)
		# ---- master column
		var left := K.vbox(8)
		left.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var lm := MarginContainer.new()
		lm.add_theme_constant_override("margin_left", 0); lm.add_theme_constant_override("margin_right", 10 if not portrait else 0)
		lm.add_theme_constant_override("margin_top", 0); lm.add_theme_constant_override("margin_bottom", 0)
		lm.add_child(left)
		if portrait: lm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else: lm.custom_minimum_size = Vector2((270.0 if ph0 else 290.0) + 18.0, 0)      # the demo's 290 unit column and the 18 unit gap (the list's scrollbar sits in the last 8 units of the gap)
		lm.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split.add_child(lm)
		var srow := K.hbox(8); srow.visible = pick; left.add_child(srow)
		var search := LineEdit.new(); search.placeholder_text = T.call("search"); search.clear_button_enabled = true
		search.custom_minimum_size = Vector2(80, 30); search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		search.text = String(S["q"]); search.tooltip_text = T.call("search")
		srow.add_child(search)
		var sort_btn := K.button("", Callable(), false, true)
		if K.text_scale >= 1.4 or TBPanel.is_portrait(vs): sort_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sort_btn.custom_minimum_size = Vector2(90, 28)      # wraps instead of widening the page
		srow.add_child(sort_btn)
		var fsc := ScrollContainer.new(); fsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; fsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		fsc.custom_minimum_size = Vector2(0, 34); fsc.visible = pick; left.add_child(fsc)
		var fl := K.hbox(6); fsc.add_child(fl)
		var filters: Array = [["all", T.call("f_all")], ["powers", T.call("tier_powers")], ["regional", T.call("tier_regional")], ["minor", T.call("tier_minor")]] if pick else [["all", T.call("f_all")], ["near", T.call("f_near")], ["war", T.call("f_war")], ["ally", T.call("f_ally")]]
		var fchips := {}
		var cntl := K.label("", 13, K.DIM); cntl.visible = false; left.add_child(cntl)
		var scroll := ScrollContainer.new(); scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus = true; scroll.scroll_deadzone = 12
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left.add_child(scroll); scroll.add_child(TBPanel.EdgeFade.new())
		var list := K.vbox(0); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		var empty := TBPanel.empty_state("globe", "", "", T.call("clear_search"), func(): search.text = ""; S["q"] = ""; (ui["apply"] as Callable).call())
		empty.visible = false; list.add_child(empty)
		ui["empty"] = empty
		var part_caps: Array = []                                    # the titles of the list's three parts
		for ck in ["nat_war", "nat_near", "nat_rest"]:
			var pc := _cap(T.call(ck), 8.0, 4.0); pc.visible = false; list.add_child(pc); part_caps.append(pc)
		for n in st["ids"]:
			var nn: int = n
			if nn == me and not pick: continue                    # the demo's list holds the other courts only
			var r := NationRow.new(nn, g.dname(nn), TBFlags.medal_of(g, nn), func(): (ui["select"] as Callable).call(nn, true))
			r.custom_minimum_size.y = row_h(portrait)
			r.rank = int(st["rank_p"][nn]); r.me = nn == me and not pick
			r.rel = g.get_rel(me, nn) if (me > 0 and nn != me and not pick) else (-2 if pick else -1)
			r.op = 100 if (nn == me and not pick) else opinion(g, me, nn)
			r.st_text = "" if pick else rel_text(g, me, nn, r.op)
			if seats.has(nn): r.seat = String(seats[nn])
			r.selected = nn == int(S["sel"])
			if on_hover.is_valid() and not pick: r.hovered.connect(on_hover)
			rows[nn] = r; names_l[nn] = g.dname(nn).to_lower()
			list.add_child(r)
			K.a11y(r, "%s, %d %s, #%d" % [g.dname(nn), int(st["prov"][nn]), T.call("lands").to_lower(), r.rank], "button")
		# ---- detail column
		var right := ScrollContainer.new(); right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; right.follow_focus = true; right.scroll_deadzone = 12
		right.size_flags_vertical = Control.SIZE_EXPAND_FILL; right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hide_scrollbar(right); right.add_child(TBPanel.EdgeFade.new())
		var rm := MarginContainer.new()
		rm.add_theme_constant_override("margin_left", 18 if not portrait else 0); rm.add_theme_constant_override("margin_right", 0)
		rm.add_theme_constant_override("margin_top", 0); rm.add_theme_constant_override("margin_bottom", 0)
		rm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dv := K.vbox(0); dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rm.add_child(dv); right.add_child(rm)
		if not portrait:
			var vr := ColorRect.new(); vr.color = TBTokens.BZ_PANE_LINE if not TBTokens.is_hc() else TBTokens.c("rule"); vr.custom_minimum_size = Vector2(1, 0); vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			split.add_child(vr)
		split.add_child(right)
		ui["detail_box"] = dv; ui["detail_scroll"] = right; ui["list_scroll"] = scroll; ui["master"] = lm; ui["count"] = cntl; ui["sort_btn"] = sort_btn
		ui["list"] = list
		# ---- behaviour
		var sort_label := func() -> String: return T.call("sort_" + String(S["sort"]))
		sort_btn.text = T.call("sort_by", {"s": sort_label.call()})
		K.a11y(sort_btn, sort_btn.text, "button")
		var apply := func() -> void:
			var q: String = String(S["q"]).to_lower()
			var key: String = S["sort"]
			var ord: Array = st["ids"].duplicate()
			if not pick: ord = ord.filter(func(x: int) -> bool: return rows.has(x))
			if key == "army": ord.sort_custom(func(a: int, b: int) -> bool: return st["army"][a] > st["army"][b] if st["army"][a] != st["army"][b] else a < b)
			elif key == "name": ord.sort_custom(func(a: int, b: int) -> bool: return names_l[a] < names_l[b])
			elif key == "tech": ord.sort_custom(func(a: int, b: int) -> bool: return g.tech_level[a] > g.tech_level[b] if g.tech_level[a] != g.tech_level[b] else a < b)
			elif key == "stars": ord.sort_custom(func(a: int, b: int) -> bool: return TBStanding.stars(g, a) > TBStanding.stars(g, b) if TBStanding.stars(g, a) != TBStanding.stars(g, b) else a < b)
			else: ord = st["by_p"].duplicate()
			var part_of := func(x: int) -> int: return 0 if me > 0 and g.get_rel(me, x) == 1 else (1 if near.has(x) else 2)
			if not pick and key == "prov":                          # the enemies, then the neighbours, then everyone else; in each part the largest army (the figure on the row) first
				ord = ord.filter(func(x: int) -> bool: return rows.has(x))
				ord.sort_custom(func(a: int, b: int) -> bool:
					var pa: int = part_of.call(a); var pb: int = part_of.call(b)
					if pa != pb: return pa < pb
					var ka: int = int(st["army"][a]); var kb: int = int(st["army"][b])
					return ka > kb if ka != kb else a < b)
			var seen := [false, false, false]
			for cp in part_caps: (cp as Control).visible = false
			var shown := 0
			for i in ord.size():
				var nn2: int = ord[i]
				var r2: NationRow = rows[nn2]
				list.move_child(r2, -1)
				var by_army: bool = key == "army" or not pick                    # the demo's rows always show the army; the pick list shows lands unless sorted by army
				r2.set_figure(K.fmt(float(st["army"][nn2])) if by_army else str(int(st["prov"][nn2])), T.call("cap_army") if by_army else T.call("cap_lands"))
				var ok := true
				match String(S["filter"]):
					"near": ok = near.has(nn2)
					"war": ok = me > 0 and g.get_rel(me, nn2) == 1
					"ally": ok = me > 0 and (g.get_rel(me, nn2) == 3 or g.get_rel(me, nn2) == 4)
					"powers", "regional", "minor": ok = tier_of(int(st["rank_p"][nn2])) == String(S["filter"])
				if ok and q != "" and not String(names_l[nn2]).contains(q): ok = false
				r2.visible = ok
				if ok: shown += 1
				if ok and not pick and key == "prov" and String(S["filter"]) == "all" and q == "":
					var pt: int = part_of.call(nn2)
					if not seen[pt]:
						seen[pt] = true
						var cp2: Control = part_caps[pt]; cp2.visible = true
						list.move_child(cp2, -1); list.move_child(r2, -1)
			cntl.text = T.call("showing_n", {"a": shown, "b": st["ids"].size()})
			cntl.visible = pick and shown != st["ids"].size()
			var emp: Control = ui["empty"]
			emp.visible = shown == 0
			if shown == 0:
				var l1: Label = emp.get_child(1)
				l1.text = T.call("no_match", {"q": String(S["q"])}) if String(S["q"]) != "" else T.call("none_yet")
		ui["apply"] = apply
		for f in filters:
			var fid: String = f[0]
			var cb := TBPanel.chip_button(String(f[1]), fid == String(S["filter"]), func():
				S["filter"] = fid; mem["filter"] = fid
				for k in fchips: (fchips[k] as TBPanel.ChipBtn).set_on(k == fid)
				apply.call())
			fl.add_child(cb); fchips[fid] = cb
		search.text_changed.connect(func(t: String): S["q"] = t; apply.call())
		sort_btn.pressed.connect(func():
			var seq: Array = ["prov", "army", "stars", "tech", "name"]
			S["sort"] = seq[(maxi(0, seq.find(String(S["sort"]))) + 1) % seq.size()]; mem["sort"] = S["sort"]
			sort_btn.text = T.call("sort_by", {"s": sort_label.call()}); apply.call())
		apply.call()
		# portrait: the detail is a second page
		if portrait: right.visible = false
		var sel0: int = int(S["sel"])
		if sel0 > 0 and rows.has(sel0): (ui["select"] as Callable).call(sel0, false)
		elif not portrait:
			var first_n: int = int(st["by_p"][0])
			for c in list.get_children():
				if c is NationRow and c.visible: first_n = (c as NationRow).n; break
			(ui["select"] as Callable).call(first_n, false)
	# =========================================================================================================================================
	ui["select"] = func(n: int, push: bool) -> void:
		S["sel"] = n
		if push and on_fly.is_valid(): on_fly.call(n)
		for k in rows: (rows[k] as NationRow).selected = (k == n)
		var dv: VBoxContainer = ui["detail_box"]
		for c in dv.get_children(): c.queue_free()
		_card(dv, g, n, st, {"h": h, "parent": parent, "on_goto": on_goto, "pick": pick, "wide": false, "on_cmd": on_cmd, "taken": taken, "me": me,
			"on_select": func(o: int) -> void:
				(ui["select"] as Callable).call(o, true)
				if rows.has(o): (ui["list_scroll"] as ScrollContainer).ensure_control_visible.call_deferred(rows[o]),
			"refresh": func():
				for k2 in rows:
					var rr: NationRow = rows[k2]
					rr.rel = g.get_rel(me, k2) if (me > 0 and k2 != me and not pick) else (-2 if pick else -1)
					rr.op = 100 if (k2 == me and not pick) else opinion(g, me, k2)
					rr.st_text = "" if pick else rel_text(g, me, k2, rr.op)
					rr.queue_redraw()
				(ui["select"] as Callable).call(S["sel"], false)})
		if portrait and push:
			S["detail"] = true
			(ui["master"] as Control).visible = false; (ui["detail_scroll"] as Control).visible = true
			h.set_title(g.dname(n))
		_footer(h, g, n, pick, taken, on_goto, on_play, opts)
		# the room the columns have: the window's most (TBPanel.avail_h) less what surrounds them (header, tabs, footer, padding); a card taller than that scrolls inside it
		var cap_fn := func() -> float:
			if not h.is_open(): return 100000.0
			return maxf(120.0, TBPanel.avail_h(h) - (h.card.get_combined_minimum_size().y - content.get_combined_minimum_size().y))      # from minimum sizes: it must not change when the columns are resized
		h.on_forced = func(forced: bool) -> void:               # the player set the height: the card scrolls inside it instead of keeping the height of its whole content
			if is_instance_valid(ui["detail_scroll"]): (ui["detail_scroll"] as ScrollContainer).custom_minimum_size.y = 120.0 if forced else minf(maxf(470.0, float(ui.get("full_h", 470.0))), float(cap_fn.call()))
			if not portrait: content.custom_minimum_size = Vector2(0, 120.0 if forced else minf(470.0, float(cap_fn.call())))
		if not ph0:                                             # the panel is as tall as the demo's card (min 470); the extras below it scroll
			var dsc: ScrollContainer = ui["detail_scroll"]
			var dv2: VBoxContainer = ui["detail_box"]
			_next_frame(dv2, func() -> void:
				if not is_instance_valid(dv2) or not h.is_open(): return
				var de: int = dv2.get_child_count() if not ph0 else int(dv2.get_meta("demo_end", dv2.get_child_count()))       # desktop: the whole card (intel, facts, allies too) is in the room, nothing scrolls
				var hh := 0.0
				for i in mini(de, dv2.get_child_count()): hh += (dv2.get_child(i) as Control).size.y
				ui["full_h"] = hh
				var cap: float = cap_fn.call()
				dsc.custom_minimum_size.y = 120.0 if h.user_size.y > 0.0 else minf(maxf(470.0, hh), cap)
				if not portrait: content.custom_minimum_size = Vector2(0, 120.0 if h.user_size.y > 0.0 else minf(470.0, cap))
				TBPanel._fit_bz(h))
		if rows.has(n) and not portrait: (ui["list_scroll"] as ScrollContainer).ensure_control_visible.call_deferred(rows[n])
	if ph0:                                                      # a phone in landscape: the panel is the full height (the demo's `height:100%`), the columns scroll inside it
		var fit_h := func() -> void:
			if not h.is_open(): return
			var chrome: float = h.card.size.y - content.size.y                      # head, tabs, body padding, footer: everything around the columns
			content.custom_minimum_size = Vector2(0, maxf(120.0, vs.y - 16.0 - 2.0 - chrome))
			TBPanel._fit_bz(h)
		_next_frame(content, fit_h)
	h.on_back = func() -> bool:
		if portrait and bool(S["detail"]):
			S["detail"] = false
			(ui["master"] as Control).visible = true; (ui["detail_scroll"] as Control).visible = false
			h.set_title(T.call("nations"))
			h.clear_actions()
			return true
		return false
	build_list.call()
	if not pick:
		live_refresh = func() -> void:
			if not h.is_open() or not is_instance_valid(h.card):
				live_refresh = Callable(); return
			if rows.is_empty() or not ui.has("apply"): return
			var s2: Dictionary = compute(g)
			for k in s2: st[k] = s2[k]
			near.clear()
			if me > 0: near.merge(land_neighbours(g, me), true)
			if int(S["sel"]) > 0 and not st["rank_p"].has(int(S["sel"])) and not (st["ids"] as Array).is_empty(): S["sel"] = me if rows.has(me) and st["rank_p"].has(me) else int(st["ids"][0])
			for k2 in rows.keys():
				var rr: NationRow = rows[k2]
				if not is_instance_valid(rr): return
				if not st["rank_p"].has(k2): rr.queue_free(); rows.erase(k2); continue          # a country that has fallen leaves the list
				rr.rank = int(st["rank_p"][k2])
				rr.rel = g.get_rel(me, k2) if (me > 0 and k2 != me) else -1
				rr.op = opinion(g, me, k2)
				rr.st_text = rel_text(g, me, k2, rr.op)
				rr.queue_redraw()
			(ui["apply"] as Callable).call()
			var dsc: ScrollContainer = ui["detail_scroll"]
			var keep: int = dsc.scroll_vertical if is_instance_valid(dsc) else 0
			if int(S["sel"]) > 0: (ui["select"] as Callable).call(int(S["sel"]), false)
			if is_instance_valid(dsc): dsc.set_deferred("scroll_vertical", keep)
	if portrait and int(S["sel"]) > 0 and rows.has(int(S["sel"])): (ui["select"] as Callable).call(int(S["sel"]), true)
	elif rows.has(int(S["sel"])): h.focus_target = rows[int(S["sel"])]          # keyboard / pad: focus starts on the selected nation row
	return h

## once the next frame has laid things out, unless `node` is gone by then (a window closed in the frame it was opened in)
static func _next_frame(node: Control, fn: Callable) -> void:
	var tree := node.get_tree()
	tree.process_frame.connect(fn, CONNECT_ONE_SHOT)
	node.tree_exiting.connect(func() -> void: if tree.process_frame.is_connected(fn): tree.process_frame.disconnect(fn), CONNECT_ONE_SHOT)

static func _footer(h: TBPanel.Handle, g: TBGame, n: int, pick: bool, taken: Array, on_goto: Callable, on_play: Callable, opts: Dictionary) -> void:
	h.clear_actions()
	var show := K.button(T.call("goto"), func(): h.close(); if on_goto.is_valid(): on_goto.call(n))
	if pick:
		var go: Button = K.button(T.call("play_as", {"nation": g.dname(n)}), func(): h.close(); on_play.call(n), true)
		if taken.has(n): K.disable(go, T.call("taken_other"))
		h.actions(show, go)
	else:
		show.queue_free()                                                       # "Show on map" lives in the card header (the demo's nations panel has no footer)

# ---- nation card (right pane): nationBody of the demo --------------------------------------------------------------------------------------
## a scroll container that scrolls (wheel, drag, keys) but draws no bar and takes no width
static func _hide_scrollbar(sc: ScrollContainer) -> void:
	var sb: VScrollBar = sc.get_v_scroll_bar()
	for st in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]: sb.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	sb.custom_minimum_size = Vector2.ZERO
	sb.modulate.a = 0.0

static func _cap(txt: String, top: float = 14.0, bottom: float = 6.0) -> Control:
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_top", int(top)); m.add_theme_constant_override("margin_bottom", int(bottom))
	m.add_child(K.wrappable(K.caps(txt, 12, K.GOLD))); return m

static func _pad(c: Control, top: float = 0.0, bottom: float = 0.0) -> Control:
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_top", int(top)); m.add_theme_constant_override("margin_bottom", int(bottom))
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; m.add_child(c); return m

static func _card(v: VBoxContainer, g: TBGame, n: int, st: Dictionary, ctx: Dictionary) -> void:
	var me: int = ctx["me"]
	var pick: bool = ctx["pick"]
	var ph: bool = K.is_phone(v)
	var rel := g.get_rel(me, n) if (n != me and me > 0) else -1
	var op: int = opinion(g, me, n)
	v.add_theme_constant_override("separation", 0)
	# header: the flag medal, the name (Cinzel 21 / 1.05, tracked .06), the ruler in italic, the standing chip
	var top := K.hbox(14); v.add_child(top)
	var medal := TBNationParts.FlagMedal.new(TBFlags.medal_of(g, n), 64.0 if ph or K.narrow() else 80.0)
	if not pick and (ctx["on_goto"] as Callable).is_valid():      # tapping the flag shows the nation on the map (the demo has no button for it)
		medal.mouse_filter = Control.MOUSE_FILTER_STOP; medal.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		medal.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: (ctx["h"] as TBPanel.Handle).close(); (ctx["on_goto"] as Callable).call(n))
		K.a11y(medal, T.call("goto"), "button")
	top.add_child(medal)
	var tv := K.vbox(0); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(tv)
	var nsz: int = 17 if ph else 21
	var nl := K.wrappable(K.title(g.dname(n), nsz, Color.TRANSPARENT, 0.06, nsz * 1.05)); tv.add_child(nl)
	if g.r_name[n] != "":
		tv.add_child(_pad(K.para_bz("[i]%s %s[/i]" % [T.call(TBRulers.title_key(g, n)), TBRulers.display_name(g, n)], 15.0, 1.25), 3.0))
	var chips := TBPanel.flow(6); tv.add_child(_pad(chips, 7.0))
	if g.r_name[n] != "" and not ph and not K.narrow() and K.text_scale < 1.3: top.add_child(TBPortrait.new().setup(g, n, 72))        # who you are dealing with, across from the flag
	if pick:
		var rt := start_rating(g, n, st)
		chips.add_child(rating_chip(rt))
		if (ctx["taken"] as Array).has(n): chips.add_child(K.chip(T.call("taken_other"), "lock", "warn"))
	elif n == me: chips.add_child(K.chip(T.call("you"), "", "own"))
	else:
		var tone: String = "pos" if op > 20 else ("neg" if op < -20 else "neutral")
		chips.add_child(K.chip("%s %s%d" % [rel_text(g, me, n, op), "+" if op > 0 else "", op] if rel != 1 else rel_text(g, me, n, op), "", tone))
	if pick: v.add_child(_pad(K.para_bz("[i]%s[/i]" % rating_reason(start_rating(g, n, st)), 16.0, 1.3), 8.0))
	# relations bar and the three cells
	if not pick and n != me and me > 0:
		v.add_child(_cap(T.call("cap_relations"), 14.0, 2.0))
		v.add_child(TBNationParts.RelBar.new(float(op), rel_color(op), TBFlags.medal_of(g, n)))
	if not pick and n != me and me > 0:                                                                       # you and them, weighed against each other
		var ia: float = float(g.income(me)["gold"]); var ib: float = float(g.income(n)["gold"])
		v.add_child(_pad(TBIns.Duel.new(g, me, n, [[T.call("lands"), st["prov"][me], st["prov"][n], str(int(st["prov"][me])), str(int(st["prov"][n]))],
			[T.call("cap_army"), st["army"][me], st["army"][n], K.fmt(float(st["army"][me])), K.fmt(float(st["army"][n]))], [T.call("cap_economy"), ia, ib, K.fmt(ia), K.fmt(ib)],
			[T.call("cap_tech"), g.tech_level[me], g.tech_level[n], "%.1f" % g.tech_level[me], "%.1f" % g.tech_level[n]]]), 10.0, 8.0))
	else:
		var earn := {}
		for m in st["ids"]: earn[m] = float(g.income(m)["gold"])
		var cells := K.hbox(8); cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cells.add_child(TBNationParts.StatCell.new("army", K.fmt(float(st["army"][n])), T.call("cap_army"), TBNationParts.against(g, n, "a", st["army"], int(st["rank_a"].get(n, 0)))))
		cells.add_child(TBNationParts.StatCell.new("gold", K.fmt(float(g.income(n)["gold"])), T.call("cap_economy"), TBNationParts.against(g, n, "", earn)))
		cells.add_child(TBNationParts.StatCell.new("flag", str(int(st["prov"][n])), T.call("lands"), TBNationParts.against(g, n, "p", st["prov"], int(st["rank_p"].get(n, 0)))))
		v.add_child(_pad(cells, 14.0, 10.0))
	# the one-line note
	var note := ""
	if n != me and me > 0:
		if rel == 1: note = "%s %d%% / %d%%" % [T.call("war_score"), g.war_score[me * g.N1 + n], g.war_score[n * g.N1 + me]]
		elif g.has_truce(me, n): note = T.call("truce_left", {"n": g.truce[me * g.N1 + n] - g.turn})
	if note == "": note = "%s: %s" % [T.call("attitude"), T.call("pers_" + TBData.PERSONALITIES[g.personality[n]]["id"])]
	v.add_child(K.para_bz("[i]%s[/i]" % note, 16.0, 1.3))
	if not pick and n != me and me > 0: _actions(v, g, n, ctx, rel)
	_facts(v, g, n, st, ctx, rel)

## everything else the game knows about a nation, in the demo's leader rows
static func _facts(v: VBoxContainer, g: TBGame, n: int, st: Dictionary, ctx: Dictionary, rel: int) -> void:
	var me: int = ctx["me"]
	var pick: bool = ctx["pick"]
	var rows: Array = [
		[T.call("lands"), "%d · #%d" % [int(st["prov"][n]), int(st["rank_p"].get(n, 0))], 0],
		[T.call("total_army"), "%s · #%d" % [K.fmt(float(st["army"][n])), int(st["rank_a"].get(n, 0))], 0],
		[T.call("govt"), T.call("g_" + TBData.REGIME_ID[g.regime[n]]), 0],
		[T.call("tech"), "%s %.1f · #%d" % [T.call("era_name_%d" % g.era[n]), g.tech_level[n], int(st["rank_t"].get(n, 0))], 0]]
	var aim: Array = []
	if not pick and n != me and g.aim_kind[n] != 0 and (g.aim_t[n] == me or g.intel[me] >= TBNetProto.AIM_INTEL):          # what a state fights for: known to its enemy, and to anyone with agents abroad
		var ak: String = TBAims.key(g, n, g.aim_t[n])
		if ak != "": aim.append([T.call("aim_label"), T.call(ak, {"a": T.call("aim_you") if g.aim_t[n] == me else g.dname(g.aim_t[n])}), -1 if g.aim_t[n] == me else 0])
	if not pick:
		if n == me: rows.append([T.call("income_net"), K.signed(float(g.income(n)["net"])), 1 if g.income(n)["net"] >= 0 else -1])
		if g.infamy[n] >= 1.0: rows.append([T.call("infamy"), "%.0f%s" % [g.infamy[n], ("  " + T.call("coalition")) if g.coalition[n] != 0 else ""], -1])
		if n != me and me > 0:
			if rel != 1:
				var cbk := TBDiplo.cb(g, me, n)
				rows.append([T.call("cb"), T.call("cb_" + cbk) if cbk != "" else "%s (+%d %s)" % [T.call("cb_none"), int(TBDiplo.NO_CB_INFAMY), T.call("infamy")], 1 if cbk != "" else 0])
			rows.append([T.call("grudge"), "%d" % g.grudge[n * g.N1 + me], 0])
	if not pick and n != me and me > 0:
		if TBTrade.has(g, me, n): rows.insert(0, [T.call("cap_trade"), "+%d" % TBTrade.value(g, n, me), 1])
		rows = rows.filter(func(r: Array) -> bool: return not String(r[0]) in [T.call("lands"), T.call("total_army")])
	v.add_child(_cap(T.call("facts"), 14.0, 6.0))
	if g.r_name[n] != "":                                                                                    # what the ruler is good at, in studs
		var sk := TBRealmScreen._grid(3)
		for it in [["council", "skill_adm", g.r_adm[n]], ["envoys", "skill_dip", g.r_dip[n]], ["attack", "skill_mil", g.r_mil[n]]]: sk.add_child(TBIns.Studs.new(it[0], T.call(it[1]), it[2], 6))
		v.add_child(_pad(sk, 0.0, 6.0))
	v.add_child(TBIns.Facts.new(rows, 2))
	if not aim.is_empty(): v.add_child(_pad(TBIns.Gains.new(aim), 6.0, 0.0))                              # its aim is a sentence: it wraps
	# who they stand with and against: flag and name, like the list
	TBRealmScreen.add_relations(v, g, n, func(o: int): (ctx["on_select"] as Callable).call(o), 6)

## the demo's actBtns(): relations, the court's reasons, then the diplomacy buttons (two columns, war in red across both), then intel
static func _actions(v: VBoxContainer, g: TBGame, n: int, ctx: Dictionary, rel: int) -> void:
	var me: int = ctx["me"]
	var on_cmd: Callable = ctx["on_cmd"]
	var parent: Control = ctx["parent"]
	var refresh: Callable = ctx["refresh"]
	var dp: float = g.dp[me]
	var dpw := func(cost: int) -> String: return "" if dp >= float(cost) else T.call("err_dp")
	var done := func(cmd: Dictionary) -> void:
		on_cmd.call(cmd); refresh.call()
	var ai: bool = g.human[n] == 0
	var vw := {}
	if ai:
		vw = {"nap": TBDipView.pact(g, n, me, D.REL_NAP), "ally": TBDipView.pact(g, n, me, D.REL_ALLY), "trade": TBDipView.trade(g, n, me),
			"white": TBDipView.peace(g, n, me, "white"), "cede": TBDipView.peace(g, n, me, "cede"), "vassal": TBDipView.peace(g, n, me, "vassal")}
	# a request to an AI court (rules >= 1): one press sends it, the likelihood is on the button, the answer comes with the next turn (TBAsks)
	var asking: bool = ai
	var pend: Dictionary = TBAsks.find(g, me, n) if asking else {}
	var pend_spy: bool = not TBAsks.find(g, me, n, true).is_empty() if asking else false
	# why they feel this way: the terms of the court's sum for the request that matters most right now
	if ai and rel in [0, 1, 2]:
		var lead: String = "white" if rel == 1 else ("nap" if rel == 0 else "ally")
		var view: Dictionary = vw[lead]
		v.add_child(_cap(T.call("dv_why"), 12.0, 6.0))
		var items: Array = []
		var cum := 0.0; var shown_cum := 0
		for term in view["terms"]:
			cum += float(term[1])
			var cur: int = int(roundf(cum * 100.0)); var step: int = cur - shown_cum; shown_cum = cur
			if step != 0: items.append([T.call(String(term[0])), float(step), "%s%d" % ["+" if step > 0 else "−", absi(step)]])
		v.add_child(TBIns.Reasons.new(items, float(view["score"]) * 100.0, float(view["need"]) * 100.0, T.call("dv_total")))
		if String(view["blocked"]) != "": v.add_child(_pad(K.mark(T.call("dvb_" + String(view["blocked"])), "bad"), 4.0))
	v.add_child(_cap(T.call("diplomacy"), 14.0, 6.0))
	var narrow: bool = (parent.size.x if parent.size.x > 1.0 else parent.get_viewport_rect().size.x) < 480.0          # a portrait phone: one button per row, two would be wider than the screen
	var acts := GridContainer.new(); acts.columns = 1 if narrow else 2
	acts.add_theme_constant_override("h_separation", 8); acts.add_theme_constant_override("v_separation", 8); acts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(acts)
	var add_btn := func(label: String, icon: String, sub: String, cb: Callable, reason: String = "", tip: String = "") -> void:
		var b: Button = K.button(label, cb, false, false, icon, sub)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0.0, 36.0)                  # every diplomacy action is the same height and the same column width
		if tip != "": b.tooltip_text = tip
		if reason != "": K.disable(b, reason)
		acts.add_child(b)
	## a diplomatic request: `cmd` is the plain command (human courts, rules 0); an AI court gets an "ask" with its likelihood on the button
	var req := func(label: String, icon: String, kind: String, op: String, cost: int, off: String, cmd: Dictionary) -> void:
		if not asking:
			add_btn.call(label, icon, "%d ✉" % cost if cost > 0 else "", func(): done.call(cmd), off); return
		var mine: bool = not pend.is_empty() and String(pend["kind"]) == kind and String(pend["op"]) == op
		var reason: String = off
		if mine: reason = T.call("ask_wait")
		elif not pend.is_empty(): reason = T.call("ask_other")
		elif reason == "":
			var chk: Dictionary = TBAsks.check(g, me, kind, n, op)
			if not bool(chk["ok"]) and String(chk["reason"]) != "":
				var ek: String = "err_" + String(chk["reason"])
				reason = T.call(ek) if TBI18n.has_key(ek) else String(chk["reason"])
		var pc: int = TBAsks.chance(g, me, kind, n, op)
		if reason == "" and pc == 0: reason = T.call("dvb_" + String(TBAsks.view(g, me, kind, n, op).get("blocked", "grudge")))
		add_btn.call(T.call("ask_proposed") if mine else label, icon, T.call("ask_next") if mine else "%d%%" % pc,
			func(): done.call({"cmd": "ask", "kind": kind, "t": n, "op": op}), reason, "" if reason != "" else (_trade_tip(g, me, n, cost) if kind == "trade" else T.call("ask_tip", {"c": cost})))
	if rel == 1:
		var ws: int = g.war_score[me * g.N1 + n]
		req.call(T.call("dip_peace"), "flag", "peace", "white", D.DP_PEACE, dpw.call(D.DP_PEACE), {"cmd": "peace", "t": n, "kind": "white"})
		req.call(T.call("dip_land"), "flag", "peace", "cede", 0, "" if ws >= 25 else T.call("err_warscore") + " (25%)", {"cmd": "peace", "t": n, "kind": "cede"})
		req.call(T.call("dip_vassal"), "crown", "peace", "vassal", 0, "" if ws >= 50 else T.call("err_warscore") + " (50%)", {"cmd": "peace", "t": n, "kind": "vassal"})
	else:
		if rel == 0:
			req.call(T.call("dip_nap"), "pact", "nap", "", D.DP_NAP, dpw.call(D.DP_NAP), {"cmd": "nap", "t": n})
			req.call(T.call("dip_ally"), "star", "ally", "", D.DP_ALLY, dpw.call(D.DP_ALLY), {"cmd": "ally", "t": n})
		if TBDiplo.can_marry(g, me, n):
			req.call(T.call("dip_marry"), "heart", "marry", "", TBDiplo.DP_MARRY, dpw.call(TBDiplo.DP_MARRY), {"cmd": "marry", "t": n})
		if TBTrade.has(g, me, n): add_btn.call(T.call("dip_close"), "trade", "", func(): done.call({"cmd": "cancelTrade", "t": n}))
		else: req.call(T.call("dip_trade"), "trade", "trade", "", TBTrade.DP_COST, dpw.call(TBTrade.DP_COST), {"cmd": "trade", "t": n})
		var ec := g.can({"cmd": "embassy", "t": n})
		var eoff := ""
		if not bool(ec["ok"]): eoff = T.call("err_" + String(ec["reason"])) if TBI18n.has_key("err_" + String(ec["reason"])) else String(ec["reason"])
		add_btn.call(T.call("dip_embassy"), "eye", "%d ✉" % TBMissions.EMBASSY_DP, func(): done.call({"cmd": "embassy", "t": n}), eoff,
			T.call("dip_embassy_tip", {"g": TBMissions.EMBASSY_GOLD, "k": TBMissions.EMBASSY_GRUDGE, "i": int(TBMissions.EMBASSY_INTEL)}))
		var acl: int = g.access_left(me, n)
		var ac := g.can({"cmd": "access", "n": me, "t": n, "turns": TBDiplo.ACCESS_MAX})
		var aoff := ""
		if not bool(ac["ok"]) and String(ac["reason"]) != "access_have":                          # a standing grant can always be asked longer (the window says what each length costs)
			aoff = T.call("err_" + String(ac["reason"])) if TBI18n.has_key("err_" + String(ac["reason"])) else String(ac["reason"])
		add_btn.call(T.call("dip_access"), "move", T.call("acc_active", {"k": acl}) if acl > 0 else "%d ✉" % TBDiplo.DP_ACCESS,
			func(): TBModals.access_picker(parent, g, n, done), aoff, T.call("dip_access_tip", {"a": g.dname(n), "c": TBDiplo.DP_ACCESS}))
		if g.overlord[n] == me:
			add_btn.call(T.call("dip_release"), "flag", "", func():
				TBPanel.confirm(parent, T.call("confirm_release_t", {"a": g.dname(n)}), T.call("confirm_release_b"), T.call("release_do"), func(): done.call({"cmd": "release", "t": n}), false, "info"), "", T.call("dip_release_tip"))
		if rel == 2 or rel == 3:
			add_btn.call(T.call("dip_break"), "close", "", func():
				TBPanel.confirm(parent, T.call("confirm_break_t", {"a": g.dname(n)}), T.call("confirm_break_b"), T.call("break_pact"), func(): done.call({"cmd": "breakPact", "t": n}), true, "warning", "",
					TBPanel.fact_row("warn", T.call("break_costs_h"), T.call("break_costs", {"a": g.dname(n), "inf": int(TBDiplo.BREAK_ALLY_INFAMY if rel == 3 else TBDiplo.BREAK_NAP_INFAMY)}), "warn", K.is_phone(parent))))
	if not narrow and acts.get_child_count() > 1 and acts.get_child_count() % 2 == 1:           # an odd one out takes the whole line: no half-empty row
		var odd: Control = acts.get_child(acts.get_child_count() - 1); acts.remove_child(odd)
		var ow := K.vbox(0); ow.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ow.add_child(odd); v.add_child(_pad(ow, 8.0))
	if rel != 1:
		var why: String = dpw.call(D.DP_WAR)
		var wb: Button = K.danger(T.call("dip_war"), func():
			TBModals.war_confirm(parent, g, n, func(): done.call({"cmd": "declareWar", "t": n})), "war")
		(wb as TBBz.Btn).sub = "%d ✉" % D.DP_WAR
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.custom_minimum_size = Vector2(0.0, 36.0)
		if why != "": K.disable(wb, why)
		var wrap := K.vbox(0); wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL; wrap.add_child(wb)
		v.add_child(_pad(wrap, 8.0))
	v.set_meta("demo_end", v.get_child_count())                     # everything above is the demo's card; what follows (intel, facts, allies) scrolls below it
	# intel
	v.add_child(_cap("%s  ·  %s %.0f" % [T.call("spy_title"), T.call("hud_intel"), g.intel[me]], 14.0, 6.0))
	var sp := GridContainer.new(); sp.columns = 1 if narrow else 2
	sp.add_theme_constant_override("h_separation", 8); sp.add_theme_constant_override("v_separation", 8); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	for op in ["survey", "steal", "sabotage", "incite"]:
		var cost: float = TBCommands.SPY_COST[op]
		var reason := ""
		if g.friendly(me, n): reason = T.call("err_ally")
		elif g.intel[me] < cost: reason = T.call("err_intel")
		var o: String = op
		var sub: String = "%d" % int(cost)
		if asking:
			sub += " · %d%%" % TBAsks.chance(g, me, "spy", n, o)
			if pend_spy: reason = T.call("ask_spy_wait")
		var sb: Button = K.button(T.call("spy_" + op), func(): done.call({"cmd": "ask", "kind": "spy", "t": n, "op": o} if asking else {"cmd": "spy", "t": n, "op": o}), false, true, "spy", sub)            # the second rank: plain letters, so the window can still be made narrow
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if reason != "": K.disable(sb, reason)
		sp.add_child(sb)


# ---- rankings tab: chart or table of the leading powers ----------------------------------------------------------------------------------------
