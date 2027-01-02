## The province dossier (b_demo.html dossierBody): a 420 unit panel docked right, three gauges (population, stability, happiness), the buildings as tiles,
## and the ledger. Opened from the tag card's "Dossier" link; a building tile builds it.
class_name TBDossier
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const D = preload("res://src/engine/data.gd")
static var T: Callable = TBI18n.T

## "occupied by X", or while a fortress holds out "besieged by X: n turns"
static func _occ_text(g: TBGame, p: int) -> String:
	if g.siege[p] > 0: return T.call("besieged_by", {"nation": g.dname(g.occupier[p]), "n": g.siege[p]})
	return T.call("occupied_by", {"nation": g.dname(g.occupier[p])})

## `.cap` with the dossier's own size: 9.5 under the gauges
static func _cap(txt: String, px: float, col: Color = Color.TRANSPARENT) -> Control:
	var c := K.caps(txt, 10, col); (c as TBBz.TLabel).px = px; (c as TBBz.TLabel).refit(); return c

class BuildTile extends Control:
	signal pressed
	var built := false
	var building := false
	var label := ""
	var sub := ""
	var icon := ""
	var enabled := true
	var _hover := false
	func _init(ic: String, l: String, s: String, is_built: bool, is_building: bool, ok: bool) -> void:
		icon = ic; label = l; sub = s; built = is_built; building = is_building; enabled = ok
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, 106.0)           # room for a second line of the name
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ok and not built else Control.CURSOR_ARROW
		mouse_entered.connect(func(): _hover = true; queue_redraw()); mouse_exited.connect(func(): _hover = false; queue_redraw())
	func _draw() -> void:
		var ci := get_canvas_item()
		var w := size.x; var h := size.y
		var ht: float = TBLife.follow(self, "hot", _hover and enabled and not built)
		TBBz.draw_well(ci, w, h, TBTokens.BZ_WELL, (TBTokens.BZ_BRASS_EDGE if built else TBTokens.BZ_TRACK_LINE).lerp(TBTokens.c("brass_lt"), ht))
		var col: Color = TBTokens.c("brass_lt") if built else TBTokens.BZ_DIM.lerp(TBTokens.BZ_IVORY, ht)
		if TBTokens.on_paper(): col = TBTokens.c("brass_ink") if built else TBTokens.c("ink_1").lerp(TBTokens.c("ink_0"), ht)
		if not enabled and not built: col = TBTokens.with_a(col, 0.6 if not TBTokens.is_hc() else 0.85)
		TBBz.icon_medal(self, icon, Vector2(w * 0.5, 27.0), 34.0 + 3.0 * ht, ht, not built and not building and not enabled)
		var fc: Font = TBKit.cinzel(700); var fi: Font = TBKit.alegreya(400, true)
		var up: String = label
		var ls: Array = _label_lines(fc, up, w - 10.0)                           # a long name (Uzbek, Russian) breaks onto a second line, or is set smaller: never over the tile's edge
		var y0: float = 8.0 + 9.0 + 34.0 + 4.0 + 11.0
		for k in ls.size():
			var lt: String = ls[k][0]; var lz: float = ls[k][1]
			var lw: float = TBBz.tw(fc, lt, lz, 0.0) - 0.0
			TBBz.text(ci, fc, Vector2((w - lw) * 0.5, y0 + float(k) * (lz + 1.5)), lt, lz, col, 0.0)
		var extra: float = 0.0 if ls.size() < 2 else float(ls[1][1]) + 1.5
		var sw: float = TBBz.tw(fi, sub, 14.0)
		TBBz.text(ci, fi, Vector2((w - sw) * 0.5, 8.0 + 9.0 + 34.0 + 4.0 + 16.0 + 12.0 + extra), sub, 14.0, col)
	## the label in one line when it fits, else in two lines split at the space or hyphen that makes the wider line shortest; still too wide: a smaller size (never under 6.5)
	func _label_lines(fc: Font, up: String, maxw: float) -> Array:
		var sz := 14.0
		if TBBz.tw(fc, up, sz, 0.0) <= maxw: return [[up, sz]]
		var best: Array = []; var bw := 1.0e9
		for i in range(1, up.length() - 1):
			var chr: String = up[i]
			if chr != " " and chr != "-": continue
			var a: String = up.substr(0, i + (1 if chr == "-" else 0)).strip_edges(); var b: String = up.substr(i + 1).strip_edges()
			var m: float = maxf(TBBz.tw(fc, a, sz, 0.0), TBBz.tw(fc, b, sz, 0.0))
			if m < bw: bw = m; best = [a, b]
		if best.is_empty():
			while sz > 9.0 and TBBz.tw(fc, up, sz, 0.0) > maxw: sz -= 0.5
			return [[up, sz]]
		while sz > 9.0 and maxf(TBBz.tw(fc, best[0], sz, 0.0), TBBz.tw(fc, best[1], sz, 0.0)) > maxw: sz -= 0.5
		return [[best[0], sz], [best[1], sz]]
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and enabled and not built and not building:
			pressed.emit(); accept_event()

static func open(parent: Control, g: TBGame, p: int, on_cmd: Callable) -> TBPanel.Handle:
	var me: int = g.human_id
	var o: int = g.owner[p]
	var oname: String = g.dname(o) if o != 0 else T.call("cc_tag_unclaimed")
	var h := TBPanel.open(parent, TBPanel.Kind.PANEL, TBI18n.place(g.pname(p)), "terrain", {"art": TBScenes.of_province(g, p), "w": roundi(420.0 * (1.0 + (K.text_scale - 1.0) * 0.6)), "h": 620, "dock": "right", "sub": "%s · %s" % [T.call("dossier_sub"), oname]})
	var ph: bool = K.is_phone(parent)
	var body: VBoxContainer = h.body
	body.add_theme_constant_override("separation", 0)
	# the three gauges, spread evenly
	var maxpop := 1
	for q in g.P: maxpop = maxi(maxpop, g.pop[q])
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; if K.narrow(): row.add_theme_constant_override("separation", 0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gs := [[T.call("pop_cap"), K.fmt(float(g.pop[p])), float(g.pop[p]) / float(maxpop), TBTokens.c("brass")],
		[T.call("stability"), "%d%%" % g.stab[p], g.stab[p] / 100.0, TBTokens.BZ_GOOD], [T.call("happiness"), "%d%%" % g.happy[p], g.happy[p] / 100.0, TBTokens.c("brass")]]
	for it in gs:
		var cell := VBoxContainer.new(); cell.add_theme_constant_override("separation", 0); cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var gg := K.gauge(25.0 if K.narrow() else (28.0 if ph else 34.0), String(it[1]), "", float(it[2]), it[3]); gg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cell.add_child(gg)
		var cp := _cap(String(it[0]), 11.5 * minf(1.0, 1.5 / K.text_scale) * (0.9 if TBI18n.lang == "ru" else 1.0));      # at 200 % text three captions side by side are wider than the window: they stop growing at 150 %
		cp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cell.add_child(cp)
		row.add_child(cell)
	var rm := MarginContainer.new(); rm.add_theme_constant_override("margin_bottom", 8); rm.add_child(row); body.add_child(rm)
	for wi in TBWonders.of(g, p):                                # a wonder of the world stands here
		var wb := TBBzParts.RowBox.new(10.0, 6.0, func(): TBWonderView.open(parent, g, wi), false); body.add_child(wb)
		var wr := K.hbox(12); wr.mouse_filter = Control.MOUSE_FILTER_IGNORE; wb.add_child(wr)
		var ws := TBWonderView.Row.new(PackedInt32Array([wi]), g.year, 64.0); ws.custom_minimum_size = Vector2(74, 64); ws.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; wr.add_child(ws)
		var wc := K.vbox(0); wc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; wc.size_flags_vertical = Control.SIZE_SHRINK_CENTER; wc.mouse_filter = Control.MOUSE_FILTER_IGNORE; wr.add_child(wc)
		for wl in [[TBWonderView.title(wi), 17, TBTokens.c("ink_0")], [T.call("wd_since", {"y": TBI18n.year(int(TBWonders.LIST[wi][3]))}), 14, K.DIM]]: var wt := TBPanel.para(wl[0], wl[1], wl[2]); wt.mouse_filter = Control.MOUSE_FILTER_IGNORE; wc.add_child(wt)
		TBKit.a11y(wb, TBWonderView.title(wi), "button")
	# buildings
	var bm := MarginContainer.new(); bm.add_theme_constant_override("margin_top", 4); bm.add_theme_constant_override("margin_bottom", 6); bm.add_child(_cap(T.call("dossier_buildings"), 13.2, K.GOLD)); body.add_child(bm)
	var grid := GridContainer.new(); grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 8); grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	var icons := {}                                            # each work is its own thing; the old signs below only where it has none
	for bd in D.BUILDINGS: icons[bd["id"]] = bd["id"]
	var order: Array = []                                      # the demo shows three tiles: what stands here first, then what can be built next (the Build verb lists them all)
	for i in D.BUILDINGS.size():
		if g.bl(p, i + 1) > 0 or g.b_building[p] == i + 1: order.append(i)
	for i in D.BUILDINGS.size():
		if order.size() >= 3: break
		if not order.has(i) and o == me and bool(g.can({"cmd": "build", "p": p, "b": i + 1})["ok"]): order.append(i)
	for i in D.BUILDINGS.size():
		if order.size() >= 3: break
		if not order.has(i): order.append(i)
	for i in order.slice(0, 3):
		var bid: String = String(D.BUILDINGS[i]["id"])
		var is_built: bool = g.bl(p, i + 1) > 0
		var is_busy: bool = g.b_building[p] == i + 1
		var cn: Dictionary = g.can({"cmd": "build", "p": p, "b": i + 1}) if (o == me and not is_built) else {"ok": false}
		var sub: String = (T.call("dossier_built") if g.bl(p, i + 1) <= 1 else "%s %d" % [T.call("dossier_built"), g.bl(p, i + 1)]) if is_built else (("%d" % g.b_turns[p]) if is_busy else T.call("dossier_build"))
		var tile := BuildTile.new(String(icons.get(bid, "build")), T.call("b_" + bid), sub, is_built, is_busy, bool(cn["ok"]))
		var bi: int = i + 1
		tile.pressed.connect(func(): h.close(); on_cmd.call({"cmd": "build", "p": p, "b": bi}))
		grid.add_child(tile)
	# ledger
	var lm := MarginContainer.new(); lm.add_theme_constant_override("margin_top", 14); lm.add_theme_constant_override("margin_bottom", 4); lm.add_child(_cap(T.call("dossier_ledger"), 13.2, K.GOLD)); body.add_child(lm)
	var seen: bool = TBVision.sees(g, p)
	var col := K.vbox(8); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; body.add_child(col)
	var sup: int = g.supply_limit(p); var men: int = g.army[p]; var top: float = maxf(float(maxi(sup, men if seen else 0)) * 1.12, 1.0)
	col.add_child(TBIns.Bar.new("army", T.call("army"), K.fmt(float(men)) if seen else "?", float(men) / top if seen else 0.0, TBIns.red() if seen and men > sup else Color.TRANSPARENT, float(sup) / top))          # the peg is what the land can feed
	if g.owner[p] == me:
		col.add_child(TBIns.Bar.new("recruit", T.call("levy"), "%d / %d" % [g.levy[p], g.levy_cap(p)], float(g.levy[p]) / maxf(1.0, float(g.levy_cap(p))), TBIns.red() if g.levy_drained(p) else Color.TRANSPARENT))
		var ip: Dictionary = TBInvest.progress(g, p)
		var pair := TBRealmScreen._grid(2); col.add_child(pair)
		for it in [["econ", g.econ[p]], ["dev", g.dev[p]]]:                                    # the level, and how far the next one has come
			var gb := TBIns.Bar.new("", T.call(String(it[0])), str(it[1]), float(ip[it[0]])); gb.tooltip_text = "%s: %s" % [T.call("invest_" + String(it[0])), T.call("invest_pct", {"n": int(roundf(float(ip[it[0]]) * 100.0))})]; pair.add_child(gb)
	if g.occupier[p] != 0 and g.siege[p] == 0: col.add_child(TBIns.Bar.new("warn", T.call("resistance"), "%d / 100" % g.unrest[p], g.unrest[p] / 100.0, TBIns.red()))
	var facts: Array = [[T.call("ins_defense"), str(g.defense[p]) if seen else "?", 0, "shield"], [T.call("supply"), K.fmt(float(sup)), -1 if seen and men > sup else 0, "supply"], [T.call("terrain"), T.call("t_" + D.TERRAIN_ID[g.terrain[p]]), 0, "terrain"]]
	if g.owner[p] != me: facts.append_array([[T.call("dev"), str(g.dev[p]), 0, "develop"], [T.call("econ"), str(g.econ[p]), 0, "coins"]])          # your own stand in the bars above, with what they are growing to
	if g.attrition(p) > 0: facts.append([T.call("attrition"), str(g.attrition(p)), -1, "grave"])
	if g.gen[p] != 0: facts.append([T.call("general"), TBGenerals.display_name(g, p), 0, "general"])
	col.add_child(TBIns.Facts.new(facts, 3))
	var rows: Array = []                                                                      # what is under way or wrong here, in words
	if g.owner[p] == me and g.proj_kind[p] != 0: rows.append([T.call("pj_" + TBInvest.project_id(g.proj_kind[p])), T.call("pj_turns_n", {"n": g.proj_left[p]}) if g.proj_left[p] != 1 else T.call("pj_turn_1"), ""])
	if g.owner[p] == me and g.econ[p] > TBInvest.econ_potential(g, p) + 0.01: rows.append([T.call("invest_limit"), T.call("invest_limit_v"), "neg"])
	if g.army[p] > 0 and g.controller(p) == me and g.owner[p] != me:
		var sd := g.supply_depth(p, me)
		rows.append([T.call("supply_line"), ("%d+" if sd >= TBGame.SUPPLY_REACH else "%d") % sd, "neg" if sd >= TBGame.SUPPLY_REACH else ""])
	if g.occupier[p] != 0: rows.append([T.call("cc_occupation"), _occ_text(g, p), "neg"])
	if not rows.is_empty(): col.add_child(K.ledger(rows))
	return h
