extends SceneTree
## A3: the title's ring as the era picker: open, click another era on the ring, arrow keys, Back, Pick a nation; the classic dialog with era_ui = classic; Off jumps. Usage: -s tests/era_ring.gd -- <out dir> (fixed fps 30)
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL ", what)
func _buttons(n: Node, out: Array) -> void:
	if n is Button: out.append(n)
	for c in n.get_children(): _buttons(c, out)
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := 1280; var h := 720
	DisplayServer.window_set_size(Vector2i(w, h)); root.size = Vector2i(w, h)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.cfg["lang"] = "en"; TBI18n.load_lang("en"); main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["text_scale"] = 1.0; main.cfg["quality"] = "medium"; main.cfg["fx"] = "full"; main.cfg["era_ui"] = "ring"; main.cfg["era"] = "napoleonic"
	main._apply_a11y(); main._update_ui_scale()
	DirAccess.remove_absolute(TBSave.path_for("auto"))
	main.show_menu()
	for i in 20: await process_frame
	_check(main._title_wide, "the title is in the wide layout")
	var era0: String = main._age_id
	main._open_era_picker()
	for i in 40: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/era_1_open.png" % out)
	var hd: TBPanel.Handle = TBPanel.top(main._overlay)
	_check(hd != null and hd.form == "page", "the ring screen is the top handle")
	var orr: TBTitleParts.Orrery = main._bezel
	_check(orr.interactive and orr.cur_era == main.g.era_id and orr.cur_era == era0, "the ring is interactive, the age that stood on the title at the top")
	# click another era
	orr.era_clicked.emit("coldwar")
	for i in 6: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/era_2_turning.png" % out)
	for i in 20: await process_frame
	_check(orr.cur_era == "coldwar", "clicking an era turns the ring to it")
	root.get_viewport().get_texture().get_image().save_png("%s/era_3_coldwar.png" % out)
	# its world comes over the globe; a country on it is named under the pointer and taken with a press
	var until := Time.get_ticks_msec() + 15000
	while (main.g.era_id != "coldwar" or main.map.labels.hold) and Time.get_ticks_msec() < until: await process_frame
	_check(main.map.g.era_id == "coldwar" and main.map.flags.nations().size() > 60, "the globe carries the age of 1947 (%d countries)" % main.map.flags.nations().size())
	var fr: int = main.g.nat_code.find("france"); if fr < 0: fr = main.g.nat_code.find("FRA")
	orr.land_hovered.emit(main.g.capital_of[fr]); await process_frame
	_check(main.map._outline_owner == fr and main.map.flags.hot == fr, "a country under the pointer is outlined")
	root.get_viewport().get_texture().get_image().save_png("%s/era_3_hover.png" % out)
	var gone: TBGame = main.g; orr.land_clicked.emit(main.g.capital_of[fr]); for i in 50: await process_frame
	_check(main.mode == "pick" and main.g == gone and main._pick_flow.sel == fr, "pressing it opens the nation pick with it chosen, on the very world that stood there")
	_check(is_equal_approx(main.map.modulate.a, 1.0) and main.map.centre_off.length() < 40.0, "the globe has come to the middle")
	# every country of the age has its place in the rail, once
	var flow = main._pick_flow; var got := {}; var twice := 0
	for r in range(1, 6): for n in flow._of(r): twice += int(got.has(n)); got[n] = true
	var all := 0
	for n in range(1, main.g.N1): if main.g.alive[n] != 0 and n != main.g.rebel and not main.g.owned(n).is_empty(): all += 1
	_check(got.size() == all and twice == 0, "the five parts of the world hold every country once (%d of %d)" % [got.size(), all])
	flow.pop(); main._on_back(); for i in 40: await process_frame
	_check(main.mode == "menu" and TBPanel.top(main._overlay) != null and main._bezel.cur_era == "coldwar" and main.g == gone, "Back closes the ring round the same world")
	orr = main._bezel
	# arrow key
	var ev := InputEventKey.new(); ev.pressed = true; ev.keycode = KEY_RIGHT
	Input.parse_input_event(ev)
	for i in 3: await process_frame
	_check(orr.cur_era == "modern", "the right arrow steps to the next era (%s)" % orr.cur_era)
	# Back (Esc) returns to the title
	main._on_back()
	for i in 20: await process_frame
	_check(TBPanel.top(main._overlay) == null and main.mode == "menu", "Back closes the ring screen")
	orr = main._bezel
	_check(not orr.interactive and main._front, "the title is restored")
	root.get_viewport().get_texture().get_image().save_png("%s/era_4_back.png" % out)
	# Pick a nation
	main._open_era_picker()
	for i in 20: await process_frame
	var bs: Array = []
	_buttons(TBPanel.top(main._overlay).root, bs)
	var go: Button = null
	for b in bs: if TBKit.a11y_text(b).to_lower().contains(TBI18n.T("pick_nation_btn").to_lower()): go = b
	_check(go != null, "the Pick a nation button exists")
	if go != null: go.pressed.emit()
	for i in 10: await process_frame
	_check(main.mode == "pick", "Pick a nation starts the nation pick (mode %s)" % main.mode)
	# classic
	main.show_menu(); main.cfg["era_ui"] = "classic"
	for i in 10: await process_frame
	main._open_era_picker()
	for i in 10: await process_frame
	var top2: TBPanel.Handle = TBPanel.top(main._overlay)
	_check(top2 != null and top2.form != "page", "era_ui classic opens the dialog")
	print("ERA_RING ", "OK" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
