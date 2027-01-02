extends SceneTree
## What stands on the map: every nation of every age has a soldier of its own and, from 1917 on, a tank that fits its time; the sheets are whole; every nation of the present day has its real flag.
var fails := 0
func ok(c: bool, what: String) -> void:
	if not c: fails += 1; print("FAIL ", what)
func _sheet(path: String, size: Vector2i) -> Image:
	var im := Image.new(); var good: bool = im.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) == OK
	ok(good and im.get_size() == size, "%s is a picture of %s" % [path, size]); im.convert(Image.FORMAT_RGBA8)
	return im
func _full(im: Image, r: Rect2i) -> bool: return not im.get_region(r).is_invisible()
func _init() -> void:
	var w := TBWorld.load_from("res://data")
	var men := _sheet("res://data/soldiers.pic", Vector2i(1536, 2048)); var M := Vector2i(TBScenes.MAN)
	for c in TBScenes.MEN.size():
		for part in 2: ok(_full(men, Rect2i(Vector2i(c % 8, (c / 8) * 2 + part) * M, M)), "figure %s has its %s" % [TBScenes.MEN[c], ["body", "coat"][part]])
	for l in TBScenes.LANDS:
		var row: Array = TBScenes.FIGHTS.get(l, []); ok(row.size() == 4, "fighters for every age of " + l)
		for who in row: ok(TBScenes.MEN.has(who), "the sheet has %s" % who)
	var C := Vector2i(TBMapTowns.CELL)
	for a in 6:
		var t := _sheet("res://data/towns_%d.pic" % a, Vector2i(C.x * 10, C.y * (TBMapTowns.STYLES.size() + int(a == 2))))
		for r in TBMapTowns.STYLES.size() + int(a == 2):
			for c in 10: ok(_full(t, Rect2i(Vector2i(c, r) * C, C)), "age %d, row %d: building %d is drawn" % [a, r, c])
	var drab: int = TBScenes.MEN.find("helmet"); var seen := {}
	for era in ["ancient", "roman", "medieval", "mongol", "timurid", "discovery", "gunpowder", "napoleonic", "victorian", "ww1", "ww2", "coldwar", "modern"]:
		var g := TBGame.new(w, TBWorld.load_era("res://data", era) if era != "modern" else {}, {"seed": 3}); var y0: int = g.year
		for y in [y0, 1916, 1925, 1943, 1965, 2024]:
			if y < y0: continue
			g.year = y
			for n in range(1, g.nat_code.size()):
				if g.alive[n] == 0: continue
				var c := TBScenes.man_of(g, n); var t := TBScenes.tank_of(g, n); seen[c] = true; seen[t] = true
				ok(c >= 0 and not TBScenes.is_tank(c), "%s %d %s: a man" % [era, y, g.nat_code[n]]); ok((c in [drab, drab + 1]) == (y >= 1915), "%s %d: the uniform of the time" % [era, y])
				ok(t == -1 if y < 1917 else TBScenes.is_tank(t), "%s %d %s: a tank in its time" % [era, y, g.nat_code[n]])
				if y >= 1980 and t >= 0: ok(TBScenes.MEN[t] in ["abrams", "t90", "leopard"], "a tank of today")
		if era == "modern":
			TBFlags.cur_era = load("res://src/ui/main.gd").g_era(g)
			for n in range(1, g.nat_code.size()):
				if g.alive[n] != 0: ok(TBFlags.historical(g.nat_code[n], TBFlags.cur_era) != null, "the real flag of %s" % g.nat_code[n])
	for c in TBScenes.MEN.size(): ok(seen.has(c), "%s is used somewhere" % TBScenes.MEN[c])
	print("FIGURES ", "OK" if fails == 0 else "%d fails" % fails); quit(1 if fails > 0 else 0)
