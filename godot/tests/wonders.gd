extends SceneTree
## The wonders of the world (engine/wonders.gd): each has a place with land under it, years that make sense, a name, a story and a picture; who holds them; the hidden task: silent until a third wonder with one taken,
## each step once, one a turn, a vassal's count, an enemy's army takes it away; an old or hostile save; the medals of the book that nobody is told about. Usage: -s tests/wonders.gd
var fails := 0
func ok(c: bool, what: String) -> void:
	if not c: fails += 1; print("FAIL: ", what)
func steps(g: TBGame) -> Array: return g.log.filter(func(l: Dictionary) -> bool: return l["kind"] == "wonder")

func _init() -> void:
	var w := TBWorld.load_from("res://data"); var at := TBWonders.places(w); var ids := {}
	for l in ["en", "ru", "uz"]:
		TBI18n.load_lang(l)
		for i in TBWonders.count(): ok(TBI18n.has_key("wd_" + TBWonders.id_of(i)) and TBI18n.T("wd_" + TBWonders.id_of(i) + "_d").length() in range(60, 231), "%s: words of %s" % [l, TBWonders.id_of(i)])
	TBI18n.load_lang("en")
	for i in TBWonders.count():
		var x: Array = TBWonders.LIST[i]; ok(not ids.has(x[0]), "twice: " + x[0]); ids[x[0]] = true
		ok(at[i] >= 0 and at[i] < w.P, "no land under " + x[0]); ok(int(x[3]) < int(x[4]), "years of " + x[0])
		ok(TBMapWonders.cell_of(i, 1900) < 40, "picture of " + x[0])
	for k in TBMapWonders.PIC: ok(ids.has(k), "second picture of " + k)
	for k in TBMapWonders.SIZE: ok(ids.has(k), "size of " + k)
	var im := Image.new(); im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://data/wonders.pic")); ok(im.get_width() == 2048 and im.get_height() == 1280, "the sheet of pictures")
	for i in TBWonders.count():
		for y in [-400, 1500, 1900]: var l := TBMapWonders.large(i, y); ok(l != null and l.get_width() == 512 and l.get_height() == 512, "the large picture of %s in %d" % [TBWonders.id_of(i), y])
	ok(TBMapWonders._large.size() <= 2, "large pictures do not pile up")
	if im.get_width() == 2048:
		for c in 40:
			var full := 0
			for y in range(8, 256, 16): for x in range(8, 256, 16): full += 1 if im.get_pixel(c % 8 * 256 + x, c / 8 * 256 + y).a > 0.9 else 0
			ok(full > 12, "cell %d is empty" % c)
	ok(TBWonders.standing(-218).has(TBWonders.index_of("pharos")) and not TBWonders.standing(1400).has(TBWonders.index_of("pharos")) and not TBWonders.standing(1400).has(TBWonders.index_of("registan")) and TBWonders.standing(1420).has(TBWonders.index_of("registan")), "they stand in their years only")
	# ---- the task
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 7}); var n := 0
	for m in range(1, g.N1): if g.nat_code[m] == "france": n = m
	g.human[n] = 1; g.human_id = n; var e := TBGlory.ensure(g, n); var all := TBWonders.standing(g.year); var w0: int = TBWonders.held(g, n).size()
	ok(w0 == 1 and int(e["w0"]) == 1 and not TBWonders.known(e), "France begins with one"); var ren: int = e["ren"]
	TBWonders.tick(g, n, e); ok(steps(g).is_empty(), "silent at first")
	var rest: Array = Array(all).filter(func(i: int) -> bool: return not TBWonders.is_held(g, n, i))
	var take := func(i: int) -> void: g.owner[at[i]] = n; g.occupier[at[i]] = 0
	take.call(rest[0]); TBWonders.tick(g, n, e); ok(steps(g).is_empty(), "two are not enough")
	take.call(rest[3]); g.occupier[at[rest[3]]] = 3 if n != 3 else 4; TBWonders.tick(g, n, e); ok(steps(g).is_empty(), "one under an enemy's army does not count")
	g.occupier[at[rest[3]]] = 0; TBWonders.tick(g, n, e); ok(steps(g).size() == 1 and int(steps(g)[0]["k"]) == 1 and int(e["ren"]) == ren + 20 and TBWonders.known(e), "the third brings it to light")
	TBWonders.tick(g, n, e); ok(steps(g).size() == 1, "each step once")
	for i in rest: if TBWonders.held(g, n).size() < 6 and TBWonders.of(g, at[i]).size() == 1: take.call(i)          # (the Wall and the Forbidden City share a province: two at once)
	TBWonders.tick(g, n, e); ok(steps(g).size() == 1, "six: not yet")
	var v: int = TBWonders.holder(g, rest.back()); g.overlord[v] = n; TBWonders.tick(g, n, e); ok(steps(g).size() == 2, "a vassal's wonder is yours"); g.overlord[v] = 0
	for i in rest: take.call(i)
	TBWonders.tick(g, n, e); TBWonders.tick(g, n, e); ok(steps(g).size() == 3 and int(steps(g)[2]["have"]) == all.size() and int(e["wk"]) == 3, "all of them")
	# ---- who begins with many must take one as well
	var r := TBGame.new(w, TBWorld.load_era("res://data", "roman"), {"seed": 7}); var ro := 0
	for m in range(1, r.N1): if r.nat_code[m] == "roman_empire": ro = m
	r.human[ro] = 1; r.human_id = ro; var er := TBGlory.ensure(r, ro); ok(int(er["w0"]) >= 9, "Rome holds most of them: %d" % int(er["w0"]))
	for i in 4: r.end_turn() if r.has_method("end_turn") else TBTurn.end_turn(r)
	ok(steps(r).is_empty() or TBWonders.held(r, ro).size() > int(er["w0"]), "and is told nothing for what it began with")
	# ---- an old file, a hostile file
	e.erase("w0"); e.erase("wk"); TBGlory.repair(g); ok(int(g.glory[n]["w0"]) == all.size() and int(g.glory[n]["wk"]) == 0, "an old record begins with what it holds")
	g.glory[n]["wk"] = "x"; g.glory[n]["w0"] = NAN; TBGlory.repair(g); ok(g.glory[n]["wk"] is int and g.glory[n]["w0"] is int, "a hostile record is mended"); TBWonders.tick(g, n, g.glory[n])
	# ---- finished and lost in their year
	var c := TBGame.new(w, TBWorld.load_era("res://data", "victorian"), {"seed": 7}); c.log.clear(); c.year = 1889; c.month_idx = 0; TBWonders.years(c); ok(c.log.size() == 1 and c.log[0]["id"] == "eiffel" and c.log[0]["kind"] == "raised", "1889"); c.month_idx = 6; TBWonders.years(c); ok(c.log.size() == 1, "told once")
	c.log.clear(); c.month_idx = 0; c.year = 1323; TBWonders.years(c); ok(c.log.size() == 1 and c.log[0]["kind"] == "fallen", "1323"); for l in c.log: ok(TBChron.text(c, l).contains("Lighthouse"), "in words: " + TBChron.text(c, l))
	# ---- the book
	var cfg := {}; var total: int = TBHonours.LIST.size()
	ok(TBHonours.total(cfg) == total and TBHonours.found(cfg).is_empty() and not TBHonours.LIST.any(func(it: Array) -> bool: return String(it[0]).begins_with("wonders")), "the Hall says nothing of them")
	var got := TBHonours.on_log(g, {"kind": "wonder", "a": n, "k": 1, "have": 3}, cfg); ok(got.has("wonders_1"), "the medal"); TBHonours.record(g, cfg, got); ok(TBHonours.total(cfg) == total + 4 and TBHonours.count(cfg) == 1 and TBHonours.points(cfg) == 10, "and now the cabinet is there")
	ok(TBHonours.on_log(g, {"kind": "wonder", "a": n + 1, "k": 1, "have": 3}, cfg).is_empty(), "not for another's")
	TBHonours.turn_played(g, cfg); ok(TBHonours.bag_size(cfg, "wonders") == all.size(), "the wonders held are noted"); TBHonours.mend(cfg); ok(TBHonours.bag_size(cfg, "wonders") == all.size(), "and kept")
	for i in TBWonders.count(): cfg["tally"]["wonders"][TBWonders.id_of(i)] = 1
	ok(TBHonours.on_state(g, cfg).has("wonders_book"), "the whole list")
	print("WONDERS FAILED: %d" % fails if fails > 0 else "ok: wonders (%d, %d stand in %d)" % [TBWonders.count(), all.size(), g.year]); quit(1 if fails > 0 else 0)
