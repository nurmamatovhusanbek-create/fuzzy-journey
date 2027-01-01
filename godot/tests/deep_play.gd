extends SceneTree
## Deep play: a player who tries every order the game offers (drawn from what can() allows, aimed at neighbours, allies and enemies, so wars, sieges, treaties, vassals and revolts really
## happen), with the whole state checked after every turn: relations mirror each other, nobody occupies land of a country he is not at war with, no dead nation holds anything, counters
## match what they count, the coffers never fill from nothing. Usage: -s tests/deep_play.gd -- [era=napoleonic] [turns=60] [seed=1] [humans=1]
var fails := 0
var seen := {}
func _bad(kind: String, what: String) -> void:
	fails += 1
	seen[kind] = int(seen.get(kind, 0)) + 1
	if int(seen[kind]) <= 3: print("FAIL: ", kind, ": ", what)

static func audit(g: TBGame, bad: Callable) -> void:
	var W := TBData.REL_WAR
	var cap_seen := {}
	var held := {}
	for p in g.P:
		var o: int = g.owner[p]; var oc: int = g.occupier[p]
		held[o] = int(held.get(o, 0)) + 1
		if oc != 0:
			if oc == o: bad.call("self-occupied", "p%d of %s" % [p, g.nat_name[o]])
			elif o == 0: bad.call("free land occupied", "p%d by %s" % [p, g.nat_name[oc]])
			elif g.alive[oc] == 0: bad.call("held by a dead nation", "t%d p%d of %s by %s" % [g.turn, p, g.nat_name[o], g.nat_name[oc]])
			elif g.get_rel(o, oc) != W: bad.call("occupied without a war", "t%d p%d of %s by %s, rel %d" % [g.turn, p, g.nat_name[o], g.nat_name[oc], g.get_rel(o, oc)])
		elif g.siege[p] != 0: bad.call("siege without a besieger", "p%d" % p)
		if g.levy[p] < 0: bad.call("levy below zero", "p%d" % p)
		if o == 0 and g.army[p] > 0 and g.levy[p] > 0: bad.call("free land with a levy", "p%d" % p)
		if g.capital[p] != 0:
			if o == 0 or g.capital_of[o] != p: bad.call("stray capital", "t%d p%d owner %s capital_of %d" % [g.turn, p, g.nat_name[o], g.capital_of[o] if o > 0 else -1])
			cap_seen[o] = true
		if g.gen[p] != 0 and g.army[p] <= 0: bad.call("general without an army", "p%d" % p)
		if g.stab[p] > 100 or g.happy[p] > 100: bad.call("mood over 100", "p%d %d %d" % [p, g.stab[p], g.happy[p]])
	for n in range(1, g.N1):
		var al: bool = g.alive[n] != 0
		if al and n != g.rebel and int(held.get(n, 0)) == 0: bad.call("alive without land", "t%d %s" % [g.turn, g.nat_name[n]])
		if not al and int(held.get(n, 0)) > 0: bad.call("dead with land", "t%d %s %d" % [g.turn, g.nat_name[n], int(held[n])])
		if al and n != g.rebel and int(held.get(n, 0)) > 0 and not cap_seen.has(n): bad.call("no capital", "t%d %s capital_of %d" % [g.turn, g.nat_name[n], g.capital_of[n]])
		for f in ["gold", "manpower", "mp", "dp", "intel", "infamy", "research", "liberty", "exh", "morale"]:
			var v: float = g.get(f)[n]
			if not is_finite(v) or v < -0.001: bad.call("%s out of range" % f, "%s %s" % [g.nat_name[n], str(v)])
		if g.budget[n * 4] + g.budget[n * 4 + 1] + g.budget[n * 4 + 2] + g.budget[n * 4 + 3] != 100: bad.call("budget does not add up", g.nat_name[n])
		var wars := 0; var deals := 0
		for o in range(1, g.N1):
			var r: int = g.get_rel(n, o)
			if r != g.get_rel(o, n): bad.call("relation one-sided", "%s %s" % [g.nat_name[n], g.nat_name[o]])
			if r == W and g.alive[o] != 0: wars += 1
			if g.trade[n * g.N1 + o] != 0:
				deals += 1
				if g.trade[o * g.N1 + n] == 0: bad.call("trade one-sided", "%s %s" % [g.nat_name[n], g.nat_name[o]])
				if r == W or g.alive[o] == 0 or not al: bad.call("trade with an enemy or a dead nation", "%s %s" % [g.nat_name[n], g.nat_name[o]])
			if r == TBData.REL_NAP and not g.nap_expiry.has(mini(n, o) * g.N1 + maxi(n, o)): bad.call("pact without an end", "%s %s" % [g.nat_name[n], g.nat_name[o]])
			if (r == TBData.REL_ALLY or r == TBData.REL_MARRIAGE) and (not al or g.alive[o] == 0): bad.call("bond with a dead nation", "%s %s" % [g.nat_name[n], g.nat_name[o]])
		if al and wars != g.war_cnt[n]: bad.call("war count", "t%d %s counts %d, has %d" % [g.turn, g.nat_name[n], g.war_cnt[n], wars])
		if deals != g.trade_cnt[n]: bad.call("trade count", "%s counts %d, has %d" % [g.nat_name[n], g.trade_cnt[n], deals])
		var ov: int = g.overlord[n]
		if ov != 0 and al:
			if ov == n: bad.call("own overlord", g.nat_name[n])
			elif g.alive[ov] == 0: bad.call("dead overlord", "t%d %s of %s" % [g.turn, g.nat_name[n], g.nat_name[ov]])
			elif g.get_rel(n, ov) == W: bad.call("at war with its liege", "t%d %s and %s" % [g.turn, g.nat_name[n], g.nat_name[ov]])
			elif g.overlord[ov] != 0: bad.call("vassal of a vassal", "t%d %s < %s < %s" % [g.turn, g.nat_name[n], g.nat_name[ov], g.nat_name[g.overlord[ov]]])
	for e in g.pending:
		if g.human[int(e["n"])] == 0: bad.call("a prompt for nobody", str(e).left(120))

var rng := RandomNumberGenerator.new()
var used := {}
func _near(g: TBGame, n: int) -> int:                                       # a country that matters to n: an enemy, a neighbour, a friend
	var l: Array = []
	for o in range(1, g.N1):
		if o != n and g.alive[o] != 0 and o != g.rebel and (g.get_rel(n, o) != TBData.REL_PEACE or g.overlord[o] == n): l.append(o)
	for p in g.owned(n):
		for i in range(g.nb_off[p], g.nb_off[p + 1]):
			var o2: int = g.owner[g.nb[i]]
			if o2 != 0 and o2 != n and o2 != g.rebel and not l.has(o2): l.append(o2)
	return int(l[rng.randi() % l.size()]) if not l.is_empty() else 1 + rng.randi() % g.N

func _order(g: TBGame, n: int) -> Dictionary:
	var own := g.owned(n)
	var p: int = own[rng.randi() % own.size()]; var t := _near(g, n)
	if rng.randf() < 0.5:                                                    # the front matters most
		for k in 12:
			var q: int = own[rng.randi() % own.size()]
			if g.army[q] > g.army[p]: p = q
	var to: int = g.nb[rng.randi_range(g.nb_off[p], g.nb_off[p + 1] - 1)] if g.nb_off[p + 1] > g.nb_off[p] else p
	match rng.randi() % 34:
		0, 1, 2, 3, 4, 5, 6: return {"cmd": "move", "from": p, "to": to}
		7: return {"cmd": "move", "from": p, "to": rng.randi() % g.P}
		8, 9: return {"cmd": "raise", "p": p, "amount": rng.randi_range(1, 20000)}
		10: return {"cmd": "disband", "p": p}
		11, 12: return {"cmd": "declareWar", "t": t}
		13: return {"cmd": "peace", "t": t, "kind": ["white", "cede", "vassal"][rng.randi() % 3]}
		14:
			var pr: Array = []
			for o in TBPeace.offers(g, n, t): if rng.randf() < 0.6: pr.append(int(o["p"]))
			return {"cmd": "peaceDeal", "t": t, "provs": pr, "gold": rng.randi() % 8, "vassal": rng.randi() % 2, "disarm": rng.randi() % 2}
		15: return {"cmd": "ally", "t": t}
		16: return {"cmd": "nap", "t": t}
		17: return {"cmd": "breakPact", "t": t}
		18: return {"cmd": "marry", "t": t}
		19: return {"cmd": "trade", "t": t}
		20: return {"cmd": "cancelTrade", "t": t} if rng.randf() < 0.3 else {"cmd": "embassy", "t": t}
		21: return {"cmd": "ultimatum", "t": t, "p": TBDiplo.ult_target(g, n, t)}
		22: return {"cmd": "spy", "t": t, "op": ["survey", "steal", "sabotage", "incite"][rng.randi() % 4]}
		23: return {"cmd": "build", "p": p, "b": 1 + rng.randi() % 9}
		24: return {"cmd": "demolish", "p": p, "b": 1 + rng.randi() % 9}
		25: return {"cmd": "develop", "p": p, "k": 1 + rng.randi() % 4}
		26: return {"cmd": "relocate", "p": p} if rng.randf() < 0.3 else {"cmd": "settle", "p": p}
		27: return {"cmd": "regime", "r": rng.randi() % 10}
		28: return {"cmd": "release", "t": t}
		29: return {"cmd": "access", "t": t}
		30: return {"cmd": "ask", "kind": TBAsks.KINDS[rng.randi() % TBAsks.KINDS.size()], "t": t, "op": ["white", "cede", "vassal", "steal"][rng.randi() % 4], "p": TBDiplo.ult_target(g, n, t)}
		31: return {"cmd": "appoint", "p": p} if rng.randf() < 0.5 else {"cmd": "spread", "p": p}
		32: return [{"cmd": "muster"}, {"cmd": "works", "id": TBWorks.LIST[rng.randi() % 6]["id"]}, {"cmd": "decide", "id": TBDecisions.LIST[rng.randi() % 9]["id"]}, {"cmd": "court", "e": rng.randi() % 4}, {"cmd": "embrace", "i": rng.randi() % 11}, {"cmd": "doctrine", "id": "martial"}][rng.randi() % 6]
	return {"cmd": "colonize", "p": to}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var era: String = a[0] if a.size() > 0 else "napoleonic"
	var turns: int = int(a[1]) if a.size() > 1 else 60
	rng.seed = int(a[2]) if a.size() > 2 else 1
	var humans: int = int(a[3]) if a.size() > 3 else 1
	TBI18n.load_lang("en")
	var g := TBGame.new(TBWorld.load_from("res://data"), TBWorld.load_era("res://data", era) if era != "modern" else {}, {"seed": int(rng.seed) + 10})
	var big: Array = []
	for n in range(1, g.N1): if n != g.rebel and g.alive[n] != 0: big.append([g.own_count(n), n])
	big.sort_custom(func(x, y): return x[0] > y[0])
	var me: Array = []
	for i in humans: me.append(int(big[mini(big.size() - 1, 1 + i * 2 + rng.randi() % 4)][1]))
	for n in me: if g.human[n] == 0: g.add_human(n)
	audit(g, _bad)
	var ok_n := 0; var tried := 0
	for t in turns:
		for n in me:
			if g.alive[n] == 0: continue
			for e in g.pending.duplicate(): if int(e["n"]) == n and rng.randf() < 0.8: g.apply({"cmd": "eventChoice", "n": n, "uid": e["uid"], "i": rng.randi() % maxi(1, int(e["count"]))})
			if t % 3 == 0: g.gold[n] += g.purse(n) * 2.0; g.dp[n] += 6.0; g.mp[n] += 10.0                  # the tester has deep pockets: more orders, deeper states
			for k in 30:
				if g.own_count(n) == 0: break
				var c := _order(g, n); c["n"] = n
				var can := g.can(c) if c["cmd"] != "ask" and c["cmd"] != "cancelTrade" and c["cmd"] != "doctrine" and c["cmd"] != "decide" and c["cmd"] != "spy" else {"ok": true}
				tried += 1
				var gold0: float = g.gold[n]; var s0 := g.rng.s
				var r := g.apply(c)
				if not bool(can["ok"]) and bool(r["ok"]): _bad("can() said no, apply() did it", "%s %s" % [str(c), String(can["reason"])])
				if bool(r["ok"]): ok_n += 1; used[c["cmd"]] = int(used.get(c["cmd"], 0)) + 1
				if g.gold[n] > gold0 + 0.01 and not c["cmd"] in ["peaceDeal", "spy", "peace"]: _bad("gold from an order", str(c))
				var f0 := fails
				if bool(r["ok"]) and c["cmd"] in ["peace", "peaceDeal", "declareWar", "move", "release", "marry", "ally", "regime", "ultimatum", "relocate", "breakPact"] and k % 3 == 0:
					audit(g, _bad)
					if fails > f0: print("   after ", c)
		g.end_turn()
		var f1 := fails
		audit(g, _bad)
		if g.over: g.over = false
	print("deep play %s seed %d: %d orders, %d carried out, turn %d, humans alive %d, %s" % [era, rng.seed, tried, ok_n, g.turn, me.filter(func(x): return g.alive[x] != 0).size(), str(used)])
	var h := TBSave.from_dict(g.world, bytes_to_var(var_to_bytes(TBSave.to_dict(g))))
	if h == null: _bad("the save", "refused")
	else:
		for f in TBSave.FIELDS_PACKED + TBSave.FIELDS_SCALAR: if g.get(f) != h.get(f): _bad("the save", "field %s is not the same" % f)
		g.end_turn(); h.end_turn()
		if g.state_checksum() != h.state_checksum(): _bad("the save", "the loaded game plays on differently")
	if not seen.is_empty(): print("findings: ", seen)
	print("DEEP_PLAY OK" if fails == 0 else "DEEP_PLAY FAIL %d" % fails)
	quit(1 if fails > 0 else 0)
