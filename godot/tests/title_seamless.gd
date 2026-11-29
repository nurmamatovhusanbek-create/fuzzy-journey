extends SceneTree
## Play on the first title stage is ONE globe moving, not two pictures swapped: the live globe is never hidden or blended (modulate stays 1), nothing on it is picked, its radius only
## shrinks and its centre only comes nearer to the second stage's, the ring is the same object before and after, and no frame differs from the one before by more than the motion
## explains (a swap would show as a spike). Usage: -s tests/title_seamless.gd -- <w> <h>
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
func _init() -> void: _run.call_deferred()
func _small(img: Image) -> Image:
	var c := img.duplicate() as Image
	c.convert(Image.FORMAT_L8); c.resize(128, 72, Image.INTERPOLATE_BILINEAR)
	return c
func _diff(a: Image, b: Image) -> float:
	var da := a.get_data(); var db := b.get_data(); var t := 0
	for i in da.size(): t += absi(int(da[i]) - int(db[i]))
	return float(t) / float(da.size())
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var w := int(a[0]); var h := int(a[1])
	DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	root.size = Vector2i(w, h)
	for i in 3: await process_frame
	main._update_ui_scale()
	main.cfg["lang"] = "en"; TBI18n.load_lang("en"); main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["comfort_seen"] = true; main.cfg["fx"] = "light"; main._apply_a11y()
	main.show_front()
	for i in 60: await process_frame                               # past the entrance
	var mp: TBMapView = main.map
	var ring0: Node = main._bezel
	_check(ring0 is TBTitleParts.Orrery and mp.visible and mp.calm, "the first stage is the live globe with the ring")
	var r0: float = mp.radius_px(); var c0: Vector2 = mp.view_centre()
	main._front_play()
	_check(main._morph != null, "Play starts the morph")
	var rs: Array = []; var cs: Array = []; var ts: Array = []; var shots: Array = []; var ks: Array = []
	var alpha_ok := true; var calm_ok := true
	var t_start := Time.get_ticks_msec()
	var guard := 0
	while main._morph != null and guard < 600:
		await process_frame
		guard += 1
		rs.append(mp.radius_px()); cs.append(mp.view_centre()); ts.append(Time.get_ticks_msec() - t_start); ks.append((ring0 as TBTitleParts.Orrery).ring_scale())
		shots.append(_small(root.get_viewport().get_texture().get_image()))
		if mp.modulate.a < 0.999: alpha_ok = false
		if not mp.calm or mp.hover != -1 or mp.selected != -1: calm_ok = false
	await process_frame
	_check(main._morph == null, "the morph ends")
	_check(alpha_ok, "the live globe is never hidden or blended during the morph")
	_check(calm_ok, "nothing on the globe is hovered, picked or selected during the morph")
	var r1: float = mp.radius_px(); var c1: Vector2 = mp.view_centre()
	_check(r1 < r0 * 0.6, "the globe came from the corner's size down to the ring's (%.0f -> %.0f)" % [r0, r1])
	var mono_r := true; var mono_c := true
	for i in range(1, rs.size()):
		if float(rs[i]) > float(rs[i - 1]) + 0.5: mono_r = false
		if (cs[i] as Vector2).distance_to(c1) > (cs[i - 1] as Vector2).distance_to(c1) + 0.5: mono_c = false
	_check(mono_r, "the radius only shrinks, frame after frame")
	_check(mono_c, "the centre only comes nearer to where the second stage holds it")
	_check(main._bezel == ring0 and ring0.get_parent() == main._overlay and ring0.era_a == 1.0, "the ring is the same object, now with the era years")
	var nat: float = (ring0 as TBTitleParts.Orrery).native_scale()
	_check(absf(float(ks[ks.size() - 1]) - nat) < 0.06, "the ring ends the morph at the size it keeps (%.3f, kept %.3f)" % [float(ks[ks.size() - 1]), nat])
	# no swap: the change from one frame to the next, per millisecond, never leaps
	var rates: Array = []
	for i in range(1, shots.size()):
		var dt: float = maxf(1.0, float(ts[i]) - float(ts[i - 1]))
		rates.append(_diff(shots[i - 1], shots[i]) / dt)
	rates.sort()
	var med: float = float(rates[rates.size() / 2]) if not rates.is_empty() else 0.0
	var mx: float = float(rates[rates.size() - 1]) if not rates.is_empty() else 0.0
	print("frames ", shots.size(), "  median change/ms ", snappedf(med, 0.0001), "  max ", snappedf(mx, 0.0001))
	_check(shots.size() >= 6, "the morph is seen over several frames (%d)" % shots.size())
	_check(mx <= med * 6.0 + 0.02, "no frame leaps from the one before (max %.4f, median %.4f per ms)" % [mx, med])
	# Back: the same movement the other way, and the first stage stands exactly as it did
	await process_frame
	main._front_back()
	_check(main._morph != null, "Back starts the morph home")
	var rb: Array = []
	guard = 0
	while main._morph != null and guard < 600:
		await process_frame
		guard += 1
		rb.append(mp.radius_px())
		if mp.modulate.a < 0.999 or not mp.calm: alpha_ok = false
	for i in 4: await process_frame
	_check(main._front and main._morph == null and alpha_ok, "Back ends on the first stage, the globe never hidden")
	var grow := true
	for i in range(1, rb.size()):
		if float(rb[i]) < float(rb[i - 1]) - 0.5: grow = false
	_check(grow and absf(mp.radius_px() - r0) < 2.0 and mp.view_centre().distance_to(c0) < 2.0, "the globe went home to the corner (%.0f at %s, was %.0f at %s)" % [mp.radius_px(), str(mp.view_centre()), r0, str(c0)])
	_check(main._bezel == ring0 and (ring0 as TBTitleParts.Orrery).era_a == 0.0 and (ring0 as TBTitleParts.Orrery).ring_k == 1.2, "the ring is the same object, without the era years")
	print("TITLE_SEAMLESS OK" if fails == 0 else "TITLE_SEAMLESS FAIL %d" % fails)
	quit(fails)
