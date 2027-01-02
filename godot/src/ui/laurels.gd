## The reward made visible (docs/OBJECTIVES.md): a card with a painting and the medal struck onto it for a deed of history done, an ambition fulfilled, a golden age begun; a small plate at the top of the map
## for the medals of the player's own book. Every movement goes through TBFx; when it has ended the picture stands still. View only.
class_name TBLaurels
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const GP = preload("res://src/ui/goal_parts.gd")
static var T: Callable = TBI18n.T

## the painting with the medal that is struck onto its lower edge
class Stage extends Control:
	var tex: Texture2D; var icon := ""; var tier := 1; var t := 1.0
	const HIGH := 190.0
	func _init(picture: Texture2D, sign: String, rank: int) -> void:
		tex = picture; icon = sign; tier = rank; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		custom_minimum_size = Vector2(200, HIGH + 62.0 if tex != null else 156.0)
	func _ready() -> void:
		t = 0.0
		TBFx.run(self, 1.25, func(k: float): t = k; queue_redraw())
	func _draw() -> void:
		var ci := get_canvas_item(); var c := Vector2(size.x * 0.5, size.y - 76.0); var full: float = 148.0
		if tex != null:
			var r := Rect2(0, 0, size.x, HIGH); var o := TBBz.scoop(0, 0, size.x, HIGH, 6.0)
			TBScenes.cover_shape(self, r, o, tex, Color.WHITE, -1.0, 1.0 + 0.05 * (1.0 - TBFx.smooth(t)))
			TBScenes.veil(self, o, Rect2(0, HIGH * 0.35, size.x, HIGH * 0.65), TBTokens.P_NIGHT, 0.0, 0.88); TBPic.rim(ci, r, 6.0)
		var fall: float = clampf(t / 0.32, 0.0, 1.0); var z: float = lerpf(1.7, 1.0, fall * fall); var after: float = clampf((t - 0.32) / 0.68, 0.0, 1.0); var g: float = 0.0 if t >= 1.0 else (1.0 - after) * float(fall >= 1.0)
		if not TBTokens.is_hc():
			if g > 0.0:                                                                  # the blow: a ring of light that runs outwards, and sparks of the metal
				draw_arc(c, full * (0.46 + 0.55 * TBIns.ease3(after)), 0.0, TAU, 72, TBTokens.with_a(TBTokens.P_BRASS_HI, 0.55 * g), 3.0 * g + 0.5, true)
				if TBFx.on(TBFx.FULL):
					for i in 18:
						var a: float = TAU * float(i) / 18.0 + 0.37 * float(i % 3); var far: float = full * (0.45 + (0.42 + 0.20 * float((i * 7) % 5) / 4.0) * TBIns.ease3(after)); var p := c + Vector2.from_angle(a) * far + Vector2(0, 26.0 * after * after)
						draw_line(p, p - Vector2.from_angle(a) * 9.0 * g, TBTokens.with_a(TBTokens.P_BRASS_HI, 0.9 * g), 2.0, true)
			for i in 5: draw_circle(c, full * (0.40 + 0.07 * i), TBTokens.with_a(TBTokens.P_NIGHT, 0.16 * fall))                # the shade it casts on the painting
		GP.medal(self, c, full * z, icon, tier, true, 0.9 * g)

## what = "wonder" {k, have, r} | "deed" {id, r, fresh} | "amb" {amb, r} | "golden" {id}; on_close runs when the card is gone; on_next (may be empty) opens the Goals window
static func card(parent: Control, g: TBGame, e: Dictionary, on_close: Callable, on_next: Callable = Callable()) -> TBPanel.Handle:
	var kind := String(e["kind"]); var me := g.human_id
	var sign := "star"; var tier := 3; var over := ""; var head := ""; var story := ""; var gains: Array = []; var pk := "triumph"
	match kind:
		"deed":
			var d := TBDeeds.deed(String(e["id"])); sign = String(d["i"]); tier = int(d["g"])
			over = "%s  ·  %s" % [T.call("gl_deed"), TBGoalText.deed_year(d)]; head = TBGoalText.deed_name(d); story = TBGoalText.deed_story(d)
			gains = [[T.call("renown"), "+%d" % int(e.get("r", 0)), 0, "trophy"]]
			if bool(e.get("fresh", false)): gains.append([T.call("gl_rank"), "+%d" % int(TBHonours.DEED_POINTS[tier]), 0, "star"])
		"amb":
			var a: Dictionary = (e["amb"] as Dictionary).duplicate(); sign = TBGoalText.sign_of(a); tier = int(a["g"]); pk = TBGoalText.pic(a)
			a["r"] = int(e.get("r", 0)); a["boon"] = String(TBGlory.BOON_OF[TBGlory.ROAD[a["k"]]]); a["bv"] = int(TBGlory.BOON[a["boon"]][tier])
			over = T.call("gl_won"); head = TBGoalText.title(g, a); gains = TBGoalText.reward(g, me, a)
		"wonder":
			tier = int(e["k"]); sign = "trophy"; over = T.call("wd_found") if tier == 1 else T.call("wonders"); head = T.call("wd_step_%d" % tier); story = T.call("wd_step_%d_d" % tier)
			gains = [[T.call("renown"), "+%d" % int(e.get("r", 0)), 0, "trophy"], [T.call("gl_rank"), "+%d" % int(TBHonours.POINTS[tier]), 0, "star"]]
		"golden":
			sign = String(TBGoalText.BLESS_SIGN[e["id"]]); over = T.call("gt_term", {"k": TBGlory.AGE_TURNS}); head = T.call("age_now", {"n": T.call("bless_" + String(e["id"]))}); story = T.call("bless_%s_d" % e["id"])
	var tex: Texture2D = null
	if not TBTokens.is_hc() and K.text_scale < 1.4 and TBKit.touch() > 0 and parent.size.y >= 600.0 and kind != "wonder": tex = TBDeedPics.big(TBDeeds.deed(String(e["id"])), g) if kind == "deed" else TBScenes.pic(pk, g)
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, "", "", {"w": 540.0, "hero": true, "on_dismiss": on_close})
	h.body.add_theme_constant_override("separation", 8)
	if kind == "wonder" and parent.size.y >= 600.0: h.body.add_child(TBWonderView.Row.new(TBWonders.held(g, me), g.year, 176.0))
	h.body.add_child(Stage.new(tex, sign, tier))
	for l in [[over, 15, TBHall.gilt(), 0], [head, 26, TBTokens.c("ink_0"), 1], [story, 17, K.TEXT, 2]]:
		if String(l[0]) == "": continue
		var lb := TBPanel.para(l[0], l[1], l[2]); lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.body.add_child(lb)
		if int(l[3]) > 0: lb.add_theme_font_override("font", K.titling(700) if int(l[3]) == 1 else K.alegreya(500))
	if not gains.is_empty(): h.body.add_child(TBIns.Gains.new(gains, false, true))
	var go := func(next: bool) -> void:
		h.close()
		if next: on_next.call()
		elif on_close.is_valid(): on_close.call()
	var more: bool = on_next.is_valid()
	var ok := K.button(T.call("gl_next"), func(): go.call(false), not more)
	var nx: Control = K.button(T.call("gl_hud_pick"), func(): go.call(true), true) if more else null
	h.actions(ok if more else null, nx if more else ok)
	h.focus_target = nx if more else ok
	TBKit.announce("%s. %s. %s" % [over, head, story], false)
	return h

## a medal of the player's own book: a plate that comes down under the top of the screen, stands a while and goes. Pressed, it opens the book
class Note extends Button:
	var mark := ""; var tier := 1; var over := ""; var head := ""; var sub := ""
	var _g := 0.0
	func _init(sign: String, rank: int, o: String, t: String, s: String) -> void:
		mark = sign; tier = rank; over = o; head = t; sub = s; focus_mode = Control.FOCUS_NONE; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; z_index = 45
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var w: float = maxf(TBBz.tw(TBIns.fb(), head, TBKit.fsf(19.0)), maxf(TBBz.tw(TBIns.fr(), sub, TBKit.fsf(14.0)), TBBz.tw(TBIns.fr(), over, TBKit.fsf(13.0))))
		size = Vector2(ceilf(minf(w + 108.0, 620.0)), ceilf(TBKit.fsf(13.0) * 1.3 + TBKit.fsf(19.0) * 1.3 + TBKit.fsf(14.0) * 1.3 + 20.0)); custom_minimum_size = size; pivot_offset = size * 0.5
		TBKit.a11y(self, "%s: %s. %s" % [over, head, sub], "button")
	func _ready() -> void: TBFx.run(self, 1.1, func(k: float): _g = sin(PI * clampf(k * 1.2 - 0.2, 0.0, 1.0)) if k < 1.0 else 0.0; queue_redraw())
	func _draw() -> void:
		var ci := get_canvas_item(); var hc := TBTokens.is_hc(); var r := Rect2(Vector2.ZERO, size)
		if hc: draw_rect(r, TBTokens.c("paper_0")); draw_rect(r.grow(-1.0), TBTokens.c("ink_0"), false, 2.0)
		else:
			draw_rect(r.grow(-2.0), TBTokens.with_a(TBTokens.P_GROUND, 0.94)); TBForge.plate(ci, r, "card"); TBForge.plate(ci, r, "card_on", TBTokens.with_a(Color.WHITE, 0.85))
		var d: float = minf(size.y - 8.0, 78.0); GP.medal(self, Vector2(d * 0.5 + 9.0, size.y * 0.5), d, mark, tier, true, 0.8 * _g)
		var x: float = d + 22.0; var room: float = size.x - x - 12.0; var ink: Color = TBTokens.P_BONE if not hc else TBTokens.c("ink_0")
		var z1: float = TBKit.fsf(13.0); var z2: float = TBKit.fsf(19.0); var z3: float = TBKit.fsf(14.0); var y: float = (size.y - (z1 + z2 + z3) * 1.3) * 0.5
		TBIns.say(ci, TBIns.fr(), x, y + z1 * 0.65, over, z1, TBTokens.P_BRASS_HI if not hc else ink, 0.0, room); y += z1 * 1.3
		TBIns.say(ci, TBIns.fb(), x, y + z2 * 0.65, head, z2, ink, 0.0, room); y += z2 * 1.3
		TBIns.say(ci, TBIns.fr(), x, y + z3 * 0.65, sub, z3, ink.darkened(0.18) if not hc else ink, 0.0, room)

## the queue of those plates: one at a time
class Notes extends Control:
	signal pressed
	signal struck
	var queue: Array = []; var cur: Note; var top := 90.0
	const HOLD := 4.6
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT); z_index = 45
	func add(sign: String, rank: int, over: String, head: String, sub: String) -> void:
		queue.append([sign, rank, over, head, sub])
		if cur == null: _next()
	## a window is open: the plates wait for it to close (one already down goes back to the head of the queue)
	var held := false
	func hold(on: bool) -> void:
		if on == held: return
		held = on
		if on and cur != null and is_instance_valid(cur): queue.push_front([cur.mark, cur.tier, cur.over, cur.head, cur.sub]); cur.queue_free(); cur = null
		elif not on and cur == null: _next()
	func clear() -> void:
		queue.clear()
		if cur != null and is_instance_valid(cur): cur.queue_free()
		cur = null
	func _next() -> void:
		cur = null
		if held or queue.is_empty() or not is_inside_tree(): return
		var q: Array = queue.pop_front(); var n := Note.new(q[0], q[1], q[2], q[3], q[4]); cur = n; add_child(n)
		n.position = Vector2(roundf((size.x - n.size.x) * 0.5), top); n.pressed.connect(func(): clear(); pressed.emit())
		TBFx.tween(n, {"position:y": top, "modulate:a": 1.0}, 0.35, TBFx.LIGHT, {"position:y": top - 26.0, "modulate:a": 0.0}); struck.emit(); TBKit.announce("%s: %s" % [q[2], q[3]], false)
		var id := n.get_instance_id()
		get_tree().create_timer(HOLD if queue.is_empty() else HOLD * 0.62).timeout.connect(func():
			if cur == null or not is_instance_valid(cur) or cur.get_instance_id() != id: return
			var tw := TBFx.tween(cur, {"modulate:a": 0.0}, 0.3)
			var end := func() -> void:
				if cur != null and is_instance_valid(cur) and cur.get_instance_id() == id: cur.queue_free(); _next()
			if tw == null: end.call()
			else: tw.finished.connect(end))
