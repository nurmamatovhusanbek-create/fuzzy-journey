extends SceneTree
## The world as it stood (TBBlocs) and wars that decide something: every code in the tables is a nation of its era, 1914 opens with its alliances, the dated wars are declared by
## the computer and never by a player, a colony a player takes over is free, split realms have harbours, and a beaten state cannot walk away with a free peace.
var bad := 0
func ck(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL ", what)

func _init() -> void:
	var w := TBWorld.load_from("res://data")
	for tab in [TBBlocs.PACTS, TBBlocs.RIVALS, TBBlocs.DEPENDENTS, TBBlocs.TREATIES, TBBlocs.WARS]:
		for era in tab:
			var codes := {}
			for x in TBWorld.load_era("res://data", era)["nations"]: codes[String(x["id"])] = true
			for row in tab[era]:
				for c in row: if c is String: ck(codes.has(c), "%s knows %s" % [era, c])
	for era in TBBlocs.MOBILISED:
		var codes := {}
		for x in TBWorld.load_era("res://data", era)["nations"]: codes[String(x["id"])] = true
		for c in TBBlocs.MOBILISED[era]: ck(codes.has(c), "%s knows %s" % [era, c])
	var g := TBGame.new(w, TBWorld.load_era("res://data", "ww1"), {"seed": 5})
	var id := func(c: String) -> int: return g.nat_code.find(c)
	var fr: int = id.call("france"); var ge: int = id.call("german_empire"); var au: int = id.call("austria_hungary"); var se: int = id.call("serbia"); var uk: int = id.call("british_empire"); var ka: int = id.call("kamerun")
	ck(g.get_rel(fr, id.call("russia")) == TBData.REL_ALLY and g.get_rel(ge, au) == TBData.REL_ALLY, "the blocs of 1914")
	ck(g.overlord[ka] == ge, "Kamerun answers to Berlin")
	ck(g.grudge[fr * g.N1 + ge] > 0 and g.grudge[ge * g.N1 + fr] > 0, "France and Germany are rivals")
	for n in range(1, g.N1): ck(TBDiplo.ally_count(g, n) <= TBDiplo.max_allies(g, n), "%s has no more allies than a court can hold" % g.nat_name[n])
	var ports := 0
	for p in g.owned(uk): if g.bl(p, TBData.B_PORT) > 0: ports += 1
	ck(ports >= 2 and ports <= TBGame.FIRST_PORTS, "the British Empire has harbours (%d)" % ports)
	ck(g.at_war(au) == false, "peace on the first day")
	g.set_human(ka); ck(g.overlord[ka] == 0, "a player answers to nobody")
	g.set_human(au)
	g.end_turn()
	ck(g.get_rel(au, se) != TBData.REL_WAR, "the player in Vienna decides for himself")
	ck(g.get_rel(ge, fr) == TBData.REL_WAR and g.get_rel(uk, ge) == TBData.REL_WAR, "the war of 1914 breaks out")
	# a beaten state gives land for its peace
	var g2 := TBGame.new(w, TBWorld.load_era("res://data", "ww1"), {"seed": 7})
	var a: int = g2.nat_code.find("german_empire"); var b: int = g2.nat_code.find("switzerland")
	g2.set_rel(a, b, TBData.REL_WAR)
	for p in g2.owned(b): g2.occupier[p] = a; g2.siege[p] = 0; g2.army[p] = 50
	g2.occ_rev += 1
	g2.war_score[a * g2.N1 + b] = 95; g2.war_score[b * g2.N1 + a] = 2; g2.war_turns[a * g2.N1 + b] = 6; g2.war_turns[b * g2.N1 + a] = 6
	ck(TBPeace.all_held(g2, a, b) and TBPeace.limit(g2, a, b) == TBPeace.budget(g2, a, b), "a country held whole signs what it is given")
	var land := g2.own_count(b)
	TBAI._seek_peace(g2, b)
	ck(g2.own_count(b) < land, "the beaten side pays with land (%d of %d left)" % [g2.own_count(b), land])
	# morale: a lost outpost of an empire is not a lost army
	var g3 := TBGame.new(w, TBWorld.load_era("res://data", "ww1"), {"seed": 7})
	TBWar.on_battle(g3, a, uk, 5, 100, 20, 20)
	ck(g3.morale[uk] > 65.0, "a lost outpost hardly shakes an empire (%.1f)" % g3.morale[uk])
	print("BLOCS OK" if bad == 0 else "BLOCS FAILED %d" % bad)
	quit(1 if bad > 0 else 0)
