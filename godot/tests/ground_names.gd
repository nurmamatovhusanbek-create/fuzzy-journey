extends SceneTree
# The names of the map lie on the ground: one place each, whatever the camera does; on their own land; none over another; worked out without holding a frame up; quiet when nothing changes.
# Needs a screen (xvfb) and --fixed-fps.
var bad := 0
func ok(c: bool, t: String) -> void:
	if not c: bad += 1
	print("  ok    " if c else "  FAIL  ", t)
func _f(n: int) -> void:
	for i in n: await process_frame
func _snap(nm: TBGroundNames) -> Dictionary:
	var d := {}
	for k in nm.lands: d[k] = [nm.lands[k]["tx"], nm.lands[k]["P"], nm.lands[k]["em"]]
	return d
func _init() -> void:
	RenderingServer.render_loop_enabled = false                                          # layout is asked for by hand, no picture is looked at
	var main: Control = load("res://src/ui/main.tscn").instantiate(); root.add_child(main); await _f(2); root.size = Vector2i(1600, 900); await _f(2)
	main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["comfort_seen"] = true; main.cfg["fx"] = "full"; main._apply_a11y(); var m: TBMapView = main.map
	for age in ["modern", "medieval", "ww2"]:
		for lang in (["en", "ru", "uz"] if age == "modern" else ["en"]):
			main.cfg["lang"] = lang; TBI18n.load_lang(lang); main._begin_pick(age, "normal"); await _f(3)
			var g: TBGame = main.g; var nm: TBGroundNames = m.labels.names; m.zoom = 2.0; m._push_view(); nm.ready_now()
			var off := 0; var over := 0; var homes := 0; var l: Array = []; var states := 0
			for n in range(1, g.N1): states += int(g.alive[n] != 0 and n != g.rebel and g.owned(n).size() >= 3)
			for k in nm.lands:
				var e: Dictionary = nm.lands[k]
				if e.has("small"): continue
				if k is int and k < g.N1: homes += 1
				if float(e["em"]) > nm.EM_TINY * 1.2 and nm._off_land(e, e["n"]) > 0.34: off += 1; print("    off: ", e["tx"], " ", nm._off_land(e, e["n"]), " em ", e["em"])
				l.append(e)
			for i in l.size():
				for j in range(i + 1, l.size()):
					var a: Dictionary = l[i]; var b: Dictionary = l[j]
					if (a["c"] as Vector3).distance_to(b["c"]) > float(a["ext"]) + float(b["ext"]): continue
					var d: float = (float(a["em"]) + float(b["em"])) * 0.30
					var hit := false
					for p in (a["P"] as PackedVector3Array):
						for q in (b["P"] as PackedVector3Array):
							if p.distance_squared_to(q) < d * d: hit = true; break
						if hit: break
					over += int(hit)
			ok(homes >= states * 0.93, "%s %s: countries named %d of %d with room" % [age, lang, homes, states]); ok(off == 0, "%s %s: names off their land %d" % [age, lang, off]); ok(over * 40 <= l.size(), "%s %s: names over one another %d of %d" % [age, lang, over, l.size()])
	# the camera changes nothing on the ground
	main.cfg["lang"] = "en"; TBI18n.load_lang("en"); main._begin_pick("modern", "normal"); await _f(3); main._start_game(main.g.nat_code.find("TUR")); main.g.pending.clear(); main._clear_overlay(); await _f(60)
	var g: TBGame = main.g; var nm: TBGroundNames = m.labels.names; m._fly = {}; nm.ready_now(); var was := _snap(nm); var same := true
	for v in [[0.3, 0.6, 1.2], [1.4, 0.2, 3.0], [-1.6, 0.7, 2.0], [0.5, 0.7, 4.9], [2.9, -0.4, 1.0]]:
		m.lon0 = v[0]; m.lat0 = v[1]; m.zoom = v[2]; m._push_view(); await _f(2); nm.ready_now(); same = same and _snap(nm) == was
	m.set_mode(1); await _f(3); nm.ready_now(); same = same and _snap(nm) == was; m.set_mode(0); await _f(3)
	ok(same, "the camera turns, nears and unrolls the world: every letter keeps its place on the ground")
	# a letter is seen where its ground is, and as the ground lies
	m.lon0 = 0.2; m.lat0 = 0.5; m.zoom = 2.0; m._push_view(); nm._look(); var worst := 0.0; var lean := 0.0
	for k in nm.lands:
		var e: Dictionary = nm.lands[k]
		for i in e["P"].size():
			var p: Vector3 = e["P"][i]; var tr := nm._lie(p, e["T"][i], e["U"][i])
			if tr.x == Vector2.ZERO: continue
			var q := m.project(rad_to_deg(atan2(p.x, p.z)), rad_to_deg(asin(p.y))); worst = maxf(worst, tr.origin.distance_to(Vector2(q.x, q.y)))
			var z: Vector3 = (p + e["T"][i] * 0.001).normalized(); var q2 := m.project(rad_to_deg(atan2(z.x, z.z)), rad_to_deg(asin(z.y))); lean = maxf(lean, (Vector2(q2.x, q2.y) - Vector2(q.x, q.y)).distance_to(tr.x * 0.001))
	ok(worst < 0.2 and lean < 0.1, "letters stand on their ground and lie as it lies (%.2f px, %.3f px)" % [worst, lean])
	# towns: no two written ones over each other, at any nearness
	var clash := 0; var seen := 0
	for z in [5.6, 8.0, 12.0]:
		m.zoom = z; m.lon0 = deg_to_rad(28.0); m.lat0 = deg_to_rad(44.0); m._push_view(); nm._look(); var rs: Array = []
		for p in nm.places:
			var e: Dictionary = nm.places[p]; var fs := nm._size_of(e["big"]); var u: Vector3 = m.labels._unit[p]
			if nm._near(u) / fs < float(e["from"]): continue
			var x := Vector3(u.z, 0.0, -u.x).normalized(); var tr := nm._lie(u, x, u.cross(x))
			if tr.x == Vector2.ZERO or not Rect2(0, 0, 1600, 900).has_point(tr.origin): continue
			var w: float = float(e["w"]) * fs / (1.16 if e["big"] else 1.0); rs.append(Rect2(tr.origin.x - w * 0.5, tr.origin.y, w, fs)); seen += 1
		for i in rs.size(): for j in range(i + 1, rs.size()): clash += int((rs[i] as Rect2).grow(-2.0).intersects((rs[j] as Rect2).grow(-2.0)))
	ok(seen > 150 and clash * 50 < seen, "towns: %d written, %d over one another" % [seen, clash])
	# land changes hands: only the two countries' names are written anew
	m.zoom = 2.0; m._push_view(); nm.ready_now(); was = _snap(nm); var tr2: int = g.nat_code.find("TUR"); var gr: int = g.nat_code.find("GRC"); var took := 0
	for p in g.owned(gr): if took < 2 and g.capital[p] == 0: g.owner[p] = tr2; took += 1
	nm.ready_now(); var now := _snap(nm); var moved := 0
	for k in now: moved += int(not was.has(k) or was[k] != now[k])
	ok(took > 0 and moved <= 4, "two provinces change hands: %d names written anew" % moved); ok(not nm.leaving.is_empty() or moved == 0, "the old ones fade where they lay")
	# no frame waits long, a still map rests
	nm._fits.clear(); nm._sig = []; nm.sync(); ok(nm.build_ms < 60.0, "the count of the lands: %.1f ms" % nm.build_ms); var top := 0.0; var steps := 0
	while not nm._lj.is_empty(): var t := Time.get_ticks_usec(); nm._step_lands(t + nm.SLICE); top = maxf(top, float(Time.get_ticks_usec() - t) / 1000.0); steps += 1
	ok(top < 60.0, "names worked out in %d slices, the longest %.1f ms" % [steps, top])
	await _f(90); var idle := true
	for k in nm.lands: idle = idle and nm.lands[k]["a"] == nm.lands[k]["t"]
	ok(idle and nm.leaving.is_empty(), "then nothing moves")
	print("FAILED %d" % bad if bad else "PASS"); quit(1 if bad else 0)
