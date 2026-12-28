extends SceneTree
## Pictures of the map's relief look: -s tests/relief_shots.gd -- <outdir> <w> <h> <era> <nation code> <relief|plain> [views, comma separated: world,country,close,flat,mil]
## TQ=low|medium|high picks the quality tier (the test machine guesses low).
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var w: int = int(a[1]); var h: int = int(a[2])
	DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.cfg["lang"] = "en"; TBI18n.load_lang("en"); main.cfg["seal_seen"] = true; main.cfg["map_look"] = a[5]
	main.cfg["quality"] = OS.get_environment("TQ") if OS.get_environment("TQ") != "" else "high"; main._apply_quality()
	TBMapView.relief = a[5] == "relief"
	main._begin_pick(a[3], "normal")
	main._start_game(main.g.nat_code.find(a[4]))
	main.g.pending.clear(); main._clear_overlay(); main._select(-1)
	main.hud.set_seal_pulse(false)
	RenderingServer.render_loop_enabled = false               # draw only the frames that are saved (needs --fixed-fps)
	var views := (a[6] if a.size() > 6 else "world,country,close,flat").split(",")
	var cap: int = main.g.capital_of[main.g.human_id]
	var lo: float = main.world.lon[cap]; var la: float = main.world.lat[cap]
	while TBMapView._relief_tex.is_empty() and TBMapView.relief: await process_frame
	for v in views:
		main.map.set_lens("political")
		if v == "flat": main.map.set_mode(1); main.map.jump_to(lo, la, 2.2)
		else:
			if main.map.mode != 0: main.map.set_mode(0)
			main.map.jump_to(lo, la, {"world": 1.0, "country": 3.2, "close": 9.0, "mil": 2.0}[v])
		if v == "mil": main.map.set_lens("military")
		for i in 20: await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 6: await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [a[0], a[3], v, a[5]])
		RenderingServer.render_loop_enabled = false
	print("relief ", main.map.relief_look(), " tier ", main.map.quality)
	quit()
