extends SceneTree
## AI aims over a long game: a state that declares war has an aim and keeps fighting for it, the map moves, and no state runs away with the world.
## Usage: -s tests/aims.gd [-- <era>]   (one era alone, so that the three can run side by side)
const ERAS := ["napoleonic", "ww1", "medieval"]
const TURNS := 200
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
func _run_world(era: String, seed_v: int) -> Dictionary:
	var w := TBWorld.load_from("res://data")
	var g := TBGame.new(w, TBWorld.load_era("res://data", era), {"seed": seed_v, "difficulty": "normal"})
	var aims := 0; var kinds := {}; var changes := 0
	var owner0: PackedInt32Array = g.owner.duplicate()
	var top0 := 0
	for n in range(1, g.N1): top0 = maxi(top0, g.own_count(n))
	for t in TURNS:
		g.end_turn()
		for n in range(1, g.N1):
			if g.alive[n] != 0 and g.aim_kind[n] != 0:
				aims += 1; kinds[g.aim_kind[n]] = int(kinds.get(g.aim_kind[n], 0)) + 1
	for p in g.P: if g.owner[p] != owner0[p] and g.owner[p] != 0 and owner0[p] != 0: changes += 1
	var alive := 0; var top := 0; var top_n := 0; var land := 0
	for n in range(1, g.N1):
		if g.alive[n] == 0 or n == g.rebel: continue
		alive += 1; land += g.own_count(n)
		if g.own_count(n) > top: top = g.own_count(n); top_n = n
	return {"aims": aims, "kinds": kinds, "changes": changes, "alive": alive, "top0": top0, "top": top, "name": g.dname(top_n), "land": land}
func _init() -> void:
	TBI18n.load_lang("en")
	var a := OS.get_cmdline_user_args()
	for e in (a if a.size() > 0 else ERAS):
		var r := _run_world(e, 3)
		var land: int = maxi(1, int(r["land"]))
		print("%-10s aims-turns %d kinds %s provinces changed hands %d of %d, alive %d, largest %s %d (at the start %d)" % [e, r["aims"], str(r["kinds"]), r["changes"], land, r["alive"], r["name"], r["top"], r["top0"]])
		_check(int(r["aims"]) > 50, "%s: states hold aims during the game (%d)" % [e, int(r["aims"])])
		_check(r["kinds"].size() >= 3, "%s: several kinds of aim occur (%s)" % [e, str(r["kinds"])])
		_check(int(r["changes"]) * 20 >= land, "%s: a hundred years move at least a twentieth of the map (%d of %d)" % [e, r["changes"], land])
		_check(int(r["alive"]) >= 15, "%s: the world keeps many states (%d)" % [e, r["alive"]])
		_check(int(r["top"]) <= maxi(land * 2 / 5, int(r["top0"]) * 5 / 4), "%s: no state runs away with the world (%s %d of %d)" % [e, r["name"], r["top"], land])
	print("AIMS OK" if fails == 0 else "AIMS FAIL %d" % fails)
	quit(fails)
