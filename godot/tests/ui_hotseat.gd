extends SceneTree
## hot-seat flow: two humans take turns on one device. Run under xvfb.
func _init() -> void:
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var fails := 0
	main._hot_n = 2; main._hot_list = PackedInt32Array()
	main._begin_pick("napoleonic", "normal")
	var fr: int = main.g.nat_code.find("france"); var pr: int = main.g.nat_code.find("prussia")
	main._confirm_pick(fr)
	if main._hot_list.size() != 1: fails += 1
	main._confirm_pick(pr)
	await process_frame
	var g: TBGame = main.g
	print("humans: ", g.humans(), " current ", g.human_id, " hotseat=", main._is_hotseat())
	if g.humans().size() != 2 or not main._is_hotseat() or g.human_id != fr: fails += 1
	main.g.pending.clear(); main._clear_overlay()
	var t0 := g.turn
	main._on_command({"cmd": "recruit", "p": g.capital_of[fr], "amount": 60}); main._on_command({"cmd": "declareWar", "t": pr})
	main._open_nations(-1, "")
	var said: Array = main.hud.feed_lines(20)
	main.end_turn()                                   # player 1 done -> curtain for player 2, no turn processed
	await process_frame
	print("after P1 end: human=", g.human_id, " turn=", g.turn)
	if g.human_id != pr or g.turn != t0: fails += 1
	if said.is_empty() or main.hud.feed_lines(20).any(func(m): return m in said): print("the next player reads the last one's messages: ", said, main.hud.feed_lines(20)); fails += 1
	if main._undo.can(): print("the next player could take back the last one's orders"); fails += 1
	if main._overlay.get_children().filter(func(c): return not c.is_queued_for_deletion()).size() != 1: print("a window of the last player is still open under the curtain"); fails += 1
	if TBPanel.pop(main._overlay) != "locked": print("curtain must swallow Back"); fails += 1
	main._seat_news(pr)
	if not main.hud.feed_lines(20).any(func(m): return String(m["text"]).contains(g.dname(fr))): print("player 2 is not told of the war: ", main.hud.feed_lines(20)); fails += 1
	main._clear_overlay()
	main.end_turn()                                   # player 2 done -> real turn runs
	var guard := 0
	while g.turn == t0 and guard < 600: await create_timer(0.05).timeout; guard += 1
	await process_frame; await process_frame
	print("after round: human=", g.human_id, " turn=", g.turn)
	if g.turn != t0 + 1 or g.human_id != fr: fails += 1
	# ---- and no game reaches into another: a save of another age is loaded after an order
	main._hot_n = 1
	main._begin_pick("ww2", "normal"); main._start_game(5); main._clear_overlay(); TBSave.save(main.g, "manual3")
	main._begin_pick("napoleonic", "normal"); main._start_game(fr); main._clear_overlay()
	main._on_command({"cmd": "recruit", "p": main.g.capital_of[fr], "amount": 60})
	if not main._undo.can(): print("an order can be taken back"); fails += 1
	main._load_slot("manual3"); main._undo_last()
	if main._undo.can() or main.g.era_id != "ww2" or main.g.human_id != 5 or main.hud.feed_lines(20).size() > 1: print("the loaded game remembers the last one: ", main.g.era_id, main.hud.feed_lines(20)); fails += 1
	TBSave.delete("manual3")
	print("HOTSEAT ", "OK" if fails == 0 else "FAIL")
	quit(1 if fails > 0 else 0)
