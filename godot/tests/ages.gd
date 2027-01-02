extends SceneTree
## The thirteen ages behind the title (TBAges, TBGlobeFlags): each is built on a worker exactly as it is built in place, its sheet of arms has a cell for every nation, the flag list of the
## ring (TBNewGame.facts) points at the right cells, an age under other rules is not handed out as a game, only a few are kept. Headless. Usage: -s tests/ages.gd
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
func _init() -> void:
	var w := TBWorld.load_from("res://data"); TBDeeds.ensure(); TBDeeds.continent(w, 0)
	var a := TBAges.new(); a.world = w; root.add_child(a); a.set_opts("normal", 1)
	OS.set_environment("TB_SEED", "7")
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/medals/index.json"))
	for id in TBAges.order():
		a.ask(id, true); while not a.has(id): await process_frame
		var g := a.peek(id); var b := TBAges.make(w, id, {"seed": 7, "difficulty": "normal", "aggression": 1})
		_check(JSON.stringify(TBSave.to_dict(g)) == JSON.stringify(TBSave.to_dict(b)), "%s: the worker's world is the one built in place" % id)
		_check(int(index[id]["n"]) == g.N1 - 2, "%s: a cell for each of %d nations (%d)" % [id, g.N1 - 2, int(index[id]["n"])])
		var sh := TBGlobeFlags.sheet(id); _check(sh != null and sh.get_width() == 1152 and sh.get_height() >= ceili(float(g.N1 - 2) / 16.0) * 72, "%s: its sheet of arms" % id)
		var f: Array = TBNewGame.facts(id, w)["all"]; _check(f.size() > 20, "%s: %d states to choose from" % [id, f.size()])
		for e in f: if g.nat_code[int(e["cell"]) + 1] != String(e["code"]): _check(false, "%s: the arms of %s are another's (%s)" % [id, e["code"], g.nat_code[int(e["cell"]) + 1]]); break
	_check(a._have.size() <= TBAges.KEEP, "only %d ages are kept" % TBAges.KEEP)
	OS.set_environment("TB_SEED", "")
	a.ask("modern", true); while not a.has("modern"): await process_frame
	var m := a.peek("modern"); _check(a.game("modern", "normal", 1) == m and not a.has("modern"), "the world on the globe is the one that is played, once")
	a.put("modern", m); _check(a.game("modern", "hard", 1) != m, "under another difficulty it is made anew")
	_check(TBAges.next_of("modern") == "ancient" and TBAges.next_of("ancient", -1) == "modern", "after today the story begins again")
	a.queue_free(); await process_frame
	print("AGES OK" if fails == 0 else "AGES FAIL %d" % fails); quit(fails)
