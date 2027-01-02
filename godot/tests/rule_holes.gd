extends SceneTree
## Holes in the rules a player could walk through (found by attacking the game with tests/deep_play.gd and by hand): each one is tried here and must stay shut.
var fails := 0
var w: TBWorld
func ok(c: bool, what: String) -> void:
	if not c: fails += 1
	print("  ok   " if c else "FAIL: ", what)
func _game(seed_n: int = 9) -> TBGame:
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": seed_n})
	g.add_human(g.nat_code.find("france")); g.human_id = g.nat_code.find("france")
	return g
func _war(g: TBGame, a: int, b: int) -> void:
	g.nap_expiry.clear(); g.truce.fill(0); g.overlord[a] = 0; g.overlord[b] = 0
	g.set_rel(a, b, TBData.REL_WAR)
func _rel(g: TBGame, a: int, b: int, r: int) -> void: g.nap_expiry.clear(); g.set_rel(a, b, r)

func _init() -> void:
	TBI18n.load_lang("en")
	w = TBWorld.load_from("res://data")
	var g := _game()
	var fr: int = g.human_id; var at: int = g.nat_code.find("austrian_empire"); var pr: int = g.nat_code.find("prussia"); var ru: int = g.nat_code.find("russian_empire")
	# ---- a vassal with an empty purse sends nothing: tribute is moved, never made
	g.overlord[pr] = fr; g.tribute[pr] = 30; g.gold[pr] = 0.0; g.liberty[pr] = 0.0
	g.budget[pr * 4] = 0; g.budget[pr * 4 + 1] = 100; g.budget[pr * 4 + 2] = 0; g.budget[pr * 4 + 3] = 0
	for p in g.owned(pr): g.army[p] = 60000                                        # wages that eat everything
	var h := TBSave.from_dict(w, TBSave.to_dict(g)); h.tribute[pr] = 0
	TBTurn._tick(g); TBTurn._tick(h)
	ok(g.gold[pr] + g.gold[fr] <= h.gold[pr] + h.gold[fr] + 1.0, "tribute makes no gold (%.0f with it, %.0f without)" % [g.gold[pr] + g.gold[fr], h.gold[pr] + h.gold[fr]])
	# ---- striking a friend costs what breaking the pact first would
	g = _game(); g.dp[fr] = 20.0
	_rel(g, fr, pr, TBData.REL_NAP)
	var i0: float = g.infamy[fr]; var said: float = float(g.can({"cmd": "declareWar", "t": pr})["infamy"])
	g.apply({"cmd": "declareWar", "n": fr, "t": pr})
	ok(g.infamy[fr] - i0 >= TBDiplo.BREAK_NAP_INFAMY - 0.01 and absf(g.infamy[fr] - i0 - said) < 0.01, "a war on a pact partner breaks the oath (+%.1f, the button said %.1f)" % [g.infamy[fr] - i0, said])
	# ---- land of a friend taken back from the common enemy is his again
	g = _game(); _war(g, fr, at); _war(g, ru, at); _rel(g, fr, ru, TBData.REL_ALLY)
	var fp := -1; var fq := -1
	for p in g.owned(fr):
		for i in range(g.nb_off[p], g.nb_off[p + 1]):
			var q: int = g.nb[i]
			if g.nb_sea[i] == 0 and g.owner[q] != fr and g.owner[q] != 0 and g.capital[q] == 0: fp = p; fq = q; break
		if fp >= 0: break
	g.set_owner(fq, ru); g.occupier[fq] = at; g.occ_rev += 1; g.army[fq] = 5; g.army[fp] = 20000; g.mp[fr] = 20.0
	var men0: int = g.army[fp] + g.army[fq]
	g.apply({"cmd": "move", "n": fr, "from": fp, "to": fq})
	ok(g.occupier[fq] == 0 and g.owner[fq] == ru, "an ally's province is freed, not pocketed")
	ok(g.army[fp] > 15000 and g.army[fp] + g.army[fq] <= men0, "the men go home and nobody is made up (%d)" % g.army[fp])
	# ---- however a war ends, no occupation outlives it
	g = _game(); _war(g, fr, at)
	var held: int = -1
	for p in g.owned(at): if g.capital[p] == 0: held = p; break
	g.occupier[held] = fr; g.army[held] = 5000; g.occ_rev += 1
	g.set_rel(fr, at, TBData.REL_PEACE)
	ok(g.occupier[held] == 0, "no occupation without a war")
	# ---- a fallen country holds nothing, owes nothing, is bound to nobody
	g = _game(); _war(g, at, pr); _rel(g, at, ru, TBData.REL_ALLY)
	for p in g.owned(pr): held = p; break
	g.occupier[held] = at; g.occ_rev += 1; g.overlord[g.nat_code.find("saxony")] = at
	for p in g.owned(at): g.set_owner(p, fr)
	g.eliminate(at)
	ok(g.occupier[held] == 0 and g.get_rel(at, ru) == TBData.REL_PEACE and g.overlord.count(at) == 0 and not g.at_war(at), "a fallen country leaves no trace")
	var cnt := 0
	for o in range(1, g.N1): if g.alive[o] != 0 and g.get_rel(pr, o) == TBData.REL_WAR: cnt += 1
	ok(cnt == g.war_cnt[pr], "the count of wars is right after it (%d)" % cnt)
	# ---- the capital: a real move, to real land
	g = _game(); g.gold[fr] = 1.0e7; g.mp[fr] = 20.0
	ok(String(g.apply({"cmd": "relocate", "n": fr, "p": g.capital_of[fr]}).get("err", "")) == "capital_already", "the capital does not move to itself")
	for p in g.owned(fr): if g.capital[p] == 0: held = p; break
	_war(g, fr, at); g.occupier[held] = at; g.occ_rev += 1
	ok(not bool(g.apply({"cmd": "relocate", "n": fr, "p": held})["ok"]), "nor into the enemy's hands")
	g.occupier[held] = 0; g.occ_rev += 1
	var mp0: float = g.mp[fr]
	ok(bool(g.can({"cmd": "relocate", "p": held})["ok"]) and bool(g.apply({"cmd": "relocate", "n": fr, "p": held})["ok"]) and g.capital_of[fr] == held and g.mp[fr] < mp0, "a move that is one costs moves, and can() knows it")
	# ---- companies hired into a full province
	g.army[held] = g.army_cap(held)
	var gd: float = g.gold[fr]
	ok(String(g.apply({"cmd": "hire", "n": fr, "p": held}).get("err", "")) == "full" and g.gold[fr] == gd and String(g.can({"cmd": "hire", "p": held})["reason"]) == "full", "no gold for men who find no room")
	g.army[held] -= 3; g.apply({"cmd": "hire", "n": fr, "p": held})
	ok(g.army[held] == g.army_cap(held) and g.gold[fr] > gd - 4.0 * g.wage(fr) * 45.0 * 3.0 - 1.0, "and only those who do are paid")
	# ---- men spent are spent: the count of the pools follows
	g = _game()
	for p in g.owned(fr): g.levy[p] = g.levy_cap(p)
	g.manpower[fr] = float(g.levy_total(fr))
	g.spend_men(fr, 1000)
	ok(absf(g.manpower[fr] - float(g.levy_total(fr))) < 1.0, "settlers and caravans come out of the pools")
	g.gain_men(fr, 400)
	ok(absf(g.manpower[fr] - float(g.levy_total(fr))) < 1.0, "and an event's volunteers go into them")
	for p in g.owned(fr): g.levy[p] = g.levy_cap(p)
	g.army[g.capital_of[fr]] = 10; g.gain_men(fr, 300)
	ok(g.army[g.capital_of[fr]] == 310, "with the pools full they join the capital's garrison")
	# ---- a muster the treasury can only half pay: can() and apply() say the same
	g.gold[fr] = 0.0; g.mp[fr] = 99.0
	for p in TBMass.fronts(g, fr): g.army[p] = 0
	ok(String(g.can({"cmd": "muster"})["reason"]) == "gold", "an empty purse musters nobody")
	g.gold[fr] = float(TBCan.recruit_gold(g, TBMass.fronts(g, fr)[0], g.levy_cap(TBMass.fronts(g, fr)[0]), TBData.REGIMES[g.regime[fr]]))
	var ch := g.can({"cmd": "muster"}); var rs := g.apply({"cmd": "muster", "n": fr})
	ok(bool(ch["ok"]) and bool(rs["ok"]) and int(rs["men"]) == int(ch["gain"]) and g.gold[fr] >= 0.0, "a thin one musters what it can pay, as the button said")
	# ---- loops that should never pay: raise and disband, build and pull down, pact and break
	g = _game(); g.mp[fr] = 200.0; g.gold[fr] = 1.0e6
	var c0: int = g.capital_of[fr]; var tot0: float = g.levy[c0] + g.army[c0]; var go: float = g.gold[fr]
	for k in 10: g.apply({"cmd": "raise", "n": fr, "p": c0, "amount": 2000}); g.apply({"cmd": "disband", "n": fr, "p": c0, "amount": 2000})
	ok(g.gold[fr] < go, "raising and disbanding costs gold")
	ok(float(g.levy[c0] + g.army[c0]) <= tot0 + 20000.0, "...and breeds no men out of the pool")
	# ---- who attacks a vassal fights its overlord, and an overlord who stays out loses his hold
	g = _game(); g.nap_expiry.clear(); g.truce.fill(0); g.dp[fr] = 20.0
	for x in [at, pr, ru]: g.overlord[x] = 0; _rel(g, fr, x, TBData.REL_PEACE)
	_rel(g, pr, ru, TBData.REL_PEACE); g.overlord[pr] = ru; g.tribute[pr] = 20
	g.apply({"cmd": "declareWar", "n": fr, "t": pr})
	ok(g.get_rel(fr, ru) == TBData.REL_WAR, "a vassal's overlord comes to its defence")
	g = _game(); g.nap_expiry.clear(); g.truce.fill(0); g.dp[ru] = 20.0
	for x in [at, pr, ru]: g.overlord[x] = 0; _rel(g, fr, x, TBData.REL_PEACE)
	_rel(g, pr, ru, TBData.REL_PEACE); g.overlord[pr] = fr; g.liberty[pr] = 10.0
	g.apply({"cmd": "declareWar", "n": ru, "t": pr})
	ok(g.get_rel(fr, ru) == TBData.REL_PEACE and g.pending.size() == 1 and g.pending[0]["id"] == "call", "a player who is the overlord is asked")
	g.apply({"cmd": "eventChoice", "n": fr, "uid": g.pending[0]["uid"], "i": 1})
	ok(g.liberty[pr] >= 44.0, "staying out loosens his hold (liberty %.0f)" % g.liberty[pr])
	# ---- hundreds of provinces can be settled in one peace
	var many: Array = []
	for i in 300: many.append(i)
	ok(not TBCommands.normalize(g, {"cmd": "peaceDeal", "n": fr, "t": at, "provs": many}).is_empty(), "a great war can be settled at one table")
	# ---- settlers are men of the real scale, and a province does not grow by half in an afternoon
	g = _game(); g.manpower[fr] = 1.0e6; g.mp[fr] = 20.0
	for p in g.owned(fr): g.levy[p] = 50000; held = p
	g.pop[held] = g.pop_cap(held) / 2
	var pop0: int = g.pop[held]; var pool0: float = g.manpower[fr]; var pv := g.can({"cmd": "settle", "p": held})
	var st := g.apply({"cmd": "settle", "n": fr, "p": held})
	ok(bool(st["ok"]) and g.pop[held] - pop0 <= int(float(pop0) * TBMissions.SETTLE_SHARE) + 1 and g.pop[held] - pop0 == int(pv["gain"]), "veterans bring their families, not a second city (+%d of %d, the button said %d)" % [g.pop[held] - pop0, pop0, int(pv["gain"])])
	ok(absf(pool0 - g.manpower[fr] - float(g.au(60.0))) < 1.0 and int(pv["men"]) == g.au(60.0), "and they leave the ranks (%d men)" % int(pool0 - g.manpower[fr]))
	# ---- an army sent into a full province keeps its men
	g = _game(); g.mp[fr] = 20.0; fp = -1; fq = -1
	for p in g.owned(fr):
		for i in range(g.nb_off[p], g.nb_off[p + 1]): if fp < 0 and g.nb_sea[i] == 0 and g.owner[g.nb[i]] == fr: fp = p; fq = g.nb[i]
	g.army[fq] = g.army_cap(fq) - 1000; g.army[fp] = 5000
	g.apply({"cmd": "move", "n": fr, "from": fp, "to": fq})
	ok(g.army[fp] == 4000 and g.army[fq] == g.army_cap(fq), "those who find no place stay where they are (%d)" % g.army[fp])
	var mv := g.apply({"cmd": "move", "n": fr, "from": fp, "to": fq})
	ok(String(mv.get("err", "")) == "full" and String(g.can({"cmd": "move", "from": fp, "to": fq})["reason"]) == "full" and g.army[fp] == 4000, "a full province says so before the order")
	# ---- worn out men do not rest by walking through a fresh garrison
	g.army[fp] = 10000; g.tired[fp] = 3; g.pop[fq] = 400000; g.army[fq] = 50000; g.tired[fq] = 0
	g.apply({"cmd": "move", "n": fr, "from": fp, "to": fq})
	ok(g.tired[fq] >= 1, "ten thousand tired men among fifty thousand are felt (%d)" % g.tired[fq])
	g.tired[fq] = 0; TBTactics.mix(g, fq, 50000, 1, 3)
	ok(g.tired[fq] == 0, "one tired man is not")
	# ---- envoys who arrive after the matter is settled come home, and what they cost with them
	for kind in ["nap", "ally", "trade", "access"]:
		g = _game(); g.dp[fr] = 20.0; _rel(g, fr, pr, TBData.REL_PEACE); g.truce.fill(0)
		var sent := g.apply({"cmd": "ask", "n": fr, "kind": kind, "t": pr, "op": "6" if kind == "access" else ""})
		if not bool(sent["ok"]): print("  skip ", kind, " ", sent); continue
		var gr0: int = g.grudge[pr * g.N1 + fr]
		g.turn += 1; _war(g, fr, pr); TBAsks.resolve(g)
		ok(absf(g.dp[fr] - 20.0) < 0.01 and String(g.log[-1]["kind"]) == "ask_void" and g.grudge[pr * g.N1 + fr] == gr0, "a %s overtaken by a war costs nothing (%.1f of 20)" % [kind, g.dp[fr]])
	g = _game(); g.intel[fr] = 20.0; g.apply({"cmd": "ask", "n": fr, "kind": "spy", "t": pr, "op": "steal"})
	g.turn += 1; g.eliminate(pr); TBAsks.resolve(g)
	ok(absf(g.intel[fr] - 20.0) < 0.01, "agents sent to a country that is gone come home (%.1f of 20)" % g.intel[fr])
	# ---- one demand at a time, and a demand for nowhere is none
	g = _game(); g.add_human(pr); _rel(g, fr, pr, TBData.REL_PEACE); g.truce.fill(0); g.dp[fr] = 20.0
	ok(String(g.apply({"cmd": "ultimatum", "n": fr, "t": pr}).get("err", "")) == "target" and g.dp[fr] == 20.0, "an ultimatum without a province is refused")
	var dem: int = TBDiplo.ult_target(g, fr, pr)
	if dem >= 0:
		g.apply({"cmd": "ultimatum", "n": fr, "t": pr, "p": dem}); var d1: float = g.dp[fr]
		ok(not bool(g.apply({"cmd": "ultimatum", "n": fr, "t": pr, "p": dem})["ok"]) and g.dp[fr] == d1, "the same demand is not paid for twice")
	print("RULE_HOLES OK" if fails == 0 else "RULE_HOLES FAIL %d" % fails)
	quit(1 if fails > 0 else 0)
