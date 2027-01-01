extends SceneTree
## The History window through the real screen: it opens from the dock, a step begins and is given up with its buttons, a fork closes the other way,
## the arrow keys reach the steps, and on a phone the step page opens as a card of its own.
const K = preload("res://src/ui/ui_kit.gd")
var main: Control
var fails := 0
func _ok(c: bool, m: String) -> void:
	print(("ok  " if c else "FAIL ") + m)
	if not c: fails += 1
func _init() -> void: _run.call_deferred()
func _f(n: int) -> void:
	for i in n: await process_frame
func _find(n: Node, nm: String) -> Node:
	if n.name == nm: return n
	for k in n.get_children():
		var r := _find(k, nm)
		if r != null: return r
	return null
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var ws := Vector2i(int(a[0]), int(a[1])) if a.size() > 1 else Vector2i(1280, 720)
	root.size = ws; DisplayServer.window_set_size(ws)
	TBBake.enabled = false
	main = load("res://src/ui/main.tscn").instantiate(); root.add_child(main); await _f(4)
	main.cfg["lang"] = a[2] if a.size() > 2 else "en"; TBI18n.load_lang(main.cfg["lang"]); main.cfg["seal_seen"] = true; main.cfg["tutorial"] = true; main.cfg["perf"] = false
	main._apply_quality(); main._update_ui_scale(); main._apply_a11y()
	main._begin_pick("napoleonic", "normal"); await _f(4)
	main._start_game(maxi(1, main.g.nat_code.find("france"))); await _f(20)
	var g: TBGame = main.g; var me: int = g.human_id
	g.pending.clear(); main._clear_overlay(); await _f(6)
	g.gold[me] = 1.0e6
	main.hud.path_pressed.emit(); await _f(40)
	var v: Control = TBPathView._live.get_ref() if TBPathView._live != null else null
	_ok(v != null and v.is_visible_in_tree(), "the dock's History opens the tree")
	if v == null: print("HISTORY UI FAIL"); quit(1); return
	var phone: bool = K.is_phone(main)
	_ok(v.tree.nodes.size() == TBPath.NODES.size(), "every step has a button (%d)" % v.tree.nodes.size())
	var clipped := 0
	for b in v.tree.nodes:
		if b.position.x < -0.5 or b.position.x + b.size.x > v.tree.size.x + 0.5: clipped += 1
	_ok(clipped == 0, "no step runs off the side of the tree (%d)" % clipped)
	v.show_step(0, true); await _f(20)
	var go: Button = _find(main._overlay, "path_go") as Button
	_ok(go != null and not go.disabled and go.is_visible_in_tree(), "an open step offers its Begin button")
	var gold0: float = g.gold[me]
	if go != null: go.pressed.emit()
	await _f(20)
	_ok(TBPath.current(g, me) == 0 and g.gold[me] < gold0, "Begin starts the step and takes its gold")
	var drop: Button = null
	v = TBPathView._live.get_ref(); v.show_step(0, true); await _f(20)
	drop = _find(main._overlay, "path_drop") as Button
	_ok(drop != null, "the step under way can be given up")
	if drop != null: drop.pressed.emit()
	await _f(20)
	_ok(TBPath.current(g, me) < 0, "giving it up leaves nothing under way")
	main._on_command({"cmd": "path", "i": 0})
	for k in TBPath.turns(0): TBPath.tick(g, me)
	main._on_command({"cmd": "path", "i": 1}); await _f(10)
	_ok(TBPath.shut(g, me, 2), "the first way of a fork closes the second")
	v = TBPathView._live.get_ref(); v.show_step(2, true); await _f(20)
	var g2: Button = _find(main._overlay, "path_go") as Button
	_ok(g2 == null or g2.disabled, "a closed step cannot be begun")
	if not phone:
		TBFrame.kbd_nav = true; v.tree.nodes[0].grab_focus(); await _f(2)
		var ev := InputEventAction.new(); ev.action = "ui_right"; ev.pressed = true; root.push_input(ev); await _f(3)
		var fo := root.gui_get_focus_owner()
		_ok(fo != null and fo != v.tree.nodes[0] and v.tree.is_ancestor_of(fo), "the right arrow goes on to a next step")
	main._clear_overlay(); await _f(6)
	for ag in 3:                                                        # each thing stands for one step of an age, and every thing exists
		var seen := {}
		for id in TBPathView.ICON: var ic: String = TBPathView.ICON[id][ag]; _ok(not seen.has(ic), "age %d: %s stands for two steps" % [ag, ic]); _ok(TBEmblem.exists(ic), "no emblem " + ic); seen[ic] = true
	print("HISTORY UI PASS" if fails == 0 else "HISTORY UI FAIL"); quit(0 if fails == 0 else 1)
