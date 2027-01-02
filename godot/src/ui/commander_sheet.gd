## Three officers offer themselves for an army (TBGenerals.candidates): who they are, how many stars they bring, and the one thing each is known for. The choice is the order: one press
## appoints. Also the words and the sign of a commander's gift wherever a commander is shown.
class_name TBCommanderSheet
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const CC = preload("res://src/ui/cmd_card.gd")
static var T: Callable = TBI18n.T
## the sign of each gift, in the order of TBGenerals.TRAIT_IDS
static var SIGN: Array = ["general", "attack", "torch", "terrain", "fortress", "build", "supply", "chevrons", "clock", "front"]

static func gift(tr: int) -> String: return T.call("tr_" + String(TBGenerals.TRAIT_IDS[tr])) if tr > 0 else ""
static func gift_line(tr: int) -> String: return T.call("tr_%s_d" % String(TBGenerals.TRAIT_IDS[tr])) if tr > 0 else ""

## the commander at p in one line ("★★★ Suvorov · Stormer"), and the long form for a tooltip
static func line(g: TBGame, p: int) -> String:
	if g.gen[p] == 0: return ""
	var tr := TBGenerals.trait_of(g, p)
	return "%s %s%s" % ["★".repeat(mini(5, TBGenerals.skill(g, p))), TBGenerals.display_name(g, p), " · " + gift(tr) if tr > 0 else ""]
static func tip(g: TBGame, p: int) -> String:
	if g.gen[p] == 0: return ""
	var tr := TBGenerals.trait_of(g, p)
	var s: String = "%s: %s" % [T.call("general"), line(g, p)]
	if tr > 0: s += "\n" + gift_line(tr)
	return s + "\n" + T.call("general_hint")

## a row of struck stars, as many as he has
class Stars extends Control:
	var n := 1
	func _init(k: int, px: float = 17.0) -> void:
		n = k; custom_minimum_size = Vector2(px * 1.15 * TBGenerals.MAX_SKILL, px + 4.0); mouse_filter = Control.MOUSE_FILTER_IGNORE
		TBKit.a11y(self, "%d / %d" % [n, TBGenerals.MAX_SKILL], "img")
	func _draw() -> void:
		var z: float = size.y - 4.0; var st: float = z * 1.15; var x: float = (size.x - st * TBGenerals.MAX_SKILL) * 0.5 + st * 0.5
		for i in TBGenerals.MAX_SKILL:
			TBGlyph.draw_ic(self, "star", Vector2(x + st * i, size.y * 0.5), z, TBTokens.ink_for(TBTokens.c("brass_lt")) if i < n else TBTokens.with_a(TBIns.dim(), 0.28), 1.2)

static func open(parent: Control, g: TBGame, p: int, on_cmd: Callable) -> TBPanel.Handle:
	var me: int = g.human_id
	var cn: Dictionary = g.can({"cmd": "appoint", "p": p})
	var vs: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size
	var side: bool = vs.x >= 760.0 and K.text_scale < 1.6                            # three abreast; where that is too tight, one under the other
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, T.call("com_title"), "general", {"classic": true, "w": 760.0 if side else 480.0, "sub": T.call("com_sub", {"p": TBI18n.place_short(g.pname(p)), "m": K.fmt(float(g.army[p]))})})
	var row := BoxContainer.new(); row.vertical = not side; row.add_theme_constant_override("separation", 10); row.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.body.add_child(row)
	var list: Array = TBGenerals.candidates(g, me)
	var ok: bool = bool(cn["ok"])
	for i in list.size():
		var c: Dictionary = list[i]
		var k: int = i
		var take := func() -> void:
			if not ok: return
			h.close(); on_cmd.call({"cmd": "appoint", "p": p, "k": k})
		row.add_child(_card(c, side, ok, CC.gold(int(cn["gold"])), take))
	var gap := Control.new(); gap.custom_minimum_size.y = 8.0; h.body.add_child(gap)
	var wait: int = TBGenerals.CHOICES_TURNS - g.turn % TBGenerals.CHOICES_TURNS
	var foot := TBPanel.para("%s %s." % [T.call("com_rule"), T.call("com_wait", {"n": CC.unit(wait, "u_turn")})], 14, K.DIM); foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.body.add_child(foot)
	if not ok:
		var why: String = T.call("err_" + String(cn["reason"])) if TBI18n.has_key("err_" + String(cn["reason"])) else String(cn["reason"])
		var wl := TBPanel.para(why, 14, TBTokens.c("neg")); wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; h.body.add_child(wl)
	return h

static func _card(c: Dictionary, side: bool, ok: bool, price: String, take: Callable) -> Control:
	var tr: int = int(c["tr"])
	var nm: String = TBGenerals.name_text(int(c["name"]))
	var rb := K.row_box(14.0, 14.0, take); rb.fill = TBTokens.BZ_WELL; rb.edge = TBTokens.BZ_WELL_LINE; rb.wash = false; rb.interactive = ok
	rb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	K.a11y(rb, "%s, %d★, %s: %s" % [nm, int(c["skill"]), gift(tr), gift_line(tr)], "button")
	var box := BoxContainer.new(); box.vertical = side; box.add_theme_constant_override("separation", 8 if side else 14); box.mouse_filter = Control.MOUSE_FILTER_IGNORE; rb.add_child(box)
	var ring: Control = K.ring_icon(String(SIGN[tr]), 64 if side else 50); ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER; box.add_child(ring)
	var words := K.vbox(4); words.size_flags_horizontal = Control.SIZE_EXPAND_FILL; words.size_flags_vertical = Control.SIZE_EXPAND_FILL; words.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.add_child(words)
	var al: int = HORIZONTAL_ALIGNMENT_CENTER if side else HORIZONTAL_ALIGNMENT_LEFT
	var tl := K.title(nm, 19, TBTokens.ink_for(TBTokens.BZ_IVORY)); tl.horizontal_alignment = al; tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tl.custom_minimum_size.x = 40; tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; words.add_child(tl)
	var st := Stars.new(int(c["skill"])); st.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if side else Control.SIZE_SHRINK_BEGIN; words.add_child(st)
	var gl := K.label(gift(tr), 16, TBTokens.ink_for(TBTokens.c("brass_lt"))); gl.add_theme_font_override("font", K.body_b()); gl.horizontal_alignment = al; gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; words.add_child(gl)
	var ds := TBPanel.para(gift_line(tr), 15, K.TEXT); ds.horizontal_alignment = al; ds.size_flags_vertical = Control.SIZE_EXPAND_FILL; words.add_child(ds)
	var b := K.button(T.call("com_take"), take, false, not side, "", price); b.disabled = not ok
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL if side else Control.SIZE_SHRINK_END; b.size_flags_vertical = Control.SIZE_SHRINK_END if side else Control.SIZE_SHRINK_CENTER; box.add_child(b)
	return rb
