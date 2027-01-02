extends SceneTree
# the globe for the app icon: the game's own, without names, 1024 px wide (tools/icon/build.py makes the icons of it)
#   xvfb-run godot --path godot -s tests/icon_globe.gd -- out.png
func _init() -> void:
	var w := 1100; root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; DisplayServer.window_set_size(Vector2i(w, w)); root.size = Vector2i(w, w)
	TBFx.level = TBFx.FULL; TBLenses.dark_land = true
	await process_frame
	var world := TBWorld.load_from("res://data"); var g := TBAges.make(world, "modern", {"seed": 1})
	var m := TBMapView.new(); m.size = Vector2(w, w); root.add_child(m); m.size = Vector2(w, w); m.setup(g); m.set_mode(0); m.calm = true; m.grid_k = 0.0
	m.lon0 = deg_to_rad(28.0); m.lat0 = deg_to_rad(30.0); m.zoom = 512.0 / (w * 0.44); m._push_view(); m.labels.visible = false; m.flags.shown = false; m.towns.visible = false
	for i in 90: await process_frame
	m.queue_redraw(); await process_frame; await process_frame
	var im := root.get_texture().get_image(); var k := float(im.get_width()) / root.get_visible_rect().size.x; var c := (m.global_position + m.view_centre()) * k; var r := m.radius_px() * k
	im.get_region(Rect2i(Vector2i((c - Vector2(r, r)).round()), Vector2i(roundi(r * 2.0), roundi(r * 2.0)))).save_png(OS.get_cmdline_user_args()[0]); print("globe ", c, " ", r, " of ", im.get_size()); quit()
