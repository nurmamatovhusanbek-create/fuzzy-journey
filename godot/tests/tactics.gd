extends SceneTree
## Battles of position (docs/WAR_DESIGN.md section 15): flanks, surrounded armies, tired armies, the three ways to attack, and commanders with a gift. What the preview says is what happens.
const D = preload("res://src/engine/data.gd")
var fails := 0
var w: TBWorld
func _ck(c: bool, m: String) -> void:
	if not c: fails += 1; print("FAIL: ", m)

## France at war with Prussia over one province q (flat, no works) whose land neighbours are all French: [game, france, prussia, from, q, the other neighbours]
func _field() -> Array:
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 5})
	var a: int = g.nat_code.find("france"); var b: int = g.nat_code.find("prussia")
	g.set_human(a); g.set_rel(a, b, D.REL_WAR); g.mp[a] = 40.0
	var q := -1
	for p in g.owned(b):
		var k := 0; var sea := false
		for i in range(g.nb_off[p], g.nb_off[p + 1]):
			if g.nb_sea[i] != 0: sea = true
			else: k += 1
		if k >= 4 and not sea and g.capital_of[b] != p and g.capital[p] == 0: q = p; break
	var nbs: Array = []
	for i in range(g.nb_off[q], g.nb_off[q + 1]):
		if not nbs.has(g.nb[i]): nbs.append(g.nb[i]); g.set_owner(g.nb[i], a); g.occupier[g.nb[i]] = 0; g.army[g.nb[i]] = 0; g.gen[g.nb[i]] = 0
	g.army[q] = g.au(40.0); g.defense[q] = 0; g.terrain[q] = 0; g.gen[q] = 0
	var from: int = nbs.pop_front()
	g.army[from] = g.au(100.0)
	return [g, a, b, from, q, nbs]

func _init() -> void:
	w = TBWorld.load_from("res://data")
	var f := _field(); var g: TBGame = f[0]; var a: int = f[1]; var b: int = f[2]; var s: int = f[3]; var q: int = f[4]; var nb: Array = f[5]
	# ---- flanks
	var p0 := g.combat_preview(a, s, q, 0, 0, true)
	_ck((p0["sides"] as PackedInt32Array).is_empty(), "no flank without a second army")
	g.army[nb[0]] = g.au(3.0)
	_ck((g.combat_preview(a, s, q, 0)["sides"] as PackedInt32Array).is_empty(), "a picket is not a flank")
	g.army[nb[0]] = g.au(12.0)
	var p1 := g.combat_preview(a, s, q, 0, 0, true)
	_ck((p1["sides"] as PackedInt32Array).size() == 1 and is_equal_approx(float(p1["atk"]) / float(p0["atk"]), 1.0 + TBTactics.FLANK), "a second army adds %.0f %%" % (TBTactics.FLANK * 100.0))
	_ck((p1["why"] as Array).any(func(x: Array) -> bool: return x[0] == "flank" and int(x[1]) == 8), "and the reasons name it")
	for o in nb: g.army[o] = g.au(12.0)
	_ck(is_equal_approx(float(g.combat_preview(a, s, q, 0)["atk"]) / float(p0["atk"]), 1.0 + TBTactics.FLANK * mini(TBTactics.FLANK_MAX, nb.size())), "at most three sides count")
	for o in nb: g.army[o] = 0
	# ---- the three ways: the preview is the result
	for plan in 3:
		for boss in [0, TBGenerals.STORMER, TBGenerals.RAIDER]:
			var f2 := _field(); var h: TBGame = f2[0]
			if boss != 0: h.gen[f2[3]] = TBGenerals.pack(3, 5, 0, boss)
			var pv := h.combat_preview(a, f2[3], f2[4], 0, plan, true)
			var d0: int = h.army[f2[4]]; var a0: int = h.army[f2[3]]; var mp0: float = h.mp[a]
			var res := h.apply({"cmd": "move", "n": a, "from": f2[3], "to": f2[4], "troops": 0, "plan": plan})
			_ck(bool(res["ok"]), "plan %d is accepted (%s)" % [plan, str(res)])
			_ck(is_equal_approx(mp0 - h.mp[a], TBTactics.mp_cost(plan)), "plan %d costs %d moves" % [plan, int(TBTactics.mp_cost(plan))])
			if plan == TBTactics.RAID:
				_ck(String(res["result"]) == "raid" and h.controller(f2[4]) == b and not bool(pv["win"]), "a raid takes no land")
				_ck(a0 - h.army[f2[3]] == int(pv["lost"]) and d0 - h.army[f2[4]] == int(pv["enemy_lost"]), "a raid costs what the preview said (%d/%d, %d/%d)" % [a0 - h.army[f2[3]], pv["lost"], d0 - h.army[f2[4]], pv["enemy_lost"]])
			else:
				_ck(bool(pv["win"]) and String(res["result"]) == "win" and h.controller(f2[4]) == a and h.army[f2[4]] == int(pv["hold"]), "plan %d wins with the men the preview promised (%d / %d)" % [plan, h.army[f2[4]], pv["hold"]])
	var st := g.combat_preview(a, s, q, 0, TBTactics.STORM); var nm := g.combat_preview(a, s, q, 0)
	_ck(float(st["atk"]) > float(nm["atk"]) * 1.1 and int(st["lost"]) > int(nm["lost"]), "a storm is stronger and dearer (%d against %d men)" % [st["lost"], nm["lost"]])
	# ---- surrounded: nobody gets away; with a way out the beaten fall back
	var k0: int = g.log.size()
	_ck(bool(nm["trapped"]) and int(nm["caught"]) + int(nm["enemy_lost"]) == g.army[q], "surrounded: every man is counted as lost")
	var men_b := 0
	for p in g.owned(b): men_b += g.army[p]
	var d1: int = g.army[q]
	g.apply({"cmd": "move", "n": a, "from": s, "to": q})
	var men_b2 := 0
	for p in g.P: if g.controller(p) == b: men_b2 += g.army[p]
	_ck(men_b - men_b2 == d1, "all %d surrendered (%d gone)" % [d1, men_b - men_b2])
	_ck(g.log.slice(k0).any(func(e: Dictionary) -> bool: return String(e["kind"]) == "surrender" and int(e["p"]) == q and int(e["k"]) > 0), "the annals tell of the surrender")
	var f3 := _field(); var h3: TBGame = f3[0]; var out: int = f3[5][0]
	h3.set_owner(out, b); h3.army[out] = h3.au(4.0); var r0: int = h3.army[out]
	_ck(not bool(h3.combat_preview(a, f3[3], f3[4], 0)["trapped"]), "a neighbour of his own is a way out")
	h3.apply({"cmd": "move", "n": a, "from": f3[3], "to": f3[4]})
	_ck(h3.army[out] > r0, "the beaten fall back to it")
	# ---- tired
	var f4 := _field(); var h4: TBGame = f4[0]; var s4: int = f4[3]; var q4: int = f4[4]
	h4.army[q4] = h4.au(400.0); h4.army[s4] = h4.au(300.0)
	var last := 0.0
	for i in TBTactics.TIRED_MAX:
		_ck(h4.tired[s4] == i, "%d attacks: tired %d" % [i, h4.tired[s4]])
		var per: float = float(h4.combat_preview(a, s4, q4, 100)["atk"])
		if i > 0: _ck(per < last, "a tired army is weaker")
		last = per
		_ck(bool(h4.apply({"cmd": "move", "n": a, "from": s4, "to": q4, "plan": 2})["ok"]), "raid %d" % (i + 1))
	_ck(h4.move_check(a, s4, q4) == "!spent" and String(h4.apply({"cmd": "move", "n": a, "from": s4, "to": q4}).get("err", "")) == "spent", "after three attacks it must rest")
	_ck(not bool(h4.can({"cmd": "move", "from": s4, "to": q4})["ok"]), "and the interface is told so")
	var home := -1                                                              # a neighbour of the tired army, by land
	for i in range(h4.nb_off[s4], h4.nb_off[s4 + 1]): if h4.nb[i] != q4 and h4.nb_sea[i] == 0: home = h4.nb[i]; break
	h4.set_owner(home, a); h4.occupier[home] = 0
	h4.army[home] = h4.army[s4]
	h4.apply({"cmd": "move", "n": a, "from": s4, "to": home, "troops": h4.army[s4] - h4.keep()})
	_ck(h4.tired[home] in [1, 2], "a tired army that joins a fresh one is half as tired (%d)" % h4.tired[home])
	TBSave.save(h4, "tactics_t"); var h5 := TBSave.load_game(w, "tactics_t")
	_ck(h5 != null and h5.tired == h4.tired, "tiredness is saved")
	TBSave.delete("tactics_t")
	h4.end_turn()
	_ck(h4.tired.count(0) == h4.P, "a night's rest and everybody is fresh")
	# ---- what a raid may not do
	var f6 := _field(); var h6: TBGame = f6[0]
	h6.defense[f6[4]] = 25
	h6.apply({"cmd": "move", "n": a, "from": f6[3], "to": f6[4], "plan": 2})
	_ck(h6.defense[f6[4]] == 25 - TBTactics.RAID_WORKS, "his works suffer")
	_ck(not bool(h6.apply({"cmd": "move", "n": a, "from": f6[3], "to": f6[5][0], "plan": 2})["ok"]), "no raid on your own land")
	h6.army[f6[4]] = 0
	_ck(not bool(h6.apply({"cmd": "move", "n": a, "from": f6[3], "to": f6[4], "plan": 2})["ok"]), "no raid where nobody stands")
	_ck(not bool(h6.apply({"cmd": "move", "n": a, "from": f6[3], "to": f6[4], "plan": 7})["ok"]) and not bool(h6.apply({"cmd": "move", "n": a, "from": f6[3], "to": f6[4], "plan": "x"})["ok"]), "nonsense plans are refused")
	# ---- gifts
	var f7 := _field(); var h7: TBGame = f7[0]; var s7: int = f7[3]; var q7: int = f7[4]
	var bare := func(tr: int, pl: int) -> Dictionary:
		h7.gen[s7] = TBGenerals.pack(2, 5, 0, tr); return h7.combat_preview(a, s7, q7, 0, pl)
	_ck(int(bare.call(TBGenerals.STORMER, 1)["lost"]) < int(bare.call(0, 1)["lost"]), "the stormer loses fewer")
	_ck(int(bare.call(TBGenerals.RAIDER, 2)["enemy_lost"]) > int(bare.call(0, 2)["enemy_lost"]), "the raider kills more")
	h7.terrain[q7] = D.TERRAIN_ATK.find(D.TERRAIN_ATK.min())
	_ck(float(bare.call(TBGenerals.HILLMAN, 0)["atk"]) > float(bare.call(0, 0)["atk"]), "rough ground does not slow the highlander")
	h7.terrain[q7] = 0; h7.gen[q7] = TBGenerals.pack(2, 5, 0, 0); var d_plain: float = float(bare.call(0, 0)["dfn"]); h7.gen[q7] = TBGenerals.pack(2, 5, 0, TBGenerals.ROCK)
	_ck(is_equal_approx(float(bare.call(0, 0)["dfn"]) / d_plain, TBGenerals.ROCK_MUL), "the rock holds harder")
	h7.gen[q7] = 0; h7.army[f7[5][0]] = h7.au(12.0)
	_ck(float(bare.call(TBGenerals.TACTICIAN, 0)["atk"]) > float(bare.call(0, 0)["atk"]), "the tactician makes more of a flank")
	h7.army[f7[5][0]] = 0; h7.set_owner(f7[5][0], b); h7.army[f7[5][0]] = h7.au(2.0)
	_ck(int(bare.call(TBGenerals.PURSUER, 0)["caught"]) > int(bare.call(0, 0)["caught"]), "fewer get away from the pursuer")
	h7.tired[s7] = 2
	_ck(float(bare.call(TBGenerals.TIRELESS, 0)["atk"]) > float(bare.call(0, 0)["atk"]), "the tireless tires slowly")
	# ---- who offers himself
	var g8 := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 5}); g8.set_human(a); g8.gold[a] = 1e7
	var c1 := TBGenerals.candidates(g8, a)
	_ck(c1.size() == 3 and c1[0]["tr"] != c1[1]["tr"] and c1[1]["tr"] != c1[2]["tr"] and c1[0]["tr"] != c1[2]["tr"], "three men, three gifts")
	_ck(int(c1[0]["name"]) >= TBGenerals.REAL and int(c1[1]["name"]) >= TBGenerals.REAL and int(c1[2]["name"]) >= TBPeople.MEN and TBGenerals.name_text(c1[2]["name"]).contains(" "), "two of them are the marshals of France (%s, %s, %s)" % [TBGenerals.name_text(c1[0]["name"]), TBGenerals.name_text(c1[1]["name"]), TBGenerals.name_text(c1[2]["name"])])
	_ck(str(c1) == str(TBGenerals.candidates(g8, a)), "asking again changes nothing")
	var big := -1
	for p in g8.owned(a): if big < 0 or g8.army[p] > g8.army[big]: big = p
	_ck(String(g8.apply({"cmd": "appoint", "n": a, "p": big, "k": 3}).get("err", "")) != "" and not bool(g8.apply({"cmd": "appoint", "n": a, "p": big, "k": -1})["ok"]), "there is no fourth")
	g8.gen[big] = 0
	var ar := g8.apply({"cmd": "appoint", "n": a, "p": big, "k": 1})
	_ck(bool(ar["ok"]) and TBGenerals.trait_of(g8, big) == int(c1[1]["tr"]) and TBGenerals.name_idx(g8, big) == int(c1[1]["name"]) and TBGenerals.skill(g8, big) == int(c1[1]["skill"]), "the chosen one takes command (%s)" % str(ar))
	_ck(not TBGenerals.candidates(g8, a).any(func(c: Dictionary) -> bool: return int(c["name"]) == int(c1[1]["name"])), "he is not offered twice")
	TBSave.save(g8, "tactics_t"); var h8 := TBSave.load_game(w, "tactics_t"); TBSave.delete("tactics_t")
	_ck(h8 != null and TBGenerals.display_name(h8, big) == TBGenerals.display_name(g8, big), "and keeps his name in a save (%s)" % TBGenerals.display_name(g8, big))
	g8.gen[big] = 3 | (17 << 4)                                                 # a commander of an old save: no gift, an old name
	_ck(TBGenerals.trait_of(g8, big) == 0 and TBGenerals.display_name(g8, big) == TBI18n.T("rn_17") and TBGenerals.mul(g8, big) > 1.0, "commanders of old saves stay as they were")
	# ---- every age and every nation finds three men
	for era in ["ancient", "mongol", "timurid", "ww2", "modern"]:
		var ge := TBGame.new(w, TBWorld.load_era("res://data", era), {"seed": 2})
		for n in range(1, ge.N1):
			if ge.alive[n] != 0 and n != ge.rebel and TBGenerals.candidates(ge, n).size() != 3: _ck(false, "%s %s has no three men" % [era, ge.nat_code[n]]); break
	print("TACTICS ", "OK" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails > 0 else 0)
