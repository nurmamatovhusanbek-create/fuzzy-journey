## The peace table (rules 4, docs/WAR_DESIGN.md section 9): the winner chooses what to ask for, every demand shows its price in points of the war score, one balance shows what is asked against
## what the other side would sign, and one sentence under it says where the offer stands. The two answers (a white peace, the offer) are pinned under the window, always in view; on a low
## screen (a phone held sideways) everything fits without scrolling. An AI court answers at once (its limit is shown, so nothing is hidden); another player is asked and answers himself.
class_name TBPeaceTable
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const TALL := 880.0                 # a stage at least this high has room for the painted head
static var T: Callable = TBI18n.T

## a sentence that changes with what is chosen: it wraps, and keeps its place
static func _line(text: String) -> Label:
	var l := K.label(text, 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.custom_minimum_size.x = 40
	return l

static func open(parent: Control, g: TBGame, enemy: int, opts: Dictionary = {}) -> TBPanel.Handle:
	var me: int = g.human_id
	var on_cmd: Callable = opts.get("on_cmd", Callable())
	var person: bool = g.human[enemy] != 0
	var po := {"w": 580, "h": 760, "key": "terms", "sub": T.call("terms_sub", {"a": g.dname(enemy), "k": g.war_turns[me * g.N1 + enemy]})}
	if parent.get_viewport_rect().size.y >= TALL: po["art"] = TBScenes.head("pact", g, 10)
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, T.call("terms_title"), "flag", po)
	var body: VBoxContainer = h.body
	body.add_theme_constant_override("separation", 8)
	var st := {"provs": [], "gold": 0, "vassal": 0, "disarm": 0}
	var offs: Array = TBPeace.offers(g, me, enemy)
	var cost_of := {}
	for o in offs: cost_of[int(o["p"])] = float(o["cost"])
	var marks_fn: Callable = opts.get("marks", Callable())
	var pick_on: bool = marks_fn.is_valid() and not h.modal                     # the window leaves the map free: the land is picked on the map, each province carrying its price
	var waits: String = TBAccords.why(g, {"cmd": "peace", "n": me, "t": enemy}) if person else ""          # a player who has your offer already: nothing more can be sent until he answers
	var white_ok: bool = waits == "" if person else TBAI.accepts_peace(g, enemy, me, "white")
	var scale := TBIns.Demand.new(T.call("terms_ask"), T.call("terms_limit") if not person else T.call("terms_budget")); body.add_child(scale)
	var verdict := _line(""); verdict.add_theme_font_override("font", TBKit.body_b()); body.add_child(verdict)
	var chosen: Label = null
	var ui := {}                                                          # the two buttons and the land line, reached through a dictionary: a lambda copies plain variables when it is made
	K.let_go(h.body, ui)
	var refresh := func() -> void:
		var cmd := {"cmd": "peaceDeal", "n": me, "t": enemy, "provs": st["provs"], "gold": st["gold"], "vassal": st["vassal"], "disarm": st["disarm"]}
		var c := g.can(cmd)
		var ok: bool = bool(c.get("ok", false))
		var pts: float = float(c.get("pts", 0.0)); var bud: float = float(c.get("budget", 0.0)); var lim: float = float(c.get("limit", 0.0))
		var empty: bool = (st["provs"] as Array).is_empty() and int(st["gold"]) == 0 and int(st["vassal"]) == 0 and int(st["disarm"]) == 0
		scale.put(pts, lim, bud, not ok and not empty)
		var say := ""
		if waits != "": say = T.call("err_" + waits)
		elif empty: say = T.call("terms_v_ask" if person else ("terms_v_white" if white_ok else "terms_v_nowhite"))
		elif ok: say = T.call("terms_v_human" if person else "terms_v_ok", {"n": maxi(0, floori(lim - pts))})
		elif String(c.get("reason", "")) == "refused": say = T.call("terms_v_over", {"n": ceili(pts - lim)})
		elif String(c.get("reason", "")) == "warscore": say = T.call("terms_v_score", {"n": ceili(pts - bud)})
		else: say = T.call("err_" + String(c.get("reason", "")))
		verdict.text = say
		verdict.add_theme_color_override("font_color", TBTokens.BZ_BAD_TXT if not ok and not empty else TBTokens.BZ_IVORY)
		(ui["offer"] as Button).disabled = not ok or empty or waits != ""
		if ui.has("chosen"):
			var sel_pts := 0.0
			for pv0 in st["provs"]: sel_pts += float(cost_of.get(int(pv0), 0.0))
			(ui["chosen"] as Label).text = T.call("terms_pick_hint") if (st["provs"] as Array).is_empty() else T.call("terms_chosen", {"n": (st["provs"] as Array).size(), "pts": "%.1f" % sel_pts})
			(ui["clear"] as Button).disabled = (st["provs"] as Array).is_empty()
		if marks_fn.is_valid():
			var mk: Array = []
			for o2 in offs: mk.append({"p": int(o2["p"]), "text": "%.1f" % float(o2["cost"]), "on": (st["provs"] as Array).has(int(o2["p"]))})
			marks_fn.call(mk, (st["provs"] as Array).duplicate())
	ui["refresh"] = refresh
	# ---- land you hold: on the map (a price on every province you hold, tap one to ask for it) or, where the window covers the map, a list of switches
	body.add_child(K.head(T.call("terms_land")))
	var flip := func(pv: int) -> void:
		if not cost_of.has(pv): return
		var arr: Array = st["provs"]
		if arr.has(pv): arr.erase(pv)
		else: arr.append(pv)
		ui["refresh"].call()
	ui["flip"] = flip
	if offs.is_empty():
		body.add_child(K.para_bz(T.call("terms_no_land"), 15.0, 1.3))
	elif pick_on:
		chosen = _line(T.call("terms_pick_hint")); chosen.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ui["chosen"] = chosen
		var fit := func() -> void:
			var c := g.can({"cmd": "peaceDeal", "n": me, "t": enemy, "gold": st["gold"], "vassal": st["vassal"], "disarm": st["disarm"]})          # what the other demands have left free
			st["provs"] = (TBPeace.auto_deal(g, me, enemy, maxf(0.0, float(c.get("limit", 0.0)) - float(c.get("pts", 0.0))))["provs"] as Array).duplicate()
			ui["refresh"].call()
		var clr := func() -> void:
			st["provs"] = []
			ui["refresh"].call()
		var prow := K.hbox(8)
		prow.add_child(chosen)
		prow.add_child(K.button(T.call("terms_fit"), fit, false, false, "flag"))
		var b_clr := K.button(T.call("terms_clear"), clr); ui["clear"] = b_clr
		prow.add_child(b_clr)
		body.add_child(prow)
	else:
		for o in offs:
			var pv: int = int(o["p"])
			var label := "%s · %s" % [TBI18n.place_short(g.pname(pv)), T.call("pts_n", {"n": "%.1f" % float(o["cost"])})]
			var pick := func(_on: bool) -> void: flip.call(pv)
			body.add_child(K.toggle(label, false, pick, 0.0))
	# ---- gold, a vassal, disarmament
	var room: int = TBPeace.gold_room(g, enemy)
	if room > 0:
		var per: float = TBPeace.gold_per_point(g, enemy)
		body.add_child(K.head(T.call("terms_gold_row")))
		var gr := K.slider_row(T.call("terms_gold_row"), 0.0, float(room), 1.0, 0.0, func(v: float) -> void:
			st["gold"] = int(v); refresh.call(),
			func(v: float) -> String: return "%s · %s" % [K.fmt(roundf(v * per)), T.call("pts_n", {"n": int(v)})])
		if gr.slider is TBBzParts.BzSlider: (gr.slider as TBBzParts.BzSlider).num_fmt = func(v: float) -> String: return K.fmt(v * per)          # the numerals name gold, as the figure at the end does
		body.add_child(gr)
	var set_vassal := func(on: bool) -> void:
		st["vassal"] = 1 if on else 0
		refresh.call()
	var set_disarm := func(on: bool) -> void:
		st["disarm"] = 1 if on else 0
		refresh.call()
	if g.overlord[enemy] == 0 and g.overlord[me] == 0:                         # a state that already has a liege, or a vassal himself, cannot make this demand
		body.add_child(K.toggle("%s · %s" % [T.call("terms_vassal"), T.call("pts_n", {"n": int(TBPeace.VASSAL_PTS)})], false, set_vassal, 0.0))
	body.add_child(K.toggle("%s · %s" % [T.call("terms_disarm"), T.call("pts_n", {"n": int(TBPeace.DISARM_PTS)})], false, set_disarm, 0.0))
	var white := K.button(T.call("terms_white"), func() -> void:
		if on_cmd.is_valid(): on_cmd.call({"cmd": "peaceDeal", "t": enemy})
		h.close(), false, false, "flag")
	white.disabled = not white_ok
	var offer: Button = K.button(T.call("terms_offer"), func() -> void:
		var cmd := {"cmd": "peaceDeal", "t": enemy, "provs": (st["provs"] as Array).duplicate(), "gold": st["gold"], "vassal": st["vassal"], "disarm": st["disarm"]}
		if on_cmd.is_valid(): on_cmd.call(cmd)
		h.close(), true, false, "envoys")
	ui["offer"] = offer
	h.actions(white, offer)
	var reg: Callable = opts.get("register", Callable())
	if pick_on and reg.is_valid():
		reg.call(flip)                                                       # a tap on the map reaches the window, never the province card or the ring
		h.root.tree_exiting.connect(func() -> void:
			reg.call(Callable())
			if marks_fn.is_valid(): marks_fn.call([], []))
	refresh.call()
	return h
