extends SceneTree
## An enemy who is winning puts his terms before a player, warns when it is the last time, and then dictates the peace; and nobody starts a war he cannot win.
const D = preload("res://src/engine/data.gd")
var fails := 0
func _ck(c: bool, m: String) -> void:
	if not c: fails += 1; print("FAIL: ", m)

func _init() -> void:
	var w := TBWorld.load_from("res://data")
	for easy in [false, true]:
		var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 5, "difficulty": "easy" if easy else "normal"})
		var h: int = g.nat_code.find("prussia"); var f: int = g.nat_code.find("france")
		g.set_human(h); g.set_rel(h, f, D.REL_WAR); g.turn = 40
		var i1: int = f * g.N1 + h
		g.war_turns[i1] = 2; g.war_turns[h * g.N1 + f] = 2; g.war_score[i1] = 60
		TBDiplo.ai_terms(g, f)
		_ck(g.pending.is_empty(), "no terms in the first turns of a war")
		g.war_turns[i1] = 12; g.war_score[i1] = 5
		TBDiplo.ai_terms(g, f)
		_ck(g.pending.is_empty(), "and none from an enemy who is not winning")
		var lost: Array = []
		for p in g.owned(h):
			if lost.size() >= 4: break
			if g.capital_of[h] != p: g.occupier[p] = f; g.siege[p] = 0; lost.append(p)
		g.occ_rev += 1; g.war_score[i1] = 60
		for t in 12:
			if not g.pending.is_empty(): break
			g.turn += 1; TBDiplo.ai_terms(g, f)
		_ck(g.pending.size() == 1 and String(g.pending[0]["id"]) == "deal", "a winning enemy lays down terms")
		if g.pending.is_empty(): continue
		_ck(not TBDiplo.final_offer(g, f, h), "the first time is not the last")
		var own0: int = g.own_count(h)
		g.apply({"cmd": "eventChoice", "n": h, "uid": g.pending[0]["uid"], "i": 1})
		_ck(g.get_rel(h, f) == D.REL_WAR and g.own_count(h) == own0, "no means no: the war goes on")
		TBDiplo.ai_terms(g, f)
		_ck(g.pending.is_empty(), "he does not ask again at once")
		_ck(TBDiplo.refused_terms(g, f, h) == 1, "one refusal is remembered")
		g.war_turns[i1] = 30; g.war_turns[h * g.N1 + f] = 30
		g.turn += TBDiplo.PEACE_AGAIN + 1
		for t in 12:
			if not g.pending.is_empty(): break
			g.turn += 1; TBDiplo.ai_terms(g, f)
		_ck(g.pending.size() == 1 and TBDiplo.final_offer(g, f, h), "the second time the window says it is the last")
		if g.pending.is_empty(): continue
		g.apply({"cmd": "eventChoice", "n": h, "uid": g.pending[0]["uid"], "i": 1})
		g.turn += TBDiplo.PEACE_AGAIN + 1
		for t in 4:
			if g.get_rel(h, f) != D.REL_WAR: break
			g.turn += 1; TBDiplo.ai_terms(g, f)
		_ck(g.get_rel(h, f) != D.REL_WAR and g.own_count(h) < own0, "then he dictates: %d of %d provinces left" % [g.own_count(h), own0])
		_ck(g.log.any(func(e: Dictionary) -> bool: return String(e["kind"]) == "dictated" and int(e["b"]) == h), "the annals tell of it")
		_ck(g.own_count(h) > own0 / 3, "a dictated peace is not the end of the country")
		_ck(TBDiplo.dictate_at(g) == (TBDiplo.DICTATE_EASY if easy else TBDiplo.DICTATE), "an easy game is more patient")
	# ---- a player who answers yes gets his peace
	var g2 := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 6})
	var h2: int = g2.nat_code.find("prussia"); var f2: int = g2.nat_code.find("france")
	g2.set_human(h2); g2.set_rel(h2, f2, D.REL_WAR); g2.turn = 40; g2.war_turns[f2 * g2.N1 + h2] = 12; g2.war_score[f2 * g2.N1 + h2] = 50
	for p in g2.owned(h2).slice(0, 3): g2.occupier[p] = f2
	for t in 12:
		if not g2.pending.is_empty(): break
		g2.turn += 1; TBDiplo.ai_terms(g2, f2)
	_ck(not g2.pending.is_empty(), "terms are offered")
	if not g2.pending.is_empty(): g2.apply({"cmd": "eventChoice", "n": h2, "uid": g2.pending[0]["uid"], "i": 0}); _ck(g2.get_rel(h2, f2) != D.REL_WAR, "signing ends the war")
	# ---- hopeless wars
	var g3 := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 5})
	var big: int = g3.nat_code.find("russian_empire"); var tiny := 0
	for n in range(1, g3.N1): if g3.alive[n] != 0 and n != g3.rebel and g3.own_count(n) > 0 and (tiny == 0 or TBDiplo.power(g3, n) < TBDiplo.power(g3, tiny)): tiny = n
	_ck(TBAI._war_odds(g3, tiny, big, TBDiplo.power(g3, tiny), TBDiplo.power(g3, big)) < TBAI.WAR_ODDS, "a dwarf does not march on an empire")
	_ck(TBAI._war_odds(g3, big, tiny, TBDiplo.power(g3, big), 0.0) > TBAI.WAR_ODDS, "an empire may march on a dwarf")
	print("TERMS ", "OK" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails > 0 else 0)
