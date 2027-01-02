## The Goals window (docs/OBJECTIVES.md): what the player is playing for now. Three pages: the ambition of the reign (three put forward by the council, one chosen), with the renown that opens a golden age;
## the deeds of history that belong to this nation and this age; the ways to win. A pure view: choices go to the engine through `cmd`.
## opts: tab "now" | "hist" | "win", deed (the id of the deed to open), cmd Callable(Dictionary), screen Callable(String), cfg (the player's book)
class_name TBGoals
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const P_ = preload("res://src/ui/goal_parts.gd")
static var T: Callable = TBI18n.T
static var live := Callable()
static func refresh_live() -> void:
	if live.is_valid(): live.call()

static func open(parent: Control, g: TBGame, opts: Dictionary = {}) -> TBPanel.Handle:
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, T.call("dk_goals"), "goals", {"w": 800, "h": 680, "sub": T.call("goals_sub")})
	var S := {"tab": String(opts.get("tab", "now")), "deed": String(opts.get("deed", "")), "sig": ""}
	var page := K.vbox(12); page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var draw := func(force: bool) -> void:
		if not is_instance_valid(page) or g.human_id <= 0: return
		var sig := _sig(g, S)
		if not force and sig == S["sig"]: return                                # nothing it shows has changed: the page stands still
		S["sig"] = sig
		for c in page.get_children(): page.remove_child(c); c.queue_free()
		match String(S["tab"]):
			"hist": _history(page, g, S, opts)
			"win": _victory(page, g, opts.get("screen", Callable()), h)
			_: _now(page, g, S, opts, h)
	var tabs: Control = K.tabs([["now", T.call("gl_tab_now")], ["hist", T.call("gl_tab_hist")], ["win", T.call("gl_tab_win")]], String(S["tab"]), func(id: String): S["tab"] = id; draw.call(true))
	S["tabs"] = tabs
	h.body.add_child(tabs); h.body.add_child(page)
	draw.call(true)
	live = func() -> void:
		if is_instance_valid(page) and h.is_open(): draw.call(false)
	page.tree_exiting.connect(func(): live = Callable(), CONNECT_ONE_SHOT)
	return h

static func _sig(g: TBGame, S: Dictionary) -> String:
	var e := TBGlory.of(g, g.human_id)
	return str([g.turn, g.human_id, S["tab"], S["deed"], e.get("cur", {}), e.get("offers", []), e.get("gt", 0), e.get("ren", 0), g.own_count(g.human_id), g.gold[g.human_id], e.get("wk", 0), TBWonders.held(g, g.human_id)])

static func _wide(page: Control) -> bool: return K.text_scale < 1.4 and not K.narrow() and not TBPanel.is_portrait(page.get_viewport_rect().size if page.is_inside_tree() else Vector2(1600, 900))

# ================================================================================================================================ the ambition of the reign
static func _now(page: VBoxContainer, g: TBGame, S: Dictionary, opts: Dictionary, h: TBPanel.Handle) -> void:
	var me := g.human_id; var e := TBGlory.of(g, me); var cmd: Callable = opts.get("cmd", Callable())
	if e.is_empty():
		page.add_child(TBPanel.empty_state("goals", T.call("gl_wait"))); return
	var wide := _wide(page)
	page.add_child(P_.renown(g, me))
	if TBGlory.age_ready(g, me): _blessings(page, g, cmd, wide)
	var cur: Dictionary = e["cur"]
	if not cur.is_empty(): page.add_child(_current(g, me, cur, cmd, h))
	elif (e["offers"] as Array).is_empty(): page.add_child(TBPanel.empty_state("council", T.call("gl_wait"), T.call("gl_wait_d", {"k": maxi(1, int(e["next"]) - g.turn)})))
	else:
		var head := K.vbox(1); page.add_child(head)
		head.add_child(TBPanel.para(T.call("gl_pick"), 20, TBTokens.c("ink_0"))); (head.get_child(0) as Label).add_theme_font_override("font", K.titling(700))
		head.add_child(TBPanel.para(T.call("gl_pick_sub"), 15, K.DIM))
		var row := BoxContainer.new(); row.vertical = not wide; row.add_theme_constant_override("separation", 12); row.size_flags_horizontal = Control.SIZE_EXPAND_FILL; page.add_child(row)
		var offers: Array = e["offers"]; var pics: Array = TBScenes.cards(offers.map(func(a) -> String: return TBGoalText.pic(a)), g, g.turn + 7)
		for i in offers.size(): row.add_child(_offer(g, me, offers[i], i, cmd, pics[i] if i < pics.size() else null))
		page.add_child(TBPanel.para(T.call("gl_hint"), 14, K.DIM))
	if TBWonders.known(e): _wonders(page, g, e, opts)
	var near := TBGoalText.nearest(g, me)
	if not near.is_empty():
		page.add_child(K.head(T.call("gl_near")))
		for x in near.slice(0, 3):
			var id := String(x["d"]["id"])
			page.add_child(_deed_row(g, x, false, opts.get("cfg", {}), func(): S["deed"] = id; (S["tabs"] as K.Tabs).select("hist", true)))

## the hidden task, once it is known (TBWonders): what it asks next, and every wonder that stands, those you hold lit
static func _wonders(page: VBoxContainer, g: TBGame, e: Dictionary, opts: Dictionary) -> void:
	var all := TBWonders.standing(g.year); var have := TBWonders.held(g, g.human_id).size(); var k := int(e["wk"]); var fin: bool = k >= TBWonders.STEPS.size()
	page.add_child(K.head(T.call("wonders"))); var c := _sheet(TBTokens.with_a(TBTokens.c("brass"), 0.7)); page.add_child(c); var v := K.vbox(9); c.add_child(v)
	var t := TBPanel.para(T.call("wd_done") if fin else T.call("wd_task"), 20, TBTokens.c("ink_0")); t.add_theme_font_override("font", K.titling(700)); v.add_child(t)
	v.add_child(TBPanel.para(T.call("wd_task_d", {"a": have, "b": all.size()}), 15, K.TEXT))
	if not fin:
		var need := TBWonders.need(k, g.year); var row := K.hbox(12); v.add_child(row)
		var l := TBPanel.para(T.call("wd_next_all") if int(TBWonders.STEPS[k]) == 0 else T.call("wd_next", {"k": need}), 15, TBTokens.c("ink_0")); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(l)
		var n := K.num("%d / %d" % [have, need], 17, TBTokens.c("ink_0")); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(n)
		v.add_child(TBIns.Thin.new(clampf(float(have) / maxf(1.0, need), 0.0, 1.0), TBIns.gold(), 7.0))
	var f := HFlowContainer.new(); f.size_flags_horizontal = Control.SIZE_EXPAND_FILL; f.add_theme_constant_override("h_separation", 8); f.add_theme_constant_override("v_separation", 8); v.add_child(f)
	var go: Callable = opts.get("wonder", Callable()); var mine := TBWonders.held(g, g.human_id); var order: Array = Array(mine)
	for i in all: if not mine.has(i): order.append(i)
	f.alignment = FlowContainer.ALIGNMENT_CENTER; f.last_wrap_alignment = FlowContainer.LAST_WRAP_ALIGNMENT_BEGIN
	for i in order: var wi: int = i; f.add_child(TBWonderView.Tile.new(g, wi, 78.0, func(): if go.is_valid(): go.call(wi)))

static func _sheet(edge: Color = Color.TRANSPARENT) -> PanelContainer:
	var c := PanelContainer.new(); c.add_theme_stylebox_override("panel", TBBz.well_box(edge if edge.a > 0.0 else TBTokens.BZ_WELL_LINE, 13.0, 12.0)); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not TBTokens.on_paper(): c.set_meta("tb_dark", true)
	return c

## the painted head of a card with the medal it can bring and how hard it is; the name stands under it, where it can always be read
static func _headline(g: TBGame, a: Dictionary, tex: Texture2D, px: float, title_px: int, high: float) -> Control:
	var v := K.vbox(7); var ph := TBPic.Head.new(tex, high if tex != null else 0.0); v.add_child(ph)
	var row := K.hbox(11); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.size_flags_vertical = Control.SIZE_SHRINK_END; ph.add_child(row)
	row.add_child(P_.Medal.new(TBGoalText.sign_of(a), int(a["g"]), true, px))
	var gl := K.label(TBGoalText.grade(int(a["g"])), 17, TBTokens.P_BRASS_HI if not TBTokens.is_hc() else TBTokens.c("ink_1")); gl.add_theme_font_override("font", K.titling(700)); gl.size_flags_vertical = Control.SIZE_SHRINK_END; gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(gl)
	var who := K.label(TBGoalText.minister(a), 14, TBTokens.P_BONE if tex != null else K.DIM); who.size_flags_vertical = Control.SIZE_SHRINK_END; who.visible = high > 110.0; row.add_child(who)
	var t := TBPanel.para(TBGoalText.title(g, a), title_px, TBTokens.c("ink_0")); t.add_theme_font_override("font", K.titling(700)); v.add_child(t)
	return v

static func _offer(g: TBGame, n: int, a: Dictionary, i: int, cmd: Callable, tex: Texture2D) -> Control:
	var c := _sheet(); c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := K.vbox(9); c.add_child(v)
	v.add_child(_headline(g, a, tex, 72.0, 18, 104.0))
	var q := TBPanel.para(TBGoalText.quote(a), 15, K.TEXT); q.add_theme_font_override("font", K.alegreya(500, true)); q.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(q)
	v.add_child(P_.checks(g, TBDeeds.measure(g, n, a["c"], TBGlory.of(g, n)), 15.0))
	v.add_child(TBIns.Gains.new(TBGoalText.reward(g, n, a), true))
	var foot := K.hbox(10); v.add_child(foot)
	var d := TBPanel.para(T.call("gt_term", {"k": int(a["turns"])}), 15, K.DIM); d.size_flags_vertical = Control.SIZE_SHRINK_CENTER; foot.add_child(d)
	var b := K.button(T.call("gl_choose"), func(): if cmd.is_valid(): cmd.call({"cmd": "ambition", "i": i}), int(a["g"]) == 2); b.tooltip_text = TBGoalText.title(g, a); foot.add_child(b)
	TBKit.a11y(c, "%s. %s" % [TBGoalText.grade(int(a["g"])), TBGoalText.title(g, a)])
	return c

static func _current(g: TBGame, n: int, a: Dictionary, cmd: Callable, h: TBPanel.Handle) -> Control:
	var c := _sheet(TBTokens.with_a(TBTokens.c("brass"), 0.7)); var v := K.vbox(10); c.add_child(v)
	var pics: Array = TBScenes.cards([TBGoalText.pic(a)], g, int(a["since"]) + 7)
	v.add_child(_headline(g, a, pics[0] if not pics.is_empty() else null, 92.0, 22, 124.0))
	var q := TBPanel.para(TBGoalText.quote(a), 16, K.TEXT); q.add_theme_font_override("font", K.alegreya(500, true)); v.add_child(q)
	var m := TBGlory.cur_measure(g, n)
	v.add_child(P_.checks(g, m, 17.0)); v.add_child(TBIns.Thin.new(float(m["f"]), TBIns.gold(), 7.0))
	var foot := BoxContainer.new(); foot.vertical = not _wide(h.body); foot.add_theme_constant_override("separation", 12); v.add_child(foot)
	var gains := TBIns.Gains.new(TBGoalText.reward(g, n, a), true); gains.size_flags_vertical = Control.SIZE_SHRINK_CENTER; foot.add_child(gains)
	var end := K.hbox(12); foot.add_child(end)
	var left := K.label(T.call("gt_left", {"k": maxi(0, int(a["until"]) - g.turn)}), 16, TBTokens.c("ink_0")); left.size_flags_vertical = Control.SIZE_SHRINK_CENTER; end.add_child(left)
	end.add_child(K.button(T.call("gl_drop"), func():
		TBPanel.confirm(h.root.get_parent(), T.call("gl_drop_q"), T.call("gl_drop_d", {"k": TBGlory.WAIT_DROP}), T.call("gl_drop"), func(): if cmd.is_valid(): cmd.call({"cmd": "ambDrop"}), false, "goals"), false, true))
	return c

static func _blessings(page: VBoxContainer, g: TBGame, cmd: Callable, wide: bool) -> void:
	var c := _sheet(TBTokens.c("brass")); page.add_child(c); var v := K.vbox(10); c.add_child(v)
	var t := TBPanel.para(T.call("age_ready"), 20, TBTokens.c("ink_0")); t.add_theme_font_override("font", K.titling(700)); v.add_child(t)
	v.add_child(TBPanel.para(T.call("age_ready_sub", {"k": TBGlory.AGE_TURNS}), 15, K.DIM))
	var grid := GridContainer.new(); grid.columns = 4 if wide else (2 if not K.narrow() and K.text_scale < 1.4 else 1); grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10); grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_child(grid)
	for id in TBGlory.BLESS:
		var bid := String(id)
		var b := TBBzParts.RowBox.new(11.0, 11.0, func(): if cmd.is_valid(): cmd.call({"cmd": "bless", "id": bid}), false); b.fill = TBTokens.BZ_WELL; b.edge = TBTokens.BZ_WELL_LINE; b.size_flags_vertical = Control.SIZE_EXPAND_FILL; grid.add_child(b)
		var bv := K.vbox(4); bv.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(bv)
		var ic := K.ring_icon(String(TBGoalText.BLESS_SIGN[bid]), 46); ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; bv.add_child(ic)
		for l in [[T.call("bless_" + bid), 17, TBTokens.c("ink_0"), true], [T.call("bless_%s_d" % bid), 14, K.DIM, false]]:
			var lb := TBPanel.para(l[0], l[1], l[2]); lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lb.mouse_filter = Control.MOUSE_FILTER_IGNORE; bv.add_child(lb)
			if l[3]: lb.add_theme_font_override("font", K.titling(700))
		TBKit.a11y(b, T.call("bless_" + bid), "button", T.call("bless_%s_d" % bid))

# ================================================================================================================================ the deeds of history
## one deed: its medal, its name and year, how far it is; opened, the story and what it takes
static func _deed_row(g: TBGame, x: Dictionary, is_open: bool, cfg: Dictionary, cb: Callable) -> Control:
	var d: Dictionary = x["d"]; var m: Dictionary = x["m"]; var did: bool = x["did"]; var book := not TBHonours.deed_entry(cfg, String(d["id"])).is_empty()
	var b := TBBzParts.RowBox.new(12.0, 8.0, cb, false); b.fill = TBTokens.BZ_WELL if is_open else Color.TRANSPARENT
	var v := K.vbox(9); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(v)
	var h := K.hbox(12); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h)
	h.add_child(P_.Medal.new(String(d["i"]), int(d["g"]), did or book, 56.0 if not is_open else 92.0))
	var c := K.vbox(0); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(c)
	var t := TBPanel.para(TBGoalText.deed_name(d), 17 if not is_open else 20, TBTokens.c("ink_0")); t.add_theme_font_override("font", K.titling(700)); t.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(t)
	var sub := TBPanel.para("%s  ·  %s" % [TBGoalText.deed_year(d), TBGoalText.grade(int(d["g"]))], 14, K.DIM); sub.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(sub)
	var ok := 0
	for r in m["rows"]: ok += 1 if r["ok"] else 0
	var fig := K.num(T.call("gt_done") if did else "%d%%" % int(floorf(float(m["f"]) * 100.0)), 17, TBIns.green() if did else TBTokens.c("ink_0")); fig.size_flags_vertical = Control.SIZE_SHRINK_CENTER; fig.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(fig)
	h.add_child(P_.Ring.new(float(m["f"]), did, 26.0))
	if is_open:
		var st := TBPanel.para(TBGoalText.deed_story(d), 17, K.TEXT); st.add_theme_font_override("font", K.alegreya(500)); v.add_child(st)
		var tex: Texture2D = TBDeedPics.big(d, g) if not TBTokens.is_hc() and K.text_scale < 1.4 else null
		if tex != null: var ct := TBHall.Cut.new(tex, 200.0, 168.0); ct.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_child(ct); v.move_child(ct, 0)
		v.add_child(P_.checks(g, m, 16.0) if not did else TBPanel.para(T.call("gl_done_now"), 15, TBIns.green()))
		var items: Array = [[T.call("renown"), "+%d" % int(TBGlory.DEED_RENOWN[int(d["g"])]), 0, "trophy"]]
		if not did: v.add_child(TBIns.Gains.new(items, true))
		if book and not did: v.add_child(TBPanel.para(T.call("gl_in_book"), 14, K.DIM))
	TBKit.a11y(b, TBGoalText.deed_name(d), "button", TBGoalText.deed_story(d))
	return b

static func _history(page: VBoxContainer, g: TBGame, S: Dictionary, opts: Dictionary) -> void:
	var all := TBGoalText.nearest(g, g.human_id, false)
	if all.is_empty(): page.add_child(TBPanel.empty_state("annals", T.call("gl_wait"))); return
	if String(S["deed"]) == "":
		S["deed"] = String(all[0]["d"]["id"])
		for x in all: if x["own"] and not x["did"]: S["deed"] = String(x["d"]["id"]); break
	var done := all.filter(func(x) -> bool: return x["did"]).size()
	var top := K.hbox(12); page.add_child(top)
	top.add_child(TBIns.Thin.new(float(done) / all.size(), TBIns.gold(), 7.0)); top.add_child(K.label(T.call("gl_deed_n", {"a": done, "b": all.size()}), 15, TBTokens.c("ink_0")))
	for own in [true, false]:
		var part := all.filter(func(x) -> bool: return x["own"] == own)
		if part.is_empty(): continue
		page.add_child(K.head(T.call("gl_deed_own" if own else "gl_deed_any")))
		for x in part:
			var id := String(x["d"]["id"]); var slot := K.vbox(0); slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL; page.add_child(slot); slot.set_meta("deed", id)
			_fill(slot, g, x, id == String(S["deed"]), S, opts.get("cfg", {}), page)
			if id == String(S["deed"]) and page.is_inside_tree(): _show(slot)

static func _fill(slot: Control, g: TBGame, x: Dictionary, is_open: bool, S: Dictionary, cfg: Dictionary, page: Control) -> void:
	for c in slot.get_children(): slot.remove_child(c); c.queue_free()
	var id := String(x["d"]["id"])
	slot.set_meta("fill", func(o: bool): _fill(slot, g, x, o, S, cfg, page))
	var row := _deed_row(g, x, is_open, cfg, func():
		var was := String(S["deed"]); S["deed"] = "-" if was == id else id
		for s in page.get_children(): if s.has_meta("deed") and String(s.get_meta("deed")) in [was, id]: (s.get_meta("fill") as Callable).call(String(s.get_meta("deed")) == String(S["deed"]))
		S["sig"] = _sig(g, S))
	slot.add_child(row)
	if is_open: TBFx.tween(row, {"modulate:a": 1.0}, 0.22, TBFx.LIGHT, {"modulate:a": 0.3})

## the page scrolls to an opened deed once its rows have their heights
static func _show(slot: Control) -> void:
	await slot.get_tree().process_frame
	await slot.get_tree().process_frame
	if not is_instance_valid(slot) or not slot.is_inside_tree(): return
	var n: Node = slot
	while n != null and not (n is ScrollContainer): n = n.get_parent()
	if n != null and slot.position.y > (n as ScrollContainer).size.y * 0.6: (n as ScrollContainer).scroll_vertical = int(slot.position.y)

# ================================================================================================================================ the ways to win
static func _victory(page: VBoxContainer, g: TBGame, on_screen: Callable, h: TBPanel.Handle) -> void:
	var me := g.human_id
	var prog := TBTurn.victory_progress(g, me)
	var ids: Array = TBTurn.win_ids(g).duplicate()
	ids.sort_custom(func(a: String, b: String) -> bool: return float(prog[a]) > float(prog[b]))
	ids.append("diplomatic")                                  # an achievement, listed last
	var amb := TBModals._ambitions(g, me)                                              # what the nation's own systems offer next: a name to claim, an institution to embrace
	if not amb.is_empty():
		page.add_child(K.head(T.call("amb_title")))
		var ag := K.vbox(8); ag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for c in amb:
			var gc := TBBzScreens.GoalCard.new("council" if bool(c.get("form", false)) else "lamp", String(c["t"]), String(c["s"]), float(c["f"]), String(c["tip"]))
			if on_screen.is_valid() and bool(c.get("form", false)):                       # a name to proclaim: the card leads to the Realm page, where its provinces and their holders are
				gc.tooltip_text += "\n" + String(T.call("amb_open_realm"))
				gc.on_press = func(): h.close(); on_screen.call("realm")
				gc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			ag.add_child(gc)
		page.add_child(ag)
		page.add_child(K.head(T.call("amb_victory")))
	var grid := K.vbox(8); grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; page.add_child(grid)
	var signs := {"domination": "goals", "economic": "treasury", "technological": "research", "diplomatic": "pact", "conquest": "war"}
	var own: int = g.own_count(me)
	var alive_others := 0; var allies := 0
	for o in range(1, g.N1):
		if o == me or g.alive[o] == 0 or o == g.rebel: continue
		alive_others += 1
		if g.get_rel(me, o) == TBData.REL_ALLY: allies += 1
	for id in ids:
		var a: Variant; var b: Variant
		match id:
			"domination": a = own; b = int(ceil(g.P * TBTurn.DOMINATION_SHARE))
			"economic": a = int(float(g.income(me)["gold"]) / maxf(1.0, g.world_y) * 100.0); b = int(roundf(g.econ_goal * 100.0))
			"technological": a = "%.1f" % g.tech_level[me]; b = "%.1f" % (g.tech_second if g.tech_level[me] >= g.tech_top else g.tech_top)
			"diplomatic": a = allies; b = int(maxf(TBTurn.DIPLOMATIC_ALLIES, ceilf(alive_others * TBTurn.DIPLOMATIC_SHARE)))
			_: a = own; b = g.P - g.own_count(0)
		var tk: String = "vc_" + String(id)
		var dk: String = tk + "_d"
		if id == "diplomatic": tk += "_a"; dk = "vc_diplomatic_a_d"
		elif id != "conquest": dk = tk + "_d3"
		var sub_t: String = T.call("vcs_" + String(id), {"a": a, "b": b})
		var hold := TBTurn.hold_status(g, me, String(id))
		if hold.x > 0 and hold.y > 0: sub_t += " · " + T.call("vc_hold", {"h": hold.x, "n": hold.y})
		grid.add_child(TBBzScreens.GoalCard.new(String(signs.get(String(id), "goals")), T.call(tk), sub_t, float(prog[id]), T.call(dk, {"s": int(roundf(g.econ_goal * 100.0))})))
	for i in TBRealms.count():
		if g.realm_done.size() != g.N1 * TBRealms.count() or g.realm_done[me * TBRealms.count() + i] != 0: continue
		var sh := TBRealms.share(g, me, i)
		if sh >= 0.25: grid.add_child(TBBzScreens.GoalCard.new("council", T.call("realm_" + String(TBRealms.LIST[i][0])), T.call("realms_title"), sh))
