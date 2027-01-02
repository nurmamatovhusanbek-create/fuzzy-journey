extends SceneTree
## The pace (docs/PACE.md): how often the player is stopped, counted over many turns. One thing to decide at a time, no court that asks the same thing again and again.
var fails := 0
func ok(c: bool, what: String) -> void:
	if not c: fails += 1; print("FAIL ", what)
func _init() -> void:
	var w := TBWorld.load_from("res://data")
	for spec in [["napoleonic", "prussia", 2], ["modern", "UZB", 1], ["timurid", "ottoman_empire", 3]]:
		var g := TBGame.new(w, TBWorld.load_era("res://data", spec[0]) if spec[0] != "modern" else {}, {"seed": spec[2]}); var n := g.nat_code.find(spec[1]); g.set_human(n); g.human_id = n
		var stops := 0; var turns := 0; var notes := 0; var asked := {}; var last_note := -99; var name := "%s %s" % [spec[0], spec[1]]
		for t in 50:
			if g.over or g.alive[n] == 0: break
			turns += 1; var here := 0; var soft := 0
			for e in g.pending.duplicate():
				if int(e["n"]) != n: continue
				var prop: bool = e["kind"] == "prop"
				if prop and bool(e.get("soft", false)): soft += 1; notes += 1
				elif (not prop or e["id"] != "call") and not TBEvents.is_news(e): here += 1
				if prop and not e["id"] in ["call", "ultimatum"]:
					var k := "%d/%s" % [int(e["from"]), e["id"]]; var gap: int = TBDiplo.PEACE_AGAIN if e["id"] in ["peace", "deal"] else TBDiplo.ASK_AGAIN
					ok(g.turn - int(asked.get(k, -999)) >= gap, "%s: %s asks again after %d turns" % [name, k, g.turn - int(asked.get(k, -999))]); asked[k] = g.turn
				g.apply({"cmd": "eventChoice", "n": n, "uid": e["uid"], "i": 1})
			ok(here <= 2, "%s turn %d: %d windows at once" % [name, g.turn, here]); ok(soft <= 1, "%s turn %d: %d notices at once" % [name, g.turn, soft])
			if soft > 0: ok(g.turn - last_note >= TBDiplo.OFFER_GAP, "%s turn %d: a court writes %d turns after the last" % [name, g.turn, g.turn - last_note]); last_note = g.turn
			stops += here; TBAI._nation(g, n); TBTurn.end_turn(g)
		print("%s: %d turns, %.2f windows and %.2f notices a turn" % [name, turns, float(stops) / turns, float(notes) / turns])
		ok(float(stops) / maxi(1, turns) <= 0.5, name + ": stopped too often"); ok(stops >= 4, name + ": nothing ever happens")
	print("PACE OK" if fails == 0 else "PACE FAIL %d" % fails); quit(1 if fails > 0 else 0)
