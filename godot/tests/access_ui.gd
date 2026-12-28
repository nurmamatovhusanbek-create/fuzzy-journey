extends SceneTree
## Passage in the interface: the Nations card has a Passage button; it opens a window with the turns, the cost and the court's chance; sending it spends the envoy and puts an ask on its way (an AI court
## answers next turn); the diplomacy list of a foreign province offers it too. Usage: -s tests/access_ui.gd -- <out dir> [lang]
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL ", what)
func _find(n: Node, test: Callable) -> Array:
	var out: Array = []
	if test.call(n): out.append(n)
	for c in n.get_children(): out.append_array(_find(c, test))
	return out
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]; var lg: String = a[1] if a.size() > 1 else "en"
	DisplayServer.window_set_size(Vector2i(1280, 800)); root.size = Vector2i(1280, 800)
	var main: Control = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.cfg["lang"] = lg; TBI18n.load_lang(lg); main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["view"] = "flat"; main.cfg["fx"] = "off"
	main._apply_a11y(); main._update_ui_scale()
	main._begin_pick("napoleonic", "normal"); main._start_game(main.g.nat_code.find("france"))
	var g: TBGame = main.g
	g.pending.clear(); main._clear_overlay(); main._select(-1)
	var me: int = g.human_id
	g.dp[me] = 10.0
	var o := -1
	for n in range(1, g.N1):
		if n != me and n != g.rebel and g.alive[n] != 0 and g.human[n] == 0 and TBDiplo.contact(g, me, n) == "border" and g.get_rel(me, n) == TBData.REL_PEACE and g.grudge[n * g.N1 + me] <= 20: o = n; break
	_check(o > 0, "a neighbour at peace was found")
	main._open_nation(o)
	for i in 20: await process_frame
	var want: String = TBI18n.T("dip_access")
	var btns := _find(main._overlay, func(x): return x is Button and String((x as Button).text).to_lower() == want.to_lower())
	_check(btns.size() == 1, "the Nations card has one Passage button (%d)" % btns.size())
	if btns.is_empty():
		print("ACCESS_UI FAIL"); quit(1); return
	root.get_viewport().get_texture().get_image().save_png("%s/acc_0_card.png" % out)
	(btns[0] as Button).pressed.emit()
	for i in 20: await process_frame
	var pickers := _find(main._overlay, func(x): return x is TBKit.SliderRow)
	_check(pickers.size() == 1, "the window opens with a turns slider (%d)" % pickers.size())
	var send_label: String = TBI18n.T("acc_send")
	var sends := _find(main._overlay, func(x): return x is Button and String((x as Button).text).to_lower() == send_label.to_lower())
	_check(sends.size() == 1 and not (sends[0] as Button).disabled, "the request can be sent")
	root.get_viewport().get_texture().get_image().save_png("%s/acc_1_window.png" % out)
	if pickers.size() == 1:
		var pk: TBKit.SliderRow = pickers[0]
		_check(int(pk.slider.min_value) == TBDiplo.ACCESS_MIN and int(pk.slider.max_value) == TBDiplo.ACCESS_MAX, "from %d to %d turns" % [TBDiplo.ACCESS_MIN, TBDiplo.ACCESS_MAX])
		pk.slider.value = 9.0
		for i in 6: await process_frame
		_check(int(pk.slider.value) == 9, "nine turns chosen (%d)" % int(pk.slider.value))
	var dp0: float = g.dp[me]
	if sends.size() == 1: (sends[0] as Button).pressed.emit()
	for i in 10: await process_frame
	_check(g.asks.size() == 1 and String(g.asks[0]["kind"]) == "access" and String(g.asks[0]["op"]) == "9", "an ask for nine turns is on its way (%s)" % str(g.asks))
	_check(is_equal_approx(g.dp[me], dp0 - float(TBDiplo.DP_ACCESS)), "the envoy is spent")
	# the court answers at the start of the next turn
	g.end_turn()
	for i in 4: await process_frame
	var answered := false
	for e in g.log: if String(e.get("kind", "")) == "ans" and String(e.get("what", "")) == "access": answered = true
	_check(answered, "the court's answer is in the log")
	# the foreign province's diplomacy list
	var p := -1
	for q in g.P: if g.owner[q] == o: p = q; break
	var items: Array = main.panel._diplo_items(o)
	var has_item := false
	for it in items: if String(it["cmd"]["cmd"]) == "access": has_item = true
	_check(has_item, "the diplomacy list of their land offers Passage")
	main.panel.access_requested.emit(o)
	for i in 14 : await process_frame
	var again := _find(main._overlay, func(x): return x is TBKit.SliderRow)
	_check(again.size() == 1, "it opens the same window")
	root.get_viewport().get_texture().get_image().save_png("%s/acc_2_again.png" % out)
	print("ACCESS_UI OK" if fails == 0 else "ACCESS_UI FAIL")
	quit(fails)
