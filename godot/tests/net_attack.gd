extends SceneTree
## A real server and real sockets on this machine, and players who do not play fair: every attack here once worked (docs/SECURITY.md). Usage: -s tests/net_attack.gd   (headless, ~45 s)
var fails := 0
var w: TBWorld
var srv: TBNet
var port := 8470
var errs := {}                       # client name -> the errors it was told
func ok(c: bool, what: String) -> void:
	if not c: fails += 1
	print("  ok   " if c else "FAIL: ", what)
func _side(nm: String) -> TBNet:                                     # every side has a network of its own inside this one process
	var h := Node.new(); h.name = nm; root.add_child(h)
	set_multiplayer(SceneMultiplayer.new(), h.get_path())
	var n := TBNet.new(); n.name = "Net"; h.add_child(n)
	return n
func _until(f: Callable, ms: int = 6000) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call():
		if Time.get_ticks_msec() - t > ms: return false
		await process_frame
	return true
func _rest(ms: int) -> void: await _until(func(): return false, ms)
func _client(nm: String) -> TBNet:
	var c := _side(nm); errs[nm] = []
	c.error_received.connect(func(m): errs[nm].append(m))
	c.connect_to(w, "ws://127.0.0.1:%d" % port)
	await _until(func(): return c._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	return c
func _gone(c: TBNet) -> void: c.close(); c.get_parent().queue_free()
func _up(c: TBNet) -> bool: return c._peer != null and c._peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _init() -> void:
	await process_frame
	w = TBWorld.load_from("res://data")
	srv = _side("S")
	while not srv.start_server(w, port) and port < 8490: port += 1
	srv.hold_ms = 400; srv.pick_ms = 1200
	var a := await _client("A"); a.create_room("Al", "modern", "normal", 0)
	ok(await _until(func(): return a.game != null and a.my_room != ""), "a room opens")
	var b := await _client("B"); b.join_room(a.my_room, "Bo"); await _until(func(): return b.game != null)
	var room: TBRoom = srv.rooms[a.my_room]
	# ---- players reach the server, not each other
	ok(a.multiplayer.get_peers() == PackedInt32Array([1]) and b.multiplayer.get_peers() == PackedInt32Array([1]), "a player's computer does not learn of the others'")
	# ---- a lobby cannot be stopped up: people who came and vanished, and one who never chooses
	for i in 6:
		var x := await _client("X%d" % i); x.join_room(a.my_room, "X"); await _until(func(): return x.game != null); _gone(x)
	await _rest(600)
	var c := await _client("C"); c.join_room(a.my_room, "Cy")
	ok(await _until(func(): return c.game != null) and room.players.size() == 3, "seats of those who dropped out are free again (%d taken)" % room.players.size())
	a.pick_nation(60); b.pick_nation(76); await _until(func(): return room.players.values().filter(func(p): return p["nation"] != 0).size() == 2)
	await _rest(1300); a.start_game()
	ok(await _until(func(): return a.room_info.get("state", "") == "playing") and not room.players.values().any(func(p): return p["nation"] == 0), "a player who never chooses a country does not hold up the start")
	# ---- a long game: a world that no longer fits 64 KB still arrives, whole
	for i in 40: room.g.end_turn()
	srv._broadcast_delta(room)
	ok(await _until(func(): return a.game.turn == room.g.turn and b.game.turn == room.g.turn), "turn %d reaches both players in one piece (they hold %d and %d)" % [room.g.turn, a.game.turn, b.game.turn])
	ok(TBNetProto.fingerprint(a.game, 60, false) == TBNetProto.fingerprint(room.g, 60, true), "and it is the same world")
	var bytes := TBNetProto.snapshot(room.g, 76).size(); var tok := b.my_token; var code := b.my_room; _gone(b)
	b = await _client("B2"); b.my_token = tok; b.join_room(code, "Bo")
	ok(await _until(func(): return b.game != null and b.game.turn == room.g.turn), "a player whose line dropped comes back to it (%d KB)" % (bytes / 1024))
	# ---- a log does not grow for ever
	var before: int = room.g.log.size()
	a.end_turn(); b.end_turn(); var t1: int = room.g.turn
	ok(await _until(func(): return a.game.turn > t1 and b.game.turn > t1), "the next turn is played")
	ok(room.g.log.size() < before, "the log is swept (%d lines, then %d)" % [before, room.g.log.size()])
	var held: int = a.game.owned(60)[0]; var g0: float = a.game.gold[60]
	a.send_command({"cmd": "recruit", "p": held, "amount": 15}); await _until(func(): return a.game.gold[60] < g0)
	ok(a.game.log.filter(func(e): return int(e["turn"]) >= room.g.turn - 1).size() == TBNetProto._tail(room.g, "log", 0, 60).filter(func(e): return int(e["turn"]) >= room.g.turn - 1).size(), "and nobody reads a line twice or misses one")
	# ---- what a request to a court costs and when it is answered is the same for a hand-made client
	room.g.dp[60] = 50.0; var ally := 0
	for t in range(1, room.g.N1): if t != 60 and t != 76 and bool(room.g.can({"cmd": "nap", "n": 60, "t": t})["ok"]): ally = t; break
	a.send_command({"cmd": "nap", "t": ally}); await _rest(300)
	ok(room.g.get_rel(60, ally) != TBData.REL_NAP and room.g.asks.any(func(q): return int(q["n"]) == 60 and int(q["t"]) == ally), "a pact asked for past the buttons waits for its answer like any other")
	# ---- the dice
	var s0: int = room.g.rng.s; a.send_command({"cmd": "budget", "key": "tax", "val": 30}); await _rest(200); var s1: int = room.g.rng.s
	a.send_command({"cmd": "budget", "key": "tax", "val": 31}); await _rest(200)
	ok(s0 != s1 and s1 != room.g.rng.s, "the dice are thrown anew for every order")
	# ---- one room cannot have the server to itself
	_gone(b); await _rest(300)
	var d := await _client("D"); d.create_room("Di", "medieval", "normal", 0); await _until(func(): return d.game != null)
	var k: int = room.g.turn; var t0 := Time.get_ticks_msec(); var said := 0; var heard := [0]
	d.chat_received.connect(func(_f, _t): heard[0] += 1)
	while Time.get_ticks_msec() - t0 < 6000:
		if _up(a): a.end_turn()
		if (Time.get_ticks_msec() - t0) / 1000 > said: said += 1; d.chat("still here")
		await process_frame
	var took: int = room.g.turn - k
	ok(took >= 1 and took <= 5, "a player alone with the End Turn button gets %d turns in six seconds, not fifteen" % took)
	ok(heard[0] >= said - 2, "and the next room goes on talking (%d of %d lines heard)" % [heard[0], said])
	# ---- worlds are not made by the dozen
	var made0: int = srv.rooms.size(); var many: Array = []
	for i in 8:
		var m := await _client("M%d" % i); m.create_room("M", "modern", "normal", 0); many.append(m)
	await _rest(1500)
	ok(srv.rooms.size() - made0 <= 4, "eight rooms asked for at once: %d made, the rest are told to wait" % (srv.rooms.size() - made0))
	for m in many: _gone(m)
	# ---- what the game never sends
	var e := await _client("E")
	e.c_cmd.rpc_id(1, "x", [1, 2]); await _rest(300)
	ok(not _up(e), "a caller who sends garbage is shown out")
	var f := await _client("F"); f.c_join_room.rpc_id(1, 5, {}, null); await _rest(300); ok(not _up(f), "at the door as well")
	var h := await _client("H")
	for i in 600: if _up(h): h.chat("flood")
	await _rest(600); ok(not _up(h), "and so is one who calls hundreds of times a second")
	for cmd in [{}, {"cmd": "recruit", "p": NAN}, {"cmd": 5}, {"cmd": "peaceDeal", "t": 2, "provs": range(600)}, {"cmd": "nap", "t": 2, "_force": true, "n": 3}]: d.send_command(cmd)
	await _rest(300); ok(_up(d) and srv.rooms.has(d.my_room), "malformed orders are refused and the server goes on")
	# ---- and a server may be a stranger too
	var good: Dictionary = d.room_info
	for bad in [{}, {"players": 5}, {"state": "lobby", "players": [7]}, {"state": "playing", "players": [{"peer": 1, "nation": 99999, "name": "x"}]}, {"state": "x", "players": []}, {"state": "lobby", "players": [{"peer": 1, "nation": 1, "name": 9}]}]: d.s_room(bad)
	ok(d.room_info == good, "room reports that make no sense are ignored")
	ok(String(d._room_ok({"state": "lobby", "players": [{"peer": 1, "nation": 1, "name": "[b]x\n[/b]"}]})["players"][0]["name"]) == "bx/b", "and names come without markup")
	print("NET_ATTACK OK" if fails == 0 else "NET_ATTACK FAIL %d" % fails)
	quit(fails)
