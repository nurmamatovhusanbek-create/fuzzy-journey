extends SceneTree
## What the server tells a player (TBNetProto), without a socket: after every order and every turn the client's game equals the server's own view for that player, field by field; what he must
## not know is not in it. And what players may do to each other (TBAccords): nothing without the other's answer.
var fails := 0
func ok(c: bool, what: String) -> void:
	if not c: fails += 1; print("FAIL: ", what)
	elif OS.get_environment("V") != "": print("ok: ", what)

func _init() -> void:
	TBI18n.load_lang("en")
	var w := TBWorld.load_from("res://data")
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 77})
	var a: int = g.nat_code.find("france"); var b: int = g.nat_code.find("prussia"); var c: int = g.nat_code.find("russian_empire")
	for n in [a, b, c]: g.add_human(n)
	g.human_id = a
	for n in [a, b, c]:
		g.dp[n] = 30.0; g.gold[n] += g.purse(n) * 5.0
	# ---- the mirrors
	var who := [a, b]; var sent := {}; var cl := {}
	for n in who:
		sent[n] = {}
		var snap := TBNetProto.snapshot(g, n, sent[n])
		cl[n] = TBNetProto.restore_snapshot(w, snap)
		ok(cl[n] != null, "the snapshot restores")
		if cl[n] == null: quit(1); return
		cl[n].human_id = n
		ok(TBNetProto.fingerprint(cl[n], n, false) == TBNetProto.fingerprint(g, n, true), "the snapshot mirrors the server")
		ok(cl[n].seed_value == 1 and cl[n].rng.s != g.rng.s, "the dice and the seed stay on the server")
	# ---- what he cannot see
	TBVision.sync(g)
	var hidden := 0; var told := 0
	for p in g.P:
		if TBVision.sees_fast(g, p): ok(cl[a].army[p] == g.army[p], "an army in sight is told as it is"); continue
		if g.army[p] > 400: hidden += 1; told += 1 if cl[a].army[p] == g.army[p] else 0
	ok(hidden > 20 and told * 10 < hidden, "armies out of sight are not placed (%d of %d could be read)" % [told, hidden])
	var full := {}; var seen := {}
	for p in g.P: full[g.controller(p)] = int(full.get(g.controller(p), 0)) + g.army[p]; seen[g.controller(p)] = int(seen.get(g.controller(p), 0)) + cl[a].army[p]
	ok(full == seen, "every country's total is right")
	# ---- orders and turns
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var st := {"b": 0, "us": 0}
	var sync := func(what: String) -> void:
		for n in who:
			var t0 := Time.get_ticks_usec()
			var d := TBNetProto.make_delta(g, n, sent[n])
			st["us"] += Time.get_ticks_usec() - t0; st["b"] = maxi(st["b"], d.size())
			var r := TBNetProto.apply_delta(cl[n], d)
			ok(not (r.size() == 1 and r[0] == TBNetProto.BAD), "%s: the delta applies" % what)
			if TBNetProto.fingerprint(cl[n], n, false) != TBNetProto.fingerprint(g, n, true):
				ok(false, "%s: the mirror differs" % what)
				for f in TBNetProto.fields(): if cl[n].get(f) != g.get(f): print("   field ", f)
	for t in 4:
		for k in 12:
			var n: int = who[k % 2]; var own := g.owned(n); var p: int = own[rng.randi() % own.size()]
			var o: Dictionary = [{"cmd": "raise", "p": p, "amount": 500}, {"cmd": "move", "from": p, "to": g.nb[g.nb_off[p]]}, {"cmd": "build", "p": p, "b": 1 + rng.randi() % 9}, {"cmd": "develop", "p": p, "k": 1}, {"cmd": "budget", "key": "tax", "val": rng.randi() % 60},
				{"cmd": "declareWar", "t": 1 + rng.randi() % g.N}, {"cmd": "works", "id": TBWorks.LIST[rng.randi() % 6]["id"]}, {"cmd": "ask", "kind": "nap", "t": 1 + rng.randi() % g.N}, {"cmd": "court", "e": 1}][rng.randi() % 9]
			o["n"] = n; g.apply(o)
			sync.call(str(o))
		g.end_turn(); sync.call("turn %d" % g.turn)
	ok(st["b"] < 400000, "the largest update is %d KB" % (st["b"] / 1024))
	print("largest update %d KB, %d ms to write them all" % [st["b"] / 1024, st["us"] / 1000])
	g.nat_name[c] = "New Name"; g.ident_rev += 1; sync.call("a new name")
	ok(cl[a].nat_name[c] == "New Name" and cl[a].ident_rev > 0, "a country's new name reaches the players")
	# ---- secrets between players
	g.log.append({"turn": g.turn, "kind": "spy", "a": a, "b": b, "op": "steal", "ok": true, "caught": false, "traced": false, "cut": []})
	g.asks.append({"n": a, "t": c, "kind": "nap", "op": "", "p": -1, "turn": g.turn})
	sync.call("a spy")
	ok(cl[a].log[-1]["kind"] == "spy" and not cl[b].log.any(func(e): return e["kind"] == "spy" and int(e["a"]) == a), "spies nobody caught are not in the victim's log")
	ok(cl[b].asks.all(func(e): return int(e["n"]) == b), "nor what the other asked a third court")
	# ---- agreements
	_accords(w, a, b, c)
	# ---- a country that has fallen does not hold the table up
	var room := TBRoom.new(); room.g = g
	for n in [a, b]: room.players[n] = {"name": "x", "nation": n, "token": "t", "connected": true}
	room.ready[a] = true
	ok(not room.all_ready(), "the turn waits for the other")
	g.alive[b] = 0
	ok(room.all_ready(), "...but not for a fallen one")
	g.alive[b] = 1
	print("NET_STATE OK" if fails == 0 else "NET_STATE FAIL %d" % fails)
	quit(1 if fails > 0 else 0)

func _accords(w: TBWorld, a: int, b: int, c: int) -> void:
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 3})
	for n in [a, b, c]: g.add_human(n); g.dp[n] = 30.0; g.gold[n] += g.purse(n) * 5.0
	g.human_id = a
	if g.get_rel(a, b) != TBData.REL_PEACE: g.nap_expiry.clear(); g.set_rel(a, b, TBData.REL_PEACE)
	var R := func(n: int, t: int) -> int: return g.get_rel(n, t)
	# a pact is asked, not made
	var dp0: float = g.dp[a]
	var r := g.apply({"cmd": "nap", "n": a, "t": b})
	ok(bool(r["ok"]) and bool(r.get("pending", false)) and R.call(a, b) == TBData.REL_PEACE and g.dp[a] == dp0, "a pact is asked: nothing signed, nothing paid")
	ok(String(g.apply({"cmd": "nap", "n": a, "t": b}).get("err", "")) == "asked" and String(g.can({"cmd": "nap", "n": a, "t": b})["reason"]) == "asked", "asking twice is refused, and can() says so")
	var e: Dictionary = g.pending[-1]
	ok(not bool(g.apply({"cmd": "eventChoice", "n": a, "uid": e["uid"], "i": 0})["ok"]), "nobody answers for another")
	g.end_turn()
	ok(g.pending.any(func(x): return int(x["uid"]) == int(e["uid"])), "the offer outlives one end of turn")
	g.apply({"cmd": "eventChoice", "n": b, "uid": e["uid"], "i": 0})
	ok(R.call(a, b) == TBData.REL_NAP, "yes signs it")
	# offers that cross are an agreement; unanswered ones lapse; the number is bounded
	g.nap_expiry.clear(); g.set_rel(a, b, TBData.REL_PEACE); g.dp[a] = 30.0; g.dp[b] = 30.0
	g.apply({"cmd": "nap", "n": a, "t": b}); g.apply({"cmd": "nap", "n": b, "t": a})
	ok(R.call(a, b) == TBData.REL_NAP and TBAccords.find(g, a, b).is_empty(), "two offers that cross are an agreement")
	g.dp[a] = 30.0
	ok(bool(g.apply({"cmd": "ally", "n": a, "t": b}).get("pending", false)), "an alliance is asked")
	g.end_turn(); g.end_turn()
	ok(R.call(a, b) != TBData.REL_ALLY and TBAccords.find(g, a, b).is_empty(), "silence is a no after the second turn")
	# peace: the old hole. No terms, hard terms and the old kinds: all need a yes
	g.nap_expiry.clear(); g.set_rel(a, b, TBData.REL_WAR)
	var held: Array = []
	for p in g.owned(b): if g.capital[p] == 0 and held.size() < 3: g.occupier[p] = a; g.siege[p] = 0; held.append(p)
	g.occ_rev += 1; g.war_score[a * g.N1 + b] = 100
	for d in [{"cmd": "peaceDeal", "n": a, "t": b}, {"cmd": "peace", "n": a, "t": b, "kind": "vassal"}, {"cmd": "peace", "n": a, "t": b, "kind": "cede"}, {"cmd": "peaceDeal", "n": a, "t": b, "provs": held, "disarm": 1}]:
		var rr := g.apply(d)
		ok(bool(rr.get("pending", false)) and R.call(a, b) == TBData.REL_WAR and g.overlord[b] == 0 and g.owner[held[0]] == b, "%s waits for the other's answer" % str(d))
		ok(String(g.apply({"cmd": "peaceDeal", "n": a, "t": b}).get("err", "")) == "asked", "one offer of peace at a time")
		var pe := TBAccords.find(g, a, b)
		if d.has("disarm"): g.apply({"cmd": "eventChoice", "n": b, "uid": pe["uid"], "i": 0})
		else: g.apply({"cmd": "eventChoice", "n": b, "uid": pe["uid"], "i": 1}); ok(R.call(a, b) == TBData.REL_WAR, "no keeps the war")
	ok(R.call(a, b) == TBData.REL_PEACE and g.owner[held[0]] == a and g.owner[held[2]] == a, "signed terms are carried out to the letter")
	# terms the war no longer bears fall through
	g.truce.fill(0); g.set_rel(a, b, TBData.REL_WAR)
	for p in g.owned(b): if g.capital[p] == 0: g.occupier[p] = a; g.siege[p] = 0; held = [p]; break
	g.occ_rev += 1; g.war_score[a * g.N1 + b] = 100
	g.apply({"cmd": "peaceDeal", "n": a, "t": b, "provs": held})
	g.occupier[held[0]] = 0; g.occ_rev += 1
	g.apply({"cmd": "eventChoice", "n": b, "uid": TBAccords.find(g, a, b)["uid"], "i": 0})
	ok(R.call(a, b) == TBData.REL_WAR and g.owner[held[0]] == b and g.log[-1]["kind"] == "offer_void", "a province won back is not signed away by an old offer")
	# an AI that sues a player for peace asks as well
	var ai: int = g.nat_code.find("austrian_empire")
	g.truce.fill(0); g.set_rel(ai, a, TBData.REL_WAR)
	g.apply({"cmd": "peace", "n": ai, "t": a, "kind": "white"})
	ok(R.call(ai, a) == TBData.REL_WAR and not TBAccords.find(g, ai, a).is_empty(), "a court asks a player for peace, it does not declare it")
