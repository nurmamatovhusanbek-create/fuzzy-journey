extends SceneTree
## The turn is worked out beside the interface. Whatever the player does in that second (to the title, a saved game, a new game, Undo, the same button again), the two must not meet:
## no script error, the turn of the old game does not land in the new one, no prompt opens on the title. Run under xvfb.
var fails := 0
var main: Control
func ok(c: bool, what: String) -> void:
	if not c: fails += 1
	print("  ok   " if c else "FAIL: ", what)
func _still() -> void:
	var t := Time.get_ticks_msec()
	while main._busy and Time.get_ticks_msec() - t < 60000: await process_frame
	for i in 6: await process_frame
func _init() -> void:
	root.size = Vector2i(844, 390); RenderingServer.render_loop_enabled = false
	main = load("res://src/ui/main.tscn").instantiate(); root.add_child(main)
	for i in 4: await process_frame
	main.cfg["tutorial"] = true; main.cfg["seal_seen"] = true
	main._begin_pick("napoleonic", "normal"); main._start_game(main.g.nat_code.find("france")); main.g.pending.clear(); main._clear_overlay()
	TBSave.save(main.g, "manual3")
	for way in ["title", "load", "new", "undo and twice"]:
		main._begin_pick("modern", "normal"); main._start_game(60); main.g.pending.clear(); main._clear_overlay()
		var was: TBGame = main.g; var t0: int = was.turn
		main._on_command({"cmd": "recruit", "p": was.capital_of[60], "amount": 15})
		main.end_turn()
		ok(main._busy, way + ": the turn is being worked out")
		match way:
			"title": main.show_menu()
			"load": main._load_slot("manual3")
			"new": main._begin_pick("medieval", "normal"); main._start_game(main.g.nat_code.find("france") if main.g.nat_code.find("france") > 0 else 3)
			_: main._undo_last(); main.end_turn(); main._on_command({"cmd": "recruit", "p": was.capital_of[60], "amount": 15}); main.end_turn()
		var now: TBGame = main.g; var t1: int = now.turn
		await _still()
		match way:
			"title": ok(main.mode == "menu" and TBPanel.top(main._overlay) == null, "title: it stays the title, with nothing over it")
			"load", "new": ok(main.g == now and now.turn == t1 and main.mode == "game" and main.hud.g == now, way + ": the game now on screen has not moved (turn %d, %s)" % [now.turn, now.era_id])
			_: ok(main.g == was and was.turn == t0 + 1, "one turn, however often it is pressed")
		ok(not main._busy, way + ": and the button answers again")
	# ---- to the title and back: what was ordered since the turn began is still there, and so is a turn that was still being worked out
	main._load_slot("manual3"); main._autosave()
	main._on_command({"cmd": "recruit", "p": main.g.capital_of[main.g.human_id], "amount": 60}); var gold: float = main.g.gold[main.g.human_id]
	main.show_menu(); main._load_slot("auto")
	ok(is_equal_approx(main.g.gold[main.g.human_id], gold), "Continue brings back the orders given before leaving")
	main.g.pending.clear(); main._clear_overlay(); main.end_turn(); main.show_menu(); await _still(); main._load_slot("auto")
	ok(main.g.turn == 2, "and the turn that was under way (turn %d)" % main.g.turn)
	TBSave.delete("manual3")
	print("UI_MIDTURN OK" if fails == 0 else "UI_MIDTURN FAIL %d" % fails)
	quit(fails)
