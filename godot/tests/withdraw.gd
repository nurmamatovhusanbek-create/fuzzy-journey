extends SceneTree
## A peace ends the occupation, and the army of each side that stood in the other's land walks home first (it used to pass to the land's owner and the player "lost all troops").
## Usage: -s tests/withdraw.gd
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
func _men(g: TBGame, n: int) -> int:
	var t := 0
	for p in g.P:
		if g.controller(p) == n: t += g.army[p]
	return t
func _scene(kind: String) -> void:
	var w := TBWorld.load_from("res://data")
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 8})
	var a := g.nat_code.find("france"); var b := -1
	for n in range(1, g.N1):
		if n != a and n != g.rebel and g.alive[n] != 0 and g.own_count(n) > 5 and g.overlord[n] == 0: b = n; break
	g.set_human(a); g.pending.clear()
	g.set_rel(a, b, TBData.REL_WAR)
	# a's army sits in two provinces of b's land (one far from any own land), b's army sits in one province of a's land
	var bl: Array = g.owned(b)
	var p1: int = bl[0]; var p2: int = bl[bl.size() - 1]
	var al: Array = g.owned(a)
	var q: int = al[0]
	g.occupier[p1] = a; g.army[p1] = 700; g.gen[p1] = 1 | (3 << 4)
	g.occupier[p2] = a; g.army[p2] = 300
	g.occupier[q] = b; g.army[q] = 400
	g.occ_rev += 1
	var ma := _men(g, a); var mb := _men(g, b)
	_check(g.army[p1] == 700, kind + ": setup")
	var r: Dictionary
	if kind == "white": r = g.apply({"cmd": "peace", "n": a, "t": b, "kind": "white", "_force": true})
	else: r = g.apply({"cmd": "peaceDeal", "n": a, "t": b, "gold": 0, "provs": [], "_force": true})
	_check(bool(r["ok"]), kind + ": the peace is signed (%s)" % str(r))
	_check(g.get_rel(a, b) == TBData.REL_PEACE and g.has_truce(a, b), kind + ": peace and a truce")
	_check(g.occupier[p1] == 0 and g.occupier[p2] == 0 and g.occupier[q] == 0, kind + ": the occupations lapse")
	_check(g.controller(p1) == b and g.army[p1] == 0 and g.army[p2] == 0, kind + ": nobody of a is left in b's land (%d, %d)" % [g.army[p1], g.army[p2]])
	_check(g.army[q] == 0, kind + ": nobody of b is left in a's land")
	_check(_men(g, a) == ma, kind + ": a keeps every man (%d before, %d after)" % [ma, _men(g, a)])
	_check(_men(g, b) == mb, kind + ": b keeps every man (%d before, %d after)" % [mb, _men(g, b)])
	var entry := {}
	for e in g.log:
		if String(e.get("kind", "")) == "withdrew" and int(e["a"]) == a: entry = e
	_check(not entry.is_empty() and int(entry["k"]) == 2 and int(entry["men"]) == 1000, kind + ": the chronicle notes the withdrawal (%s)" % str(entry))
	if not entry.is_empty():
		var to := int(entry["p"])
		_check(g.owner[to] == a and g.occupier[to] == 0, kind + ": the biggest army went to a province of its own")
		_check(g.army[to] >= 700, kind + ": ... with its men (%d)" % g.army[to])
		_check(TBGenerals.count(g, a) >= 1, kind + ": the general went with them")
func _init() -> void:
	_scene("white")
	_scene("deal")
	# a nation with no land left of its own keeps its men where they stand (nothing to walk to)
	var w := TBWorld.load_from("res://data")
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 8})
	var a := g.nat_code.find("france"); var b := -1
	for n in range(1, g.N1):
		if n != a and n != g.rebel and g.alive[n] != 0 and g.own_count(n) > 5: b = n; break
	var d := TBWar.withdraw(g, 0, b)
	_check(int(d["k"]) == 0, "nation 0 has no army to withdraw")
	print("WITHDRAW OK" if fails == 0 else "WITHDRAW FAIL %d" % fails)
	quit(fails)
