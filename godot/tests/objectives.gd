extends SceneTree
## What a player plays for (engine/deeds.gd, engine/glory.gd): every deed of history can be read, names a nation that exists, asks for something the nation does not have on the first day, and can be
## done; the council's three goals are possible and differ; a goal done pays once, one missed costs nothing; renown opens a golden age and the blessing works for ten turns; Undo, a save, a hostile
## save and the network all leave the record right. Usage: -s tests/objectives.gd [-- era]
var fails := 0
func ok(c: bool, what: String) -> void:
	if not c: fails += 1; print("FAIL: ", what)

func world(era: String, w: TBWorld, seed_v: int = 7) -> TBGame: return TBGame.new(w, TBWorld.load_era("res://data", era) if era != "modern" else {}, {"seed": seed_v})

func _init() -> void:
	var w := TBWorld.load_from("res://data")
	TBDeeds.ensure(); TBLineage.ensure()
	var a := OS.get_cmdline_user_args()
	_data(w, a)
	if a.is_empty(): _rules(w)
	print("OBJECTIVES FAILED: %d" % fails if fails > 0 else "ok: objectives (%d deeds)" % TBDeeds.LIST.size())
	quit(1 if fails > 0 else 0)

func _data(w: TBWorld, only: PackedStringArray) -> void:
	ok(TBDeeds.LIST.size() > 250, "there are deeds")
	var ids := {}; var eras := {}
	for d in TBDeeds.LIST:
		ok(not ids.has(d["id"]), "id twice: " + d["id"]); ids[d["id"]] = true
		eras[d["era"]] = true
		ok(d["g"] >= 1 and d["g"] <= 3 and not (d["c"] as Array).is_empty(), "grade and conditions: " + d["id"])
		for l in 3: ok(String(d["n"][l]).length() > 2 and String(d["n"][l]).length() <= 44 and String(d["h"][l]).length() > 40 and String(d["h"][l]).length() <= 290, "words of %s, language %d: %d, %d" % [d["id"], l, String(d["n"][l]).length(), String(d["h"][l]).length()])
		ok(TBEmblem.exists(String(d["i"])) or ResourceLoader.exists("res://assets/objects/%s.png" % d["i"]), "sign of %s: %s" % [d["id"], d["i"]])
	ok(eras.size() == 13, "every age has deeds: %d" % eras.size())
	for k in TBDeeds.PLACES: ok(not (TBDeeds.PLACES[k]["p"] as PackedInt32Array).is_empty(), "place without land: " + k)
	for era in eras:
		if not only.is_empty() and not only.has(era): continue
		if only.is_empty() and not era in ["ancient", "timurid", "coldwar"]: continue                  # the other ages with an argument (tools/test_all.sh runs all)
		var g := world(era, w)
		ok(not TBDeeds.of(era, "nobody").is_empty(), "a deed for everyone in " + era)
		var tags := {}
		for d in TBDeeds.LIST: if d["era"] == era: for t in d["tags"]: tags[t] = true
		for t in tags:
			var n := TBDeeds.nation_of(g, t)
			ok(n > 0 and g.alive[n] != 0, "%s: no such nation %s" % [era, t])
			if n <= 0: continue
			g.set_human(n)
			var e := TBGlory.of(g, n)
			for d in TBDeeds.of(era, t):
				var m := TBDeeds.measure(g, n, d["c"], e)
				ok(not bool(m["done"]), "%s is done on the first day by %s" % [d["id"], t])
				ok((m["rows"] as Array).size() == (d["c"] as Array).size(), "rows of " + d["id"])
				for r in m["rows"]: ok(is_finite(r["have"]) and is_finite(r["need"]) and float(r["need"]) > 0.0 or d["era"] == "ancient", "numbers of %s: %s" % [d["id"], str(r)])
				for c in d["c"]:
					if c[0] == "stab": ok(int(c[1]) <= int(TBData.REGIMES[g.regime[n]]["stabCeil"]) - 8, "%s asks %s for more order than its government can keep" % [d["id"], t])
			var o: Array = e["offers"]
			ok(o.size() == 3, "%s %s: three goals, got %d" % [era, t, o.size()])
			var kinds := {}
			for i in o.size():
				kinds[String(o[i]["k"]) + str(o[i]["c"])] = true
				ok(int(o[i]["g"]) == i + 1, "one of each weight")
				ok(not bool(TBDeeds.measure(g, n, o[i]["c"], e)["done"]), "%s %s: an offered goal is already done: %s" % [era, t, str(o[i])])
			ok(kinds.size() == o.size(), "%s %s: the same goal twice" % [era, t])
			g.glory.clear()

func _rules(w: TBWorld) -> void:
	var g := world("timurid", w)
	var n := TBDeeds.nation_of(g, "ottoman_empire")
	ok(g.glory.is_empty(), "the AI has no record")
	g.set_human(n)
	var e := TBGlory.of(g, n)
	# ---- choosing
	ok(String(g.apply({"cmd": "ambDrop", "n": n})["err"]) == "amb_none", "nothing to give up")
	ok(not bool(g.apply({"cmd": "ambition", "n": n, "i": 9})["ok"]), "no tenth goal")
	ok(not bool(g.apply({"cmd": "ambition", "n": n + 1, "i": 0})["ok"]), "not for the AI")
	ok(bool(g.can({"cmd": "ambition", "n": n, "i": 1})["ok"]), "can() agrees")
	var snap := TBSave.snapshot(g)
	ok(bool(g.apply({"cmd": "ambition", "n": n, "i": 1})["ok"]), "a goal is chosen")
	ok(int(TBGlory.of(g, n)["cur"]["g"]) == 2 and (TBGlory.of(g, n)["offers"] as Array).is_empty(), "the one that was asked for")
	ok(String(g.apply({"cmd": "ambition", "n": n, "i": 0})["err"]) == "amb_busy", "one at a time")
	TBSave.restore(g, snap)
	ok((TBGlory.of(g, n)["cur"] as Dictionary).is_empty() and (TBGlory.of(g, n)["offers"] as Array).size() == 3, "Undo takes the choice back")
	# ---- a goal that is done pays once
	e = TBGlory.of(g, n)
	e["offers"] = [TBGlory._amb("grow", 1, [["lands", g.own_count(n) + 1]]), TBGlory._amb("trade", 2, [["trade", 99]])]
	g.apply({"cmd": "ambition", "n": n, "i": 0})
	TBGlory.tick(g)
	ok(int(e["ren"]) == 0 and not (e["cur"] as Dictionary).is_empty(), "not done yet")
	var free := -1
	for p in g.P: if g.owner[p] != n and g.owner[p] != 0 and g.own_count(g.owner[p]) > 3 and p != g.capital_of[g.owner[p]]: free = p; break
	g.cede(free, n)
	var gold0: float = g.gold[n]
	g.turn += 1; TBGlory.tick(g)
	ok(int(e["ren"]) == 10 and int(e["won"]) == 1 and g.gold[n] > gold0, "done: renown %d, gold %.0f -> %.0f" % [int(e["ren"]), gold0, g.gold[n]])
	ok((e["cur"] as Dictionary).is_empty() and (e["offers"] as Array).size() == 3, "the council speaks again at once")
	ok(String(g.log.back()["kind"]) == "amb" and int(g.log.back()["ok"]) == 1, "the chronicle has it")
	g.turn += 1; TBGlory.tick(g)
	ok(int(e["ren"]) == 10, "it pays once")
	# ---- a date that is missed costs nothing but time
	e["offers"] = [TBGlory._amb("trade", 1, [["trade", 99]])]
	g.apply({"cmd": "ambition", "n": n, "i": 0})
	g.turn += 21; TBGlory.tick(g)
	ok((e["cur"] as Dictionary).is_empty() and int(e["missed"]) == 1 and int(e["ren"]) == 10 and (e["offers"] as Array).is_empty(), "missed without a loss")
	g.turn += TBGlory.WAIT_LAPSE; TBGlory.tick(g)
	ok((e["offers"] as Array).size() == 3, "new goals after a pause")
	# ---- the news of the chronicle pays renown once
	g.log.append({"turn": g.turn, "kind": "realm", "a": n, "id": "anatolia"})
	g.turn += 1; TBGlory.tick(g)
	ok(int(e["ren"]) == 20, "a region united: %d" % int(e["ren"]))
	g.turn += 1; TBGlory.tick(g)
	ok(int(e["ren"]) == 20, "counted once: %d" % int(e["ren"]))
	# ---- a golden age
	ok(String(g.apply({"cmd": "bless", "n": n, "id": "trade"})["err"]) == "age_renown", "not famous enough")
	TBGlory.add_renown(e, 25)
	ok(TBGlory.age_ready(g, n), "ready")
	ok(String(g.apply({"cmd": "bless", "n": n, "id": "gold"})["err"]) == "unknown", "one of the four")
	var inc0: int = int(g.income(n)["gold"])
	ok(bool(g.apply({"cmd": "bless", "n": n, "id": "trade"})["ok"]), "the blessing is chosen")
	ok(int(g.income(n)["gold"]) > inc0 and TBGlory.in_age(g, n), "it pays: %d -> %d" % [inc0, int(g.income(n)["gold"])])
	ok(String(g.apply({"cmd": "bless", "n": n, "id": "arms"})["err"]) == "age_now", "one at a time")
	ok(int(e["ren"]) == 45 and TBGlory.age_have(e) == 5 and TBGlory.age_need(e) == 55, "the next asks for more")
	g.turn += TBGlory.AGE_TURNS
	ok(not TBGlory.in_age(g, n) and int(g.income(n)["gold"]) == inc0, "ten turns and it is over")
	# ---- a deed
	var d := TBDeeds.deed("after_ankara")
	ok(not (e["deeds"] as Dictionary).has("after_ankara"), "not yet")
	var k := 0
	for p in (TBDeeds.PLACES["anatolia"]["p"] as PackedInt32Array):
		if k >= 30: break
		if g.owner[p] != n: g.cede(p, n)
		k += 1
	g.year = 1420
	for p in g.owned(n): g.stab[p] = 90
	TBGlory.tick(g)
	ok((e["deeds"] as Dictionary).has("after_ankara"), "the deed is done: %s" % str(TBDeeds.measure(g, n, d["c"], e)))
	ok(int(e["ren"]) >= 45 + 25, "and pays")
	# ---- save, load, a damaged save
	var back := TBSave.from_dict(w, bytes_to_var(var_to_bytes(TBSave.to_dict(g))))
	ok(back != null and back.glory == g.glory, "a save keeps the record")
	var old := TBSave.to_dict(g); old.erase("glory")
	var ob := TBSave.from_dict(w, old)
	ok(ob != null and not TBGlory.of(ob, n).is_empty() and (TBGlory.of(ob, n)["offers"] as Array).size() == 3, "an older save opens and the council speaks")
	for junk in [5, {"x": 1}, {n: 3}, {n: {"tag": "ottoman_empire"}}, {n: {"tag": "ottoman_empire", "cur": {"k": "take", "c": [["own", PackedInt32Array([999999])]], "b": [0]}, "offers": ["a", {}], "deeds": {"zzz": 1, 4: 4}, "ren": NAN, "last": [1, {}], "gk": "zz", "gt": 99999999}},
			{n: {"tag": "q", "cur": {"k": "rival", "g": 3, "x": 88888, "turns": 20, "r": 10, "boon": "gold", "bv": 9, "since": 1, "until": 5, "b": [1], "c": [["above", 88888]]}}}, {"a": {}, -4: {}, 999999: {"tag": "q"}}]:
		var bad := TBSave.to_dict(g); bad["glory"] = junk
		var bg := TBSave.from_dict(w, bytes_to_var(var_to_bytes(bad)))
		if not (junk is Dictionary): ok(bg == null, "a record of the wrong type is refused"); continue
		ok(bg != null, "a damaged record is put right")
		if bg == null: continue
		for i in 2: bg.end_turn()
		ok((TBGlory.of(bg, n)["offers"] as Array).size() == 3 or not (TBGlory.of(bg, n)["cur"] as Dictionary).is_empty(), "and the game goes on: %s" % str(junk).left(60))
	# ---- the network: each player his own plans, everyone each other's fame
	var g2 := world("timurid", w)
	var m := TBDeeds.nation_of(g2, "france")
	g2.add_human(n); g2.add_human(m)
	g2.apply({"cmd": "ambition", "n": m, "i": 2})
	g2.glory[m]["ren"] = 33
	var sent := {}
	var cl := TBNetProto.restore_snapshot(w, TBNetProto.snapshot(g2, n, sent))
	ok(cl != null and (cl.glory[n]["offers"] as Array).size() == 3, "your own goals arrive")
	ok((cl.glory[m]["cur"] as Dictionary).is_empty() and (cl.glory[m]["offers"] as Array).is_empty() and int(cl.glory[m]["ren"]) == 33, "another's plans do not, his renown does")
	g2.log.append({"turn": g2.turn, "kind": "amb", "a": m, "ok": 1, "amb": {}, "r": 30})
	g2.apply({"cmd": "ambition", "n": n, "i": 0})
	TBNetProto.apply_delta(cl, TBNetProto.make_delta(g2, n, sent))
	ok(not (cl.glory[n]["cur"] as Dictionary).is_empty(), "a choice arrives with the next update")
	ok(not cl.log.any(func(l: Dictionary) -> bool: return String(l["kind"]) == "amb"), "what another's council wanted stays his business")
	ok(TBNetProto.fingerprint(g2, n, true) == TBNetProto.fingerprint(cl, n, false), "both sides hold the same")
	# ---- the same seed, the same goals
	var g3 := world("timurid", w); var g4 := world("timurid", w)
	g3.set_human(n); g4.set_human(n)
	ok(g3.glory == g4.glory, "the same seed gives the same goals")
