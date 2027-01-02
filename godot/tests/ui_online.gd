extends SceneTree
## The interface in an online game where everything goes wrong: the line drops with windows open, the player walks out while it is being mended, goes to a game of his own, the server forgets the
## room or stops. A real server on this machine, in this process. Run under xvfb.   -- presses seed
var fails := 0
var main: Control
var srv: TBNet
var port := 8500
var rng := RandomNumberGenerator.new()
func ok(c: bool, what: String) -> void:
	if not c: fails += 1
	print("  ok   " if c else "FAIL: ", what)
func _until(f: Callable, ms: int = 8000) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > ms: return false
		await process_frame
	return true
func _rest(ms: int) -> void: await _until(func(): return false, ms)
func _buttons(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled: out.append(c)
		_buttons(c, out)
func _room() -> TBRoom: return srv.rooms.get(main.mp.net.my_room) if main.mp.net != null else null
## a room of our own, a country, and into the game
func _online(nation: int) -> bool:
	main.mp.url = "ws://127.0.0.1:%d" % port; main.mp.player_name = "Al"; main.mp.retry_s = 0.3
	main.mp._connect(func(): main.mp.net.create_room("Al", "modern", "normal", 0))
	if not await _until(func(): return main.mode == "mp_lobby"): return false
	main.mp.net.pick_nation(nation); await _until(func(): return main.mp.net.my_nation == nation)
	main.mp.net.start_game()
	return await _until(func(): return main.mp.in_game and main.mode == "game")
func _cut() -> void:
	var pid: int = _room().players.keys()[0]
	srv._on_peer_gone(pid); srv._peer.disconnect_peer(pid)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var presses := int(a[0]) if a.size() > 0 else 60
	rng.seed = int(a[1]) if a.size() > 1 else 1
	root.size = Vector2i(844, 390)
	RenderingServer.render_loop_enabled = false                                 # nothing is looked at here
	main = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 4: await process_frame
	main.cfg["tutorial"] = true; main.cfg["seal_seen"] = true
	var h := Node.new(); h.name = "S"; root.add_child(h)
	set_multiplayer(SceneMultiplayer.new(), h.get_path())
	srv = TBNet.new(); srv.name = "Net"; h.add_child(srv)
	while not srv.start_server(main.world, port) and port < 8520: port += 1
	ok(await _online(60), "an online game begins")
	var code: String = main.mp.net.my_room
	# ---- an order, a turn
	var p: int = main.g.capital_of[60]; var g0: float = main.g.gold[60]
	main._on_command({"cmd": "recruit", "p": p, "amount": 15})
	ok(await _until(func(): return main.g.gold[60] < g0), "an order goes to the server and its result comes back")
	main.end_turn(); ok(await _until(func(): return main.g.turn == 1), "the turn ends")
	# ---- the line drops under an open window
	main._open_nations(-1, ""); await process_frame
	var old: TBGame = main.g
	_cut(); ok(await _until(func(): return main.mp._reconnecting), "the line drops: the interface notices")
	main.end_turn(); main._on_command({"cmd": "recruit", "p": p, "amount": 15})             # nothing to send them to: said, not lost in silence
	ok(await _until(func(): return main.g != old and not main.mp._reconnecting), "and mends it")
	ok(main.hud.g == main.g and main.mp.net.game == main.g and main.g.human_id == 60 and TBPanel.top(main._overlay) == null, "every screen looks at the world that came back, and the old window is gone")
	# ---- rough play
	for i in presses:
		if main.mode != "game": break
		match rng.randi() % 6:
			0, 1: main._on_pick(rng.randi() % main.g.P, false)
			2: main.end_turn()
			3: if rng.randf() < 0.2 and main.mp.net.is_up() and _room() != null: _cut()
			_:
				var bs: Array = []; _buttons(main, bs)
				if not bs.is_empty(): (bs[rng.randi() % bs.size()] as Button).pressed.emit()
		await process_frame
	ok((main.mode == "game") == main.mp.in_game, "after %d rough presses the game on screen and the line agree (%s)" % [presses, main.mode])
	# ---- the player walks out while the line is being mended
	if not main.mp.in_game: await _online(60)
	_cut(); await _until(func(): return main.mp._reconnecting)
	main.show_menu(); await _rest(1200)
	ok(main.mode in ["menu"] and not main.mp.in_game and main.mp.net == null, "who leaves for the title while the line is down stays there")
	# ---- from an online game straight into one of his own
	ok(await _online(76), "a second online game")
	code = main.mp.net.my_room
	main._begin_pick("napoleonic", "normal"); main._start_game(main.g.nat_code.find("france"))
	await _rest(500)
	ok(main.g.era_id == "napoleonic" and not main.mp.in_game and main.mp.net == null, "a game of his own ends the online one")
	ok(not srv.rooms.has(code) or srv.rooms[code].connected_count() == 0, "and the server has been told")
	var t0: int = main.g.turn; main.g.pending.clear(); main._clear_overlay(); main.end_turn()
	ok(await _until(func(): return main.g.turn == t0 + 1 and not main._busy, 60000), "its turns are worked out here")
	# ---- the server no longer knows the room
	ok(await _online(60), "a third")
	code = main.mp.net.my_room; _cut(); srv.rooms.erase(code)
	ok(await _until(func(): return main.mode == "menu"), "a room that is gone leads back to the title")
	# ---- the server stops
	ok(await _online(60), "a fourth")
	srv._peer.close()
	main.mp.retry_s = 0.05
	ok(await _until(func(): return main.mode == "menu", 30000) and not main.mp.in_game, "a server that stays silent does too, and nobody is left in front of a dead map")
	print("UI_ONLINE OK" if fails == 0 else "UI_ONLINE FAIL %d" % fails)
	quit(fails)
