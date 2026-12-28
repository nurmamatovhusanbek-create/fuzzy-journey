extends SceneTree
## The history tree (engine/path.gd): the words are all there, a fork closes its other way, costs and conditions hold, a step takes its turns and its gains last, the AI walks it, saves keep it.
## Usage: -s tests/history_tree.gd (run with timeout)
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)

func _run(g: TBGame, n: int, i: int) -> void:
	g.gold[n] = 1e8
	var r := g.apply({"cmd": "path", "n": n, "i": i})
	_check(bool(r.get("ok", false)), "%s starts (%s)" % [TBPath.NODES[i]["id"], str(r)])
	for k in TBPath.turns(i): TBPath.tick(g, n)
	_check(TBPath.done(g, n, i) and TBPath.current(g, n) == -1, "%s is finished after its turns" % TBPath.NODES[i]["id"])

func _init() -> void:
	var w := TBWorld.load_from("res://data")
	# ---- the words: every step of every nation of every era, in three languages
	var paths := {}
	for era in ["ancient", "roman", "medieval", "mongol", "timurid", "discovery", "gunpowder", "napoleonic", "victorian", "ww1", "ww2", "coldwar"]:
		var gg := TBGame.new(w, TBWorld.load_era("res://data", era), {"seed": 1})
		for n in range(1, gg.N1):
			var o: Dictionary = TBPath.data()["own"][gg.path_own[n]]
			paths[o["id"]] = true
			_check(gg.start_year >= int(o["from"]) and gg.start_year <= int(o["to"]), "%s in %s has a path of its own time" % [gg.nat_code[n], era])
		for i in TBPath.NODES.size():
			for lang in ["en", "ru", "uz"]:
				var t: Array = TBPath.words(gg, 1, i, lang)
				_check(String(t[0]) != "" and String(t[1]) != "", "%s %s %s has words" % [era, TBPath.NODES[i]["id"], lang])
	_check(paths.size() >= 18, "the great states have paths of their own (%d kinds)" % paths.size())
	# ---- the shape of the tree
	for i in TBPath.NODES.size():
		var r := TBPath.rival(i)
		_check((r >= 0) == (int(TBPath.NODES[i]["s"]) >= 0) and (r < 0 or TBPath.rival(r) == i), "%s: a fork has two ways" % TBPath.NODES[i]["id"])
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 5})
	var fr := g.nat_code.find("france"); g.set_human(fr); g.pending.clear()
	_check(String(TBPath.words(g, fr, 21, "en")[0]) == "The civil code", "France of 1804 has its own path")
	g.gold[fr] = 1e8
	_check(String(TBPath.can_start(g, fr, 6)["reason"]) == "path_far", "the second step needs the first")
	_check(String(g.apply({"cmd": "path", "n": fr, "i": 99}).get("err", "")) == "unknown", "an unknown step is refused")
	# ---- cost, time, one at a time
	var gold0: float = g.gold[fr]; var c := TBPath.cost(g, fr, 5)
	_check(c > 0 and bool(g.apply({"cmd": "path", "n": fr, "i": 5})["ok"]) and absf(gold0 - g.gold[fr] - float(c)) < 32.0, "a step is paid for when it starts")
	_check(String(TBPath.can_start(g, fr, 0)["reason"]) == "path_busy", "one step at a time")
	var levy0 := TBPath.levy_mul(g, fr)
	for k in TBPath.turns(5) - 1: TBPath.tick(g, fr)
	_check(not TBPath.done(g, fr, 5) and g.path_left[fr] == 1, "not finished a turn early")
	TBPath.tick(g, fr)
	_check(TBPath.done(g, fr, 5) and TBPath.levy_mul(g, fr) > levy0, "finished on time, and its gain is there")
	_check(String(g.log[g.log.size() - 1]["kind"]) == "path", "the chronicle records it")
	# ---- a fork
	_run(g, fr, 6)
	_check(String(TBPath.can_start(g, fr, 7)["reason"]) == "path_shut" and String(TBPath.can_start(g, fr, 9)["reason"]) == "path_shut", "the other way and what lay behind it are closed")
	# ---- giving up opens the fork again
	_run(g, fr, 21)
	g.gold[fr] = 1e8; g.apply({"cmd": "path", "n": fr, "i": 22})
	_check(TBPath.shut(g, fr, 23), "working on one way closes the other")
	_check(bool(g.apply({"cmd": "pathDrop", "n": fr})["ok"]) and not TBPath.shut(g, fr, 23) and String(g.apply({"cmd": "pathDrop", "n": fr}).get("err", "")) == "path_none", "giving up opens it again")
	# ---- claims
	_run(g, fr, 22)
	var cl := 0
	for p in g.P: if g.claim[p] == fr: cl += 1; _check(g.owner[p] != fr and g.get_rel(fr, g.owner[p]) != TBData.REL_ALLY, "a claim is on foreign land, never an ally's")
	_check(cl >= 1 and cl <= 4, "the bold way brings claims (%d)" % cl)
	_run(g, fr, 24)
	# ---- conditions
	g.war_cnt[fr] = 1
	_run(g, fr, 0)
	for p in g.owned(fr): g.stab[p] = 80
	_run(g, fr, 2)
	_check(String(TBPath.can_start(g, fr, 4)["reason"]) == "path_peace", "a constitution is written in peace")
	g.war_cnt[fr] = 0
	_run(g, fr, 4)
	_check(String(TBPath.can_start(g, fr, 20)["reason"]) == "path_ends", "the last chapter needs three finished branches")
	_run(g, fr, 8)
	_run(g, fr, 20)
	_check(TBPath.stab_add(g, fr) >= 10.0 and TBPath.income_mul(g, fr) > 1.05 and TBPath.admin_mul(g, fr) < 1.0 and TBPath.combat_mul(g, fr) > 1.1, "the gains add up")
	# ---- saves
	g.gold[fr] = 1e8; g.apply({"cmd": "path", "n": fr, "i": 10})
	var g2 := TBSave.from_dict(w, bytes_to_var(var_to_bytes(TBSave.to_dict(g))))
	_check(g2 != null and g2.path_done[fr] == g.path_done[fr] and g2.path_cur[fr] == 11 and g2.path_left[fr] == g.path_left[fr] and g2.path_own[fr] == g.path_own[fr], "a save keeps the tree")
	var old := TBSave.to_dict(g)
	for k in ["path_own", "path_cur", "path_left", "path_done"]: old.erase(k)
	var g3 := TBSave.from_dict(w, old)
	_check(g3 != null and g3.path_done[fr] == 0 and g3.path_own[fr] == g.path_own[fr], "a save from before the tree loads, with the nation's own path")
	# ---- undo
	var g4 := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 5}); g4.set_human(fr); g4.gold[fr] = 1e8
	var u := TBUndo.new(); u.push(g4); g4.apply({"cmd": "path", "n": fr, "i": 0}); u.undo(g4)
	_check(g4.path_cur[fr] == 0 and absf(g4.gold[fr] - 1e8) < 16.0, "undo takes a step back")
	# ---- the AI plays by the same rules
	for k in 30: g4.end_turn()
	var walked := 0; var most := 0; var alive := 0
	for n in range(1, g4.N1):
		if g4.alive[n] == 0 or n == g4.rebel or n == fr: continue
		alive += 1
		var kk := TBPath.count(g4, n); most = maxi(most, kk)
		if kk > 0 or g4.path_cur[n] > 0: walked += 1
	print("after 30 turns: %d of %d courts are on the tree, the furthest has %d steps" % [walked, alive, most])
	_check(walked * 3 >= alive, "the AI uses the tree")
	_check(TBPath.count(g4, fr) == 0, "nobody walks the player's tree")
	print("HISTORY TREE PASS" if fails == 0 else "HISTORY TREE FAIL (%d)" % fails)
	quit(1 if fails > 0 else 0)
