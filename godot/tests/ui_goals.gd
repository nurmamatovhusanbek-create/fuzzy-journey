## The goals on the screen: the plate on the map, the Goals window, the ceremony of an achievement, the medal notes, the Hall, the way from a deed into a game. Usage: xvfb-run godot -s tests/ui_goals.gd
extends SceneTree
var failed := 0
func ok(c: bool, what: String) -> void:
	if not c: failed += 1; print("FAIL ", what)
func wait(k: int) -> void: for i in k: await process_frame
func all(n: Node, out: Array = []) -> Array:
	for c in n.get_children(): out.append(c); all(c, out)
	return out
func _init() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720)); root.size = Vector2i(1280, 720)
	var main: Control = load("res://src/ui/main.tscn").instantiate(); root.add_child(main)
	await process_frame
	for k in ["honours", "deeds", "tally", "records"]: main.cfg.erase(k)
	main.cfg["tutorial"] = true; main.cfg["seal_seen"] = true; main.cfg["fx"] = "light"; main.cfg["lang"] = "en"; TBI18n.load_lang("en"); main._apply_a11y()
	main._play_deed("napoleonic", ["nobody", "france"]); await wait(3)
	ok(main.mode == "pick" and main._pick_flow != null and main._pick_flow.sel == main.g.nat_code.find("france"), "a deed opens its age with its nation laid out")
	main._start_game(main.g.nat_code.find("france")); await wait(90); main._clear_overlay(); await wait(4)
	var g: TBGame = main.g; var me := g.human_id; var t: TBGoalTracker = main.hud.goal
	# ---- the plate
	ok(t.visible and t.a.visible and t.b.visible and t.a.head == TBI18n.T.call("gl_hud_pick"), "the plate asks for an ambition and names a deed")
	ok(t.a.size.x <= t.size.x and t.b.get_rect().end.y <= t.size.y, "the rows lie inside the plate")
	t.a.pressed.emit(); await wait(4)
	ok(TBPanel.any_open(main._overlay) and t.covered and t.a.mouse_filter == Control.MOUSE_FILTER_IGNORE, "pressed, it opens the window and gives way to it")
	# ---- the window: choose
	ok(main._on_command({"cmd": "ambition", "i": 1}) != null or true, "")
	await wait(4)
	ok(not (TBGlory.of(g, me)["cur"] as Dictionary).is_empty(), "the choice is taken")
	for tab in ["hist", "win", "now"]: main._clear_overlay(); main._open_goals(tab); await wait(3); ok(TBPanel.top(main._overlay).body.get_child_count() == 2 and TBPanel.top(main._overlay).body.get_child(1).get_child_count() > 1, "page " + tab)
	main._clear_overlay(); await wait(4)
	ok(not t.covered and t.a.f >= 0.0 and t.a.head != TBI18n.T.call("gl_hud_pick"), "the plate shows the ambition")
	# ---- achieved: the card, the book, the order before events
	g.log.append({"kind": "deed", "turn": g.turn, "a": me, "id": "austerlitz", "r": 25}); g.log.append({"kind": "deed", "turn": g.turn, "a": me, "id": "jenner", "r": 10}); main._flush_log()
	ok(TBHonours.deed_count(main.cfg) == 2, "the deeds are in the book")
	main.show_events(); await wait(4)
	ok(main._cheer_h != null and main._cheer_h.is_open(), "a card for the greater deed")
	ok(main._laurels.held and main._laurels.cur == null, "the medal notes wait behind it")
	var n1: int = main._cheers[me].size()
	ok(n1 == 0 and main._laurels.queue.any(func(q): return q[2] == TBI18n.T.call("gl_deed")), "the second deed of the turn is a medal note, not a second card")
	TBPanel.pop(main._overlay); await wait(6)
	ok(not main._cheer_h.is_open(), "Back closes a card as well")
	main._clear_overlay(); await wait(8)
	ok(not main._laurels.held, "and the notes are let go")
	main._medal_notes(PackedStringArray(["first_blood"])); await wait(4)
	ok(main._laurels.cur != null, "a medal note comes down")
	main._flush_log(); ok(TBHonours.deed_count(main.cfg) == 2, "nothing counts twice")
	g.log.append({"kind": "deed", "turn": g.turn, "a": me + 1, "id": "austerlitz", "r": 25}); main._flush_log(); ok((main._cheers.get(me + 1, []) as Array).is_empty(), "no ceremony for a computer nation")
	# ---- a turn is counted once
	var tn: int = TBHonours.tally(main.cfg, "turns"); g.turn += 1; main._flush_log(); main._flush_log()
	ok(TBHonours.tally(main.cfg, "turns") == tn + 1, "a finished turn counts once")
	# ---- the Hall
	for pg in ["medals", "deeds", "records"]:
		TBHall.mem = {"page": pg, "era": "timurid", "deed": "ulugh_beg"}; main._clear_overlay(); main._open_menu_hub("honours"); await wait(4)
		var h := TBPanel.top(main._overlay); ok(h != null and h.body.get_child(2).get_child_count() >= 1, "the Hall: " + pg)
		ok(all(h.root).filter(func(c): return c is Button and c.text == TBI18n.T.call("hall_play")).is_empty(), "no way out of a running game")
	main.show_front(); await wait(4)
	TBHall.mem = {"page": "deeds", "era": "timurid", "deed": "ulugh_beg"}; main._open_menu_hub("honours"); await wait(4)
	var go: Array = all(TBPanel.top(main._overlay).root).filter(func(c): return c is Button and c.text == TBI18n.T.call("hall_play"))
	ok(go.size() == 1, "Play this")
	if go.size() == 1:
		(go[0] as Button).pressed.emit(); await wait(6)
		ok(main.mode == "pick" and main.g.era_id == "timurid" and main._pick_flow.sel > 0, "leads into the age")
	ok(not TBHall.today(main.cfg).is_empty(), "a deed for today")
	# ---- every deed has a picture that is there
	for d in TBDeeds.LIST:
		var k := TBDeedPics.key(d, null); ok(TBScenes.gallery().has(k) and FileAccess.file_exists("res://data/art/%s.pic" % k), "picture of " + String(d["id"]))
	# ---- the wonders of the world: on the map, on the card, in their window; the hidden task
	main.show_front(); main._begin_pick("napoleonic", "normal"); main._start_game(main.g.nat_code.find("france")); await wait(20); main._clear_overlay(); main._dismiss_map_info(); g = main.g; me = g.human_id; main._cheers.clear(); g.pending.clear()
	var m: TBMapView = main.map; var wl: TBMapWonders = m.wonders; TBMapWonders.atlas(true);
	var nd: int = TBWonders.index_of("notredame"); var paris: int = TBWonders.places(g.world)[nd]
	m.fly_to(2.35, 48.85, 11.0); await wait(90)
	ok(m.lenses.mode == "political" and wl._shown.any(func(s2): return s2[0] == nd), "Notre-Dame stands on the political map")
	ok(m.towns.rects.is_empty(), "no town, fort or farm does")
	var dr: int = TBMapWonders.draws; await wait(20); ok(TBMapWonders.draws == dr, "a still map draws no wonder again")
	m.set_lens("buildings"); await wait(30); ok(not m.towns.rects.is_empty() and not wl._shown.is_empty(), "the map of buildings shows both")
	m.set_lens("economic"); await wait(30); ok(m.towns.rects.is_empty() and wl._shown.is_empty(), "other maps show neither")
	m.set_lens("political"); m.fly_to(2.35, 48.85, 1.0); await wait(90); ok(wl._shown.is_empty() and wl.low.is_empty(), "and none from far away")
	m.fly_to(2.35, 48.85, 11.0); await wait(90); main._select(paris); await wait(20)
	ok(main.card.visible and main.card._wd.has(nd) and main.card._wd_r.size() == main.card._wd.size(), "the card of its province names it")
	main.card.wonder_requested.emit(nd); await wait(4); var wh := TBPanel.top(main._overlay)
	var says := func(h3: TBPanel.Handle, t3: String) -> bool: return all(h3.root).any(func(c): return c is Label and c.text == t3)
	ok(wh != null and says.call(wh, TBWonderView.title(nd)) and says.call(wh, TBI18n.T.call("wd_hint")), "its window, with the mark on the stone")
	main._clear_overlay(); main._open_goals("now"); await wait(4); ok(not says.call(TBPanel.top(main._overlay), TBI18n.T.call("wd_task")), "the Goals say nothing of a task"); main._clear_overlay()
	main._open_menu_hub("honours"); TBHall.mem = {"page": "medals", "era": "", "deed": ""}; main._clear_overlay(); main._open_menu_hub("honours"); await wait(4); ok(not all(TBPanel.top(main._overlay).root).any(func(c): return c is Label and c.text.begins_with(TBI18n.T.call("hset_hidden"))), "nor does the Hall"); main._clear_overlay()
	for q in ["colosseum", "pisa"]: var qp: int = TBWonders.places(g.world)[TBWonders.index_of(q)]; g.owner[qp] = me; g.occupier[qp] = 0
	TBWonders.tick(g, me, TBGlory.of(g, me)); main._flush_log(); main.show_events(); await wait(4)
	ok(main._cheer_h != null and main._cheer_h.is_open() and says.call(main._cheer_h, TBI18n.T.call("wd_step_1")), "three: the task comes to light with a card")
	ok(TBHonours.has(main.cfg, "wonders_1"), "and a medal"); main._clear_overlay(); await wait(4)
	main._open_goals("now"); await wait(4); var gh := TBPanel.top(main._overlay); ok(says.call(gh, TBI18n.T.call("wd_task")), "from now on it is in the Goals")
	var tl: Array = all(gh.root).filter(func(c): return c is TBWonderView.Tile); ok(tl.size() == TBWonders.standing(g.year).size() and tl[0].mine and tl[2].mine and not tl[3].mine, "every wonder that stands, yours first")
	(tl[3] as Button).pressed.emit(); await wait(4); ok(says.call(TBPanel.top(main._overlay), TBWonderView.title(tl[3].i)), "a tile opens its wonder"); main._clear_overlay()
	main._open_menu_hub("honours"); await wait(4); ok(all(TBPanel.top(main._overlay).root).any(func(c): return c is Label and c.text.begins_with(TBI18n.T.call("hset_hidden"))), "the Hall has its cabinet"); main._clear_overlay()
	# ---- around one screen nobody's book is written
	main.g = null; main._begin_pick("napoleonic", "normal"); main._hot_n = 2; main._hot_list = PackedInt32Array([main.g.nat_code.find("france"), main.g.nat_code.find("prussia")]); main._start_game(main._hot_list[0]); await wait(4)
	var dc: int = TBHonours.deed_count(main.cfg); g = main.g; g.log.append({"kind": "deed", "turn": g.turn, "a": g.human_id, "id": "waterloo", "r": 25}); main._flush_log()
	ok(TBHonours.deed_count(main.cfg) == dc and not (main._cheers.get(g.human_id, []) as Array).is_empty(), "hot seat: a card, no book")
	print("UI GOALS ", "OK" if failed == 0 else "FAILED %d" % failed); quit(1 if failed > 0 else 0)
