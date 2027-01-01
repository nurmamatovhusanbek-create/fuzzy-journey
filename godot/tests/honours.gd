extends SceneTree
func _init() -> void:
	var w := TBWorld.load_from("res://data")
	var fails := 0
	TBI18n.load_lang("en")
	var g := TBGame.new(w, TBWorld.load_era("res://data", "gunpowder"), {"seed": 8})
	var a := g.nat_code.find("france"); g.set_human(a)
	var cfg := {"honours": {}}
	for it in TBHonours.LIST:
		for k in ["honour_" + it[0], "honour_" + it[0] + "_d"]:
			if not TBI18n.has_key(k): print("missing ", k); fails += 1
	for lang in ["en", "ru", "uz"]:
		TBI18n.load_lang(lang)
		for id in TBModals.CODEX:
			for k in ["codex_%s_t" % id, "codex_%s_b" % id]:
				if not TBI18n.has_key(k): print("missing ", lang, " ", k); fails += 1
		for it in TBHonours.LIST:
			if not TBI18n.has_key("honour_" + it[0]): print("missing ", lang, " honour_", it[0]); fails += 1
	TBI18n.load_lang("en")
	var signs := {}
	for it in TBHonours.LIST:
		if not TBEmblem.exists(TBEmblem.id_of(String(it[1]))): print("no sign: ", it[0], " ", it[1]); fails += 1
		if signs.has(it[0]): print("twice: ", it[0]); fails += 1
		signs[it[0]] = 1
	for lang in ["en", "ru", "uz"]:
		TBI18n.load_lang(lang)
		for s in TBHonours.SETS: if not TBI18n.has_key("hset_" + String(s)): print("missing hset_", s); fails += 1
		for r in TBHonours.RANKS.size(): if not TBI18n.has_key("rank_%d" % r): print("missing rank_", r); fails += 1
	TBI18n.load_lang("en")
	var fresh := TBHonours.record(g, cfg, TBHonours.on_state(g, cfg))
	print("turn 0 earned: ", fresh)
	if not fresh.is_empty(): print("earned before a turn was played: ", fresh); fails += 1
	g.gold[a] = int(TBDeeds.gold_unit(g, a) * 6.0)
	fresh = TBHonours.record(g, cfg, TBHonours.on_state(g, cfg))
	if not "treasure" in fresh: print("no treasure"); fails += 1
	if TBHonours.record(g, cfg, TBHonours.on_state(g, cfg)).size() != 0: print("twice"); fails += 1     # never twice
	var e := {"kind": "occupied", "a": a, "b": 3, "p": 1}
	if not "first_blood" in TBHonours.on_log(g, e, cfg): print("no first blood"); fails += 1
	if TBHonours.tally(cfg, "taken") != 1: print("taken not counted"); fails += 1
	# a deed goes into the book once; points and rank follow
	var p0 := TBHonours.points(cfg)
	if not TBHonours.record_deed(g, cfg, String(TBDeeds.LIST[0]["id"])) or TBHonours.record_deed(g, cfg, String(TBDeeds.LIST[0]["id"])): print("deed book"); fails += 1
	if TBHonours.points(cfg) <= p0: print("a deed pays no points"); fails += 1
	var seen := 0
	for t in 110:
		g.end_turn()
		while seen < g.log.size(): TBHonours.record(g, cfg, TBHonours.on_log(g, g.log[seen], cfg)); seen += 1
		TBHonours.turn_played(g, cfg)
		TBHonours.record(g, cfg, TBHonours.on_state(g, cfg))
	print("after 110 turns: ", cfg["honours"].keys(), " ", TBHonours.rank(cfg), " ", cfg["records"])
	if not cfg["honours"].has("veteran"): print("no veteran"); fails += 1
	if int(cfg["records"]["turns"]["v"]) != g.turn: print("record of turns"); fails += 1
	# the settings file may hold anything: what does not fit is dropped, what does stays
	var keep: Dictionary = (cfg["honours"] as Dictionary).duplicate()
	cfg["honours"][5] = "x"; cfg["honours"]["bad"] = {"a": 1}; cfg["deeds"]["nothing"] = {"y": 1, "n": "x"}; cfg["tally"]["turns_x"] = -4; cfg["tally"]["ages"] = {"ancient": "many"}; cfg["records"]["lands"] = 7
	TBHonours.mend(cfg)
	if cfg["honours"] != keep or cfg["deeds"].has("nothing") or cfg["tally"].has("turns_x") or cfg["records"].has("lands"): print("mend"); fails += 1
	print("HONOURS ", "OK" if fails == 0 else "FAIL")
	quit(1 if fails > 0 else 0)
