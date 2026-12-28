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
		for a in 5:
			for w in (3 if TBScenes.CITY.has(k) else 1): _check(TBScenes.named(k, a, w) != null, "%s, age %d, way %d" % [k, a, w])
	for id in TBScenes.ERA: _check(TBScenes.of_era(id) != null, "age picture " + id)
	_check(TBScenes._have.size() <= TBScenes.KEEP, "few pictures stay in memory (%d)" % TBScenes._have.size())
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
