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
			for w in TBMapTowns.STYLES: _check(TBScenes.choose(k, a, w) != "", "%s, age %d, %s" % [k, a, w])
	for a in 6: _check(FileAccess.file_exists("res://data/towns_%d.pic" % a), "the towns of age %d" % a)
	for q in [["Samarkand", 66.97, 39.65, 1, "turan"], ["Kyiv", 30.5, 50.45, 1, "rus"], ["Beijing", 116.4, 39.9, 1, "china"], ["Kyoto", 135.8, 35.0, 1, "japan"], ["Delhi", 77.2, 28.6, 1, "india"], ["Cairo", 31.2, 30.0, 1, "arab"], ["Rome", 12.5, 41.9, 0, "med"], ["London", -0.1, 51.5, 1, "europe"], ["Tenochtitlan", -99.1, 19.4, 1, "mesoam"], ["Karakorum", 102.8, 47.2, 1, "steppe"],
		["Timbuktu", -3.0, 16.8, 1, "africa"], ["Angkor", 103.9, 13.4, 1, "seasia"], ["Istanbul", 29.0, 41.0, 2, "arab"], ["Moscow", 37.6, 55.75, 3, "rus"], ["Tehran", 51.4, 35.7, 2, "turan"], ["New York", -74.0, 40.7, 3, "europe"], ["Tunis", 10.2, 36.8, 1, "arab"], ["Madrid", -3.7, 40.4, 2, "med"], ["Berlin", 13.4, 52.5, 3, "europe"], ["Seoul", 127.0, 37.5, 1, "china"]]:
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
