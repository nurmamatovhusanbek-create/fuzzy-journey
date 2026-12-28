extends SceneTree
## How alive is the world: -s tests/war_report.gd -- <era> <turns> <seed>. Counts wars, how they end, land that changes hands, armies against the land's people, and gold left idle.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var w := TBWorld.load_from("res://data")
	var g := TBGame.new(w, TBWorld.load_era("res://data", a[0]), {"seed": int(a[2])})
	var base := g.owner.duplicate(); var turns := int(a[1])
	var idle := 0.0; var idle_n := 0
	var t0 := Time.get_ticks_msec()
	for i in turns: g.end_turn()
	var k := {}; var ceded := 0; var big := 0
	for e in g.log:
		var kd := String(e["kind"])
		k[kd] = int(k.get(kd, 0)) + 1
		if kd == "ceded": ceded += int(e.get("k", 0))
		if kd == "war" and g.own_count(int(e["a"])) >= 25 and g.own_count(int(e["b"])) >= 25: big += 1
	var moved := 0; var fromn := 0
	for p in g.P:
		if g.owner[p] != base[p]:
			moved += 1
			if base[p] == 0: fromn += 1
	for n in range(1, g.N1):
		if g.alive[n] == 0 or n == g.rebel: continue
		idle += g.gold[n] / maxf(1.0, float(g.income(n)["gold"])); idle_n += 1
	var want := ["war", "peace", "ceded", "vassal", "annexed", "occupied", "liberated", "eliminated", "independence", "ally", "coalition", "formed", "ultimatum", "rebels"]
	var s := PackedStringArray()
	for x in want: s.append("%s=%d" % [x, int(k.get(x, 0))])
	print("%s seed %s, %d turns (%d ms/turn): %s | provinces ceded=%d, changed hands=%d (settled %d), wars between big states=%d, idle gold=%.0f turns of income" % [a[0], a[2], turns, (Time.get_ticks_msec() - t0) / turns, " ".join(s), ceded, moved, fromn, big, idle / maxf(1.0, idle_n)])
	quit()
