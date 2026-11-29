extends SceneTree
## Passage (military access, like Age of Civilizations 2): an army may cross a court's land for the turns it granted, never stop in it. The request, the court's sum, the answer next turn,
## the end by time or by war, the saves. Usage: -s tests/access.gd
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
## a small world: a's army in p, a's land r, the whole rest b's: p and r both touch the b province q and not each other, so the only road between them runs through q
func _scene(w: TBWorld, era: String) -> Dictionary:
	var g := TBGame.new(w, TBWorld.load_era("res://data", era) if era != "" else {}, {"seed": 11})
	var a := g.nat_code.find("france") if era == "napoleonic" else 0
	if a <= 0: a = g.owner[0] if g.owner[0] != 0 else 1
	var b := -1
	for n in range(1, g.N1):
		if n != a and n != g.rebel and g.alive[n] != 0 and g.own_count(n) > 5: b = n; break
	for q in g.P:
		var nbs: Array = []
		for i in range(g.nb_off[q], g.nb_off[q + 1]):
			if g.nb_sea[i] == 0: nbs.append(g.nb[i])
		for i in nbs.size():
			for j in range(i + 1, nbs.size()):
				var p: int = nbs[i]; var r: int = nbs[j]
				var touch := false
				for k in range(g.nb_off[p], g.nb_off[p + 1]):
					if g.nb[k] == r: touch = true
				if touch or p == q or r == q: continue
				for x in g.P: g.owner[x] = b
				g.owner[p] = a; g.owner[r] = a; g.occupier.fill(0); g.occ_rev += 1; g.own_dirty = true
				g.army.fill(0); g.army[p] = 500
				g.set_human(a); g.pending.clear()
				for o in range(1, g.N1):
					if o != a and o != b: g.set_rel(a, o, TBData.REL_PEACE)
				g.set_rel(a, b, TBData.REL_PEACE)
				g.truce[a * g.N1 + b] = 0; g.truce[b * g.N1 + a] = 0
				g.overlord[a] = 0; g.overlord[b] = 0
				return {"g": g, "a": a, "b": b, "p": p, "q": q, "r": r}
	return {}
func _init() -> void:
	var w := TBWorld.load_from("res://data")
	var sc := _scene(w, "napoleonic")
	_check(not sc.is_empty(), "a scene was found")
	var g: TBGame = sc["g"]; var a: int = sc["a"]; var b: int = sc["b"]; var p: int = sc["p"]; var q: int = sc["q"]; var r: int = sc["r"]
	g.mp[a] = 10.0; g.dp[a] = 10.0
	# without a grant the road through b is shut
	var pl0 := TBMarch.plan(g, a, p, r)
	_check(not bool(pl0["ok"]), "no passage, no road through b's land (%s)" % str(pl0.get("err")))
	_check(not g.has_access(a, b) and g.access_left(a, b) == 0, "nothing is granted yet")
	var cn := g.can({"cmd": "access", "n": a, "t": b, "turns": 5})
	_check(bool(cn["ok"]) and int(cn["dp"]) == TBDiplo.DP_ACCESS, "can(): the request may be made and costs %d envoy (%s)" % [TBDiplo.DP_ACCESS, str(cn)])
	# the request itself (the court has said yes)
	var dp0: float = g.dp[a]
	var res := g.apply({"cmd": "access", "n": a, "t": b, "turns": 5, "_force": true})
	_check(bool(res["ok"]), "the grant is made (%s)" % str(res))
	_check(is_equal_approx(g.dp[a], dp0 - float(TBDiplo.DP_ACCESS)), "it costs diplomacy points")
	_check(g.has_access(a, b) and g.access_left(a, b) == 5, "five turns are granted (%d)" % g.access_left(a, b))
	_check(not g.has_access(b, a), "the grant goes one way")
	var log_ok := false
	for e in g.log: if String(e.get("kind", "")) == "access" and int(e["a"]) == a and int(e["b"]) == b and int(e["k"]) == 5: log_ok = true
	_check(log_ok, "the grant is in the log")
	# the road opens: the army crosses b's land to r in one order and does not stand in it
	var pl := TBMarch.plan(g, a, p, r)
	_check(bool(pl["ok"]) and String(pl["kind"]) == "move" and (pl["path"] as PackedInt32Array).has(q), "the way runs over b's land (%s)" % str(pl.get("path")))
	var mv := g.apply({"cmd": "move", "n": a, "from": p, "to": r})
	_check(bool(mv["ok"]), "the order is accepted (%s)" % str(mv))
	_check(g.army[r] == 500 and g.army[p] == 0 and g.army[q] == 0, "the army stands in its own land at the far side, nobody stands in b's (%d, %d, %d)" % [g.army[r], g.army[p], g.army[q]])
	_check(g.controller(q) == b, "b still holds the land it let them cross")
	# one cannot stop in the land crossed
	g.army[p] = 300
	var stop := TBMarch.plan(g, a, p, q)
	_check(not bool(stop["ok"]) and String(stop["err"]) == "friendly", "stopping in b's land is refused (%s)" % str(stop.get("err")))
	_check(not TBMarch.targets(g, a, p).has(q), "b's land is not a target")
	# the grant runs out by itself
	g.turn += 5
	_check(not g.has_access(a, b) and g.access_left(a, b) == 0, "after five turns it is over")
	_check(not bool(TBMarch.plan(g, a, p, r)["ok"]), "the road is shut again")
	g.turn -= 5
	# the longer of two grants stands; a shorter one is not needed
	_check(String(g.can({"cmd": "access", "n": a, "t": b, "turns": 3})["reason"]) == "access_have", "asking again for less is pointless (access_have)")
	_check(bool(g.can({"cmd": "access", "n": a, "t": b, "turns": 9})["ok"]), "asking for longer is allowed")
	# a war ends it at once, both ways
	g.apply({"cmd": "declareWar", "n": a, "t": b, "_force": true})
	_check(g.get_rel(a, b) == TBData.REL_WAR and g.access[a * g.N1 + b] == 0, "war ends the passage")
	g.apply({"cmd": "peace", "n": a, "t": b, "kind": "white", "_force": true})
	_check(not g.has_access(a, b), "and peace does not bring it back")
	# no request at war, nor between those who cross freely
	g.set_rel(a, b, TBData.REL_WAR)
	_check(String(g.can({"cmd": "access", "n": a, "t": b, "turns": 4})["reason"]) == "war", "no request while at war")
	g.set_rel(a, b, TBData.REL_ALLY)
	_check(String(g.can({"cmd": "access", "n": a, "t": b, "turns": 4})["reason"]) == "allyland", "allies cross without asking")
	g.set_rel(a, b, TBData.REL_PEACE)
	g.dp[a] = 0.0
	_check(String(g.can({"cmd": "access", "n": a, "t": b, "turns": 4})["reason"]) == "dp", "no envoys, no request")
	g.dp[a] = 10.0
	# the court's sum: refusals have reasons, the AI decides with the same terms
	g.grudge[b * g.N1 + a] = 50
	var v := TBDipView.access(g, b, a, 6)
	_check(String(v["blocked"]) == "grudge" and not bool(v["ok"]) and TBAsks.chance(g, a, "access", b, "6") == 0, "a deep grudge closes the court")
	var r1 := g.apply({"cmd": "access", "n": a, "t": b, "turns": 6})
	_check(not bool(r1["ok"]) and String(r1["err"]) == "refused", "an AI court that will not hear it refuses (%s)" % str(r1))
	g.grudge[b * g.N1 + a] = 0
	var s_short := float(TBDipView.access(g, b, a, 3)["score"]); var s_long := float(TBDipView.access(g, b, a, 12)["score"])
	_check(s_long < s_short, "a longer stay weighs on the court (%.2f -> %.2f)" % [s_short, s_long])
	g.set_rel(a, b, TBData.REL_NAP)
	var s_nap := float(TBDipView.access(g, b, a, 3)["score"])
	_check(s_nap > s_short, "a pact between them helps (%.2f -> %.2f)" % [s_short, s_nap])
	g.set_rel(a, b, TBData.REL_PEACE)
	var vv := TBDipView.access(g, b, a, 6)
	_check(TBAI.accepts_access(g, b, a, 6) == bool(vv["ok"]), "the AI's answer is the view's")
	_check(vv["terms"].size() >= 1 and String(vv["terms"][0][0]) == "dv_temper", "the court's temperament is the first term")
	# the request to an AI court goes by an ask: answered next turn at the chance the button showed
	var w2 := TBAsks.wrap(g, {"cmd": "access", "n": a, "t": b, "turns": 7})
	_check(String(w2["cmd"]) == "ask" and String(w2["kind"]) == "access" and String(w2["op"]) == "7", "the interface's request becomes an ask (%s)" % str(w2))
	var rc := TBAsks.real_cmd(a, "access", b, "7", -1)
	_check(String(rc["cmd"]) == "access" and int(rc["turns"]) == 7, "the ask stands for the real command")
	var ch := TBAsks.chance(g, a, "access", b, "7")
	_check(ch >= 3 and ch <= 97, "the button shows a chance (%d%%)" % ch)
	var dpa: float = g.dp[a]
	var sent := g.apply(w2)
	_check(bool(sent["ok"]) and g.asks.size() == 1 and is_equal_approx(g.dp[a], dpa - float(TBDiplo.DP_ACCESS)), "the ask is sent and paid (%s)" % str(sent))
	var again := g.apply(w2)
	_check(not bool(again["ok"]) and String(again["err"]) == "asked", "one request at a time")
	g.turn += 1
	for i in 40:                                                           # whatever the roll, the court answers; a yes grants the passage, a no leaves a grudge
		if g.asks.is_empty(): break
		TBAsks.resolve(g)
	_check(g.asks.is_empty(), "the court answered")
	var answered := false
	for e in g.log: if String(e.get("kind", "")) == "ans" and String(e.get("what", "")) == "access": answered = true
	_check(answered, "the answer is in the log")
	# the countdown alert
	g.access[a * g.N1 + b] = g.turn + 2
	var alert := false
	for al in TBAdvisor.alerts(g, a): if String(al["id"]) == "access_end" and int(al["n"]) == b and int(al["k"]) == 2: alert = true
	_check(alert, "the advisor says the passage is about to end")
	# saves: the grant is kept, and a save from before the field existed still loads
	g.access[a * g.N1 + b] = g.turn + 4
	var d := TBSave.to_dict(g)
	var h := TBSave.from_dict(w, d)
	_check(h != null and h.access_left(a, b) == 4, "the passage survives a save")
	var d2 := d.duplicate()
	d2.erase("access")
	var h2 := TBSave.from_dict(w, d2)
	_check(h2 != null and not h2.has_access(a, b), "a save written before passages existed still loads, with none granted")
	# the undo snapshot carries it
	var snap := TBSave.snapshot(g)
	g.access[a * g.N1 + b] = 0
	TBSave.restore(g, snap)
	_check(g.access_left(a, b) == 4, "undo gives the passage back")
	print("ACCESS OK" if fails == 0 else "ACCESS FAIL %d" % fails)
	quit(fails)
