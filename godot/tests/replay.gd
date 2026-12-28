extends SceneTree
## The territorial history and the campaign replay. Headless part: the differences add up to the game's own borders every turn, survive a save, and a save without them (or with a broken one)
## starts its story at the load. With a display: the replay runs over the map, seeking gives the borders of that turn, and closing gives the game back untouched.
##   -s tests/replay.gd                          (engine part only, headless)
##   -s tests/replay.gd -- <outdir> <w> <h> [era] [turns] [lang]      (add --fixed-fps 60 before -s)
var bad := 0
func ck(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL ", what)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.is_empty(): _engine(); quit(1 if bad > 0 else 0); return
	var w := int(a[1]); var h := int(a[2])
	TBBake.enabled = false                                      # its bitmaps need frames that are drawn, and this test draws only the ones it saves
	DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var lang: String = a[5] if a.size() > 5 else "en"
	main.cfg["lang"] = lang; TBI18n.load_lang(lang); main.cfg["seal_seen"] = true
	main.cfg["quality"] = "high"; main._apply_quality()
	main._begin_pick(a[3] if a.size() > 3 else "napoleonic", "normal")
	var big := 1
	for n in range(1, main.g.N1):
		if n != main.g.rebel and main.g.own_count(n) > main.g.own_count(big): big = n
	main._start_game(big)
	RenderingServer.render_loop_enabled = false                 # draw only the frames that are saved (needs --fixed-fps 60)
	var g: TBGame = main.g
	for i in (int(a[4]) if a.size() > 4 else 40):
		g.end_turn()
		for e in g.pending.duplicate(): g.apply({"cmd": "eventChoice", "n": e["n"], "uid": e["uid"], "i": 0})
	g.pending.clear(); main._clear_overlay(); main.map.repaint_all(); main.hud.refresh()
	var own := g.owner.duplicate(); var occ := g.occupier.duplicate(); var tr := g.turn; var rel := g.rel.duplicate(); var alive := g.alive.duplicate(); var caps := g.capital_of.duplicate()
	main._open_annals()
	for i in 12: await process_frame
	await _shot()
	root.get_viewport().get_texture().get_image().save_png("%s/annals_%s.png" % [a[0], lang])
	main._clear_overlay(); await process_frame
	var t0 := Time.get_ticks_msec()
	main.open_replay()
	var rp: TBReplay = null
	for c in main._overlay.get_children(): if c is TBReplay: rp = c
	ck(rp != null, "the replay opened")
	if rp == null: quit(1); return
	print("open %d ms, %d frames" % [Time.get_ticks_msec() - t0, rp.count()])
	await process_frame; await process_frame
	ck(rp.playing, "it starts by itself"); ck(main._modal_open(), "End Turn is out of reach"); ck(not main.hud.visible, "the interface stepped aside")
	rp.pause()
	for i in [0, rp.count() / 2, rp.count() - 1]:
		rp.seek(i)
		var ok := true
		for p in g.P:
			if main.map.g.owner[p] + main.map.g.occupier[p] * TBHistory.OCC != rp.fr["s"][i][p]: ok = false
		ck(ok, "the map shows turn %d" % i)
		await _shot()
		root.get_viewport().get_texture().get_image().save_png("%s/replay_%s_%d.png" % [a[0], lang, i])
	ck(rp._plate.get_global_rect().end.x <= main.size.x and rp._plate.get_global_rect().position.x >= 0 and rp._plate.get_global_rect().end.y <= main.size.y, "the plate is on the screen %s" % rp._plate.get_global_rect())
	ck(Array(main.map.g.owner) == Array(own), "the last turn is today's map")
	rp.seek(0); rp.play(); rp.speed = 4.0
	var spent := 0
	while rp.playing and spent < 2000: await process_frame; spent += 1
	ck(rp.at == rp.count() - 1, "it plays to the end"); ck(not rp.is_processing(), "a finished replay is still")
	main._on_back(); await process_frame; await process_frame
	ck(main.mode == "game" and main.hud.visible and main.map.g == g, "Back gives the game back")
	ck(g.owner == own and g.occupier == occ and g.turn == tr and g.rel == rel and g.alive == alive and g.capital_of == caps, "the game is untouched")
	print("REPLAY OK" if bad == 0 else "REPLAY FAILED %d" % bad)
	quit(1 if bad > 0 else 0)

## most frames are not drawn (no GPU here), so the bitmap cache of the still pieces, which needs drawn frames, is off for the pictures
func _shot() -> void:
	for k in 45: await process_frame
	RenderingServer.render_loop_enabled = true
	for k in 20: await process_frame
	RenderingServer.render_loop_enabled = false

func _engine() -> void:
	var w := TBWorld.load_from("res://data")
	var g := TBGame.new(w, TBWorld.load_era("res://data", "napoleonic"), {"seed": 5})
	var truth: Array = [g.owner.duplicate()]; var held: Array = [g.occupier.duplicate()]
	for i in 40:
		g.end_turn(); truth.append(g.owner.duplicate()); held.append(g.occupier.duplicate())
	var fr := TBHistory.frames(g)
	ck((fr["t"] as PackedInt32Array).size() == 41, "one frame per turn and the start")
	var moved := 0
	for i in 41:
		for p in g.P:
			if fr["s"][i][p] != truth[i][p] + held[i][p] * TBHistory.OCC: ck(false, "turn %d province %d" % [i, p]); break
		if i > 0 and truth[i] != truth[i - 1]: moved += 1
		var cnt := PackedInt32Array(); cnt.resize(g.N1)
		for p in g.P: cnt[truth[i][p]] += 1
		ck(cnt == fr["n"][i], "counts of turn %d" % i)
	ck(moved > 0, "borders moved in 40 turns")
	ck(TBSave.save(g, "histtest"), "saved")
	var l := TBSave.load_game(w, "histtest")
	ck(l != null and l.hist.size() == g.hist.size() and l.hist_last == g.hist_last and l.hist_base == g.hist_base, "a save keeps the story")
	l.end_turn(); ck(l.hist.size() == g.hist.size() + 1, "a loaded game goes on with it")
	var d := TBSave.to_dict(g).duplicate()
	for k in ["hist", "hist_base", "hist_last", "hist_t0", "hist_y0"]: d.erase(k)
	var old := TBSave.from_dict(w, d)
	ck(old != null and old.hist.is_empty() and old.hist_t0 == g.turn and old.hist_last[3] == TBHistory.cell(g, 3), "an older save starts its story at the load")
	d = TBSave.to_dict(g).duplicate(); d["hist"] = [{"t": 1, "y": 1801, "d": PackedInt32Array([999999, 5])}]
	var br := TBSave.from_dict(w, d)
	ck(br != null and br.hist.is_empty(), "a broken story is dropped, not trusted")
	TBSave.delete("histtest")
	print("history bytes for 40 turns: ", var_to_bytes(g.hist).size(), ", turns with new borders ", moved)
	print("HISTORY OK" if bad == 0 else "HISTORY FAILED %d" % bad)
