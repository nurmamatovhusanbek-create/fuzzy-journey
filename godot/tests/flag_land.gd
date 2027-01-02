extends SceneTree
# The countries of the title's globe are filled with their flags: every state of every age has one flag per piece of land, in place and in shape (also round the back of the world);
# the pointer names a country; a game gives the flags back and the fine relief tiles return. Needs a screen (xvfb).
var bad := 0
func ok(c: bool, t: String) -> void:
	if not c: bad += 1
	print("  ok    " if c else "  FAIL  ", t)
func _f(n: int) -> void:
	for i in n: await process_frame
func _init() -> void:
	RenderingServer.render_loop_enabled = false                                                 # only the state is asked, no picture (needs --fixed-fps; no GPU particles on the title)
	var w := 2048; var main: Control = load("res://src/ui/main.tscn").instantiate(); root.add_child(main); await _f(3)
	root.size = Vector2i(1600, 900); await _f(2)
	main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["comfort_seen"] = true; main.cfg["fx"] = "full"; main._apply_a11y(); main.show_menu(); await _f(70)
	var m: TBMapView = main.map
	ok(m.flags_on_land() and m._flag_k == 1.0, "the title's countries stand in their flags"); ok(m.names_off(), "no names are written over them")
	for id in TBAges.order():
		var g: TBGame = TBAges.make(main.g.world, id, {"seed": 7}); var pal := PackedByteArray(); pal.resize(w * 7 * 4); TBFlagLand.write(g, pal, w, m._pbb)
		var n_sheet: int = FileAccess.get_file_as_bytes("res://data/medals/%s.land.pic" % id).size(); var none := 0; var wrong := 0; var outside := 0; var shape := 0; var all := 0
		for p in g.P:
			var n: int = g.owner[p]; var c: int = pal.decode_u32((6 * w + p + 1) * 4)
			if n <= 0 or n == g.rebel or not TBGlobeFlags.state(g.nat_name[n]): continue
			all += 1
			if (c >> 8) == 0: none += 1; continue
			if (c & 255) != n - 1: wrong += 1
			var x: float = pal.decode_u16((4 * w + p + 1) * 4) / 65535.0; var y: float = pal.decode_u16((4 * w + p + 1) * 4 + 2) / 65535.0
			var sx: float = pal.decode_u16((5 * w + p + 1) * 4) / 32767.0; var sy: float = pal.decode_u16((5 * w + p + 1) * 4 + 2) / 32767.0
			if absf(wrapf(g.world.vlon[p] / 360.0 + 0.5 - x, -0.5, 0.5)) > sx * 0.5 + 0.004 or absf(0.5 - g.world.vlat[p] / 180.0 - y) > sy * 0.5 + 0.004: outside += 1
			var r: float = sx * 2.0 / sy * cos((0.5 - y) * PI)
			if r > 2.3 or r < 0.85: shape += 1
		ok(n_sheet > 10000 and all > 0 and none == 0 and wrong == 0, "%s: a flag over each of %d provinces" % [id, all])
		ok(outside * 12 < all, "%s: provinces beyond the edge of their flag %d" % [id, outside]); ok(shape * 20 < all, "%s: flags out of shape %d" % [id, shape])
		if id == "modern":
			ok(g.N1 - 1 <= 256, "the age fits on its sheet"); var ru: int = g.nat_code.find("RUS"); var o := g.owned(ru); var most := 0; var at := {}
			for p in o: var k: int = pal.decode_u32((4 * w + p + 1) * 4); at[k] = int(at.get(k, 0)) + 1; most = maxi(most, at[k])
			ok(most > o.size() * 0.9, "Russia is one flag to the far side of the date line (%d of %d)" % [most, o.size()])
	# the pointer
	var tr: int = main.g.nat_code.find("TUR"); var p0: int = main.g.capital_of[tr]; var tag: Control = main._land_tag.get_ref()
	m.calm_hovered.emit(p0); ok(tag.visible and m._outline_owner == tr, "the country under the pointer is named and outlined")
	var lo := m.lon0; await _f(20); ok(m.lon0 == lo, "the globe waits meanwhile"); m.calm_hovered.emit(-1); await _f(20); ok(not tag.visible and m.lon0 != lo, "and goes on afterwards")
	m.calm_hovered.emit(p0); await _f(430); ok(not tag.visible, "a tapped name goes by itself")
	# another age: the old flags leave before the new ones come
	main._age_show("medieval"); var t0 := Time.get_ticks_msec()
	while main._age_want != "" and Time.get_ticks_msec() - t0 < 20000: await _f(1)
	await _f(2); ok(m._flag_k < 1.0, "the flags of the old age fade"); await _f(260); ok(m._flag_k == 1.0 and m._flag_g == main.g and main.g.era_id == "medieval", "those of the new age stand")
	# high contrast: a plain map with the round arms
	main.cfg["hc"] = "light"; main._apply_a11y(); await _f(30); ok(not m.flags_on_land() and m._flag_k == 0.0 and m.names_off() and m.flags.shown and m.flags.visible, "high contrast: plain land under the round arms, no name among them")
	main.cfg["hc"] = "off"; main._apply_a11y(); await _f(60); ok(m._flag_k == 1.0, "and back")
	# a game
	main.g.human_id = main.g.nat_code.find("FRA") if main.g.nat_code.has("FRA") else 1; main.mode = "game"; main._enter_game_visuals(); await _f(40)
	ok(m._flag_k == 0.0 and TBFlagLand._sheets.is_empty() and m._mat.get_shader_parameter("flag_k") == 0.0 and (m._mat.get_shader_parameter("hi_tex") == TBReliefTiles._tex), "a game: the land in the colours of the map, the flags' memory given back")
	print("FAILED %d" % bad if bad else "PASS"); quit(1 if bad else 0)
