extends SceneTree
## The painted pictures (TBScenes): every kind exists for every age and way of building, every event leads to a picture, and only a few stay in memory. Headless.
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL ", what)
func _init() -> void:
	var kinds := {}
	for t in [TBScenes.RANDOM, TBScenes.ICON, TBScenes.CATS]:
		for k in t: kinds[t[k]] = true
	for w in TBScenes.WORDS: kinds[w[1]] = true
	for k in ["war", "ruin", "triumph", "pact", "trade", "court"]: kinds[k] = true
	for k in kinds:
		for a in 6:
			for l in TBScenes.LANDS:
				for salt in 3:
					var key := TBScenes.choose(k, a, l, salt); _check(key != "", "%s, age %d, %s" % [k, a, l])
					if key != "": _check(TBScenes.fits(TBScenes.gallery()[key]["w"], l) > 0, "%s, age %d: %s shows another land than %s" % [k, a, key, l])
					if key != "" and k in ["war", "court", "trade", "harvest", "faith"]:
						var far := 9
						for y in TBScenes.gallery()[key]["a"]: far = mini(far, absi(int(y) - a))
						_check(far <= 1, "%s, age %d, %s: %s is of a wholly other time" % [k, a, l, key])
	for k in TBScenes.gallery():
		for l in TBScenes.gallery()[k]["w"]: _check(l == "*" or TBScenes.LANDS.has(l), "%s: no land is called %s" % [k, l])
	# provinces lie in the land people would say, and in the one it was then
	var world := TBWorld.load_from("res://data"); var at := func(lon: float, lat: float) -> int:
		var best := -1; var d0 := 1e9
		for p in world.id.size():
			var d := Vector2((world.vlon[p] - lon) * cos(deg_to_rad(lat)), world.vlat[p] - lat).length_squared()
			if d < d0: d0 = d; best = p
		return best
	for q in [["Santa Fe", -105.9, 35.7, 1804, "farwest"], ["New York", -74.5, 41.5, 1804, "namerica"], ["Mexico City", -99.1, 19.4, 1500, "mesoam"], ["Cuzco", -72.0, -13.5, 1500, "samerica"], ["Paris", 2.35, 48.85, 1804, "europe"], ["Rome", 12.5, 41.9, 117, "med"],
		["Ankara", 32.8, 39.9, 1000, "med"], ["Ankara", 32.8, 39.9, 1402, "arab"], ["Cairo", 31.2, 30.0, 1400, "egypt"], ["Fez", -5.0, 34.0, 1200, "maghreb"], ["Isfahan", 51.7, 32.6, 1600, "persia"], ["Samarkand", 66.97, 39.65, 1400, "turan"], ["Karakorum", 102.8, 47.2, 1250, "steppe"],
		["Delhi", 77.2, 28.6, 1600, "india"], ["Beijing", 116.4, 39.9, 1400, "china"], ["Seoul", 127.0, 37.5, 1600, "korea"], ["Kyoto", 135.8, 35.0, 1600, "japan"], ["Angkor", 103.9, 13.4, 1200, "seasia"], ["Timbuktu", -3.0, 16.8, 1400, "africa"], ["Sydney", 150.9, -33.8, 1800, "oceania"], ["Nuuk", -51.0, 64.5, 1800, "polar"], ["Moscow", 37.6, 55.75, 1700, "rus"]]:
		var got := TBScenes.land(world, at.call(q[1], q[2]), q[3]); _check(got == q[4], "%s in %d lies in %s, not %s" % [q[0], q[3], q[4], got])
	# and each shows the nearest picture of its land: nothing from its other end, nothing that was not there yet, no empty sea
	for e in ["ancient", "medieval", "timurid", "discovery", "napoleonic", "ww1", "ww2", "modern"]:
		var g := TBGame.new(world, TBWorld.load_era("res://data", e) if e != "modern" else {}, {"seed": 3}); var ds: Array = []
		for p in range(0, world.id.size(), 3):
			var k := TBScenes.province_key(g, p); var d: Dictionary = TBScenes.gallery().get(k, {})
			if d.is_empty(): _check(false, "%s in %s has no picture" % [world.id[p], e]); continue
			_check(not d["w"].has("*"), "%s in %s shows no land (%s)" % [world.id[p], e, k])
			if e != "ancient" and not world.id[p].begins_with("ata"): _check(int((d["a"] as Array).min()) <= TBScenes.age(g.year), "%s in %s shows what came later (%s)" % [world.id[p], e, k])
			_check(int(d.get("s", -9999)) <= g.year, "%s in %s shows %s, which was not before %d" % [world.id[p], e, k, int(d.get("s", 0))])
			if d.has("p"): ds.append(TBScenes._km(Vector2(world.vlon[p], world.vlat[p]), d["p"]))
		ds.sort(); _check(ds[ds.size() / 2] < 1600.0 and ds[-1] < 6800.0, "%s: the pictures come from near by (median %d km, farthest %d)" % [e, ds[ds.size() / 2], ds[-1]])
	for q in [["Paris", 2.35, 48.85, 1914, ["h_empire", "wr_versailles.0", "wr_reichstag.0"]], ["Madrid", -3.7, 40.4, 1804, ["da_coronation.0", "da_eagles.0"]], ["Mecca", 39.8, 21.4, 1914, ["ai_const.0", "ai_const.1", "ar_istanbul5"]]]:
		var p: int = at.call(q[1], q[2]); var l := TBScenes.land(world, p, q[3])
		for k in ["triumph", "court", "pact", "faith"]:
			for salt in 5:
				var key := TBScenes.choose(k, TBScenes.age_in(l, q[3]), l, salt, {}, Vector2(q[1], q[2]), q[3]); _check(not q[4].has(key), "%s in %d shows %s" % [q[0], q[3], key])
	# every deed of history has its place, and its picture comes from there
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/deeds.json"))["deeds"]:
		var l := TBDeedPics.place(d["id"]); var key := TBDeedPics.key(d, null)
		_check(l != "*" or String(d["id"]) in ["magellan", "bojador"], "the place of the deed " + d["id"]); _check(TBScenes.gallery().has(key), "the picture of the deed " + d["id"])
		if l != "*" and TBScenes.gallery().has(key): _check(TBScenes.fits(TBScenes.gallery()[key]["w"], l) > 0, "the deed %s is of %s, its picture %s is not" % [d["id"], l, key])
	for a in 6: _check(FileAccess.file_exists("res://data/towns_%d.pic" % a), "the towns of age %d" % a)
	for q in [["Samarkand", 66.97, 39.65, 1, "turan"], ["Kyiv", 30.5, 50.45, 1, "rus"], ["Beijing", 116.4, 39.9, 1, "china"], ["Kyoto", 135.8, 35.0, 1, "japan"], ["Delhi", 77.2, 28.6, 1, "india"], ["Cairo", 31.2, 30.0, 1, "arab"], ["Rome", 12.5, 41.9, 0, "med"], ["London", -0.1, 51.5, 1, "europe"], ["Tenochtitlan", -99.1, 19.4, 1, "mesoam"], ["Karakorum", 102.8, 47.2, 1, "steppe"],
		["Timbuktu", -3.0, 16.8, 1, "africa"], ["Angkor", 103.9, 13.4, 1, "seasia"], ["Istanbul", 29.0, 41.0, 2, "arab"], ["Moscow", 37.6, 55.75, 3, "rus"], ["Tehran", 51.4, 35.7, 2, "turan"], ["New York", -74.0, 40.7, 3, "europe"], ["Manhattan", -74.0, 40.7, 1, "woods"], ["Cahokia", -90.0, 38.6, 0, "woods"], ["Santa Fe", -105.9, 36.5, 2, "woods"], ["Tahiti", -149.5, -17.6, 1, "isles"], ["Nuuk", -51.7, 64.2, 2, "woods"], ["Sydney", 151.2, -33.9, 3, "europe"], ["Tunis", 10.2, 36.8, 1, "arab"], ["Madrid", -3.7, 40.4, 2, "med"], ["Berlin", 13.4, 52.5, 3, "europe"], ["Seoul", 127.0, 37.5, 1, "china"]]:
		var st: String = TBMapTowns.STYLES[TBMapTowns.style(q[1], q[2], q[3])]; _check(st == q[4], "%s is built like %s, not %s" % [q[0], q[4], st])
	for id in TBScenes.ERA_ART: _check(TBScenes.of_era(id) != null, "age picture " + id)
	for id in ["ancient", "roman", "medieval", "mongol", "timurid", "discovery", "gunpowder", "napoleonic", "victorian", "ww1", "ww2", "coldwar", "modern"]: _check(TBScenes.ERA_ART.has(id), "a painting announces " + id)
	for k in TBScenes.gallery(): _check(FileAccess.file_exists("res://data/art/%s.pic" % k), "the file of " + k)
	_check(TBScenes._have.size() <= TBScenes.KEEP, "few pictures stay in memory (%d)" % TBScenes._have.size())
	# the rulers' portraits: every one names a ruler the ages begin with, and its file is there
	var who: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/portraits.json")); var rulers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rulers.json"))
	_check(who.size() >= 100, "a hundred rulers have their portrait (%d)" % who.size())
	for k: String in who:
		_check(FileAccess.file_exists("res://data/portraits/%s.pic" % who[k]["f"]), "the portrait of " + k)
		_check((rulers[k.get_slice("/", 0)] as Array).any(func(r: Dictionary) -> bool: return String(r["nation"]).to_lower() == k.get_slice("/", 1) and r["name"]["en"] == who[k]["n"]), "the ruler of " + k)
	var rnd: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/events/random.json")); var seen := {}; var n := 0
	var stack: Array = [rnd]
	while not stack.is_empty():
		var o: Variant = stack.pop_back()
		if o is Array: stack.append_array(o)
		elif o is Dictionary:
			if o.has("id") and o.has("cat"): _check(TBScenes.RANDOM.has(o["id"]), "random event without its own picture: %s" % o["id"]); n += 1
			stack.append_array((o as Dictionary).values())
	for f in DirAccess.get_files_at("res://data/events"):
		if not f.begins_with("sched_") or not f.ends_with(".json"): continue
		stack = [JSON.parse_string(FileAccess.get_file_as_string("res://data/events/" + f))]
		while not stack.is_empty():
			var o: Variant = stack.pop_back()
			if o is Array: stack.append_array(o)
			elif o is Dictionary:
				if o.has("title") and o.has("icon"):
					var e: Dictionary = (o as Dictionary).duplicate(); e["kind"] = "sched"
					var k := TBScenes.of_event(e); _check(kinds.has(k), "%s -> %s" % [e["title"], k]); seen[k] = int(seen.get(k, 0)) + 1; n += 1
				stack.append_array((o as Dictionary).values())
	print("SCENES ", "OK" if fails == 0 else "FAIL", " events ", n, " dated by picture ", seen)
	quit(0 if fails == 0 else 1)
