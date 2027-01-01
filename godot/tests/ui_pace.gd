## The pace on the screen: a quiet notice opens no window, a loose end is named once and not each turn, one award card a turn and the rest as medals; then turns are really ended and every window counted.
## Usage: xvfb-run godot -s tests/ui_pace.gd -- [turns=6] [dir for pictures]
extends SceneTree
var failed := 0
func ok(c: bool, what: String) -> void:
	if not c: failed += 1; print("FAIL ", what)
func wait(k: int) -> void: for i in k: await process_frame
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var turns: int = int(a[0]) if a.size() > 0 else 6; var out: String = a[1] if a.size() > 1 else ""
	DisplayServer.window_set_size(Vector2i(1280, 720)); root.size = Vector2i(1280, 720)
	var main: Control = load("res://src/ui/main.tscn").instantiate(); root.add_child(main); await process_frame
	for k in ["honours", "deeds", "tally", "records"]: main.cfg.erase(k)
	main.cfg["tutorial"] = true; main.cfg["seal_seen"] = true; main.cfg["fx"] = "light"; main.cfg["lang"] = "en"; main.cfg["turn_check"] = true; TBI18n.load_lang("en"); main._apply_a11y()
	main._begin_pick("napoleonic", "normal"); main._start_game(main.g.nat_code.find("france")); await wait(60); main._clear_overlay(); await wait(4)
	var g: TBGame = main.g; var me := g.human_id; var sp := g.nat_code.find("spain"); g.pending.clear()
	# ---- a court's small question is a notice at the edge; a great one a window
	g.ev_uid += 1; g.pending.append({"uid": g.ev_uid, "n": me, "kind": "prop", "id": "nap", "from": sp, "icon": "", "cat": "", "count": 2, "soft": true}); main._after_change(); await wait(6)
	ok(not TBPanel.any_open(main._overlay), "a quiet notice opens no window"); ok(main.hud._entries.any(func(e): return String(e["cls"]) == "offer"), "it stands in the strip")
	g.pending.clear(); main._after_change()
	g.ev_uid += 1; g.pending.append({"uid": g.ev_uid, "n": me, "kind": "prop", "id": "marry", "from": sp, "icon": "", "cat": "", "count": 2, "soft": false}); main._after_change(); await wait(6)
	ok(TBPanel.any_open(main._overlay), "a bond for good opens one"); g.pending.clear(); main._after_change(); await wait(4); main._clear_overlay(); await wait(4)
	# ---- news of the world is told at the edge, opens when asked for, is put away with the cross, and holds up nothing
	g.ev_uid += 1; var nu: int = g.ev_uid; g.pending.append({"uid": nu, "n": me, "kind": "sched", "id": "austerlitz", "icon": "", "title": {"en": "News"}, "flavor": {"en": "Far away."}, "count": 1, "labels": [], "fx": [], "world": true}); main._after_change(); await wait(6)
	ok(not TBPanel.any_open(main._overlay), "news opens no window"); ok(main.hud._entries.any(func(e): return bool(e.get("news", false))), "news stands in the strip"); ok(main.hud._pending_count() == 0, "news does not hold up the turn")
	main.hud.event_requested.emit(nu); await wait(6); ok(TBPanel.any_open(main._overlay), "pressed, it opens"); main._on_command({"cmd": "eventChoice", "uid": nu, "i": 0}); await wait(6); main._clear_overlay(); await wait(4)
	ok(g.pending.is_empty(), "read, it is gone")
	# ---- loose ends
	if not TBLoose.scan(g, me).is_empty():
		ok(main._loose_check(), "a loose end is named"); await wait(4); main._clear_overlay(); await wait(4)
		g.turn += 1; ok(not main._loose_check(), "and not again the turn after"); g.turn += main.LOOSE_AGAIN; ok(main._loose_check(), "but after a long while"); main._clear_overlay(); g.turn -= main.LOOSE_AGAIN + 1; await wait(4)
	# ---- three things achieved at once: one card
	main._laurels.clear(); var q: Array = []; for id in ["jenner", "forty_centuries", "austerlitz"]: if not TBDeeds.deed(id).is_empty(): q.append({"kind": "deed", "a": me, "id": id, "r": 15 * (1 + q.size()), "fresh": true})
	var many := q.size(); main._cheers[me] = q; main.show_events(); await wait(6)
	ok(main._cheer_h != null and main._cheer_h.is_open(), "one card"); ok((main._cheers[me] as Array).is_empty(), "nothing else waits behind it"); ok(main._laurels.queue.size() + (1 if main._laurels.cur != null else 0) == many - 1, "the others are medals (%d)" % main._laurels.queue.size())
	main._cheer_h.close(); await wait(6); main._laurels.clear(); main._clear_overlay(); await wait(2)
	# ---- real turns
	var opened := 0; var worst := 0
	for t in turns:
		var t0 := g.turn; var here := 0
		if main._loose_check(): here += 1; main._clear_overlay(); await wait(2)
		main.hud.force_end_turn(); var guard := 0
		while (g.turn == t0 or main._busy) and guard < 4000: guard += 1; await process_frame
		await wait(12)
		for k in 8:
			if not TBPanel.any_open(main._overlay): break
			here += 1
			if out != "": root.get_texture().get_image().save_png("%s/turn_%d_%d.png" % [out, g.turn, here])
			if main._cheer_h != null and main._cheer_h.is_open(): main._cheer_h.close()
			else:
				var mine := g.pending.filter(func(e): return int(e["n"]) == me and not bool(e.get("soft", false)))
				if mine.is_empty(): print("  window without a question at turn ", g.turn); main._clear_overlay()
				else: main._on_command({"cmd": "eventChoice", "uid": mine[0]["uid"], "i": 0})
			await wait(10)
		if out != "": root.get_texture().get_image().save_png("%s/turn_%d.png" % [out, g.turn])
		ok(g.turn == t0 + 1, "the turn ended"); opened += here; worst = maxi(worst, here)
	print("%d turns ended, %d windows, at most %d in one" % [turns, opened, worst]); ok(worst <= 3, "no more than three windows in a turn")
	print("UI PACE OK" if failed == 0 else "UI PACE FAIL %d" % failed); quit(1 if failed > 0 else 0)
