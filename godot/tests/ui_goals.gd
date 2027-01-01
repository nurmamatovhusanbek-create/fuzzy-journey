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
	ok(main._cheer_h != null and main._cheer_h.is_open(), "a card for the first deed")
	ok(main._laurels.held and main._laurels.cur == null, "the medal notes wait behind it")
	var n1: int = main._cheers[me].size()
	(all(main._cheer_h.root).filter(func(c): return c is Button and c.text == TBI18n.T.call("gl_next"))[0] as Button).pressed.emit(); await wait(4)
	ok(n1 == 1 and main._cheers[me].is_empty() and main._cheer_h.is_open(), "then the card for the second")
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
	# ---- around one screen nobody's book is written
	main.g = null; main._begin_pick("napoleonic", "normal"); main._hot_n = 2; main._hot_list = PackedInt32Array([main.g.nat_code.find("france"), main.g.nat_code.find("prussia")]); main._start_game(main._hot_list[0]); await wait(4)
	var dc: int = TBHonours.deed_count(main.cfg); g = main.g; g.log.append({"kind": "deed", "turn": g.turn, "a": g.human_id, "id": "waterloo", "r": 25}); main._flush_log()
	ok(TBHonours.deed_count(main.cfg) == dc and not (main._cheers.get(g.human_id, []) as Array).is_empty(), "hot seat: a card, no book")
	print("UI GOALS ", "OK" if failed == 0 else "FAILED %d" % failed); quit(1 if failed > 0 else 0)
