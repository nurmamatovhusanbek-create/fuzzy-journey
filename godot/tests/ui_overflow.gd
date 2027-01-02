extends SceneTree
## Overflow audit: opens every screen and lists labels / buttons that are wider than the room they were given and children that stick
## out of their panel. Usage: -- <w> <h> <text_scale> <lang>
var _bad := []
func _walk(n: Node, tag: String) -> void:
	if n is Control and (n as Control).is_visible_in_tree():
		var c := n as Control
		if c is Label and c.size.x > 1.0 and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and (c as Label).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
			var need: float = c.get_minimum_size().x
			if need > c.size.x + 1.5 and not c.clip_contents: _bad.append("%s label overflows %.0f > %.0f: '%s' (%s)" % [tag, need, c.size.x, (c as Label).text.left(40), c.get_path()])
		elif c is Button and c.size.x > 1.0 and not c.clip_contents and not (c as Button).clip_text:
			var need2: float = c.get_minimum_size().x
			if need2 > c.size.x + 1.5: _bad.append("%s button overflows %.0f > %.0f: '%s' (%s)" % [tag, need2, c.size.x, (c as Button).text.left(30), c.get_path()])
		# a word wider than its wrapping box is broken in the middle (or squeezed): the label / button needs room for its longest word
		if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF and c.size.x > 1.0 and (c as Label).text != "":
			var lf: Font = c.get_theme_font("font"); var ls: int = c.get_theme_font_size("font_size")
			for wd in (c as Label).text.split(" ", false):
				var ww: float = lf.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, ls).x
				if ww > c.size.x + 1.0: _bad.append("%s word broken (%.0f > %.0f): '%s' in '%s' (%s)" % [tag, ww, c.size.x, wd, (c as Label).text.left(30), c.get_path()]); break
		elif c is Button and (c as Button).autowrap_mode != TextServer.AUTOWRAP_OFF and c.size.x > 1.0 and (c as Button).text != "":
			var bf: Font = c.get_theme_font("font"); var bs: int = c.get_theme_font_size("font_size")
			var sbn: StyleBox = c.get_theme_stylebox("normal")
			var room: float = c.size.x - (sbn.get_margin(SIDE_LEFT) + sbn.get_margin(SIDE_RIGHT) if sbn != null else 0.0)
			for wd2 in (c as Button).text.split(" ", false):
				var bw: float = bf.get_string_size(wd2, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x
				if room > 8.0 and bw > room + 1.0: _bad.append("%s button word broken (%.0f > %.0f): '%s' in '%s' (%s)" % [tag, bw, room, wd2, (c as Button).text.left(30), c.get_path()]); break
		# in a row, a line of text that sits at the top of a box taller than itself stands higher than what is beside it
		if c is Label and c.get_parent() is HBoxContainer and (c as Label).vertical_alignment == VERTICAL_ALIGNMENT_TOP and (c as Label).text != "" and (c as Label).get_line_count() > 0:
			var lh: float = c.get_theme_font("font").get_height(c.get_theme_font_size("font_size")) * (c as Label).get_line_count() + float(c.get_theme_constant("line_spacing") * ((c as Label).get_line_count() - 1))
			if c is TBBz.TLabel and not (c as TBBz.TLabel)._native: lh = (c as TBBz.TLabel).line_h()          # draws its own line: the theme's font size is only a stand-in
			if c.size.y > lh + 5.0 and c.get_parent().get_child_count() > 1: _bad.append("%s text not in the middle of its row (%.0f in %.0f): '%s' (%s)" % [tag, lh, c.size.y, (c as Label).text.left(30), c.get_path()])
		var par := c.get_parent()
		if par is Control and not (par is ScrollContainer) and not (par is Container) and c.size.x > 4.0:
			var pr := Rect2(Vector2.ZERO, (par as Control).size)
			if pr.size.x > 0.0 and c.position.x > -5000.0 and (c.position.x < -2.0 or c.position.x + c.size.x > pr.size.x + 2.0) and not (par as Control).clip_contents and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and not c.has_meta("side") and not (c is TBMapView):             # (a window's resize handles are centred on its corner on purpose)
				_bad.append("%s sticks out of its parent: %s (%.0f..%.0f in %.0f) widest: %s" % [tag, c.get_path(), c.position.x, c.position.x + c.size.x, pr.size.x, _widest(c)])
	for k in n.get_children(): _walk(k, tag)


## the rectangle (global coordinates) that a label's text really occupies: its own width when it does not wrap, placed by the alignment
func _text_rect(c: Label) -> Rect2:
	var f: Font = c.get_theme_font("font"); var fs: int = c.get_theme_font_size("font_size")
	var gr := c.get_global_rect()
	var w: float; var hgt: float
	if c.autowrap_mode != TextServer.AUTOWRAP_OFF:
		w = gr.size.x; hgt = f.get_multiline_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, gr.size.x, fs).y
	else:
		var sz: Vector2 = f.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs); w = minf(sz.x, gr.size.x); hgt = sz.y
	var x: float = gr.position.x
	if c.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: x += (gr.size.x - w) * 0.5
	elif c.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: x += gr.size.x - w
	var y: float = gr.position.y
	if c.vertical_alignment == VERTICAL_ALIGNMENT_CENTER: y += (gr.size.y - hgt) * 0.5
	elif c.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM: y += gr.size.y - hgt
	return Rect2(x, y, w, hgt)

func _visible_part(c: Control, r: Rect2) -> Rect2:
	var cur: Node = c.get_parent()
	while cur != null:
		if cur is ScrollContainer: r = r.intersection((cur as Control).get_global_rect())
		elif cur is Control and (cur as Control).clip_contents: r = r.intersection((cur as Control).get_global_rect())
		cur = cur.get_parent()
	return r

func _labels(n: Node, acc: Array) -> void:
	if n is Label and (n as Label).is_visible_in_tree() and (n as Label).text.strip_edges() != "" and (n as Label).modulate.a > 0.2 and (n as Label).self_modulate.a > 0.2:
		acc.append(n)
	for k in n.get_children(): _labels(k, acc)

## two labels whose text lies on top of each other (not nested, both on screen): wrong spacing / a misplaced item
func _overlaps(root_n: Node, tag: String) -> void:
	var ls: Array = []
	_labels(root_n, ls)
	var rects: Array = []
	for l in ls:
		var tr: Rect2 = _visible_part(l, _text_rect(l))
		rects.append(tr)
	for i in ls.size():
		var ri: Rect2 = rects[i]
		if ri.size.x < 4.0 or ri.size.y < 4.0: continue
		for j in range(i + 1, ls.size()):
			var rj: Rect2 = rects[j]
			if rj.size.x < 4.0 or rj.size.y < 4.0: continue
			if ls[i].is_ancestor_of(ls[j]) or ls[j].is_ancestor_of(ls[i]): continue
			var ov: Rect2 = ri.intersection(rj)
			if ov.size.x <= 1.5 or ov.size.y <= 2.0: continue
			if ov.get_area() > 0.2 * minf(ri.get_area(), rj.get_area()):
				_bad.append("%s text overlaps text: '%s' x '%s' (%.0f x %.0f px)" % [tag, (ls[i] as Label).text.left(24), (ls[j] as Label).text.left(24), ov.size.x, ov.size.y])

## every scroll area of the open windows turned to its end: the lower half of a long page is looked at too
func _scroll_end(n: Node) -> void:
	for i in 8: await process_frame
	var st: Array = [n]
	while not st.is_empty():
		var c: Node = st.pop_back()
		if c is ScrollContainer and (c as ScrollContainer).is_visible_in_tree() and (c as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED: (c as ScrollContainer).scroll_vertical = 100000
		st.append_array(c.get_children())

func _widest(c: Control) -> String:
	var best: Control = c
	var guard := 0
	while guard < 40:
		guard += 1
		var nxt: Control = null; var nw := 0.0
		for k in best.get_children():
			if k is Control and (k as Control).visible:
				var kw: float = (k as Control).get_combined_minimum_size().x
				if kw > nw: nw = kw; nxt = k
		if nxt == null or nw < best.get_combined_minimum_size().x * 0.6: break
		best = nxt
	var t := ""
	if best is Label: t = (best as Label).text.left(30)
	elif best is Button: t = (best as Button).text.left(30)
	return "%s '%s' min %.0f" % [best.get_class(), t, best.get_combined_minimum_size().x]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var w := int(a[0]); var h := int(a[1]); var sc := float(a[2]); var lang := a[3]
	DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	TBI18n.load_lang(lang)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 20: await process_frame
	main.cfg["text_scale"] = sc; main.cfg["lang"] = lang; main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true
	if OS.get_environment("TB_PERF") != "": main.cfg["perf"] = true                                                          # tests: the performance line on
	if OS.get_environment("HC") != "": main.cfg["hc"] = OS.get_environment("HC"); main._on_setting_changed("hc")                # HC=dark or HC=light: the high-contrast skins
	main._on_setting_changed("lang")                                              # main._ready read the language from the saved settings (en): apply the one under test
	assert(TBI18n.lang == lang)
	main._begin_pick("napoleonic", "normal")
	var fr: int = main.g.nat_code.find("france")
	main._start_game(fr)
	var g: TBGame = main.g
	g.pending.clear(); main._clear_overlay(); main._select(-1)
	main._apply_a11y()
	for i in 20: await process_frame
	var sp: int = g.nat_code.find("spain"); var au: int = g.nat_code.find("austrian_empire")
	var tests := {
		"hud": func(): main._select(-1),
		"inspect": func(): main._select(g.capital_of[fr]),
		"nations_self": func(): main._open_nations(fr),
		"nations_foreign": func(): main._open_nations(sp),
		"nations_war": func(): g.set_rel(fr, au, TBData.REL_WAR); main._open_nations(au),
		"budget": func(): main._open_budget(),
		"decisions": func(): main._open_decisions(),
		"council": func(): main._open_council(),
		"goals": func(): main._open_council("goals"),
		"goals_deeds": func(): main._open_goals("hist"),
		"goals_win": func(): main._open_goals("win"),
		"goals_chosen": func(): TBGlory.pick(g, fr, 0); main.hud.refresh(); main._open_goals("now"),
		"goals_age": func(): g.glory[fr]["ren"] = 90; main.hud.refresh(); main._open_goals("now"),
		"goals_wonders": func(): g.glory[fr]["wk"] = 1; main._open_goals("now"); _scroll_end.call_deferred(main),
		"award_deed": func(): main._cheers[fr] = [{"kind": "deed", "a": fr, "id": "forty_centuries", "r": 25, "fresh": true}]; main._cheer(),
		"award_ambition": func(): TBGlory.pick(g, fr, 0); main._cheers[fr] = [{"kind": "amb", "a": fr, "ok": 1, "r": 18, "amb": TBGlory._short(g.glory[fr]["cur"])}]; main._cheer(),
		"award_age": func(): main._cheer_h = TBLaurels.card(main._overlay, g, {"kind": "golden", "id": "order"}, Callable()),
		"award_wonder": func():                                                                                      # two more wonders lent to France while the card is made
			var spot := TBWonders.places(g.world); var was := {}
			for wi in TBWonders.standing(g.year):
				if TBWonders.id_of(wi) in ["pisa", "colosseum"]: was[spot[wi]] = g.owner[spot[wi]]; g.owner[spot[wi]] = fr
			main._cheer_h = TBLaurels.card(main._overlay, g, {"kind": "wonder", "a": fr, "k": 1, "have": 3, "r": 20}, Callable())
			for q in was: g.owner[q] = was[q]
			,
		"wonder": func(): main._open_wonder(TBWonders.index_of("artemis")),
		"wonder_long": func(): main._open_wonder(TBWonders.index_of("notredame")),
		"hall_medals": func(): TBHall.mem = {"page": "medals", "era": "", "deed": ""}; main._open_menu_hub("honours"),
		"hall_deeds": func(): TBHall.mem = {"page": "deeds", "era": "ancient", "deed": "wonders"}; main._open_menu_hub("honours"),
		"hall_records": func(): TBHall.mem = {"page": "records", "era": "", "deed": ""}; main.cfg["records"] = {"lands": {"v": 84, "n": "france", "e": "napoleonic", "y": 1822}, "renown": {"v": 120, "n": "rome", "e": "ancient", "y": -44}}; main._open_menu_hub("honours"),
		"hall_hidden": func(): main.cfg["honours"] = {"wonders_1": "1800"}; TBHall.mem = {"page": "medals", "era": "", "deed": ""}; main._open_menu_hub("honours"); _scroll_end.call_deferred(main),
		"history": func(): main.hud.path_pressed.emit(),
		"annals": func(): main._open_annals(),
		"menu": func(): main._open_menu_hub(""),
		"settings": func(): main._open_menu_hub("settings"),
		"event": func(): TBModals.event_prompt(main._overlay, {"kind": "rand", "id": "golden_age", "count": 2, "uid": 1, "cat": "culture"}, func(c): pass, g),
		"prop": func(): TBModals.event_prompt(main._overlay, {"kind": "prop", "id": "nap", "from": sp, "count": 2, "uid": 2, "p": g.capital_of[sp]}, func(c): pass, g),
	}
	# scheduled history events carry their own text per language: the longest flavour, title and choice labels of every era, in the language under test
	var lg: String = TBI18n.lang
	var best := {"flavor": [0, {}], "title": [0, {}], "label": [0, {}]}
	for era_id in ["ancient", "roman", "medieval", "mongol", "timurid", "discovery", "gunpowder", "napoleonic", "victorian", "ww1", "ww2", "coldwar", "modern"]:
		for e in TBEvents.scheduled_for(era_id):
			var ch: Array = e.get("choices", [])
			var ll := 0
			for c in ch: ll = maxi(ll, String(c["label"].get(lg, c["label"].get("en", ""))).length())
			for pair in [["flavor", String(e["flavor"].get(lg, e["flavor"].get("en", ""))).length()], ["title", String(e["title"].get(lg, e["title"].get("en", ""))).length()], ["label", ll]]:
				if int(pair[1]) > int((best[pair[0]] as Array)[0]) and (pair[0] != "label" or ch.size() > 0): best[pair[0]] = [int(pair[1]), e]
	for kind in ["flavor", "title", "label"]:
		var ev: Dictionary = (best[kind] as Array)[1]
		if ev.is_empty(): continue
		var ch2: Array = ev.get("choices", [])
		var pend := {"kind": "sched", "id": ev["id"], "uid": 3, "n": fr, "icon": ev.get("icon", "flag"), "title": ev["title"], "flavor": ev["flavor"], "count": maxi(1, ch2.size()),
			"labels": ch2.map(func(c): return c.get("label", {})), "fx": ch2.map(func(c): return c.get("effects", [])), "world": String(ev.get("scope", "world")) == "world"}
		tests["sched_" + kind] = func(): TBModals.event_prompt(main._overlay, pend, func(c): pass, g)
	tests["dossier"] = func(): main._open_dossier(g.capital_of[fr])
	# the rest of the windows: the realm page and its parts, war and peace, the host, saves, help, honours, the small cards on the map
	var nocmd := func(_c = null) -> void: pass
	tests["realm"] = func(): main._open_realm_page()
	tests["realm_end"] = func(): main._open_realm_page(); _scroll_end.call_deferred(main)
	# the ledger with sixty turns behind it, in three parts
	var past := func() -> void:
		if g.stats.size() > 5: return
		g.stats.clear(); TBStats.record(g); var one: Dictionary = {}
		if g.stats.is_empty(): g.turn = 2; TBStats.record(g); g.turn = 1
		one = g.stats[0]; g.stats.clear()
		for i in 31:
			var s2: Dictionary = one.duplicate(true); s2["t"] = i * 2; s2["y"] = 1804 + i
			for key in ["p", "a", "g", "k"]:
				for j in s2["n"].size(): s2[key][j] = s2[key][j] * (0.45 + 0.018 * i * (1.0 + 0.5 * sin(j * 2.0)) + 0.06 * sin(i * 0.7 + j))
			g.stats.append(s2)
	var led := func(at: float) -> void:
		past.call(); var hd: Object = TBRealmScreen.open(main._overlay, g, {"tab": "led"})
		for i in 8: await process_frame
		for sc2 in hd.root.find_children("*", "ScrollContainer", true, false): sc2.scroll_vertical = int(at)
	tests["ledger"] = func(): led.call(0.0)
	tests["ledger_mid"] = func(): led.call(620.0)
	tests["ledger_end"] = func(): led.call(100000.0)
	tests["ultimatum"] = func(): TBModals.event_prompt(main._overlay, {"kind": "prop", "id": "ultimatum", "from": sp, "count": 2, "uid": 4, "p": g.capital_of[fr]}, func(c): pass, g)
	tests["terms_end"] = func(): g.set_rel(fr, au, TBData.REL_WAR); main._open_terms(au); _scroll_end.call_deferred(main)
	tests["budget_end"] = func(): main._open_budget(); _scroll_end.call_deferred(main)
	tests["decisions_end"] = func(): main._open_decisions(); _scroll_end.call_deferred(main)
	tests["nations_end"] = func(): main._open_nations(sp); _scroll_end.call_deferred(main)
	tests["settings_end"] = func(): main._open_menu_hub("settings"); _scroll_end.call_deferred(main)
	tests["howto"] = func(): main._open_menu_hub("howto")
	tests["honours"] = func(): main._open_menu_hub("honours")
	tests["gear"] = func(): main._open_game_menu()
	tests["outliner"] = func(): main.hud.outliner_pressed.emit()
	tests["host"] = func(): main.hud.host_pressed.emit()
	tests["call"] = func(): g.set_rel(fr, au, TBData.REL_WAR); TBCallSheet.open(main._overlay, g, au, nocmd)
	tests["terms"] = func(): g.set_rel(fr, au, TBData.REL_WAR); main._open_terms(au)
	tests["offer_deal"] = func():                                                        # another player's terms of peace: everything a yes would cost
		var lost: Array = []
		for p in g.owned(fr): if g.capital[p] == 0 and lost.size() < 5: lost.append(p)
		TBModals.event_prompt(main._overlay, {"kind": "prop", "id": "deal", "from": au, "n": fr, "count": 2, "uid": 9, "gold": 48250, "deal": {"cmd": "peaceDeal", "n": au, "t": fr, "provs": lost, "gold": 1, "vassal": 1, "disarm": 1}}, func(c): pass, g)
	tests["offer_access"] = func(): TBModals.event_prompt(main._overlay, {"kind": "prop", "id": "access", "from": sp, "n": fr, "count": 2, "uid": 10, "deal": {"cmd": "access", "n": sp, "t": fr, "turns": 12}}, func(c): pass, g)
	tests["terms_human"] = func(): g.set_rel(fr, au, TBData.REL_WAR); g.add_human(au); main._open_terms(au)
	tests["war_liege"] = func(): g.set_rel(fr, sp, TBData.REL_PEACE); g.overlord[sp] = au; g.set_rel(fr, au, TBData.REL_PEACE); TBModals.war_confirm(main._overlay, g, sp, func(): pass)
	tests["terms_held"] = func():                                                        # a war being won: land held, gold to take, a score to spend
		var en0 := au; g.set_rel(fr, en0, TBData.REL_WAR)
		var ol0: Array = g.owned(en0)
		for i in mini(5, ol0.size()): g.occupier[ol0[i]] = fr; g.siege[ol0[i]] = 0
		g.occ_rev += 1; g.war_score[fr * g.N1 + en0] = 48; g.war_turns[fr * g.N1 + en0] = 9; g.exh[en0] = 30.0; g.gold[en0] = 900000.0
		main._open_terms(en0)
		if main._peace_flip.is_valid(): main._peace_flip.call(int(TBPeace.offers(g, fr, en0)[1]["p"])); main._peace_flip.call(int(TBPeace.offers(g, fr, en0)[2]["p"]))
	tests["war_confirm"] = func(): TBModals.war_confirm(main._overlay, g, sp, func(): pass)
	tests["access"] = func(): TBModals.access_picker(main._overlay, g, sp, nocmd)
	tests["battle"] = func(): TBModals.battle_report(main._overlay, {"win": true, "name": "Vienna", "my_loss": 800, "foe_loss": 2100, "claimed": true, "left": 3200, "my0": 4000, "foe0": 2100, "g": g, "me_n": fr, "foe_n": au})
	tests["confirm"] = func(): TBPanel.confirm(main._overlay, TBI18n.T("confirm_break_t", {"a": g.dname(sp)}), TBI18n.T("confirm_break_b"), TBI18n.T("break_pact"), func(): pass, true, "warning")
	tests["mp_soon"] = func(): main._multiplayer_entry()
	tests["tutorial"] = func(): TBModals.tutorial(main._overlay, func(): pass)
	tests["briefing"] = func(): TBModals.briefing(main._overlay, g, func(): pass)
	tests["comfort"] = func(): TBMenuHub.comfort(main._overlay, main.cfg, nocmd)
	tests["pass_device"] = func(): TBModals.pass_device(main._overlay, g, fr, func(): pass)
	tests["plate"] = func(): main._open_country_plate(sp)
	tests["amount"] = func(): main._close_country_plate(); main._open_amount("recruit", g.capital_of[fr])
	tests["foreign"] = func(): main._close_amount(); main._select(g.capital_of[sp])
	tests["game_over"] = func(): main._select(-1); g.winner = fr; g.victory_kind = "conquest"; TBModals.game_over(main._overlay, g, func(): pass)
	tests["title"] = func(): g.winner = 0; main.show_menu()
	tests["era"] = func(): main.show_menu(); main._open_era_picker()                  # the real route: the title first (it decides the era picker's layout)
	tests["pick"] = func(): main._clear_overlay(); main._begin_pick("napoleonic", "normal"); main._pick_flow.select_nation(fr, false)
	var only: PackedStringArray = OS.get_environment("ONLY").split(",", false)                    # ONLY=realm,terms: just these screens
	for k in tests:
		if not only.is_empty() and not only.has(k): continue
		main._clear_overlay(); main._select(-1)
		g.set_rel(fr, au, TBData.REL_PEACE)
		(tests[k] as Callable).call()
		for i in 14: await process_frame
		_walk(main, "%s@%dx%d s%.2f %s" % [k, w, h, sc, lang])
		_overlaps(main, "%s@%dx%d s%.2f %s" % [k, w, h, sc, lang])
		if a.size() > 4: root.get_viewport().get_texture().get_image().save_png("%s/%s_%dx%d.png" % [a[4], k, w, h])      # optional 5th argument: a folder for a picture of every screen
	var seen := {}
	for b in _bad:
		var key: String = String(b).substr(String(b).find(" ") + 1)
		if seen.has(key): continue
		seen[key] = true
		print("OVERFLOW ", b)
	print("OVERFLOW_AUDIT %d findings %dx%d s%.2f %s" % [seen.size(), w, h, sc, lang])
	quit(0)
