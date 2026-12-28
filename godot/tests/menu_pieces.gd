extends SceneTree
## The parts of the menus: figures of a save, dates and names in three languages, sentences of the help, real present-day flags, one track with equal cells,
## and dialogs whose buttons keep a readable width at 200 % text (the era list and the footer once collapsed there).
## Usage: -s tests/menu_pieces.gd      prints MENU_PIECES OK
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
func _all(n: Node, out: Array) -> void:
	out.append(n)
	for c in n.get_children(): _all(c, out)
func _wait(n: int) -> void:
	for i in n: await process_frame
func _init() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900)); root.size = Vector2i(1600, 900)
	# dates
	TBI18n.load_lang("en"); _check(TBI18n.year(1804) == "1804 AD" and TBI18n.year(-218) == "218 BC" and TBI18n.year(1804, true) == "1804", "years in English")
	TBI18n.load_lang("ru"); _check(TBI18n.year(1804) == "1804 г." and TBI18n.year(-218) == "218 до н. э.", "years in Russian")
	TBI18n.load_lang("uz"); _check(TBI18n.year(1804) == "1804-yil" and TBI18n.year(-218).ends_with("218"), "years in Uzbek")
	TBI18n.load_lang("en")
	# help text cut into points
	var pts: PackedStringArray = TBMenuCards.sentences("Armies need food. At 1.5 times the limit they starve. Watch the supply lens.")
	_check(pts.size() == 3 and pts[1].contains("1.5"), "a help topic is cut at sentences, not at decimals: %s" % [pts])
	# present-day flags are real pictures
	for code in ["USA", "RUS", "TUR", "UZB", "FRA", "JPN", "BRA"]:
		_check(ResourceLoader.exists("res://assets/flags/modern/%s.png" % code) or ResourceLoader.exists("res://assets/flags/modern/%s.png" % code.to_lower()), "a real flag for " + code)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await _wait(20)
	main.cfg["lang"] = "en"; main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["fx"] = "off"; main.cfg["text_scale"] = 1.0
	main._on_setting_changed("lang"); main._apply_a11y()
	main._begin_pick("napoleonic", "normal")
	var fr: int = main.g.nat_code.find("france")
	main._start_game(fr)
	main.g.pending.clear(); main._clear_overlay(); main._select(-1)
	await _wait(10)
	# what a save says about itself
	TBSave.save(main.g, "5")
	var m: Dictionary = TBSave.meta("5")
	var held := 0
	for p in main.g.owner.size(): if main.g.owner[p] == fr: held += 1
	_check(int(m.get("lands", -1)) == held, "a save knows its provinces: %s, %d" % [m.get("lands"), held])
	_check(m.has("army") and m.has("gold") and TBMenuCards.figures(m).size() == 3, "a save knows its soldiers and gold")
	_check(TBMenuCards.figures({"nation": "France", "turn": 3}).is_empty(), "an old save without figures still makes a card")
	_check(TBMenuCards.flag_of(m) != null, "a save shows the realm's flag")
	# equal cells on one track
	var box := VBoxContainer.new(); box.custom_minimum_size.x = 420; main.add_child(box)
	var seg: Control = TBPanel.seg([["a", "Easy"], ["b", "Normal"], ["c", "Hard"]], "b", func(_v: String): pass); box.add_child(seg)
	await _wait(8)
	var cells: Array = []; _all(seg, cells)
	cells = cells.filter(func(n): return n is TBPanel.SegCell)
	var ws: Array = cells.map(func(c): return (c as Control).size.x)
	_check(cells.size() == 3 and float(ws.max()) - float(ws.min()) <= 1.0, "three choices have equal cells: %s" % [ws])
	box.queue_free()
	# the largest text
	for lang in ["en", "ru", "uz"]:
		main.cfg["lang"] = lang; main.cfg["text_scale"] = 2.0; main._on_setting_changed("lang"); main._apply_a11y(); main._clear_overlay()
		await _wait(6)
		main._open_budget() if main.has_method("_open_budget") else main._open_menu_hub("saves")
		await _wait(12)
		_buttons(main, "a window, " + lang)
		main.show_menu(); await _wait(6); main._open_era_picker(); await _wait(12)
		_buttons(main, "era list, " + lang)
		var rows: Array = []; _all(main._overlay, rows)
		rows = rows.filter(func(n): return n is TBMenuParts.EraRow and (n as Control).is_visible_in_tree())
		var seen := 0
		for r in rows:
			var sc: Node = r
			while sc != null and not (sc is ScrollContainer): sc = sc.get_parent()
			if sc != null and (sc as Control).get_global_rect().intersects((r as Control).get_global_rect()) and (sc as Control).size.y > 200.0: seen += 1
		_check(rows.size() == TBNewGame.ERAS.size() and seen >= 5, "the era list can be seen at 200 %% text, %s: %d of %d" % [lang, seen, rows.size()])
		main._clear_overlay()
		main._begin_pick("napoleonic", "normal"); main._start_game(main.g.nat_code.find("france")); main.g.pending.clear(); main._clear_overlay(); await _wait(6)
	print("MENU_PIECES OK" if fails == 0 else "MENU_PIECES FAILED %d" % fails)
	quit(0 if fails == 0 else 1)
func _buttons(main: Control, where: String) -> void:
	var l: Array = []; _all(main._overlay, l); _all(main.panel, l)
	for b in l:
		if b is TBBz.Btn and (b as Control).is_visible_in_tree() and (b as Button).text != "":
			_check((b as Control).size.y < (b as Control).size.x * 1.6, "%s: the button '%s' is a strip %s" % [where, b.text, (b as Control).size])
