## Parts of the goals, the medals and their ceremony: the medal itself (modelled in three metals, each with an outline of its own), a line of a checklist, the strip of renown.
class_name TBGoalParts
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

## a medal: bronze, silver or gold, with the sign of what was done in its middle; the same in the dark while it is not earned
class Medal extends Control:
	var icon := ""; var tier := 1; var got := false
	var glow := 0.0: set = _set_glow                                            # the light that runs over it when it is awarded (0..1)
	func _set_glow(v: float) -> void: glow = v; queue_redraw()
	func _init(icon_id: String, rank: int, earned: bool, px: float = 64.0) -> void:
		icon = icon_id; tier = clampi(rank, 1, 3); got = earned
		custom_minimum_size = Vector2(px, px); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER; size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	func _draw() -> void: TBGoalParts.medal(self, size * 0.5, minf(size.x, size.y), icon, tier, got, glow)

static func medal(item: CanvasItem, c: Vector2, d: float, icon: String, tier: int, got: bool, glow: float = 0.0) -> void:
	var ci := item.get_canvas_item()
	if not TBTokens.is_hc():
		var m: float = 1.0 + 0.5 * glow
		TBForge.put(ci, "obj/ui/medal_%d" % tier, c, d, Color(m, m, m) if got else TBTokens.CAST_FAR)                       # not earned: its own shape in the dark, so that it is known what there is to win
		TBBz.icon_medal(item, icon, c, d * (0.50 if tier == 1 else 0.46), glow, not got)
		return
	# high contrast: the rank is told by the number of rings and rays, in ink
	var ink: Color = TBTokens.c("ink_0"); var r: float = d * 0.5 - 1.5
	if got:
		var n: int = [0, 0, 8, 16][tier]
		for i in n: var a := TAU * float(i) / n; item.draw_line(c + Vector2.from_angle(a) * r * 0.78, c + Vector2.from_angle(a) * r, ink, 2.0, true)
		for i in tier: TBBz.ring_stroke(ci, c, r * 0.78 - float(i) * 3.0, 1.4, ink)
	else: TBBz.ring_stroke(ci, c, r * 0.74, 1.0, TBTokens.c("ink_1"))
	TBBz.icon_medal(item, icon, c, d * 0.44, 0.0, not got)

## how far one part of a goal is: a small ring that fills, a tick when it is done
class Ring extends Control:
	var f := 0.0; var ok := false; var _k := 1.0
	func _init(frac: float, done: bool, px: float = 20.0) -> void:
		f = clampf(frac, 0.0, 1.0); ok = done; custom_minimum_size = Vector2(px, px); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _ready() -> void: TBFx.run(self, 0.6, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _draw() -> void:
		var ci := get_canvas_item(); var c := size * 0.5; var r: float = minf(size.x, size.y) * 0.5 - 2.0
		if ok:
			TBBz.disc(ci, c, r + 1.0, c, TBIns.green(), TBIns.green(), r)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.46, 0.02 * r), c + Vector2(-r * 0.10, r * 0.38), c + Vector2(r * 0.50, -r * 0.38)]), TBTokens.P_NIGHT if not TBTokens.is_hc() else TBTokens.c("paper_0"), 2.0, true); return
		TBBz.ring_stroke(ci, c, r, 2.4, TBTokens.P_LINE if not TBTokens.is_hc() else TBTokens.c("rule"))
		if f > 0.004: draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * f * _k, maxi(6, int(40.0 * f)), TBIns.gold(), 2.6, true)

## one line of a checklist: its ring, what is asked, how it stands
static func check(g: TBGame, r: Dictionary, px: float = 15.0) -> Control:
	var w := TBGoalText.row(g, r); var ok: bool = r["ok"]
	var h := K.hbox(9); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Ring.new(float(r["f"]), ok))
	var l := TBPanel.para(w[0], int(px), K.DIM if ok else K.TEXT); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; h.add_child(l)
	if w[1] != "" and not ok:
		var n := K.num(w[1], int(px), TBTokens.c("ink_0")); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(n)
	TBKit.a11y(h, w[0], "", "%s %s" % [w[1], T.call("gt_done") if ok else T.call("gt_notyet")])
	return h

static func checks(g: TBGame, m: Dictionary, px: float = 15.0) -> Control:
	var v := K.vbox(5); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for r in m["rows"]: v.add_child(check(g, r, px))
	return v

## renown: what has been earned, how much is still missing for a golden age, or how long the one that runs will last
static func renown(g: TBGame, n: int) -> Control:
	var e := TBGlory.of(g, n); var on := TBGlory.in_age(g, n)
	var h := K.hbox(14); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.tooltip_text = T.call("renown_tip")
	h.add_child(K.ring_icon(String(TBGoalText.BLESS_SIGN.get(e["gk"], "star")) if on else "trophy", 44))
	var v := K.vbox(3); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(v)
	var top := K.hbox(10); v.add_child(top)
	var have: int = TBGlory.age_have(e); var need: int = TBGlory.age_need(e)
	var t := K.title(T.call("age_now", {"n": T.call("bless_" + String(e["gk"]))}) if on else "%s  %d" % [T.call("renown"), int(e["ren"])], 19); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.custom_minimum_size.x = 40; top.add_child(t)
	var left: int = int(e["gt"]) - g.turn
	var s := K.label(T.call("gt_left", {"k": left}) if on else (T.call("age_ready") if have >= need else T.call("renown_next", {"k": need - have})), 15, TBTokens.c("brass_lt") if on or have >= need else K.DIM); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; s.custom_minimum_size.x = 40; s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(s)
	v.add_child(TBIns.Thin.new(float(left) / TBGlory.AGE_TURNS if on else clampf(float(have) / need, 0.0, 1.0), TBIns.gold(), 7.0))
	if on: v.add_child(K.label(T.call("bless_%s_d" % e["gk"]), 15, K.DIM))
	return h
