extends SceneTree
## The start as a player sees it: the loading screen is up at once, the year on its ring only ever goes forward, the title stands under it before it fades, and it hands the game over as the
## current scene with the modern world on the globe. Usage: -s tests/boot.gd -- <w> <h> [out prefix]
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var w := int(a[0]); var h := int(a[1]); var pre: String = a[2] if a.size() > 2 else ""
	DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://src/boot/boot.tscn", "the game starts with it")
	var t0 := Time.get_ticks_msec(); var b: Node = load("res://src/boot/boot.tscn").instantiate(); root.add_child(b); current_scene = b; await process_frame
	var up := Time.get_ticks_msec() - t0; _check(up < 1500, "it is up at once (%d ms)" % up)
	var p := 0.0; var back := false; var stood := -1; var early := false; var k := 0
	while is_instance_valid(b) and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
		if not is_instance_valid(b): break
		if b._p < p - 0.001: back = true
		p = b._p
		if b._stage == 3:
			if stood < 0: stood = Time.get_ticks_msec() - t0
			if b.modulate.a < 0.5 and b._words > 0.05: early = true
		if pre != "" and k < 4 and Time.get_ticks_msec() - t0 > 900 * (k + 1): k += 1; root.get_texture().get_image().save_png("%s_%d.png" % [pre, k])
	_check(stood > 0, "the title stood under it before it went"); _check(not back, "the ring never runs back"); _check(not early, "its words leave before the menu shows through")
	var m: Node = current_scene
	_check(m != null and m.scene_file_path == "res://src/ui/main.tscn" and m.is_inside_tree(), "the game is the current scene")
	if m != null:
		for i in 10: await process_frame
		_check(m.mode == "menu" and m.g != null and m.g.era_id == TBAges.HOME and m.world == m.g.world, "the title has the modern world the loading screen built")
	print("up %d ms, title stood at %d ms" % [up, stood]); print("BOOT ", "OK" if fails == 0 else "FAIL %d" % fails); quit(fails)
