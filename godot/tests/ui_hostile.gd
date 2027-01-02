extends SceneTree
## Rough play on a sideways phone: buttons pressed twice in one frame, any key, Back at any moment, End Turn with windows open, and a world that changes under an open window (the enemy makes
## peace or falls, the province on the card is lost, the player himself is beaten). Nothing may raise a script error, leave a veil over the map without a window, or carry out an order twice.
## -- iterations seed
var rng := RandomNumberGenerator.new()

func _buttons(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is Button and c.is_visible_in_tree() and not c.disabled: out.append(c)
		_buttons(c, out)

func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = down; e.unicode = code if code < 127 else 0
		Input.parse_input_event(e)

func _tap(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.position = at; e.global_position = at; e.pressed = down
		Input.parse_input_event(e)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var iters := int(a[0]) if a.size() > 0 else 150
	rng.seed = int(a[1]) if a.size() > 1 else 1
	root.size = Vector2i(844, 390)
	RenderingServer.render_loop_enabled = false                                 # no picture is looked at: the drawing code still runs, only the frames are not rendered
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 4: await process_frame
	main.cfg["lang"] = ["ru", "uz", "en"][rng.randi() % 3]; TBI18n.load_lang(main.cfg["lang"])
	main.cfg["tutorial"] = true; main.cfg["seal_seen"] = true; main.cfg["confirm_end"] = "never"
	main._begin_pick("napoleonic", "normal")
	var g: TBGame = main.g
	main._start_game(g.nat_code.find(["france", "russian_empire", "prussia", "spain"][rng.randi() % 4]))
	g.pending.clear(); main._clear_overlay()
	var me: int = g.human_id
	var bad := 0; var turns := 0; var said := ""
	var screens := ["nations", "budget", "decrees", "council", "history", "annals", "goals", "settings", "save", "ledger"]
	for i in iters:
		g = main.g
		if g == null or main.mode != "game": break
		var what := rng.randi() % 13
		if OS.get_environment("V") != "": print("step ", i, " ", what, " ", said)
		said = str(what)
		match what:
			0, 1:
				var own := g.owned(me)
				main._on_pick(own[rng.randi() % own.size()] if not own.is_empty() and rng.randf() < 0.6 else rng.randi() % g.P, false)
			2, 3, 4:                                                                       # a button, twice in one frame
				var bs: Array = []
				_buttons(main, bs)
				if not bs.is_empty():
					var b: Button = bs[rng.randi() % bs.size()]
					said = "button %s" % (b.text if b.text != "" else b.tooltip_text)
					b.pressed.emit()
					if is_instance_valid(b) and b.is_inside_tree(): b.pressed.emit()
			5: said = "key"; _key([KEY_ESCAPE, KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_TAB, KEY_N, KEY_B, KEY_D, KEY_C, KEY_H, KEY_M, KEY_U, KEY_1, KEY_5, KEY_LEFT, KEY_F1][rng.randi() % 16])
			6: for k in 3: _tap(Vector2(rng.randf() * 844.0, rng.randf() * 390.0))
			7:                                                                             # a war, its peace table, and the war ends under it
				var foe := 0
				for n in range(1, g.N1): if g.alive[n] != 0 and n != me and n != g.rebel and not g.friendly(me, n) and rng.randf() < 0.1: foe = n; break
				if foe != 0:
					g.nap_expiry.clear(); g.set_rel(me, foe, TBData.REL_WAR)
					var ol := g.owned(foe)
					if not ol.is_empty(): g.occupier[ol[0]] = me; g.occ_rev += 1; g.war_score[me * g.N1 + foe] = 60
					main._clear_overlay(); main._open_terms(foe)
					await process_frame
					if rng.randf() < 0.5: g.set_rel(me, foe, TBData.REL_PEACE)
					elif rng.randf() < 0.5:
						for p in ol: g.set_owner(p, me)
						g.eliminate(foe)
			8:                                                                             # the province on the card changes hands
				var own2 := g.owned(me)
				if own2.size() > 1:
					main._on_pick(own2[1], false); await process_frame
					g.set_owner(own2[1], 1 + rng.randi() % g.N); main.hud.refresh(); main.panel.rebuild()
			9:
				if main._undo.can(): main._undo_last()
			10: g.pending.append({"uid": 9000 + i, "n": me, "kind": "prop", "id": ["nap", "ally", "peace", "marry"][rng.randi() % 4], "from": 1 + rng.randi() % g.N, "icon": "", "cat": "", "count": 2}); main.show_events()
			_:
				said = "turn"
				main.end_turn(); main.end_turn()                                          # twice: the second must do nothing
				var t0: int = g.turn; var guard := 0
				while main._busy and guard < 1200: await create_timer(0.05).timeout; guard += 1
				if g.turn - t0 > 1: bad += 1; print("FAIL: two turns for one press")
				turns += 1
		await process_frame
		var gg: TBGame = main.g
		if gg != null and main.mode == "game":
			if gg.gold[me] < -0.01 or not is_finite(gg.gold[me]) or gg.mp[me] < -0.01 or gg.dp[me] < -0.01: bad += 1; print("FAIL: a negative purse after %s: gold %f mp %f dp %f" % [said, gg.gold[me], gg.mp[me], gg.dp[me]])
			for p in gg.P: if gg.army[p] < 0: bad += 1; print("FAIL: a negative army after ", said); break
	# the way home is always open: Back closes everything that lies over the map
	if main.mode == "game" and not main.g.over:
		for k in 12: _key(KEY_ESCAPE); await process_frame; await process_frame
	print("UI_HOSTILE ", "OK" if bad == 0 else "FAIL %d" % bad, " turns=", turns, " mode=", main.mode, " lang=", main.cfg["lang"])
	await create_timer(1.5).timeout                                              # what was still waiting (a window closing, a reel) comes to its end first
	quit(1 if bad > 0 else 0)
