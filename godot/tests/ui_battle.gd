extends SceneTree
# The attack bar with its three ways, the commander's window and the enemy's terms, pressed like a player presses them.   args: W H scale lang
var fails := 0
func _ck(c: bool, m: String) -> void:
	if not c: fails += 1; print("FAIL: ", m)
func _all(n: Node, out: Array = []) -> Array:
	for c in n.get_children(): out.append(c); _all(c, out)
	return out
func _wait(k: int) -> void:
	for i in k: await process_frame

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var w := int(a[0]); var h := int(a[1])
	DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	var main: Control = load("res://src/ui/main.tscn").instantiate(); root.add_child(main); await _wait(15)
	main.cfg["text_scale"] = float(a[2]); main.cfg["lang"] = a[3]; main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["fx"] = "off"
	if h < 480: TBHudParts.touch_phys = 44.0
	TBI18n.load_lang(a[3]); main._begin_pick("napoleonic", "normal"); main._start_game(main.g.nat_code.find("france")); TBI18n.load_lang(a[3])
	main.g.pending.clear(); main._clear_overlay(); main._select(-1); main._apply_a11y()
	var g: TBGame = main.g; var me: int = g.human_id; var src := -1; var tgt := -1
	for p in g.owned(me):
		for i in range(g.nb_off[p], g.nb_off[p + 1]):
			var q: int = g.nb[i]
			if src < 0 and g.nb_sea[i] == 0 and g.owner[q] != 0 and g.owner[q] != me and g.owner[q] != g.rebel: src = p; tgt = q
	var foe: int = g.owner[tgt]
	g.set_rel(me, foe, TBData.REL_WAR); g.mp[me] = 30.0; g.gold[me] = 1e6
	g.army[src] = g.au(90.0); g.army[tgt] = g.au(30.0); g.gen[src] = 0; g.defense[tgt] = 0
	main.flow.g = g; main._select(src); main.flow.preview_to(tgt); await _wait(20)
	# ---- three ways on the bar: inside the screen, apart from each other, one chosen
	var plates: Array = _all(main).filter(func(n: Node) -> bool: return n is TBMoveBar.Way and (n as Control).is_visible_in_tree())
	_ck(plates.size() == 3, "three ways to attack (%d)" % plates.size())
	if plates.size() == 3:
		for i in 3:
			var r: Rect2 = plates[i].get_global_rect()
			_ck(main.get_viewport_rect().encloses(r), "way %d is on the screen %s" % [i, r])
			_ck(r.size.y >= (34.0 if h < 480 else 30.0), "way %d is big enough to press (%.0f)" % [i, r.size.y])
			for j in i: _ck(not r.grow(-1.0).intersects(plates[j].get_global_rect()), "ways %d and %d lie apart" % [i, j])
		_ck(plates[0].on and not plates[2].on, "an advance is the first choice")
		plates[2].pressed.emit(); await _wait(4)
		_ck(main.flow.way == TBTactics.RAID and plates[2].on, "a press chooses the raid")
		var d0: int = g.army[tgt]; var m0: float = g.mp[me]
		main.flow.confirm(); await _wait(10)
		_ck(g.controller(tgt) == foe and g.army[tgt] < d0 and is_equal_approx(m0 - g.mp[me], TBTactics.RAID_MP), "the raid is carried out and takes no land")
		_ck(g.tired[src] == 1, "the raiders are tired")
	main._select(src); main.flow.preview_to(tgt); await _wait(6)
	_ck(main.flow.way == TBTactics.STEADY, "the next order starts with an advance again")
	main.flow.set_way(TBTactics.STORM); main.flow.confirm(); await _wait(20)
	_ck(g.controller(tgt) == me, "the storm takes the province")
	main._clear_overlay(); await _wait(4)
	# ---- a commander
	g.army[src] = g.au(90.0); main._select(src); await _wait(4)
	var want: Array = TBGenerals.candidates(g, me)
	main.panel.commander_requested.emit(src); await _wait(10)
	var takes: Array = _all(main._overlay).filter(func(n: Node) -> bool: return n is Button and (n as Control).is_visible_in_tree() and (n as Button).text == TBI18n.T("com_take"))
	_ck(takes.size() == 3, "three men offer themselves (%d)" % takes.size())
	if takes.size() == 3:
		takes[1].pressed.emit(); await _wait(6)
		_ck(TBGenerals.name_idx(g, src) == int(want[1]["name"]) and TBGenerals.trait_of(g, src) == int(want[1]["tr"]), "the second takes command")
	main._clear_overlay(); await _wait(4)
	# ---- the enemy's last offer
	g.turn = 40; var ix: int = foe * g.N1 + me
	g.set_rel(me, foe, TBData.REL_WAR); g.war_turns[ix] = 30; g.war_score[ix] = 80; g.war_score[me * g.N1 + foe] = 0
	for p in g.owned(me).slice(0, 4): if g.capital_of[me] != p: g.occupier[p] = foe
	g.occ_rev += 1; g.log.clear(); g.pending.clear()
	for k in 12: if g.pending.is_empty(): g.turn += 1; TBDiplo.ai_terms(g, foe)
	_ck(not g.pending.is_empty(), "terms are laid down")
	main.show_events(); await _wait(12)
	var words := ""
	for n in _all(main._overlay): for k in n.get_meta_list(): words += str(n.get_meta(k)) + "\n"
	for n in _all(main._overlay): if "accessibility_description" in n: words += str(n.get("accessibility_description")) + "\n"
	_ck(words.contains(TBI18n.T("deal_last")), "the window says that it is the last offer")
	print("UI BATTLE ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails > 0 else 0)
