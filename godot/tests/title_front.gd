extends SceneTree
## The title: one menu, today's world in the lower right with its ring, every country's border, names and arms, and today's world again after another age was looked at. Usage: -s tests/title_front.gd -- <w> <h> <outprefix>
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL: ", what)
func _frames(n: int) -> void:
	for i in n: await process_frame
func _init() -> void: _run.call_deferred()
func _walk(n: Node, out: Array, test: Callable) -> void:
	if test.call(n): out.append(n)
	for c in n.get_children(): _walk(c, out, test)
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var w := int(a[0]); var h := int(a[1]); var pre: String = a[2]
	DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	root.size = Vector2i(w, h)
	for i in 3: await process_frame
	main._update_ui_scale()
	var lg: String = OS.get_environment("TB_LANG") if OS.get_environment("TB_LANG") != "" else "en"
	main.cfg["lang"] = lg; TBI18n.load_lang(lg); main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["comfort_seen"] = true
	main.cfg["fx"] = OS.get_environment("TB_FX") if OS.get_environment("TB_FX") != "" else "light"; main._apply_a11y()
	main.show_front()
	await _frames(20)
	_check(main._front and main.mode == "menu", "the title is up")
	var btns: Array = []; _walk(main._overlay, btns, func(x): return (x is TBTitleParts.CardBtn or x is TBTitleParts.RowBtn) and (x as Button).is_visible_in_tree())
	_check(btns.size() == (4 if not TBSave.meta("auto").is_empty() else 3), "New game, Multiplayer and a deed to try, and a row more when there is a game to go on with (%d)" % btns.size())
	var chips: Array = []; _walk(main._overlay, chips, func(x): return x is TBMenuParts.ToolChip and (x as Button).is_visible_in_tree())
	_check(chips.size() == 3, "Honours, Settings and How to play stand along the foot (%d)" % chips.size())
	var vs: Vector2 = main.size
	for c in btns + chips: _check((c as Control).get_global_rect().end.x < vs.x * 0.5 and Rect2(Vector2.ZERO, vs).encloses((c as Control).get_global_rect()), "'%s' is on screen, in the left half" % TBKit.a11y_text(c))
	var mp: TBMapView = main.map
	_check(mp.visible and mp.calm and mp.view_centre().x > vs.x * 0.85 and mp.view_centre().y > vs.y * 0.9, "the live globe stands in the lower right corner (%s)" % str(mp.view_centre()))
	_check(mp.hover == -1 and mp.calm, "nothing on it is hovered or picked")
	root.get_viewport().get_texture().get_image().save_png(pre + "_1front.png")
	var t0: float = mp.lon0
	await _frames(40)
	_check(mp.lon0 != t0 or not TBKit.motion_ok(), "the globe turns slowly (%.4f -> %.4f)" % [t0, mp.lon0])
	# the world of an age with its countries: names and arms
	_check(mp.labels.visible and mp.flags.shown and mp.flags.nations().size() > 20, "the globe names its countries and shows their arms (%d)" % mp.flags.nations().size())
	_check(main._bezel.note.contains(str(mp.flags.nations().size())), "the caption counts them (%s)" % main._bezel.note)
	# it is today's world, all of it
	var all := 0
	for n in range(1, main.g.N1): all += int(main.g.alive[n] != 0 and n != main.g.rebel and not main.g.owned(n).is_empty())
	_check(main.g.era_id == "modern" and all >= 240 and mp.flags.nations().size() >= all - 1, "the globe is the modern world with every country of it (%d of %d; one is an empty archipelago nobody can play)" % [mp.flags.nations().size(), all])
	# back from another age: today's world comes over the globe again
	main._open_era_picker(); await _frames(30); main._bezel.era_clicked.emit("medieval")
	var guard := Time.get_ticks_msec()
	while (main.g.era_id != "medieval" or mp.labels.hold) and Time.get_ticks_msec() - guard < 15000: await process_frame
	_check(mp.g.era_id == "medieval", "another age stands on the globe of the ring")
	root.get_viewport().get_texture().get_image().save_png(pre + "_2ring.png")
	main._on_back(); guard = Time.get_ticks_msec()
	while (main.g.era_id != "modern" or mp.labels.hold) and Time.get_ticks_msec() - guard < 15000: await process_frame
	await _frames(20); _check(main._front and mp.g == main.g and main.g.era_id == "modern" and main._bezel.cur_era == "modern", "the title turns back to the modern world")
	# Settings opens over the title
	main.show_front(); await _frames(12)
	main._open_menu_hub("settings"); await _frames(20)
	_check(main._front and TBPanel.any_open(main._overlay), "Settings opens over the title")
	root.get_viewport().get_texture().get_image().save_png(pre + "_4settings.png")
	main._clear_overlay(); main.show_front(); await _frames(8)
	for hub in ["honours", "howto"]:
		main._open_menu_hub(hub); await _frames(20)
		_check(main._front and TBPanel.any_open(main._overlay), "%s opens over the title" % hub)
		root.get_viewport().get_texture().get_image().save_png(pre + "_5" + hub + ".png")
		main._on_back(); await _frames(8)
		_check(main._front and not TBPanel.any_open(main._overlay), "Esc closes %s and stays on the title" % hub)
	main._on_back(); _check(main._exit_armed and main._front, "Esc on the title asks once more before it quits")
	print("TITLE_FRONT OK" if fails == 0 else "TITLE_FRONT FAIL %d" % fails)
	quit(fails)
