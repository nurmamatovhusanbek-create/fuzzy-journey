extends SceneTree
## Names and arms on the title's globe while it turns (high contrast: elsewhere the countries are filled with their flags and no name is written): no two written names run over one another and no medal lies on a name for longer than a fade. The globe is set to a new longitude 24 times round the
## world and turned on from there as it turns by itself. Usage: --fixed-fps 30 -s tests/title_names.gd -- <w> <h> <lang>
func _rect(m: TBMapView, e: Dictionary) -> Rect2:
	var pr: Vector3 = m.labels._proj_vec(e["v"]); var w: float = float(e["w"]) + float(e["gw"]); var h: float = float(e["lh"]) * (e["lines"] as Array).size()
	return Rect2(Vector2(pr.x, pr.y) + (e["off"] as Vector2) - Vector2(w, h) * 0.5, Vector2(w, h))
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var w := int(a[0]); var h := int(a[1]); DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	var main: Control = load("res://src/ui/main.tscn").instantiate(); root.add_child(main); await process_frame; root.size = Vector2i(w, h); for i in 3: await process_frame
	main._update_ui_scale(); main.cfg["lang"] = a[2]; TBI18n.load_lang(a[2]); main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["comfort_seen"] = true; main.cfg["fx"] = "full"; main.cfg["hc"] = "dark"; main._apply_a11y(); main.show_front()
	RenderingServer.render_loop_enabled = false                              # the layout needs no picture (and --fixed-fps keeps the time)
	var m: TBMapView = main.map; var looked := 0; var names := 0; var nn := 0; var nm := 0; var off := 0; var worst := {}
	for turn in 24:
		m.lon0 = wrapf(m.lon0 + TAU / 24.0, -PI, PI); m._push_view()
		for i in 40: m._lbl_t = 0; await process_frame                           # (the layout is held back by the clock on the wall: here frames are far shorter)
		m.labels._cam_update(); var rs: Array = []; looked += 1
		for k in m.labels._nc:
			var e: Dictionary = m.labels._nc[k]
			if float(e["a"]) < 0.5 or e.has("cv"): continue
			rs.append([" ".join(e["lines"]), _rect(m, e).grow_individual(-1, -4, -1, -4), k, e])
		names += m.labels._nc.size()
		for i in rs.size():
			for j in range(i + 1, rs.size()):
				if (rs[i][1] as Rect2).intersects(rs[j][1]): nn += 1; worst["%s / %s" % [rs[i][0], rs[j][0]]] = true
			for s in m.flags._spots:
				var c: Vector2 = s[1]; var q: Rect2 = rs[i][1]
				if float(m.flags._a.get(s[0], 0.0)) > 0.5 and c.clamp(q.position, q.end).distance_to(c) < float(s[2]) - 3.0: nm += 1; worst["%s under the arms of %s" % [rs[i][0], m.g.dname(s[0])]] = true
	print("%d looks, %.1f names each: name on name %d, medal on name %d" % [looked, float(names) / looked, nn, nm]); print(worst.keys())
	print("TITLE_NAMES ", "OK" if nn + nm <= 1 and names > looked * 5 else "FAIL"); quit(0 if nn + nm <= 1 else 1)          # (one look in 24 may catch a name that is just fading out)
