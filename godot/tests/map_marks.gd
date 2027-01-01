extends SceneTree
## The map's furniture: the bar of maps stays inside its frame, a country's name is never cut by the edge of the view or a window, an order names both its armies at any distance, an army is never in two places, and a march shows one link for each turn.
## Usage: -s tests/map_marks.gd -- <w> <h> [lang] [text scale]
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL ", what)
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var w := int(a[0]); var h := int(a[1]); var lang: String = a[2] if a.size() > 2 else "en"
	root.size = Vector2i(w, h)
	var main: Control = load("res://src/ui/main.tscn").instantiate(); root.add_child(main)
	await process_frame
	root.size = Vector2i(w, h); await process_frame; await process_frame
	main._update_ui_scale()
	for k in {"contrast": false, "reduce_motion": false, "readable": false, "touch_large": false}: main.cfg[k] = false
	main.cfg["text_scale"] = float(a[3]) if a.size() > 3 else 1.0
	main.cfg["lang"] = lang; TBI18n.load_lang(lang); main._apply_a11y(); main.cfg["tutorial"] = true; main.cfg["seal_seen"] = true
	main._begin_pick("napoleonic", "normal")
	var fr: int = main.g.nat_code.find("france"); main._start_game(fr); main.g.pending.clear(); main._clear_overlay()
	var g: TBGame = main.g; var map: TBMapView = main.map; var lb: TBMapLabels = map.labels; g.mp[fr] = 8
	for i in 60: await process_frame
	# the bar of maps: nothing of a cell on the moulding, nothing under the screen's edge, every name in its own cell
	var ms: TBHudParts.ModeSwitch = main.hud._mode; var b := ms.band(); var rail: float = b["top"]
	_check(float(b["iy"]) - float(b["ic"]) * 0.5 >= rail, "the emblems stand under the moulding")
	_check(float(b["iy"]) + float(b["ic"]) * 0.5 <= float(b["ly"]) - float(ms._zz) * 0.70, "the emblems stand clear of their names")
	_check(float(b["ly"]) + float(ms._zz) * 0.30 <= ms.size.y and ms.get_global_rect().end.y <= main.size.y + 0.5, "the names stand over the screen's edge")
	_check(float(b["ic"]) >= 18.0, "the emblems are large enough to tell apart (%.1f)" % float(b["ic"]))
	for i in ms.items.size():
		var tw: float = TBHudParts.tw(ms._font(true), ms._lab(i), ms._zz); var r: Rect2 = ms._rects[i]
		_check(tw <= r.size.x and r.position.x >= -0.5 and r.end.x <= ms.size.x + 0.5, "'%s' fits its cell" % ms._lab(i))
	# the plate of the chosen map is there after every change, at both ends of the bar too; the key of a map stands clear of the small globe and its buttons
	for id in ["terrain", "political", "military", "economic", "political"]:
		main.hud._pick_lens(id)
		for i in 25: await process_frame
		var want := -1
		for i in ms.items.size(): if String(ms.items[i][0]) == id: want = i
		_check(want < 0 or absf(ms._px - float(want)) < 0.01, "the plate stands on '%s' (%.3f)" % [id, ms._px])
		var lg: Control = main.hud._legend
		if lg.visible:
			for o in [main.hud._minimap, main.hud._zin, main.hud._zout]:
				_check(not (o as Control).visible or not (o as Control).get_global_rect().intersects(lg.get_global_rect()), "the key of '%s' stands clear of the small globe" % id)
	# names: whole, wherever the camera stands
	var n_curved := 0
	for cam in [[10.0, 47.0, 2.2], [10.0, 47.0, 3.4], [25.0, 50.0, 4.4], [-3.0, 52.0, 4.8], [60.0, 45.0, 3.0]]:
		map.fly_to(cam[0], cam[1], cam[2])
		for i in 70: await process_frame
		for k in lb._nc:
			var e: Dictionary = lb._nc[k]
			if not e.has("cv") or float(e["t"]) < 0.5: continue
			n_curved += 1
			var tx: String = e["tx"]; var sp := lb._span(e["cv"], float(e["em"]), tx.length()); var q: float = e["q"]
			for end in [-0.5, 0.5]:
				var at := lb._proj_vec(lb._on_curve(e["cv"], float(e["sh"]) + float(end) * float(sp["w"]) * q / float(sp["R"]), float(e["lf"])))
				_check(at.x > 4.0 and at.x < map.size.x - 4.0 and at.y > 4.0 and at.y < map.size.y - 4.0, "zoom %.1f: '%s' is whole on the screen (%.0f, %.0f)" % [cam[2], tx, at.x, at.y])
				_check(not lb._blocked(Rect2(at.x - 3.0, at.y - 3.0, 6.0, 6.0)), "zoom %.1f: '%s' is not under a window or the dial" % [cam[2], tx])
	_check(n_curved >= 12, "names were measured (%d)" % n_curved)
	# an order: both armies named, at country scale and close up; it leaves nothing behind
	var src := -1; var tgt := -1
	for p in g.owned(fr):
		for e in range(g.nb_off[p], g.nb_off[p + 1]):
			var q2: int = g.nb[e]; var o := g.owner[q2]
			if src < 0 and g.nb_sea[e] == 0 and o != 0 and o != fr and g.get_rel(fr, o) == 0 and main.world.lat[p] > 44.0: src = p; tgt = q2
	_check(src >= 0, "a border to attack over")
	if src >= 0:
		g.set_rel(fr, g.owner[tgt], 1); g.army[src] = 12400; g.army[tgt] = 3200; map.repaint_all()
		for z in [3.0, 4.4, 8.0]:
			map.fly_to(main.world.lon[src], main.world.lat[src], z)
			for i in 70: await process_frame
			main._select(src); main.flow.preview_to(tgt)
			for i in 40: await process_frame
			_check(lb._pl.has(src) and float(lb._pl[src]["a"]) > 0.9 and lb._pl.has(tgt) and float(lb._pl[tgt]["a"]) > 0.9, "zoom %.1f: the order names both armies" % z)
			_check(lb.last_shaft >= 20.0, "zoom %.1f: the arrow can be seen (%.0f px)" % [z, lb.last_shaft])
			main.flow.cancel(); main._select(-1)
			for i in 40: await process_frame
			_check(lb._order.is_empty() and lb._ghost.is_empty(), "zoom %.1f: a dropped order leaves no arrow" % z)
	# an army on the march is not in two places at once
	lb.add_glide(src, tgt, fr, 4200)
	await process_frame; lb.queue_redraw(); await process_frame; await process_frame
	_check(lb._coming.has(tgt), "the place an army is bound for waits for it")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1100: await process_frame
	lb.queue_redraw(); await process_frame; await process_frame
	_check(not lb._coming.has(tgt), "and shows it once it has come")
	# a march: its road has one stop for each turn, no name stands on it, and a place on the way still has its name
	var far := src; var way := PackedInt32Array()
	for p in g.owned(fr):
		var pl := TBMarch.plan(g, fr, src, p)
		if bool(pl["ok"]) and (pl["path"] as PackedInt32Array).size() > way.size(): way = pl["path"]; far = p
	_check(way.size() >= 4, "a march of several turns was found")
	g.marches.append({"n": fr, "at": src, "to": far, "men": 4000})
	map.fly_to((main.world.lon[src] + main.world.lon[far]) * 0.5, (main.world.lat[src] + main.world.lat[far]) * 0.5, 7.0)
	for i in 90: await process_frame
	var ways: Array = map.routes.march_lines()
	_check(ways.size() == 1 and (ways[0]["at"] as PackedFloat32Array).size() == way.size() - 1, "one link for each turn")
	for p in lb._pc:
		var e: Dictionary = lb._pc[p]
		if float(e["t"]) < 0.5: continue
		var at := lb._screen(p, cos(map.lat0), sin(map.lat0), sin(map.lon0), cos(map.lon0), map.radius_px(), map.view_centre().x, map.view_centre().y); var tw: Vector2 = e["tw"]
		_check(not lb._on_a_way(ways, Rect2(Vector2(at.x, at.y) + (e["under"] as Vector2) - Vector2(tw.x * 0.5, 0.0), tw).grow(-2.0)), "'%s' does not stand on the road" % e["txt"])
	g.marches.clear()
	print("MAP_MARKS ", "OK" if fails == 0 else "FAIL %d" % fails); quit(mini(fails, 1))
