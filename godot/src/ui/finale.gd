## The game-over finale (Path B7, docs/screens/popup_mocks/sheet_C_finale.png): a full-screen sheet with the nation's medal, the headline, the standing counted up and the milestones of
## the game written out one by one. Same data as the old result dialog (no new state, nothing saved); same two buttons. Motion through TBFx: Full runs the 3 s sequence, Light fades
## everything in at once, Off shows it complete. Phones, short windows and large text keep the old dialog (TBModals.game_over decides).
class_name TBFinale
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const GP = preload("res://src/ui/goal_parts.gd")
static var T: Callable = TBI18n.T

## the medal: laurel (victory) or a broken ring (defeat) around the flag
class Medal extends Control:
	var g: TBGame
	var won := true
	var u := 1.0
	func _init(game: TBGame, is_won: bool, scale_u: float) -> void:
		g = game; won = is_won; u = scale_u
		custom_minimum_size = Vector2(264, 250) * u; mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var c := size * 0.5; var ci := get_canvas_item(); var tex: Texture2D = TBFlags.medal_of(g, g.human_id); var r: float = 60.0 * u
		if TBTokens.is_hc():
			if tex != null: TBFlags.draw_medal(self, tex, c, r)
			draw_arc(c, r + 2.0, 0.0, TAU, 64, TBTokens.c("ink_0"), 4.0, true); return
		TBBz.disc(ci, c, r * 2.5, c, TBTokens.with_a(TBTokens.P_NIGHT, 0.92), TBTokens.with_a(TBTokens.P_NIGHT, 0.0), r * 2.5, 72)
		TBForge.put(ci, "laurel" if won else "laurel_iron", c + Vector2(0, 2.0 * u), size.x)
		if tex != null: TBFlags.draw_medal(self, tex, c, r); if not won: draw_circle(c, r, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.5))
		TBForge.frame(ci, c, r * 0.985, not won)

## a number that counts up
class Stat extends VBoxContainer:
	var target := 0.0
	var prefix := ""
	var label: Label
	var shown := 0.0:
		set(v):
			shown = v
			if label != null: label.text = prefix + K.fmt(roundf(shown))
	func _init(value: float, caption: String, col: Color, pre: String, u: float) -> void:
		target = value; prefix = pre
		add_theme_constant_override("separation", int(2.0 * u))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		alignment = BoxContainer.ALIGNMENT_CENTER
		label = K.num(prefix + K.fmt(value), int(46.0 * u), col)
		label.add_theme_font_override("font", K.titling(800)); label.add_theme_font_size_override("font_size", int(40.0 * u))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(label)
		var cap := K.caps(caption.left(1).to_upper() + caption.substr(1), int(16.0 * u), TBTokens.P_DIM if not TBTokens.is_hc() else TBTokens.c("smoke")); cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", int(15.0 * u))
		add_child(cap)

## a soft coloured glow behind everything
class Glow extends Control:
	var col := Color.WHITE
	func _init(c: Color) -> void:
		col = c; set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.32)
		var r: float = maxf(size.x, size.y) * 0.62
		TBBz.disc(get_canvas_item(), c, r, c, TBTokens.with_a(col, 0.28), TBTokens.with_a(col, 0.0), r, 72)

## the painting over the upper half: the army come home, or what is left of the field; it fades into the sheet below the headline
class Painting extends Control:
	var tex: Texture2D
	var t := 1.0
	func _init(p: Texture2D) -> void:
		tex = p; set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	func _draw() -> void:
		var h: float = size.y * 0.66; var r := Rect2(0, 0, size.x, h); var tb: Color = TBTokens.c("table")
		TBScenes.cover(self, r, tex, TBTokens.with_a(Color.WHITE, TBFx.smooth(t / 0.25)), 1.0 + 0.07 * (1.0 - TBFx.smooth(t)))
		draw_rect(r, TBTokens.with_a(tb, 0.30))
		TBScenes.shade(self, Rect2(0, h * 0.30, size.x, h * 0.42), tb, 0.0, 0.78)                  # in two steps: it eases out and leaves no edge where the picture ends
		TBScenes.shade(self, Rect2(0, h * 0.72, size.x, h * 0.28 + 1.0), tb, 0.78, 1.0)

static func _milestones(g: TBGame) -> Array:
	var me: int = g.human_id
	var keep: Array = []
	for e in g.log:
		var k := String(e.get("kind", ""))
		if not (k in ["war", "peace", "ally", "vassal", "ceded", "annexed", "eliminated", "union", "independence"]): continue
		if not TBChron.involves(e, me): continue
		var t: String = TBChron.text(g, e)
		if t != "": keep.append([int(e.get("turn", 0)), t])
	if keep.size() <= 4: return keep
	var out: Array = []
	for i in 4: out.append(keep[int(roundf(float(i) * float(keep.size() - 1) / 3.0))])
	return out

static func open(parent: Control, g: TBGame, on_menu: Callable) -> TBPanel.Handle:
	var me: int = g.human_id
	var won: bool = g.winner == me
	var sub: String = T.call("e_victory", {"a": g.dname(g.winner)}) if won else T.call("e_defeat")
	if won and g.victory_kind != "": sub = "%s — %s" % [T.call("vc_" + g.victory_kind), g.dname(g.winner)]
	elif g.winner != 0 and not won: sub = T.call("e_lost_to", {"a": g.dname(g.winner)})
	# the standing: provinces now, the peak, the rank among the living, the turn
	var rows: Array = []
	for n in range(1, g.N1):
		if g.alive[n] == 0 or n == g.rebel: continue
		rows.append([g.own_count(n), n])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var rank := 0
	for i in rows.size():
		if rows[i][1] == me: rank = i + 1
	var peak := 0
	for pt in TBStats.series(g, me, "p"): peak = maxi(peak, int(pt[1]))
	peak = maxi(peak, g.own_count(me))
	var tone: Color = TBTokens.c("brass_lt") if won else TBTokens.c("smoke")
	var vs: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size
	var u: float = clampf(vs.y / 720.0, 1.0, 2.2)
	var h := TBPanel.Handle.new()
	h.kind = TBPanel.Kind.DIALOG; h.form = "dialog"; h.modal = true; h.dismissable = false; h.bz = true
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.set_meta("tb_handle", h); root.set_meta("tb_modal", true); root.z_index = TBTokens.Z_MODAL
	h.root = root
	var bd := ColorRect.new(); bd.set_anchors_preset(Control.PRESET_FULL_RECT); bd.color = TBTokens.ca("table", 0.94); bd.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(bd); h.backdrop = bd
	var art: Painting = null
	if not TBTokens.is_hc():
		var pt := TBScenes.pic("triumph" if won else "ruin", g)
		if pt != null: art = Painting.new(pt); root.add_child(art)
	if art == null: root.add_child(Glow.new(TBTokens.c("brass_lt") if won else TBTokens.BZ_NOTICE_BAD))
	var sc := ScrollContainer.new(); sc.set_anchors_preset(Control.PRESET_FULL_RECT); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	var cc := CenterContainer.new(); cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(cc)
	var v := K.vbox(int(14.0 * u)); v.custom_minimum_size.x = 640.0 * u
	cc.add_child(v)
	var sections: Array = []                                           # [node, start of its appearance 0..1]
	var medal := Medal.new(g, won, u); v.add_child(medal); sections.append([medal, 0.04])
	var head := K.label(T.call("go_won") if won else T.call("go_lost"), 28, tone)
	var hf: Font = K.titling(800); var hz: int = int(78.0 * u)                                                # the verdict at its own size, off the type scale
	while hz > 30 and hf.get_string_size(head.text, HORIZONTAL_ALIGNMENT_LEFT, -1, hz).x > 620.0 * u: hz -= 2
	head.add_theme_font_override("font", hf); head.add_theme_font_size_override("font_size", hz)
	if won: TBTitleParts.cast(head)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; head.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(head); sections.append([head, 0.18])
	var subl := TBPanel.para(sub, int(19.0 * u), TBTokens.c("cream").lerp(tone, 0.2)); subl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(subl); sections.append([subl, 0.28])
	var orn := K.ornament(); orn.col = TBTokens.with_a(tone, 0.7); v.add_child(orn); sections.append([orn, 0.34])
	var stats := HBoxContainer.new(); stats.alignment = BoxContainer.ALIGNMENT_CENTER; stats.add_theme_constant_override("separation", int(56.0 * u))
	var stat_nodes: Array = []
	var ink: Color = TBTokens.c("cream") if won else TBTokens.c("smoke")
	for s in [[float(g.own_count(me)), T.call("lands")], [float(peak), T.call("go_peak")], [float(rank), T.call("go_rank")], [float(g.turn), T.call("turn")]]:
		var st := Stat.new(float(s[0]), String(s[1]), ink, "#" if String(s[1]) == T.call("go_rank") else "", u)
		stats.add_child(st); stat_nodes.append(st)
	stats.add_theme_constant_override("separation", 0); v.add_child(stats); sections.append([stats, 0.40])
	var gl := TBGlory.of(g, me) if me > 0 else {}                                             # what was achieved on the way: the deeds of this game as their medals, the renown, the ambitions
	if not gl.is_empty() and (not (gl["deeds"] as Dictionary).is_empty() or int(gl["ren"]) > 0):
		var got := K.vbox(int(6.0 * u)); got.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(got); sections.append([got, 0.52])
		var row := TBPanel.flow(int(10.0 * u)); row.alignment = FlowContainer.ALIGNMENT_CENTER; row.custom_minimum_size.x = 600.0 * u; got.add_child(row)
		var dn := PackedStringArray()
		for id in gl["deeds"]:
			var dd := TBDeeds.deed(String(id))
			if dd.is_empty() or dn.size() >= 9: continue
			dn.append(TBGoalText.deed_name(dd)); row.add_child(GP.Medal.new(String(dd["i"]), int(dd["g"]), true, 58.0 * u))
		if not dn.is_empty(): var nl := TBPanel.para(", ".join(dn.slice(0, 4)) + ("…" if dn.size() > 4 else ""), int(16.0 * u), TBTokens.c("cream")); nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; got.add_child(nl)
		var rl := TBPanel.para("%s %d" % [T.call("renown"), int(gl["ren"])], int(16.0 * u), tone); rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; got.add_child(rl)
	var chron := K.vbox(0); chron.custom_minimum_size.x = 600.0 * u; chron.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ms: Array = _milestones(g)
	var lines: Array = []
	for m in ms:
		var row := K.hbox(int(18.0 * u))
		var yr := TBChron.date(g, int(m[0]))
		var yl := K.caps(yr, int(13.0 * u), TBTokens.c("smoke")); yl.custom_minimum_size.x = 96.0 * u; row.add_child(yl)
		var tl := K.label(String(m[1]), int(17.0 * u), TBTokens.c("cream")); tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tl.custom_minimum_size.x = 40
		row.add_child(tl)
		chron.add_child(row); chron.add_child(K.hair()); lines.append(row); sections.append([row, 0.60 + 0.06 * float(lines.size() - 1)])
	if not ms.is_empty(): v.add_child(chron)
	# the two buttons of the old result: view the final map (hides the sheet, a chip brings it back) and the main menu
	var chip_back: Array = [null]
	var view := K.button(T.call("go_view_map"), func():
		root.visible = false
		var b := K.button(T.call("go_show_result"), func():
			root.visible = true
			if is_instance_valid(chip_back[0]): (chip_back[0] as Control).queue_free(), true)
		b.set_anchors_preset(Control.PRESET_CENTER_TOP); b.offset_top = float(TBPanel.DRAWER_TOP) + 8.0; b.grow_horizontal = Control.GROW_DIRECTION_BOTH
		parent.add_child(b); chip_back[0] = b)
	var menu := K.button(T.call("main_menu"), func(): h.close(); on_menu.call(), true)
	var btns := HBoxContainer.new(); btns.alignment = BoxContainer.ALIGNMENT_CENTER; btns.add_theme_constant_override("separation", 14)
	if TBReplay.available(g):                                          # the whole story on the map, then back to this sheet
		btns.add_child(K.button(T.call("rp_open"), func():
			root.visible = false
			TBReplay.opener.call(func(): if is_instance_valid(root): root.visible = true)))
	btns.add_child(view); btns.add_child(menu)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 8); v.add_child(gap)
	v.add_child(btns); sections.append([btns, 0.84])
	for b2 in btns.get_children():
		if b2 is TBBz.Btn: (b2 as TBBz.Btn).big = true
	parent.add_child(root)
	h.focus_target = menu
	if TBPanel.wants_focus(): menu.grab_focus.call_deferred()
	# ---- the sequence
	var step := func(t: float):
		bd.color.a = 0.94 * TBFx.smooth(t / 0.18)
		if art != null: art.t = t; art.queue_redraw()
		for sec in sections:
			if is_instance_valid(sec[0]): (sec[0] as CanvasItem).modulate.a = TBFx.smooth((t - float(sec[1])) / 0.10)
		head.pivot_offset = head.size * 0.5
		head.scale = Vector2.ONE * lerpf(1.12, 1.0, TBFx.smooth((t - 0.18) / 0.16))
		for st in stat_nodes: (st as Stat).shown = (st as Stat).target * TBFx.smooth((t - 0.40) / 0.30)
	if TBFx.on(TBFx.FULL):
		step.call(0.0)
		var tw := TBFx.run(root, 3.4, step, Callable(), TBFx.FULL)
		root.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and tw != null and tw.is_valid(): tw.kill(); step.call(1.0))
		bd.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and tw != null and tw.is_valid(): tw.kill(); step.call(1.0))
	elif TBFx.on(TBFx.LIGHT):
		root.modulate.a = 0.0
		TBFx.tween(root, {"modulate:a": 1.0}, 0.4, TBFx.LIGHT)
	return h
