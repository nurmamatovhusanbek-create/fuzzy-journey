extends SceneTree
## What an army costs (docs/POLISH_TRACKER.md H8): in every era the peace army takes a noticeable but bearable share of the income, nobody opens a campaign in debt or with an empty purse, the Raise bar's
## price agrees with the income sheet, and a computer state on an empty purse stops recruiting and sends men home after a war. Run: godot --headless -s tests/upkeep.gd
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
func _init() -> void:
	var w := TBWorld.load_from("res://data")
	for e in ["ancient", "roman", "medieval", "mongol", "timurid", "discovery", "gunpowder", "napoleonic", "victorian", "ww1", "ww2", "coldwar"]:
		var g := TBGame.new(w, TBWorld.load_era("res://data", e), {"seed": 5})
		var share: Array = []; var debt := 0; var purse_min := 99.0
		for n in range(1, g.N1):
			if g.alive[n] == 0 or n == g.rebel or g.own_count(n) < 5: continue
			var i: Dictionary = g.income(n)
			share.append(float(i["upkeep"]) / maxf(1.0, float(i["gold"])))
			if int(i["net"]) < 0: debt += 1
			purse_min = minf(purse_min, g.gold[n] / maxf(1.0, float(i["gold"])))
		share.sort(); var med: float = share[share.size() / 2]
		print("%-11s peace army %2d %% of the income (median), most %2d %%, purse at least %.2f of a turn" % [e, roundi(med * 100.0), roundi(float(share[-1]) * 100.0), purse_min])
		_check(med >= 0.10 and med <= 0.40, "%s: the peace army takes 10 to 40 %% of the income (%.2f)" % [e, med])
		_check(debt == 0, "%s: nobody opens in debt (%d do)" % [e, debt])
		_check(purse_min > 0.05, "%s: nobody opens with an empty purse (%.2f)" % [e, purse_min])
	# the bar and the sheet agree
	var g2 := TBGame.new(w, TBWorld.load_era("res://data", "victorian"), {"seed": 5})
	var fr: int = g2.nat_code.find("france"); g2.set_human(fr)
	var cap: int = g2.capital_of[fr]
	var u0: int = int(g2.income(fr)["upkeep"]); var k: int = g2.keep_cost(fr, cap, 5000)
	g2.army[cap] += 5000; g2.touch(cap)
	var du: int = int(g2.income(fr)["upkeep"]) - u0
	_check(absi(du - k) <= maxi(2, k / 50), "the bar's upkeep agrees with the sheet (%d and %d)" % [k, du])
	_check(absf(g2.gold[fr] - g2.purse(fr) * float(g2.diff["startGold"]) / 100.0) < maxf(50.0, g2.gold[fr] * 0.25), "the player opens with about a turn's income")
	# after a war the men go home
	var au: int = g2.nat_code.find("austria_hungary"); var ac: int = g2.capital_of[au]
	g2.turn = 10; g2.army[ac] = int(g2.army[ac]) * 6; g2.mp[au] = 8.0; g2.touch(ac)
	var before := 0
	for p in g2.owned(au): before += g2.army[p]
	TBAI._nation(g2, au)
	var after := 0
	for p in g2.owned(au): after += g2.army[p]
	_check(after < before, "a state at peace with six times its peace army sends men home (%d, then %d)" % [before, after])
	print("UPKEEP OK" if fails == 0 else "UPKEEP FAIL %d" % fails); quit(fails)
