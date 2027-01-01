extends SceneTree
## Hostile saves: a real save, mid-game, with one thing in it changed at random (a number, a name, an entry of a list, a whole field) and sealed again. It is either refused, or it loads into a
## game that plays on: two turns, the interface's own questions, a second save. The engine's errors are counted by whoever runs this (SCRIPT ERROR in the output fails it).
## -- rounds seed
const EVIL := [-1, -2147483648, 2147483647, 99999, 0, 255, -7, 1.0e30, "x", "", null, true, [], {}, [1, "a"], {"n": 5}]
const CH = preload("res://src/ui/chronicle.gd")
var r := RandomNumberGenerator.new()

func _evil() -> Variant: return EVIL[r.randi() % EVIL.size()]

## change one thing somewhere inside v; returns the changed value and appends the path to `way`
func _spoil(v: Variant, way: Array) -> Variant:
	if r.randf() < 0.08: way.append("="); return _evil()
	match typeof(v):
		TYPE_DICTIONARY:
			if v.is_empty(): return {"zz": _evil()}
			var k = v.keys()[r.randi() % v.size()]; way.append(k)
			if r.randf() < 0.12: v.erase(k); way.append("gone")
			else: v[k] = _spoil(v[k], way)
			return v
		TYPE_ARRAY:
			if v.is_empty() or r.randf() < 0.1: v.append(_evil()); way.append("+"); return v
			var i: int = r.randi() % v.size(); way.append(i); v[i] = _spoil(v[i], way); return v
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY:
			if v.is_empty(): return v
			for k in 1 + r.randi() % 4:
				var j: int = r.randi() % v.size(); way.append(j)
				v[j] = [-1, 99999, 2147483647, 255, -2147483648, 0, 7][r.randi() % 7] if typeof(v) != TYPE_PACKED_FLOAT32_ARRAY else [NAN, INF, -1.0e30, -5.0, 1.0e12][r.randi() % 5]
			return v
	way.append("="); return _evil()

func _init() -> void:
	TBI18n.load_lang("en")
	var a := OS.get_cmdline_user_args()
	var rounds: int = int(a[0]) if a.size() > 0 else 60
	r.seed = int(a[1]) if a.size() > 1 else 1
	var w := TBWorld.load_from("res://data")
	var g := TBGame.new(w, TBWorld.load_era("res://data", "ww1"), {"seed": 4})
	var me: int = g.nat_code.find("germany") if g.nat_code.find("germany") > 0 else 1
	g.add_human(me); g.human_id = me
	g.gold[me] = 1.0e6; g.dp[me] = 30.0
	for t in 6: g.end_turn(); g.apply({"cmd": "ask", "n": me, "kind": "nap", "t": 1 + r.randi() % g.N})
	g.apply({"cmd": "appoint", "n": me, "p": g.capital_of[me]}); g.apply({"cmd": "trade", "n": me, "t": 1 + r.randi() % g.N})
	var raw := var_to_bytes(TBSave.to_dict(g))
	var refused := 0; var played := 0
	for k in rounds:
		var d: Dictionary = bytes_to_var(raw)
		var way: Array = []
		# the lists and dictionaries hold the free-form parts: half of the attempts go there
		if r.randf() < 0.6:
			var f: String = ["log", "pending", "asks", "marches", "stats", "hist", "nap_expiry", "ev_fired", "ev_last", "access", "over", "winner", "turn", "year", "pk"][r.randi() % 15]
			if not d.has(f):
				var free: Array = d.keys().filter(func(q): return d[q] is Array or d[q] is Dictionary); f = free[r.randi() % free.size()]
			way.append(f); d[f] = _spoil(d[f], way)
		else:
			var k2 = d.keys()[r.randi() % d.size()]; way.append(k2); d[k2] = _spoil(d[k2], way)
		print("> ", k, " ", str(way).left(120))
		var h := TBSave.from_dict(w, d)
		if h == null: refused += 1; continue
		played += 1
		TBVision.sync(h)
		for e in h.log: CH.text(h, e)
		h.can({"cmd": "declareWar", "t": 2}); h.income(maxi(1, h.human_id))
		for e in h.pending.duplicate(): h.apply({"cmd": "eventChoice", "n": e.get("n", 1), "uid": e.get("uid", 0), "i": 0})
		h.end_turn(); h.end_turn()
		if TBSave.from_dict(w, bytes_to_var(var_to_bytes(TBSave.to_dict(h)))) == null: print("FAIL: what it became cannot be saved and loaded again")
	print("SAVE_FUZZ OK (%d refused, %d played on)" % [refused, played])
	quit(0)
