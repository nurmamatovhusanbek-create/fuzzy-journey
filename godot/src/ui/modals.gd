## Screens and dialogs. Every container comes from TBPanel (Dialog / Drawer-Sheet / Wide panel-Page); this file holds the recipes:
##   merged screens   nations_screen (Nations + Statistics + Nation card), council (Advice + Goals), menu_hub (Saves, Settings, How to play, Honours)
##   drawers          budget, chronicle (Annals), council
##   panels           new_game (era, difficulty, players), decisions
##   dialogs          event / ultimatum (hero sheet), game over (hero sheet), briefing, tutorial, pass-device, confirm
class_name TBModals
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const D = preload("res://src/engine/data.gd")
static var T: Callable = TBI18n.T
const ERAS := TBNewGame.ERAS
const ERA_YEAR := TBNewGame.ERA_YEAR
const CODEX := ["infamy", "cb", "ultimatum", "generals", "battle", "supply", "rulers", "doctrine", "trade", "realms", "victory"]

# ---- entry points used by main / HUD ------------------------------------------------------------------------------------------------------------
static func nations_screen(parent: Control, g: TBGame, opts: Dictionary = {}) -> TBPanel.Handle:
	return TBNationsScreen.open(parent, g, opts)

static func menu_hub(parent: Control, ctx: Dictionary) -> TBPanel.Handle:
	return TBMenuHub.open(parent, ctx)

static func new_game(parent: Control, opts: Dictionary) -> TBPanel.Handle:
	return TBNewGame.open(parent, opts)

## compatibility entry for the multiplayer room creator: era + difficulty only (no Players selector)
static func era_picker(parent: Control, difficulty: String, on_start: Callable, on_back: Callable) -> void:
	TBNewGame.open(parent, {"difficulty": difficulty, "mp": true, "next_label": T.call("create_room"), "on_back": on_back,
		"on_next": func(era: String, diff: String, _players: int): on_start.call(era, diff)})

static func confirm(parent: Control, title_text: String, text: String, confirm_label: String, on_yes: Callable, danger: bool = true) -> TBPanel.Handle:
	return TBPanel.confirm(parent, title_text, text, confirm_label, on_yes, danger)

# ---- effect text and chips ------------------------------------------------------------------------------------------------------------------
## "-40 gold · stability -8" summary of scheduled-event effects
static func fx_text(effects: Array) -> String:
	var parts: PackedStringArray = []
	for e in effects:
		var op := String(e.get("op", "")).trim_prefix("nation.")
		var d := float(e.get("delta", 0))
		if op == "dev": parts.append(T.call("fx_dev")); continue
		if d == 0.0 or not TBI18n.has_key("fx_" + op): continue
		var ds := "%+d" % int(d) if op != "combat" else "%+d%%" % int(d)
		parts.append(T.call("fx_" + op, {"d": ds.replace("-", "−"), "t": int(e.get("turns", 6))}))
	return " · ".join(parts)

## the same effects as chips [[text, glyph, tone]]. One rule everywhere (art bible 4.4): the glyph follows the SIGN of the number (up = +, down = U+2212),
## the colour follows meaning (good / bad). Infamy and upkeep are bad when they rise: they keep the up glyph in the negative colour.
static func fx_chips(effects: Array) -> Array:
	var out: Array = []
	for e in effects:
		var op := String(e.get("op", "")).trim_prefix("nation.")
		var d := float(e.get("delta", 0))
		if op == "dev": out.append([T.call("fx_dev"), "tri_up", "pos"]); continue
		if d == 0.0 or not TBI18n.has_key("fx_" + op): continue
		var ds := "%+d" % int(d) if op != "combat" else "%+d%%" % int(d)
		var txt: String = T.call("fx_" + op, {"d": ds.replace("-", "−"), "t": int(e.get("turns", 6))})
		out.append([txt, "tri_up" if d > 0.0 else "tri_down", delta_tone(d > 0.0, op == "infamy")])
	return out

## chips for the previewed effects of a choice (TBEvents.preview): the numbers are what the engine will add to this nation, in its own units, abbreviated for reading
static func chips_from_preview(rows: Array) -> Array:
	var out: Array = []
	for r in rows:
		var op := String(r["op"])
		var v: float = float(r["v"])
		if op == "dev": out.append([_scoped(T.call("fx_dev"), String(r.get("scope", ""))), "tri_up", "pos"]); continue
		if v == 0.0 or not TBI18n.has_key("fx_" + op): continue
		var ds: String
		match op:
			"army_pct", "pop_pct", "combat": ds = "%+d%%" % int(round(v))
			_: ds = K.signed(v)
		ds = ds.replace("-", "−")
		var txt: String = String(T.call("fx_" + op, {"d": ds, "t": int(r.get("turns", 6)), "e": T.call("est_" + String(r.get("estate", "nobility"))) if r.has("estate") else ""}))
		out.append([_scoped(txt, String(r.get("scope", ""))), "tri_up" if v > 0.0 else "tri_down", delta_tone(v > 0.0, op == "infamy")])
	return out

## " (the capital)" after an effect that touches only some provinces; nothing for all of them
static func _scoped(txt: String, scope: String) -> String:
	if scope == "" or scope == "all" or not TBI18n.has_key("sc_" + scope): return txt
	return "%s (%s)" % [txt, T.call("sc_" + scope)]

## tone of a change: `up` = the number rises; `bad_when_up` = a rising number hurts (infamy)
static func delta_tone(up: bool, bad_when_up: bool = false) -> String:
	return "pos" if (up != bad_when_up) else "neg"

static var _minus_re: RegEx
## a hyphen-minus before a digit becomes the true minus U+2212
static func true_minus(t: String) -> String:
	if _minus_re == null:
		_minus_re = RegEx.new(); _minus_re.compile("(^|[\\s(])-(?=\\d)")
	return _minus_re.sub(t, "$1−", true)

## chips from a prose effect line ("−60 gold · +30 research", or the comma list of the random events: "+40 gold, +25 manpower"): one chip per effect; the glyph follows the sign, the tone the meaning
static func chips_from_text(line: String) -> Array:
	var out: Array = []
	if line.strip_edges() == "": return out
	var inf: String = T.call("infamy").to_lower()
	for part in (line.split(" · ") if line.contains(" · ") else line.split(", ")):
		var p: String = true_minus(part.strip_edges())
		if p == "": continue
		var neg: bool = p.contains("−")
		var pos: bool = p.contains("+")
		if pos != neg:
			out.append([p, "tri_up" if pos else "tri_down", delta_tone(pos, p.to_lower().contains(inf))])
		else: out.append([p, "", "neutral"])
	return out

static func _loc(d: Variant) -> String:
	if d is Dictionary: return String(d.get(TBI18n.lang, d.get("en", "")))
	return String(d)

# =====================================================================================================================================================
# Budget (drawer / sheet): headline net/turn, four allocation sliders with their effect lines, presets; [Revert] [Done]
# =====================================================================================================================================================
const BUDGET_KEYS := ["tax", "goods", "research", "invest"]
const PRESETS := {"balanced": [50, 20, 15, 15], "war": [60, 10, 10, 20], "growth": [40, 20, 20, 20]}

static func _budget_set(g: TBGame, n: int, vals: Array) -> void:
	for pass_i in 4:
		for i in 4:
			if int(g.budget[n * 4 + i]) != int(vals[i]): g.apply({"cmd": "budget", "n": n, "key": BUDGET_KEYS[i], "val": int(vals[i])})

## the demo's `budgetEff`: the effect line under each slider, with the game's real numbers
static func _bud_effect(g: TBGame, n: int, i: int, v: float) -> String:
	var inc := g.income(n)
	match i:
		0: return T.call("bud_tax_fx", {"g": int(inc["tax"])})
		1: return T.call("bud_goods_fx", {"h": int(clampf(50.0 + (v - 20.0) * 0.6 - maxf(0.0, g.budget[n * 4] - 50.0) * 0.5, 0.0, 100.0))})
		2:
			var gain: float = D.tech_gain(int(inc["pop"]), int(v))
			var line: String = T.call("bud_research_fx", {"r": ("%.1f" % gain) if gain < 10.0 else K.fmt(gain)})
			if g.tech_level[n] < 5.0 and gain > 0.0:                    # how long the next level takes at this setting (the catch-up bonus is left out: "about")
				var left: float = maxf(0.0, float(TBTurn.tech_need(g, g.tech_level[n])) - g.research[n])
				var turns := int(ceil(left / gain))
				line += " · " + (T.call("bud_research_next1") if turns <= 1 else T.call("bud_research_next", {"t": turns}))
			return line
	return T.call("bud_invest_fx", {"p": "%.1f" % (v * 0.05)})

static func budget(parent: Control, g: TBGame, on_change: Callable) -> TBPanel.Handle:
	var n := g.human_id
	var vsb: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size
	var h := TBPanel.open(parent, TBPanel.Kind.DRAWER, T.call("budget"), "treasury", {"art": TBScenes.head("trade", g, 1), "w": 740, "h": 850})
	var two_col: bool = h.phone and vsb.x >= 900.0                                   # a phone held sideways: the four policies sit two by two
	var stacked: bool = h.phone or vsb.x < 900.0 or K.text_scale >= 1.5            # a narrow window: each policy is a name line and a slider line
	var start: Array = []
	for i in 4: start.append(int(g.budget[n * 4 + i]))
	var rows: Array = []
	var sync_ref: Array = [Callable()]
	var net_slot := K.hbox(16)                                  # the gauge and the six figures of the summary
	var sum_m := MarginContainer.new(); sum_m.add_theme_constant_override("margin_bottom", 8 if h.phone else 16); sum_m.add_child(net_slot)
	h.body.add_theme_constant_override("separation", 0)
	h.body.add_child(sum_m)
	var sync := func() -> void:
		var inc := g.income(n)
		var net: int = int(inc["net"])
		h.set_sub(T.call("bud_sub", {"n": K.signed(float(net))}))
		for c in net_slot.get_children(): c.queue_free()
		var gw := MarginContainer.new(); gw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gw.add_child(K.gauge(24.0 if h.phone else 40.0, K.signed(float(net)), "" if h.phone else T.call("bud_per_turn"), clampf(absf(float(net)) / maxf(1.0, float(inc["gold"])), 0.02, 1.0), TBTokens.c("pos") if net >= 0 else TBTokens.c("neg")))
		net_slot.add_child(gw)
		var trade_inc: float = float(TBTrade.income(g, n))
		var mods: float = float(inc["gold"]) - float(inc["tax"]) - float(inc["production"]) - trade_inc       # regime, technology, ruler, works, lineage, institutions: so the cells add up to the net
		var stats: Array = [[T.call("bud_taxes"), float(inc["tax"]), 1], [T.call("bud_provinces"), float(inc["production"]), 1]]
		if trade_inc > 0.0: stats.append([T.call("trade"), trade_inc, 1])
		stats.append([T.call("bud_mods"), mods, 1 if mods >= 0.0 else -1])
		stats.append([T.call("tkr_upkeep"), -float(inc["upkeep"]), -1]); stats.append([T.call("tkr_admin"), -float(inc["admin"]), -1])
		if trade_inc <= 0.0: stats.append([T.call("infl_row"), -g.gold[n] * g.infl, -1])
		var grid_s := GridContainer.new(); grid_s.columns = 3 if h.phone and vsb.x >= 900.0 else (2 if h.phone else 3)
		grid_s.add_theme_constant_override("h_separation", 8); grid_s.add_theme_constant_override("v_separation", 8); grid_s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for st in stats: grid_s.add_child(_stat_cell(String(st[0]), float(st[1]), int(st[2]), h.phone))
		net_slot.add_child(grid_s)
		for i in 4: (rows[i] as TBBudgetRow).set_value(float(g.budget[n * 4 + i]))
		(func(): _even_rows(rows)).call_deferred()
		on_change.call()
	# ---- the ledger: a header, then the four policies on one grid
	if not stacked:
		var hd := K.hbox(16); hd.custom_minimum_size.y = 24.0
		var sp0 := Control.new(); sp0.custom_minimum_size.x = TBBudgetRow.ICON_W; hd.add_child(sp0)
		var c1 := K.caps(T.call("bud_col_policy")); c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hd.add_child(c1)
		var c2 := K.caps(T.call("bud_col_share")); c2.custom_minimum_size.x = TBBudgetRow.SLIDER_W; hd.add_child(c2)
		var c3 := K.caps(T.call("bud_col_now")); c3.custom_minimum_size.x = TBBudgetRow.VAL_W; c3.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hd.add_child(c3)
		var sp1 := Control.new(); sp1.custom_minimum_size.x = TBBudgetRow.STEP * 2.0 + 4.0; hd.add_child(sp1)
		h.body.add_child(hd); h.body.add_child(HSeparator.new())
	var pol: Control = h.body
	if two_col:
		var pg := GridContainer.new(); pg.columns = 2; pg.add_theme_constant_override("h_separation", 24); pg.add_theme_constant_override("v_separation", 0); pg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.body.add_child(pg); pol = pg
	for i in 4:
		var idx := i
		var r := TBBudgetRow.new(["tax", "happy", "research", "invest"][i], T.call(BUDGET_KEYS[i]), float(g.budget[n * 4 + i]),
			func(v: float) -> String: return _bud_effect(g, n, idx, v), 50.0 if i == 0 else -1.0, stacked)
		r.changed.connect(func(v: float): g.apply({"cmd": "budget", "n": n, "key": BUDGET_KEYS[idx], "val": int(v)}); (func(): if h.is_open(): (sync_ref[0] as Callable).call()).call())
		pol.add_child(r); rows.append(r)
	sync_ref[0] = sync
	var pre := K.hbox(16); pre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pm := MarginContainer.new(); pm.add_theme_constant_override("margin_top", 12); pm.add_child(pre); h.body.add_child(pm)
	var pl := K.caps(T.call("preset")); pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; pre.add_child(pl)
	var preset_seg := K.segmented([["balanced", T.call("pre_balanced")], ["war", T.call("pre_war")], ["growth", T.call("pre_growth")]], "", func(id: String): _budget_set(g, n, PRESETS[id]); sync.call(), true)
	preset_seg.custom_minimum_size.x = 360.0; preset_seg.size_flags_horizontal = Control.SIZE_SHRINK_END
	pre.add_child(preset_seg)
	var revert := K.button(T.call("revert"), func(): _budget_set(g, n, start); sync.call())
	var done := K.button(T.call("done"), func(): h.close(), true)
	h.actions(revert, done)
	sync.call()
	return h

## every policy row as tall as the tallest (a language with longer effect lines needs three lines): the four rows keep one pitch
static func _even_rows(rows: Array) -> void:
	var mh := 0.0
	for r in rows:
		if is_instance_valid(r): mh = maxf(mh, (r as TBBudgetRow).natural_h())
	for r in rows:
		if is_instance_valid(r): (r as TBBudgetRow).set_row_h(mh)

## one figure of the budget summary: its name, its signed amount (teal gain, rust cost), on an engraved plate of one fixed height
static func _stat_cell(caption: String, amount: float, tone: int, phone: bool) -> Control:
	var pc := PanelContainer.new(); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.BZ_WELL_LINE, 12.0, 6.0))
	pc.custom_minimum_size.y = 44.0 if phone else 52.0
	var v := K.vbox(0); v.size_flags_vertical = Control.SIZE_SHRINK_CENTER; pc.add_child(v)
	var cp := K.caps(caption); (cp as TBBz.TLabel).px = 9.5; (cp as TBBz.TLabel).refit(); cp.custom_minimum_size.x = 40; cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(cp)
	var vl := TBBz.TLabel.new(TBKit.alegreya(700), 18.0 if phone else 20.0, 0.0)
	vl.text = K.signed(amount) if (amount != 0.0 and tone != 0) else (str(int(amount)) if amount != 0.0 else "0"); vl.refit()
	vl.add_theme_color_override("font_color", TBTokens.c("pos") if (tone > 0 and amount != 0.0) else (TBTokens.c("neg") if (tone < 0 and amount != 0.0) else TBTokens.c("ink_0")))
	v.add_child(vl)
	return pc

# =====================================================================================================================================================
# Decrees (panel / page): the demo's `decreesBody`, a grid of engraved cards (2 columns, 3 on a phone); doctrine (game only) above it
# =====================================================================================================================================================
const DEC_GLYPH := {"mil_reform": "army", "trade_fair": "trade", "centralize": "decrees", "conscript": "people", "propaganda": "star", "patronage": "annals", "fortify": "fortify", "amnesty": "pact", "mil_academy": "army"}
## effect rows of each decree (i18n `dec_<id>_e1` / `_e2`), the tone of each: pos = good (teal), neg = bad (rust), "" = neutral note
const DEC_PIC := {"mil_reform": "war", "trade_fair": "trade", "centralize": "court", "conscript": "triumph", "propaganda": "unrest", "patronage": "learn", "fortify": "frontier", "amnesty": "pact", "mil_academy": "war"}
const WORK_PIC := {"academy": "learn", "roads": "trade", "granaries": "harvest", "guard": "triumph", "palace": "court", "canals": "voyage"}
const DEC_FX := {"mil_reform": ["pos"], "trade_fair": ["pos"], "centralize": ["pos"], "conscript": ["pos", "neg"], "propaganda": ["pos", "pos"], "patronage": ["pos"], "fortify": ["pos"], "amnesty": ["pos", ""], "mil_academy": ["pos", "pos"]}

static func _dec_reason(why: String) -> String:
	var key := "err_" + why
	return T.call(key) if TBI18n.has_key(key) else why

static var _fxp_re: RegEx
static var _fxp_re2: RegEx
## the demo's `fxp`: "+8 army / turn" -> ["Army / turn", "+8", sign]; a leading or trailing figure, label capitalised
static func fx_item(txt: String, tone: String) -> Array:
	if _fxp_re == null:
		_fxp_re = RegEx.new(); _fxp_re.compile("^([+−-]?\\d[\\d.,]*%?)\\s+(.*)$")
		_fxp_re2 = RegEx.new(); _fxp_re2.compile("^(.*?)\\s*([+−-]\\d[\\d.,]*%?)$")
	var n := ""; var t := txt
	var m := _fxp_re.search(txt)
	if m != null: n = m.get_string(1).replace("-", "−"); t = m.get_string(2)
	else:
		m = _fxp_re2.search(txt)
		if m != null: t = m.get_string(1); n = m.get_string(2).replace("-", "−")
	if t != "": t = t.substr(0, 1).to_upper() + t.substr(1)
	return [t, n, 1 if tone == "pos" else (-1 if tone == "neg" else 0)]

## one decree card: ring + name, the effect rows, then the cost mark and Enact / In force
class DecisionRow extends PanelContainer:
	func _init(g: TBGame, i: int, me: int, on_enact: Callable, tex: Texture2D = null) -> void:
		var d: Dictionary = TBDecisions.LIST[i]
		var id: String = d["id"]
		var active := TBDecisions.is_active(g, me, i)
		var why := TBDecisions.why_not(g, me, i)
		var locked: bool = why != "" and not active
		var reason: String = "" if active else TBModals._dec_reason(why)
		add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.BZ_GOOD if active else TBTokens.BZ_WELL_LINE, 11.0, 11.0))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tooltip_text = TBI18n.T("dec_%s_d" % id)
		var col := TBKit.vbox(8); add_child(col)
		if tex != null:
			var out := TBBz.well_box(TBTokens.BZ_GOOD if active else TBTokens.BZ_WELL_LINE, 5.0, 5.0); add_theme_stylebox_override("panel", out)
			remove_child(col); var all := TBKit.vbox(7); add_child(all)
			var ph := TBPic.Head.new(tex, 74.0); ph.off = locked; all.add_child(ph)
			var im := MarginContainer.new(); im.size_flags_vertical = Control.SIZE_EXPAND_FILL; im.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for sd in ["left", "right"]: im.add_theme_constant_override("margin_" + sd, 7)
			im.add_theme_constant_override("margin_bottom", 5); im.add_child(col); all.add_child(im)
		var head := TBKit.hbox(10)
		if tex != null: head.size_flags_vertical = Control.SIZE_SHRINK_END; (get_child(0).get_child(0) as Control).add_child(head)
		else: col.add_child(head)
		head.add_child(TBKit.ring_icon(TBModals.DEC_GLYPH.get(id, "decrees"), 36, locked))
		var tt := TBKit.title(TBI18n.T("dec_" + id), 12, TBTokens.c("ink_0") if tex == null else TBTokens.P_BONE, 0.08, 1.2)
		(tt as TBBz.TLabel).px = 12.5 if tex == null else 15.0; (tt as TBBz.TLabel).refit()
		tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tt.size_flags_vertical = Control.SIZE_SHRINK_CENTER; tt.custom_minimum_size.x = 40
		head.add_child(tt)
		var items: Array = []
		var tones: Array = TBModals.DEC_FX.get(id, [])
		for k in tones.size():
			var key := "dec_%s_e%d" % [id, k + 1]
			if TBI18n.has_key(key): items.append(TBModals.fx_item(TBI18n.T(key), tones[k]))
		if not items.is_empty():
			var fx := TBKit.fxl(items); col.add_child(fx)
			for r in fx.find_children("*", "HBoxContainer", true, false):
				if r is TBBzParts.FxRow: (r as TBBzParts.FxRow).fit_narrow(172.0)          # a long effect wraps: one long line would force the whole list into a single column
		if reason != "":                                  # a locked decree says why (the demo has no such state: a `.mk` rust mark)
			col.add_child(TBKit.mark(reason, "bad"))
		var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; sp.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.add_child(sp)
		var foot := TBKit.hbox(8); col.add_child(foot)
		var cf := TBKit.hbox(10); cf.size_flags_vertical = Control.SIZE_SHRINK_CENTER; foot.add_child(cf)
		if active:
			var left := TBDecisions.turns_left(g, me, i)
			foot.add_child(TBKit.chip_icon(TBI18n.T("dec_forever") if left > 5000 else TBI18n.T("dec_left", {"n": left}), "check", "pos"))
		else:
			cf.add_child(TBKit.chip_icon(str(TBDecisions.cost(g, me, i)), "gold", "info" if g.gold[me] >= float(TBDecisions.cost(g, me, i)) else "neg"))
			cf.add_child(TBKit.chip_icon(str(int(d["mp"])), "army", "info" if g.mp[me] >= float(d["mp"]) else "neg"))
		var fs := Control.new(); fs.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fs.mouse_filter = Control.MOUSE_FILTER_IGNORE; foot.add_child(fs); foot.move_child(fs, 1)
		if not active:
			var b := TBKit.button(TBI18n.T("dec_do"), on_enact, false, true)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if why != "": TBKit.disable(b, reason)
			foot.add_child(b)

## one state work: its emblem, name and what a level gives, a bar with a cell for every level, and the price of the next one on its button
const WORK_IC := {"academy": "research", "roads": "routes", "granaries": "granary", "guard": "recruit", "palace": "crown", "canals": "trade"}
class WorkCard extends PanelContainer:
	var pic: Texture2D
	func _init(g: TBGame, wi: int, me: int, on_build: Callable, tex: Texture2D = null) -> void:
		pic = tex
		var wd: Dictionary = TBWorks.LIST[wi]
		var id: String = wd["id"]
		var lvl: int = TBWorks.level(g, me, wi); var top: int = int(wd["max"])
		var why: String = TBWorks.why_not(g, me, wi)
		add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.BZ_GOOD if lvl >= top else TBTokens.BZ_WELL_LINE, 11.0, 11.0))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := TBKit.hbox(12); add_child(row)
		if pic != null: row.add_child(TBPic.Cell.new(pic, String(TBModals.WORK_IC.get(id, "build")), 96.0, 72.0))
		else: row.add_child(TBKit.ring_icon(String(TBModals.WORK_IC.get(id, "build")), 40, why != "" and lvl == 0))
		var col := TBKit.vbox(2); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(col)
		var nm := TBPanel.para(TBI18n.T("works_" + id + "_t"), 15, TBTokens.c("ink_0")); nm.add_theme_font_override("font", TBKit.body_b()); col.add_child(nm)
		col.add_child(TBPanel.para(TBI18n.T("works_" + id + "_d", {"v": int(wd["per"])}), 13, TBKit.DIM))
		var cells := Control.new(); cells.custom_minimum_size = Vector2(0, 12); cells.mouse_filter = Control.MOUSE_FILTER_IGNORE; cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cells.draw.connect(func() -> void:
			var w: float = minf(22.0, (cells.size.x - 3.0 * (top - 1)) / float(top))
			for i in top: cells.draw_rect(Rect2((w + 3.0) * i, 5.0, w, 5.0), TBTokens.c("brass_lt") if i < lvl else TBTokens.BZ_WELL_LINE))
		col.add_child(cells)
		TBKit.a11y(self, "%s, %s" % [TBI18n.T("works_" + id + "_t"), TBI18n.T("works_lvl", {"l": lvl, "m": top})], "group")
		tooltip_text = TBI18n.T("works_lvl", {"l": lvl, "m": top})
		if lvl >= top:
			row.add_child(TBKit.chip_icon(TBI18n.T("works_full"), "check", "pos")); return
		var b := TBKit.button(TBI18n.T("works_build"), on_build, false, true, "gold", TBKit.fmt(float(TBWorks.cost(g, me, wi))))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if why != "": TBKit.disable(b, TBI18n.T("err_" + why) if TBI18n.has_key("err_" + why) else "")
		row.add_child(b)

static func decisions(parent: Control, g: TBGame, on_cmd: Callable) -> TBPanel.Handle:
	var me := g.human_id
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, T.call("dk_decisions"), "decrees", {"art": TBScenes.head("court", g, 2), "w": 740 if K.is_phone(parent) else 900, "h": 540, "sub": T.call("dec_sub", {"n": int(g.dp[me])})})
	var body: VBoxContainer = h.body
	# ---- doctrine (game rules >= 1)
	body.add_child(K.head(T.call("doctrine")))
	body.add_child(K.para_bz(T.call("doctrine_hint", {"c": TBDoctrine.cost(g, me)}), 16.0, 1.3))
	var items: Array = []
	for di in range(1, TBDoctrine.IDS.size()): items.append([TBDoctrine.IDS[di], T.call("doc_" + TBDoctrine.IDS[di])])
	var cur_id: String = TBDoctrine.IDS[g.doctrine[me]] if g.doctrine[me] != 0 else ""
	var fx_slot := K.vbox(0)
	var say := func(txt: String, col: Color) -> void:
		for c in fx_slot.get_children(): c.queue_free()
		fx_slot.add_child(K.para_bz(txt, 16.0, 1.3, col))
	var DS := {"sel": cur_id}
	var adopt_slot := K.hbox(0); adopt_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var refresh_adopt := func() -> void:                                        # choosing a doctrine only selects it: the player adopts it with the button
		for c in adopt_slot.get_children(): c.queue_free()
		var sid: String = DS["sel"]
		adopt_slot.visible = sid != ""
		if sid == "": return
		var cost: int = TBDoctrine.cost(g, me)
		var same: bool = sid == cur_id
		var ab := K.button(T.call("doc_in_force") if same else T.call("doc_adopt"), func():
			if same or g.dp[me] < cost: return
			on_cmd.call({"cmd": "doctrine", "id": sid})
			h.close(), true, true, "", "" if same else "%d ✉" % cost)
		if same: K.disable(ab, "")
		elif g.dp[me] < cost: K.disable(ab, T.call("err_dp"))
		var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		adopt_slot.add_child(sp); adopt_slot.add_child(ab)
	var seg := K.segmented(items, cur_id, func(id: String):
		DS["sel"] = id
		say.call(T.call("doc_%s_d" % id), TBTokens.c("ink_1"))
		refresh_adopt.call(), true)                                # the same segmented control as everywhere: equal cells
	var sm := MarginContainer.new(); sm.add_theme_constant_override("margin_top", 8); sm.add_theme_constant_override("margin_bottom", 8); sm.add_child(seg)
	body.add_child(sm)
	say.call(T.call("doc_%s_d" % cur_id) if cur_id != "" else T.call("doc_none"), TBTokens.c("ink_1"))
	body.add_child(fx_slot)
	body.add_child(adopt_slot); refresh_adopt.call(); adopt_slot.visible = cur_id != ""
	body.add_child(K.head(T.call("dk_decisions")))
	# ---- the decrees, in the game's order (the card carries the state: teal rule = in force, rust mark = why not)
	var grid := GridContainer.new(); grid.columns = 3                                  # three columns on desktop too (a 900 wide panel): the whole list fits without scrolling
	grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	var dpics: Array = TBScenes.cards(TBDecisions.LIST.map(func(d) -> String: return String(DEC_PIC.get(String(d["id"]), "court"))), g, 41)
	for i in TBDecisions.LIST.size():
		var i2: int = i
		grid.add_child(DecisionRow.new(g, i2, me, func(): on_cmd.call({"cmd": "decide", "id": String(TBDecisions.LIST[i2]["id"])}); h.close(), dpics[i] if not dpics.is_empty() else null))
	body.add_child(K.head(T.call("works_head")))
	body.add_child(K.para_bz(T.call("works_hint"), 16.0, 1.3))
	var wgrid := GridContainer.new(); wgrid.columns = 2
	wgrid.add_theme_constant_override("h_separation", 10); wgrid.add_theme_constant_override("v_separation", 10); wgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(wgrid)
	var wpics: Array = TBScenes.cards(TBWorks.LIST.map(func(d) -> String: return String(WORK_PIC.get(String(d["id"]), "industry"))), g, 53)
	for wi in TBWorks.LIST.size():
		var wid: String = TBWorks.LIST[wi]["id"]
		wgrid.add_child(WorkCard.new(g, wi, me, func(): on_cmd.call({"cmd": "works", "id": wid}); h.close(), wpics[wi] if not wpics.is_empty() else null))
	var vsd: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size            # fewer columns when the rows do not fit side by side
	var cell_w := 0.0
	for k in grid.get_children(): cell_w = maxf(cell_w, (k as Control).get_combined_minimum_size().x)
	cell_w = maxf(cell_w, 270.0 * TBKit.text_scale)                                   # the cards wrap their text, so their minimum is tiny: a card needs room for its longest words
	wgrid.columns = 2 if minf(740.0 if h.phone else 900.0, vsd.x - 12.0) >= 660.0 * TBKit.text_scale else 1
	grid.columns = clampi(int((minf(740.0 if h.phone else 900.0, vsd.x - 12.0) - 40.0 + 10.0) / (cell_w + 10.0)), 1, grid.columns)
	return h

# =====================================================================================================================================================
# Annals (drawer / sheet): filter chips, rows grouped by turn, whole row jumps to the map, "Older" instead of a silent cap
# =====================================================================================================================================================
static func chronicle(parent: Control, g: TBGame, on_goto: Callable, feed: Array = []) -> TBPanel.Handle:
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, T.call("dk_chronicle"), "annals", {"art": TBScenes.head("learn", g, 3), "w": 560, "h": 660, "sub": T.call("annals_sub")})
	var S := {"cat": "mine", "limit": 40}
	var mirror := Label.new()                                    # text mirror of the toasts and alerts of this session (A11Y-SR-003): for screen readers, not drawn
	var lines := PackedStringArray()
	for line in feed.slice(maxi(0, feed.size() - 6)): lines.append(line if line is String else String((line as Dictionary).get("text", line)))
	mirror.text = "\n".join(lines); mirror.visible = false; h.body.add_child(mirror)
	var list_slot := K.vbox(0); list_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var draw := func() -> void:
		for c in list_slot.get_children(): c.queue_free()
		var holder := TBBzScreens.TimelineHolder.new()
		var col := K.vbox(0); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; holder.add_child(col)
		var shown := 0
		var total := 0
		var merged := {}
		for i in range(g.log.size() - 1, -1, -1):
			var e: Dictionary = g.log[i]
			var cat := TBChron.category(e)
			if S["cat"] == "mine" and not TBChron.involves(e, g.human_id): continue
			if S["cat"] in ["war", "diplo", "events"] and cat != S["cat"]: continue
			var tx := TBChron.text(g, e)
			if tx == "": continue
			if String(e["kind"]) == "spy" and not bool(e.get("ok", true)) and int(e.get("b", -1)) == g.human_id and int(e.get("a", -1)) != g.human_id:       # several caught in one turn: one line
				var mk := int(e["turn"])
				if merged.has(mk): continue
				merged[mk] = true
				var who := PackedStringArray()
				for q in g.log:
					if String(q["kind"]) == "spy" and int(q["turn"]) == mk and not bool(q.get("ok", true)) and int(q.get("b", -1)) == g.human_id and int(q.get("a", -1)) != g.human_id: who.append(g.dname(int(q["a"])))
				if who.size() > 1: tx = T.call("e_spy_caught", {"a": ", ".join(who)})
			total += 1
			if shown >= int(S["limit"]): continue
			var jump := Callable()
			if e.has("p") and int(e["p"]) >= 0:
				var pp: int = e["p"]
				jump = func(): h.close(); on_goto.call(pp)
			var ik: Array = TBBzScreens.chron_kind(String(e["kind"]))
			col.add_child(TBBzScreens.TimelineItem.new(String(ik[0]), TBBzScreens.date_str(g, int(e["turn"])), T.call(String(ik[1])), tx, jump))
			shown += 1
		if total == 0:
			list_slot.add_child(TBPanel.empty_state("annals", T.call("chron_empty"), T.call("chron_empty_why")))
			return
		list_slot.add_child(holder)
		if total > shown:
			var older := K.button(T.call("older"), func(): S["limit"] = int(S["limit"]) + 60; (S["draw"] as Callable).call(), false, true)
			older.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			list_slot.add_child(older)
	S["draw"] = draw
	var tabs := K.tabs([["mine", T.call("an_t_all")], ["war", T.call("an_t_war")], ["diplo", T.call("an_t_dip")], ["events", T.call("an_t_ev")]], "mine", func(id: String):
		S["cat"] = id; S["limit"] = 40; draw.call())
	var tsc := ScrollContainer.new(); tsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO; tsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tsc.get_h_scroll_bar().modulate.a = 0.0; tsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tsc.add_child(tabs)      # four tabs in a narrow card scroll sideways instead of widening it
	if TBReplay.available(g):
		var rb := K.button(T.call("rp_open"), func(): h.close(); TBReplay.opener.call(Callable()), true)
		rb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; rb.tooltip_text = T.call("rp_open_why"); h.body.add_child(rb)
	h.body.add_child(tsc)
	var lm := MarginContainer.new(); lm.add_theme_constant_override("margin_top", 3); lm.add_child(list_slot); h.body.add_child(lm)
	draw.call()
	return h

# =====================================================================================================================================================
# Council (the ministers' advice) and Goals (what the realm strives for): two screens, as in the demo
# =====================================================================================================================================================
## alert id -> [icon, minister key, button key, screen to open or "map"]
const MINISTERS := {
	"threat": ["army", "min_army", "min_show_map", "map"], "occupied": ["army", "min_army", "min_show_map", "map"], "capital_lost": ["army", "min_army", "min_show_map", "map"],
	"war_winning": ["army", "min_army", "min_open_nations", "nations"], "war_declared": ["army", "min_army", "min_open_nations", "nations"], "idle_men": ["army", "min_army", "min_show_map", "map"],
	"no_general": ["army", "min_army", "", ""], "spread_army": ["army", "min_army", "min_show_map", "map"], "attrition": ["army", "min_army", "min_show_map", "map"], "idle_mp": ["army", "min_army", "", ""], "idle_dp": ["pact", "min_foreign", "min_open_nations", "nations"], "ult_chance": ["army", "min_army", "min_open_nations", "nations"],
	"coalition": ["pact", "min_foreign", "min_open_nations", "nations"], "infamy": ["pact", "min_foreign", "min_open_nations", "nations"], "peacetime": ["pact", "min_foreign", "min_open_nations", "nations"], "no_trade": ["pact", "min_foreign", "min_open_nations", "nations"],
	"bankrupt": ["treasury", "min_treasury", "min_open_budget", "budget"], "low_treasury": ["treasury", "min_treasury", "min_open_budget", "budget"], "idle_gold": ["treasury", "min_treasury", "min_open_budget", "budget"], "no_research": ["treasury", "min_treasury", "min_open_budget", "budget"],
	"unrest": ["spy", "min_police", "min_open_decrees", "decrees"],
	"form_ready": ["council", "min_realm", "min_open_realm", "realm"], "inst_ready": ["council", "min_realm", "min_open_realm", "realm"], "estate_low": ["council", "min_realm", "min_open_realm", "realm"]}

## the name an advisor tip speaks of: the stage that can be formed, the institution that can be embraced
## a strength ratio kept in tenths (k = 10 x the ratio): one decimal below ten, none above
static func _ratio(k: int) -> String:
	var r := float(k) / 10.0
	return ("%.1f" % r) if r < 10.0 else ("%d" % int(round(r)))

static func _alert_name(id: String, k: int) -> String:
	if id == "form_ready" and k >= 0 and k < TBLineage.STAGES.size(): return TBI18n.nation(String(TBLineage.STAGES[k]["name"]))
	if id == "estate_low" and k >= 0 and k < TBEstates.COUNT: return T.call("est_" + String(TBEstates.IDS[k]))
	if id == "inst_ready" and k >= 0 and k < TBInstitutions.count(): return T.call("inst_" + String(TBInstitutions.LIST[k]["id"]))
	return ""

static func council(parent: Control, g: TBGame, on_goto: Callable, tab: String = "", on_screen: Callable = Callable()) -> TBPanel.Handle:
	if tab == "goals": return goals(parent, g, on_screen)
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, T.call("council"), "council", {"art": TBScenes.head("court", g, 4), "w": 600, "h": 560, "sub": T.call("council_sub")})
	var al := TBAlertPrefs.filter(TBAdvisor.alerts(g, g.human_id))
	if al.is_empty():
		h.body.add_child(TBPanel.empty_state("council", T.call("al_quiet"), T.call("al_quiet_why"))); return h
	al.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["sev"]) > int(b["sev"]))
	var order: Array = []                                                       # the ministers, the one with the gravest matter first; each keeps its own matters in severity order
	var by_min := {}
	for a in al:
		var id: String = String(a["id"])
		var m: Array = MINISTERS.get(id, ["info", "min_police", "", ""])
		var quote: String = T.call("al_" + id, {"k": int(a["k"]), "kf": K.fmt(float(a["k"])), "r": _ratio(int(a["k"])), "a": g.dname(int(a["n"])) if int(a["n"]) > 0 else "", "x": _alert_name(id, int(a["k"]))})
		var btn := ""
		var cb := Callable()
		if String(m[3]) == "map" and int(a["p"]) >= 0:
			var pp: int = a["p"]
			btn = T.call(String(m[2])); cb = func(): h.close(); on_goto.call(pp)
		elif String(m[3]) != "map" and String(m[3]) != "" and on_screen.is_valid():
			var sc: String = String(m[3])
			btn = T.call(String(m[2])); cb = func(): h.close(); on_screen.call(sc)
		var key := String(m[1])
		if not by_min.has(key): by_min[key] = {"icon": String(m[0]), "items": []}; order.append(key)
		(by_min[key]["items"] as Array).append({"sev": int(a["sev"]), "quote": quote, "btn": btn, "cb": cb})
	for key in order:
		h.body.add_child(TBBzScreens.minister_group(String(by_min[key]["icon"]), T.call(key), T.call(key + "_r"), by_min[key]["items"]))
	return h

## the nation's own next steps, as goal cards: [{t, s, f, tip}] (a stage of its line it could form, institutions it could embrace)
static func _ambitions(g: TBGame, me: int) -> Array:
	var out: Array = []
	var opts: Array = TBLineage.options(g, me)
	var cur := TBLineage.current(g, me)
	opts.sort_custom(func(a: int, b: int) -> bool:
		var la: bool = TBLineage.line_of(a) == TBLineage.line_of(cur); var lb: bool = TBLineage.line_of(b) == TBLineage.line_of(cur)
		if la != lb: return la
		return int(TBLineage.STAGES[a]["order"]) < int(TBLineage.STAGES[b]["order"]))
	for si in opts.slice(0, 2):
		var cs: Array = TBLineage.conditions(g, me, si)
		var ok := 0
		for c in cs: if bool(c["ok"]): ok += 1
		var lines := PackedStringArray()
		for r in TBLineageView.condition_lines(g, me, si): lines.append(("✓ " if bool(r[0]) else "✗ ") + String(r[1]))
		out.append({"form": true, "t": T.call("amb_form", {"n": TBI18n.nation(String(TBLineage.STAGES[si]["name"]))}), "s": T.call("amb_form_sub", {"a": ok, "b": cs.size()}), "f": float(ok) / maxf(1.0, float(cs.size())), "tip": "\n".join(lines)})
	for i in TBInstitutions.count():
		if g.inst_seen[i] == 0 or TBInstitutions.embraced(g, me, i): continue
		var sh := TBInstitutions.share(g, me, i)
		var id := String(TBInstitutions.LIST[i]["id"])
		out.append({"t": T.call("amb_embrace", {"n": T.call("inst_" + id)}), "s": T.call("amb_embrace_sub", {"a": int(round(sh * 100.0))}), "f": minf(1.0, sh / TBInstitutions.EMBRACE_SHARE), "tip": T.call("inst_" + id + "_d")})
	return out

static func goals(parent: Control, g: TBGame, on_screen: Callable = Callable()) -> TBPanel.Handle:
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, T.call("dk_goals"), "goals", {"art": TBScenes.head("triumph", g, 5), "w": 660, "h": 400, "sub": T.call("goals_sub")})
	var me := g.human_id
	var prog := TBTurn.victory_progress(g, me)
	var ids: Array = TBTurn.win_ids(g).duplicate()
	ids.sort_custom(func(a: String, b: String) -> bool: return float(prog[a]) > float(prog[b]))
	ids.append("diplomatic")                                  # an achievement, listed last
	var amb := _ambitions(g, me)                                              # what the nation's own systems offer next: a name to claim, an institution to embrace
	if not amb.is_empty():
		h.body.add_child(K.head(T.call("amb_title")))
		var ag := GridContainer.new(); ag.columns = 2
		if TBKit.text_scale >= 1.4: ag.columns = 1                                  # the same rule as the victory cards below: two cards need room a large text size does not leave
		ag.add_theme_constant_override("h_separation", 12); ag.add_theme_constant_override("v_separation", 12); ag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for c in amb:
			var gc := TBBzScreens.GoalCard.new(String(c["t"]), String(c["s"]), float(c["f"]), String(c["tip"]))
			if on_screen.is_valid() and bool(c.get("form", false)):                       # a name to proclaim: the card leads to the Realm page, where its provinces and their holders are
				gc.tooltip_text += "\n" + String(T.call("amb_open_realm"))
				gc.on_press = func(): h.close(); on_screen.call("realm")
				gc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			ag.add_child(gc)
		h.body.add_child(ag)
		var apics: Array = TBScenes.cards(amb.map(func(c) -> String: return "court" if bool(c.get("form", false)) else "learn"), g, 61)
		for i in apics.size(): (ag.get_child(i) as TBBzScreens.GoalCard).tex = apics[i]
		h.body.add_child(K.head(T.call("amb_victory")))
	var grid := GridContainer.new(); grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12); grid.add_theme_constant_override("v_separation", 12); grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.body.add_child(grid)
	var vp := parent.get_viewport()
	if vp != null and (vp.get_visible_rect().size.x < 560.0 * TBKit.text_scale or TBKit.text_scale >= 1.4): grid.columns = 1       # two cards need ~330 px (more at a larger text size): one column on a narrow window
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
		grid.add_child(TBBzScreens.GoalCard.new(T.call(tk), sub_t, float(prog[id]), T.call(dk, {"s": int(roundf(g.econ_goal * 100.0))})))
	for i in TBRealms.count():
		if g.realm_done.size() != g.N1 * TBRealms.count() or g.realm_done[me * TBRealms.count() + i] != 0: continue
		var sh := TBRealms.share(g, me, i)
		if sh >= 0.25: grid.add_child(TBBzScreens.GoalCard.new(T.call("realm_" + String(TBRealms.LIST[i][0])), T.call("realms_title"), sh))
	var GP := {"domination": "triumph", "economic": "trade", "technological": "learn", "diplomatic": "pact", "conquest": "war"}
	var gk: Array = []
	for i in grid.get_child_count(): gk.append(GP.get(String(ids[i]), "court") if i < ids.size() else "frontier")
	var gpics: Array = TBScenes.cards(gk, g, 67)
	for i in gpics.size(): (grid.get_child(i) as TBBzScreens.GoalCard).tex = gpics[i]
	return h

# =====================================================================================================================================================
# Briefing (start of a campaign): who you are, who borders you, what to do first. Wide dialog: facts left, neighbours and advice right.
# =====================================================================================================================================================
static func briefing(parent: Control, g: TBGame, on_done: Callable) -> TBPanel.Handle:
	var me := g.human_id
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, g.dname(me), "flag", {"art": TBScenes.head("triumph", g, 11), "wide": true, "on_dismiss": on_done})
	var year := g.year
	var sub := TBI18n.year(year)
	var vs: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size
	var wide: bool = not TBPanel.is_portrait(vs) and vs.x >= 720.0 and K.text_scale < 1.4
	h.body.add_child(K.caps(sub + " · " + T.call("era_" + g.era_id) if TBI18n.has_key("era_" + g.era_id) else sub, 12, K.DIM))
	var host: BoxContainer = BoxContainer.new(); host.vertical = not wide
	host.add_theme_constant_override("separation", 24 if wide else 12); host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.body.add_child(host)
	var lcol := K.vbox(8); lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL; host.add_child(lcol)
	var rcol := K.vbox(8); rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL; host.add_child(rcol)
	if g.r_name[me] != "":
		var hb := K.hbox(12)
		hb.add_child(TBPortrait.new().setup(g, me, 72))
		var rc := K.vbox(2); rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rc.add_child(TBPanel.para("%s %s" % [T.call(TBRulers.title_key(g, me)), TBRulers.display_name(g, me)], 16, K.GOLD2))
		rc.add_child(TBPanel.para(T.call("ruler_age", {"a": TBRulers.age(g, me)}), 13, K.DIM))
		var tr: String = TBRulers.TRAITS[g.r_trait[me]]
		if tr != "none": rc.add_child(TBPanel.para("%s: %s" % [T.call("rtr_" + tr), T.call("rtr_%s_d" % tr)], 13, K.DIM))
		hb.add_child(rc); lcol.add_child(hb)
	var army := 0
	for p in g.P:
		if g.controller(p) == me: army += g.army[p]
	var figs := K.hbox(6); figs.size_flags_horizontal = Control.SIZE_EXPAND_FILL                                      # the three figures side by side, in the wells every window uses
	for fc in [["flag", str(g.own_count(me)), T.call("lands")], ["army", K.fmt(army), T.call("cap_army")], ["gold", K.fmt(g.gold[me]), T.call("gold")]]:
		figs.add_child(TBNationParts.StatCell.new(String(fc[0]), String(fc[1]), String(fc[2])))
	lcol.add_child(figs)
	var shared := TBNationsScreen.land_neighbours(g, me)
	var order := shared.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return shared[a] > shared[b])
	if not order.is_empty():
		rcol.add_child(TBPanel.section(T.call("neighbours")))
		for i in mini(4, order.size()):
			var o: int = order[i]
			var oa := 0
			for p in g.P:
				if g.controller(p) == o: oa += g.army[p]
			var ratio := float(oa) / maxf(1.0, army)
			var tag: String = T.call("brief_stronger") if ratio > 1.3 else (T.call("brief_weaker") if ratio < 0.75 else T.call("brief_equal"))
			var rowb := K.hbox(8); rowb.add_child(TBFlags.chip(g, o, 0.6)); var nl := K.label(g.dname(o), 14); nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; nl.custom_minimum_size.x = 40; rowb.add_child(nl)
			rowb.add_child(K.chip(tag, "warning" if ratio > 1.3 else ("check" if ratio < 0.75 else "diamond"), "neg" if ratio > 1.3 else ("pos" if ratio < 0.75 else "neutral")))      # comparison, not a delta: no up / down triangles
			rcol.add_child(rowb)
	var al := TBAdvisor.alerts(g, me)
	if not al.is_empty():
		h.body.add_child(K.head(T.call("advisor")))
		for i in mini(2, al.size()):
			h.body.add_child(TBPanel.para(T.call("al_" + String(al[i]["id"]), {"k": int(al[i]["k"]), "kf": K.fmt(float(al[i]["k"])), "r": _ratio(int(al[i]["k"])), "a": g.dname(int(al[i]["n"])) if int(al[i]["n"]) > 0 else "", "x": _alert_name(String(al[i]["id"]), int(al[i]["k"]))}), 14, K.TEXT))
	var go := K.button(T.call("brief_begin"), func(): h.close(); on_done.call(), true)
	h.actions(null, go)
	return h

# =====================================================================================================================================================
# Tutorial: 7 short steps in a small dialog. Skip leaves the whole first-turn intro (tutorial AND briefing) in one tap.
# =====================================================================================================================================================
static func tutorial(parent: Control, on_done: Callable, on_skip: Callable = Callable(), on_target: Callable = Callable()) -> TBPanel.Handle:
	var step := [1]
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, T.call("tut_title"), "book", {"width": 460})
	var title := K.title("", 18, K.TEXT)
	var body := TBPanel.para("", 17)
	var pips := K.Pips.new(1, 7); pips.custom_minimum_size = Vector2(7 * 14, 18)
	h.body.add_child(pips); h.body.add_child(title); h.body.add_child(body)
	var skip_cb: Callable = on_skip if on_skip.is_valid() else on_done
	var skip := K.button(T.call("tut_skip_intro") if on_skip.is_valid() else T.call("tut_skip"), func(): h.close(); skip_cb.call())
	var next := K.button(T.call("tut_next"), Callable(), true)
	h.actions(skip, next)
	h.on_dismiss = skip_cb                               # Esc / X also skip the whole intro
	var spot := TBSpotlight.new(); h.root.add_child(spot)                  # rings the controls a step talks about (the HUD supplies where they are)
	var draw := func():
		if on_target.is_valid(): spot.point_at(on_target.call(step[0]))
		title.text = T.call("tut_%d_t" % step[0]); body.text = T.call("tut_%d_b" % step[0])
		pips.n = step[0]; pips.queue_redraw()
		next.text = T.call("tut_done") if step[0] == 7 else T.call("tut_next")
	next.pressed.connect(func():
		if step[0] >= 7: h.close(); on_done.call(); return
		step[0] += 1; draw.call())
	draw.call()
	return h

## the first-turn sequence of a new campaign: tutorial (first game only) then the briefing; Skip on the tutorial (or Esc) skips both
static func first_turn(parent: Control, g: TBGame, show_tutorial: bool, on_target: Callable = Callable()) -> void:
	if show_tutorial: tutorial(parent, func(): briefing(parent, g, func(): pass), func(): pass, on_target)
	else: briefing(parent, g, func(): pass)

# =====================================================================================================================================================
# Event / ultimatum prompt: the hero sheet. Narrative left (scrolls), the choice cards right and PINNED (beneath the narrative in a single column), so
# an answer is always on screen. "Decide later" (not for ultimatums) leaves an Event chip in the HUD ticker. Unanswered: Back, Esc and backdrop are swallowed.
# =====================================================================================================================================================

## tertiary text button ("Decide later"): flat, underlined on hover / focus, hourglass glyph
class LinkBtn extends Button:
	var glyph := "hourglass"
	func _init(t: String, cb: Callable, g: String = "hourglass") -> void:
		text = t; glyph = g; flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(0, TBKit.touch())
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: add_theme_stylebox_override(st, TBFrame.plate(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0, 30, 6, false, 0))
		add_theme_stylebox_override("focus", TBFrame.focus(false, 0, 2))
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: add_theme_color_override(fc, TBTokens.c("ink_1"))
		add_theme_font_override("font", TBKit.body_b()); add_theme_font_size_override("font_size", TBKit.fs(14))
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if cb.is_valid(): pressed.connect(cb)
		mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		TBGlyph.draw(self, glyph, Vector2(14, roundf(size.y * 0.5)), 16.0, TBTokens.c("ink_1"))
		if is_hovered() or has_focus(): draw_rect(Rect2(30, size.y - 8, size.x - 38, 1), TBTokens.c("ink_1"))

## `eventBody` medallion: a 96 unit instrument ring shown at 76 (bezelSvg(48,48,44,36)) with the category icon (34, stroke 1.5) in its face
class EventMedal extends Control:
	var glyph := "warn"
	var col := Color.WHITE
	var gsize := 34.0
	func _init(g: String, c: Color, px: float = 76.0, gs: float = 34.0) -> void:
		glyph = g; col = c; gsize = gs; custom_minimum_size = Vector2(px, px); mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var k: float = size.x / 96.0
		var c := size * 0.5
		TBBezel.ring(self, c, 44.0 * k, 36, TBTokens.BZ_FACE, true, false, k)
		TBGlyph.draw_ic(self, glyph, c, gsize, col, 1.5)

## kicker colour / icon of an event category (the demo's ultimatum is bad-toned; boons are brass)
const CAT_IC := {"military": "war", "crisis": "warn", "domestic": "crown", "trade": "trade", "enlightenment": "research", "diplomacy": "envoys", "disaster": "warn", "golden age": "star"}
const CAT_BAD := ["military", "crisis", "disaster"]

## the icon of a choice's ring: what its first effect touches (read from the effect itself, so it is the same in every language)
const OP_IC := {"gold": "gold", "trade": "trade", "manpower": "people", "pop": "people", "pop_pct": "people", "army": "army", "army_pct": "army", "combat": "army", "stability": "scales", "happy": "happy", "infamy": "crown",
	"research": "research", "intel": "spy", "dp": "envoys", "mp": "move", "dev": "build", "loyalty": "crown"}
static func effects_icon(rows: Array) -> String:
	for r in rows:
		var op := String(r.get("op", "")).trim_prefix("nation.")
		if OP_IC.has(op) and (op == "dev" or float(r.get("v", r.get("delta", 0))) != 0.0): return String(OP_IC[op])
	return "check"

## one choice row (`.row` with an inline #100d0a fill and a 1 unit inset edge, padding 9 12): ring 36, Cinzel 13 title, effect leader rows beneath
static func event_choice(icon: String, title_text: String, chips: Array, cb: Callable, advised: bool = false) -> Control:
	var rb := K.row_box(12.0, 9.0, cb)
	rb.fill = TBTokens.BZ_WELL; rb.edge = TBTokens.c("brass") if advised else TBTokens.BZ_WELL_LINE; rb.wash = false
	var hb := K.hbox(14); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE; rb.add_child(hb)
	var ri: Control = K.ring_icon(icon, 36); ri.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(ri)
	var col := K.vbox(0); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_SHRINK_CENTER; col.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(col)
	var tl := TBBz.TLabel.new(K.cinzel(700), 13.0, 0.1, 0.0, true)
	tl.text = title_text; tl.add_theme_color_override("font_color", TBTokens.ink_for(TBTokens.BZ_IVORY))
	tl.wrap_ok = true; tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.refit(); tl.custom_minimum_size.x = 40             # after refit (which sets the one-line width): the title may wrap on a narrow screen
	col.add_child(tl)
	if not chips.is_empty():
		_gap(col, 4)
		for c in chips:
			var fr: Control = K.fx_row(String(c[0]), String(c[2]) if c.size() > 2 else "neutral"); fr.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.add_child(fr)
		_gap(col, 2)                                       # `.fxl{margin:2px 0}`: the bottom margin stays inside the row
	K.a11y(rb, title_text, "button", " · ".join(chips.map(func(c): return String(c[0]))))
	return rb

static func _gap(v: Control, px: float) -> void:
	var g := Control.new(); g.custom_minimum_size = Vector2(0, px); g.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(g)

## the "Declare war on X?" modal (B3): a rust-edged card, the two flags face to face, the effect ledger, Cancel + the hold-to-declare **seal**; after the command the
## "War" moment plays (Full / Light) and the map turns to the front. The hold rule is the old one: 0.6 s, or Enter twice.
static func war_confirm(parent: Control, g: TBGame, n: int, on_yes: Callable) -> TBPanel.Handle:
	var me: int = g.human_id
	var phone: bool = K.is_phone(parent)
	var low: bool = parent.size.y < 820.0
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, T.call("confirm_war_t", {"a": g.dname(n)}), "war", {"art": TBScenes.head("war", g, 12), "w": 540.0 if phone else (620.0 if low else 520.0)})
	if h.bz: h.card.add_theme_stylebox_override("panel", TBBz.plate_box(12.0, true, TBWarParts.rust()))
	var cbk := TBDiplo.cb(g, me, n)
	var dp: int = int(D.DP_WAR)
	var body: String = T.call("war_body_cb", {"cb": T.call("cb_" + cbk), "dp": dp}) if cbk != "" else T.call("war_body_nocb", {"dp": dp})
	var col := K.vbox(0); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.body.add_child(col)
	var lead := K.para_bz(body, 17.0, 1.4); (lead as TBBzParts.Para).align_c = h.announce
	col.add_child(lead); _gap(col, 10)
	col.add_child(TBWarParts.FaceOff.new(g, me, n, parent.size.y))
	var rows: Array = [[T.call("war_fx_env"), "−%d" % dp, -1]]
	var was: int = g.get_rel(me, n)
	rows.append([T.call("war_fx_grudge"), "+%d" % (80 if was == D.REL_ALLY else (60 if was == D.REL_NAP else 40)), -1])
	rows.append([T.call("war_fx_inf"), "+%d" % int(TBDiplo.NO_CB_INFAMY) if cbk == "" else T.call("war_fx_none"), -1 if cbk == "" else 0])
	var joining := 0; var kin := 0
	var gr: int = 80 if was == D.REL_ALLY else (60 if was == D.REL_NAP else 40)
	for o in range(1, g.N1):
		if o == me or o == n or g.alive[o] == 0 or o == g.rebel or TBDiplo.tie(g, o, me) > 0.0: continue
		if g.get_rel(n, o) == D.REL_ALLY:
			if g.get_rel(me, o) != D.REL_WAR and not g.has_truce(me, o): joining += 1
		elif TBDiplo.tie(g, o, n) >= TBDiplo.TIE_KIN: kin += 1
	if joining > 0: rows.append([T.call("war_fx_join", {"k": joining}), str(joining), -1])
	if kin > 0: rows.append([T.call("war_fx_friends", {"k": kin}), "+%d" % int(roundf(float(gr) * TBDiplo.TIE_KIN)), -1])
	if TBTrade.has(g, me, n): rows.append([T.call("war_fx_trade"), T.call("war_fx_ends"), 0])
	col.add_child(K.fxl(rows, 2 if low and rows.size() > 3 else 1))                            # a low screen shows the consequences side by side: nothing to scroll before a war
	var cancel := K.button(T.call("cancel"), func(): h.close())
	var seal := TBWarParts.Seal.new(T.call("war_hold"))
	var veil0: Color = h.backdrop.color if h.backdrop != null else Color.TRANSPARENT
	seal.progress.connect(func(f: float):                                                     # holding: the veil warms toward rust, the edge of the screen reddens
		if h.backdrop != null and TBFx.on(TBFx.LIGHT) and h.is_open(): h.backdrop.color = veil0.lerp(TBTokens.with_a(TBWarParts.rust().darkened(0.55), 0.7), f * 0.55))
	seal.confirmed.connect(func():
		TBAudio.cue("stamp")
		var main_node: Node = parent.get_parent()
		h.close(); on_yes.call()
		if TBFx.on(TBFx.LIGHT) and is_instance_valid(parent):
			if main_node != null and main_node.has_method("_fly_to_nation"): main_node.call("_fly_to_nation", n)
			var mo := TBWarParts.Moment.new(g, me, n, TBFx.on(TBFx.FULL)); parent.add_child(mo); mo.play())
	if h.announce:                                                                             # the hold button on the card's axis, Cancel beneath it
		seal.stack()
		h.footer.vertical = true
	h.actions(cancel, seal)
	h.focus_target = cancel
	if TBPanel.wants_focus(): cancel.grab_focus.call_deferred()
	return h

## Passage: ask a court to let your armies cross its land for a number of turns (docs: TBDiplo.access). One window: what it is for, how many turns (the number picker the armies use), what it costs and
## how likely a court is to agree; an AI court answers next turn, a human one at once. `on_send` gets the plain command, the interface turns it into an ask.
static func access_picker(parent: Control, g: TBGame, n: int, on_send: Callable) -> TBPanel.Handle:
	var me: int = g.human_id
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, T.call("acc_title", {"a": g.dname(n)}), "move", {"w": 520.0})
	var col := K.vbox(10); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.body.add_child(col)
	col.add_child(K.para_bz(T.call("acc_body", {"a": g.dname(n)}), 16.0, 1.4))
	var left: int = g.access_left(me, n)
	if left > 0: col.add_child(K.chip(T.call("acc_active", {"k": left}), "clock", "info"))
	col.add_child(K.head(T.call("acc_turns"), 4.0))
	var picker := K.slider_row(T.call("acc_turns"), float(TBDiplo.ACCESS_MIN), float(TBDiplo.ACCESS_MAX), 1.0, float(clampi(maxi(6, left + 1), TBDiplo.ACCESS_MIN, TBDiplo.ACCESS_MAX)),
		Callable(), func(v: float) -> String: return TBCmdCard.unit(int(round(v)), "u_turn"))
	col.add_child(picker)
	var holder := K.vbox(0); holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.add_child(holder)
	var send := K.button(T.call("acc_send"), Callable(), true)
	var refresh := func(turns: int):
		for c in holder.get_children(): c.queue_free()
		var cn: Dictionary = g.can({"cmd": "access", "n": me, "t": n, "turns": turns})
		var pc: int = TBAsks.chance(g, me, "access", n, str(turns))
		var ai: bool = g.human[n] == 0
		var rows: Array = [[T.call("acc_cost"), "%d ✉" % int(TBDiplo.DP_ACCESS), 0 if bool(cn["ok"]) else -1]]
		rows.append([T.call("acc_chance"), (T.call("acc_next", {"p": pc}) if ai else T.call("acc_now")), 1 if (not ai or pc >= 50) else 0])
		holder.add_child(K.fxl(rows))
		if ai:                                                                                  # why they would or would not: the court's own sum, term by term
			var vw: Dictionary = TBDipView.access(g, n, me, turns)
			var why_rows: Array = []
			for term in vw["terms"]:
				var pts: int = int(roundf(float(term[1]) * 100.0))
				if pts != 0: why_rows.append([T.call(String(term[0])), "%s%d" % ["+" if pts > 0 else "−", absi(pts)], 1 if pts > 0 else -1])
			why_rows.append([T.call("dv_total"), "%d / %d" % [int(roundf(float(vw["score"]) * 100.0)), int(roundf(float(vw["need"]) * 100.0))], 1 if bool(vw["ok"]) else -1])
			holder.add_child(K.head(T.call("dv_why")))
			holder.add_child(K.fxl(why_rows))
		var why := ""
		if not bool(cn["ok"]): why = T.call("err_" + String(cn["reason"])) if TBI18n.has_key("err_" + String(cn["reason"])) else String(cn["reason"])
		elif ai and pc == 0: why = T.call("dvb_" + String(TBAsks.view(g, me, "access", n, str(turns)).get("blocked", "grudge")))
		if why != "":
			holder.add_child(K.para_bz("[color=#%s]%s[/color]" % [TBTokens.c("neg").to_html(false), why], 15.0, 1.3))
			K.disable(send, why)
		else:
			send.disabled = false
	picker.changed.connect(func(v: float): refresh.call(int(round(v))))
	send.pressed.connect(func():
		var turns: int = int(round(picker.slider.value))
		h.close(); on_send.call({"cmd": "access", "n": me, "t": n, "turns": turns}))
	refresh.call(int(round(picker.slider.value)))
	var cancel := K.button(T.call("cancel"), func(): h.close())
	h.actions(cancel, send)
	h.focus_target = send
	if TBPanel.wants_focus(): send.grab_focus.call_deferred()
	return h

## the demo's battle report (`battleBody`): result medallion, kicker, "Battle of X", a line of flavour and the ledger; one "Onward" button
## r = {win, name, my_loss, foe_loss, claimed (bool), left (men that hold the province)}
static func battle_report(parent: Control, r: Dictionary) -> TBPanel.Handle:
	var win: bool = r["win"]
	var phone: bool = K.is_phone(parent)
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, T.call("br_of", {"p": r["name"]}), "attack", {"classic": true, "w": 480.0 if phone else 640.0, "sub": T.call("br_won" if win else "br_lost")})
	var box := K.vbox(0); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.body.add_child(box)
	if r.has("my0") and r.has("g") and not h.short and not h.phone and K.text_scale < 1.5:                      # B4: the armies face to face
		var gg: TBGame = r["g"]
		TBAudio.cue("gain" if win else "loss")
		if not TBTokens.is_hc():
			var tone2: Color = TBTokens.c("brass_lt") if win else TBTokens.BZ_NOTICE_BAD
			var sc := TBScenes.pic(("triumph" if r["claimed"] else "war") if win else "ruin", gg)
			box.add_child(TBEventBand.new("swords", tone2).paint(sc, scene_high(parent, 270.0))); _gap(box, 8)
		var bars := TBBattleParts.Bars.new(gg, r)
		box.add_child(bars); _gap(box, 10)
		var rib := TBBattleParts.Ribbon.new(gg, win, T.call("br_victory" if win else "br_defeat"))
		box.add_child(rib); _gap(box, 10)
		var facts: Array = [[T.call("br_hold_you" if win else "br_hold_foe", {"p": r["name"]}), K.fmt(float(r["left"])), 1 if win else -1]]          # what the day left behind, as facts: who stands there, what it did to the war
		var ws: int = gg.war_score[int(r["me_n"]) * gg.N1 + int(r["foe_n"])]
		if ws != 0: facts.append([T.call("war_score"), ("+%d %%" % ws) if ws > 0 else "%d %%" % ws, signi(ws)])
		if r["claimed"]: facts.append([T.call("br_claimed"), "+1", 1])
		box.add_child(K.fxl(facts))
		if win and not r["claimed"]: _gap(box, 6); box.add_child(TBPanel.para(T.call("br_held"), 14, K.DIM))
		bars.t = 0.0; rib.t = 0.0
		TBFx.run(bars, 1.0, func(v: float): bars.t = v; bars.queue_redraw(), Callable(), TBFx.FULL, 0.4)
		TBFx.run(rib, 0.5, func(v: float): rib.t = v; rib.queue_redraw(), Callable(), TBFx.FULL, 1.2)
		var onward2 := K.button(T.call("br_onward"), func(): h.close(), true)
		h.actions(null, onward2)
		h.focus_target = onward2
		if TBPanel.wants_focus(): onward2.grab_focus.call_deferred()
		return h
	var tone: Color = TBTokens.BZ_GOOD if win else TBTokens.BZ_BAD
	var top := K.hbox(16); top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(EventMedal.new("crown" if win else "skull", tone, 84.0, 36.0))
	var tc := K.vbox(3); tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var kk := K.caps(T.call("br_victory" if win else "br_defeat"), 11, tone); (kk as TBBz.TLabel).wrap_ok = true; kk.custom_minimum_size.x = 40; kk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tc.add_child(kk)
	top.add_child(tc)
	box.add_child(top); _gap(box, 7)
	var rows: Array = [[T.call("br_my"), "−%d" % int(r["my_loss"])], [T.call("br_foe"), "−%d" % int(r["foe_loss"])]]
	rows.append([T.call("br_claimed"), "+1" if r["claimed"] else "0"])
	rows.append([T.call("br_hold_you" if win else "br_hold_foe", {"p": r["name"]}), str(int(r["left"]))])
	box.add_child(K.tbl(rows, true))
	var onward := K.button(T.call("br_onward"), func(): h.close(), true)
	h.actions(null, onward)
	h.focus_target = onward
	if TBPanel.wants_focus(): onward.grab_focus.call_deferred()
	return h

## how tall a painted picture may be in a window: less where the window has little room
static func scene_high(parent: Control, want: float) -> float:
	var vh: float = parent.size.y if parent.size.y > 1.0 else parent.get_viewport_rect().size.y
	return clampf(vh * 0.31, 96.0, want)

static func event_prompt(parent: Control, e: Dictionary, on_choose: Callable, g: TBGame = null, on_defer: Callable = Callable()) -> TBPanel.Handle:
	var can_defer: bool = on_defer.is_valid() and not (e["kind"] == "prop" and e["id"] == "ultimatum")
	var phone: bool = K.is_phone(parent)
	var turn: int = g.turn if g != null else 0
	var opts := {"classic": true, "w": 600.0 if phone else 640.0, "dismissable": can_defer, "sub": ("%s %d" % [T.call("turn"), turn]) if turn > 0 else ""}
	if can_defer: opts["on_dismiss"] = on_defer
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, T.call("ev_event"), "warn", opts)
	var box := K.vbox(0); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.body.add_child(box)
	var kicker := ""
	var title := ""
	var flavor := ""
	var icon := "warn"
	var bad := true
	var choices: Array = []                        # [icon, title, chips, index]
	var after: Control = null
	if e["kind"] == "prop":
		var ult: bool = e["id"] == "ultimatum"
		var from_n: int = int(e["from"])
		var from_name: String = g.dname(from_n) if g != null else ""
		kicker = "%s · %s" % [T.call("ev_ultimatum") if ult else T.call("ev_proposal"), from_name]
		title = T.call("prop_ult_title" if ult else "prop_title", {"a": from_name})
		var place: String = TBI18n.place_short(g.pname(int(e["p"]))) if ult and g != null else ""
		flavor = T.call("prop_" + String(e["id"]), {"a": from_name, "p": place})
		icon = "warn" if ult else ("pact" if e["id"] != "peace" else "flag")
		bad = ult
		if ult and g != null:
			var mine: int = int(TBDiplo.power(g, g.human_id))
			var theirs: int = int(TBDiplo.power(g, from_n))
			after = TBEventBand.Versus.new(theirs, mine, T.call("strength_theirs"), T.call("strength_yours"))
		var yes_chips: Array = [[T.call("ev_yield_lost", {"p": place}), "tri_down", "neg"]] if ult and place != "" else []
		var no_chips: Array = [[T.call("ev_defy_war", {"a": from_name}), "swords", "neg"]] if ult else []
		choices.append(["flag" if ult else "check", T.call("mp_yield") if ult else T.call("mp_accept"), yes_chips, 0])
		choices.append(["war" if ult else "close", T.call("mp_defy") if ult else T.call("mp_decline"), no_chips, 1])
	else:
		var rand: bool = e["kind"] == "rand"
		var id: String = e["id"]
		title = T.call("ev_%s_t" % id) if rand else _loc(e.get("title", {}))
		flavor = T.call("ev_%s_f" % id) if rand else _loc(e.get("flavor", {}))
		var cat_raw: String = String(e.get("cat", "")).to_lower()
		var icon_id: String = String(e.get("icon", ""))
		icon = icon_id if (icon_id != "" and TBGlyph.ic_name(icon_id) != "") else String(CAT_IC.get(cat_raw, "star" if (not rand and e.get("world", false)) else "warn"))
		bad = cat_raw in CAT_BAD or (cat_raw == "" and icon == "warn")
		var cat_key := "evcat_" + cat_raw.replace(" ", "_")
		kicker = T.call("ev_worldwide") if (not rand and e.get("world", false)) else (T.call("ev_event") if not rand else T.call(cat_key if TBI18n.has_key(cat_key) else "ev_event"))
		var labels: Array = e.get("labels", [])
		for i in int(e["count"]):
			var ttl: String
			var chips: Array = []
			var pre: Array = []
			if rand:
				ttl = T.call("ev_%s_c%d" % [id, i])
				pre = TBEvents.random_effects(id, i)
				if g != null: pre = TBEvents.preview(g, g.human_id, pre); chips = chips_from_preview(pre)
				else: chips = chips_from_text(T.call("ev_%s_d%d" % [id, i]))
			elif i < labels.size():
				ttl = _loc(labels[i])
				var fx: Array = e.get("fx", [])
				if i < fx.size():
					pre = fx[i]
					if g != null: pre = TBEvents.preview(g, g.human_id, pre); chips = chips_from_preview(pre)
					else: chips = fx_chips(pre)
			else: ttl = T.call("ev_ack")
			choices.append([effects_icon(pre), ttl, chips, i])
	# ---- header block: the class band (B2) or the medallion, then kicker + title
	var use_band: bool = not h.short and not h.phone and K.text_scale < 1.5
	if use_band:
		var tone_cat: String = "" if e["kind"] == "prop" else String(e.get("cat", ""))
		var band := TBEventBand.new(icon, TBEventBand.tone_of(tone_cat, bad))
		if g != null and not TBTokens.is_hc(): band.paint(TBScenes.for_event(e, g), scene_high(parent, 290.0))
		box.add_child(band); _gap(box, 10)
	h.set_title(title); h.set_sub("%s · %s %d" % [kicker, T.call("turn"), turn] if turn > 0 else kicker)          # the window is named after what happened; its kind and the turn are the small line
	box.add_child(K.para_bz(flavor, 17.0, 1.4)); _gap(box, 12)
	if after != null:
		box.add_child(after); _gap(box, 12)
	var cv := K.vbox(6); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(cv)
	var first: Control = null
	for c in choices:
		var idx: int = int(c[3])
		var row := event_choice(String(c[0]), String(c[1]), c[2], func(): h.close(); on_choose.call(idx))
		cv.add_child(row)
		if first == null: first = row
	if can_defer:
		_gap(box, 6)
		var later := LinkBtn.new(T.call("decide_later"), func(): h.close(); on_defer.call())
		later.autowrap_mode = TextServer.AUTOWRAP_OFF
		K.a11y(later, T.call("decide_later"), "button", T.call("decide_later_d"))
		box.add_child(later)
	if first != null: h.focus_target = first
	return h

# =====================================================================================================================================================
# Game over: hero sheet with the wax stamp, headline, key numbers and the top five standings
# =====================================================================================================================================================
static func game_over(parent: Control, g: TBGame, on_menu: Callable) -> TBPanel.Handle:
	var won: bool = g.winner == g.human_id
	var sub: String = T.call("e_victory", {"a": g.dname(g.winner)}) if won else T.call("e_defeat")
	if won and g.victory_kind != "": sub = "%s — %s" % [T.call("vc_" + g.victory_kind), g.dname(g.winner)]
	elif g.winner != 0 and not won: sub = T.call("e_lost_to", {"a": g.dname(g.winner)})
	var vs: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size
	if TBFrame.bezel and vs.y >= 560.0 and vs.x >= vs.y and K.text_scale < 1.5 and not K.is_phone(parent): return TBFinale.open(parent, g, on_menu)        # B7: the full-screen finale
	var wide: bool = not TBPanel.is_portrait(vs) and vs.x >= 720.0 and K.text_scale < 1.4
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, "", "", {"hero": true, "wide": true, "dismissable": false})
	var host: BoxContainer = BoxContainer.new(); host.vertical = not wide
	host.add_theme_constant_override("separation", 24); host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.body.add_child(host)
	var lcol := K.vbox(10); lcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL; host.add_child(lcol)
	var rcol := K.vbox(6); rcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL; host.add_child(rcol)
	# stamp: the one wax object of this screen (flat plate, no ring)
	var short: bool = vs.y < 480.0
	var stamp := Control.new(); stamp.custom_minimum_size = Vector2(48, 48) if short else Vector2(72, 72); stamp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sp := TBFrame.plate(TBTokens.c("wax"), TBTokens.c("wax_rim"), 6, 1, 0, 0, false, 2)
	stamp.draw.connect(func():
		stamp.draw_style_box(sp, Rect2(Vector2.ZERO, stamp.size))
		TBGlyph.draw(stamp, "trophy" if won else "skull", (stamp.size * 0.5).round(), 28.0 if short else 36.0, TBTokens.c("on_wax")))
	lcol.add_child(stamp)
	var head := K.title(T.call("go_won") if won else T.call("go_lost"), 28 if short else 34, TBTokens.c("brass_ink") if won else TBTokens.c("neg"))
	lcol.add_child(head)
	if not short: lcol.add_child(K.ornament())
	lcol.add_child(TBPanel.para(sub, 15))
	var rows: Array = []
	var army_of := {}
	for p in g.P:
		var o: int = g.controller(p)
		if o > 0: army_of[o] = int(army_of.get(o, 0)) + g.army[p]
	for n in range(1, g.N1):
		if g.alive[n] == 0 or n == g.rebel: continue
		rows.append([g.own_count(n), n, int(army_of.get(n, 0))])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var rank := 0
	for i in rows.size():
		if rows[i][1] == g.human_id: rank = i + 1
	var peak := 0
	for pt in TBStats.series(g, g.human_id, "p"): peak = maxi(peak, int(pt[1]))
	peak = maxi(peak, g.own_count(g.human_id))
	var kn := TBPanel.flow(6)
	kn.add_child(K.chip("%s %d" % [T.call("turn"), g.turn], "hourglass", "neutral"))
	kn.add_child(K.chip("%s %d" % [T.call("go_peak"), peak], "flag", "neutral"))
	kn.add_child(K.chip("%s %d" % [T.call("go_rank"), rank], "trophy", "own"))
	lcol.add_child(kn)
	rcol.add_child(TBPanel.section(T.call("go_final")))
	var shown: Array = rows.slice(0, 5)
	var me_in := false
	for r in shown: if r[1] == g.human_id: me_in = true
	if not me_in:
		for r in rows: if r[1] == g.human_id: shown.append(r)
	for r in shown:
		var rk: int = rows.find(r) + 1
		var is_me: bool = r[1] == g.human_id
		var row := K.hbox(10); row.custom_minimum_size = Vector2(0, 30 if short else 36)
		var rkl := K.num("%d" % rk, 15, K.GOLD2 if is_me else K.DIM); rkl.custom_minimum_size = Vector2(26, 0); row.add_child(rkl)
		row.add_child(TBFlags.chip(g, r[1], 0.7))
		var nm := K.label(g.dname(r[1]), 15, K.GOLD2 if is_me else K.TEXT); nm.add_theme_font_override("font", K.body_b()); nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; nm.custom_minimum_size.x = 40; row.add_child(nm)
		if is_me: row.add_child(K.chip(T.call("you"), "", "own"))
		row.add_child(K.num("%d" % r[0], 15, K.TEXT)); row.add_child(K.glyph_label("swords", K.fmt(float(r[2])), K.DIM, 12))
		rcol.add_child(row)
		rcol.add_child(K.hair())
	# footer: [View final map] hides the sheet and leaves a chip to bring it back; [Main menu] is the primary
	var chip_back: Array = [null]
	var view := K.button(T.call("go_view_map"), func():
		h.root.visible = false
		var b := K.button(T.call("go_show_result"), func():
			h.root.visible = true
			if is_instance_valid(chip_back[0]): (chip_back[0] as Control).queue_free(), true)
		b.set_anchors_preset(Control.PRESET_CENTER_TOP); b.offset_top = float(TBPanel.DRAWER_TOP) + 8.0; b.grow_horizontal = Control.GROW_DIRECTION_BOTH       # below the top bar (m-07)
		parent.add_child(b); chip_back[0] = b)
	var menu := K.button(T.call("main_menu"), func(): h.close(); on_menu.call(), true)
	h.actions(view, menu)
	return h

# =====================================================================================================================================================
# Pass-the-device curtain (hot-seat): opaque, swallows Back, one tap reveals
# =====================================================================================================================================================
static func pass_device(parent: Control, g: TBGame, n: int, on_ready: Callable) -> TBPanel.Handle:
	var seat: int = g.humans().find(n)
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, g.dname(n), "people", {"width": 420, "dismissable": false, "opaque": true, "eyebrow": "%s %d. %s" % [T.call("hot_seat_n"), seat + 1, T.call("hot_pass")]})
	var fl := TBFlags.chip(g, n, 2.4); fl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; h.body.add_child(fl)
	var tl := K.label("%s %d · %s" % [T.call("turn"), g.turn, TBChron.date(g, g.turn)], 15, K.DIM); tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.body.add_child(tl)
	var rb := K.button(T.call("hot_ready"), func(): h.close(); on_ready.call(), true)
	h.actions(null, rb)
	h.focus_target = rb
	return h

