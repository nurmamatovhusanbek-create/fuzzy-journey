## Council, Goals and Annals as the Bezel demo draws them (b_demo.html: councilBody, goalsBody, annalsBody): the pieces the three screens are built from.
class_name TBBzScreens
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

## "Jan 1804": the month and year a turn began (a turn is half a year)
static func date_str(g: TBGame, turn: int) -> String:
	var m: int = g.start_month + turn * 6
	var y: int = g.start_year + m / 12
	return "%s %s" % [T.call("mo_%d" % (m % 12)), TBI18n.year(y, true)]

## a chronicle entry's headline and icon, from its kind
static func chron_kind(kind: String) -> Array:
	match kind:
		"war", "occupied", "annexed", "liberated", "freed", "call_refused", "ceded", "eliminated", "independence", "ultimatum", "rebels", "reconciled", "rebels_end", "victory", "defeat", "raided", "surrender", "dictated": return ["war", "an_war"]
		"peace", "ally", "vassal", "coalition", "coalition_end", "marriage", "marriage_end", "union", "spy": return ["pact", "an_dip"]
		"trade": return ["trade", "an_dip"]
		"formed", "estate_courted", "reform": return ["crown", "an_gov"]
		"path": return ["path", "an_gov"]
		"inst_born", "inst_embraced": return ["lamp", "an_prog"]
		"bankrupt", "decision", "doctrine": return ["treasury", "an_econ"]
		"era", "golden", "golden_end": return ["star", "an_age"]
		"wonder", "raised", "fallen": return ["trophy", "wonders"]
		"amb", "deed": return ["trophy", "gl_deed" if kind == "deed" else "gl_tab_now"]
		"ruler", "realm": return ["crown", "an_crown"]
	return ["info", "an_event"]

## one timeline entry: a 30 unit medal hanging off the left rule, the date in brass caps, the headline in Cinzel, the line in Alegreya.
class TimelineItem extends MarginContainer:
	var icon := "info"
	var click: Callable = Callable()
	func _init(ic: String, date: String, head: String, body: String, cb: Callable = Callable()) -> void:
		icon = ic; click = cb
		add_theme_constant_override("margin_top", 3); add_theme_constant_override("margin_bottom", 16)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(v)
		var c := K.caps(date, 10, TBTokens.c("ink_1")); (c as TBBz.TLabel).px = 12.0; (c as TBBz.TLabel).refit(); v.add_child(c)
		var t := K.title(head, 15, Color.TRANSPARENT, 0.08, 14.5 * 1.2); (t as TBBz.TLabel).px = 14.5; (t as TBBz.TLabel).lh = 0.0; (t as TBBz.TLabel).refit()
		var tm := MarginContainer.new(); tm.add_theme_constant_override("margin_top", 2); tm.add_theme_constant_override("margin_bottom", 2); tm.mouse_filter = Control.MOUSE_FILTER_IGNORE; tm.add_child(t); v.add_child(tm)
		v.add_child(K.para_bz(body, 16.0, 1.3))
		if cb.is_valid():
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _gui_input(e: InputEvent) -> void:
		if click.is_valid() and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			click.call(); accept_event()
	func _draw() -> void:
		var c := Vector2(-42.0 + 15.0, 1.0 + 15.0)
		TBBz.icon_medal(self, icon, c, 32.0)

## the rule down the left of the timeline: minor ticks every 8 units on its left half, a 1 unit lo line
class TimelineHolder extends MarginContainer:
	func _init() -> void:
		add_theme_constant_override("margin_left", 42); size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _draw() -> void:
		if size.y < 14.0: return
		var y := 6.0
		while y < size.y - 6.0:
			draw_rect(Rect2(14, y, 5, 1), TBTokens.c("rule")); y += 8.0
		draw_rect(Rect2(23, 6, 1, size.y - 12.0), TBTokens.c("rule"))

## the council, one minister at a time: the sign of the office, the name and the role, and under them one row per matter: a bar that says how grave it is (red a crisis, amber a warning), the words, and the
## way there at the right edge, every one in the same column. No pictures: the window has one in its head. items: [{sev: 0..2, quote, btn, cb}]
static func minister_group(icon: String, name_text: String, role: String, items: Array, tex: Texture2D = null) -> Control:
	var card := PanelContainer.new(); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL; card.add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.BZ_WELL_LINE, 16.0, 14.0))
	card.set_meta("minister", name_text)
	if tex != null:                                                        # the field of the office, painted in the right half of the card behind its name
		card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; card.draw.connect(func(): TBPic.side(card, tex, 0.6))
	var box := VBoxContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.add_theme_constant_override("separation", 12); card.add_child(box)
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 9 if K.narrow() else 14); box.add_child(hb)
	var face: Control = K.ring_icon(icon, 36 if K.narrow() else 44); face.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(face)
	var nv := VBoxContainer.new(); nv.add_theme_constant_override("separation", 0); nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(nv)
	var t := K.label(name_text, 17 if K.narrow() else 19, TBTokens.c("ink_0")); t.add_theme_font_override("font", K.titling(700)); nv.add_child(t)
	nv.add_child(K.label(role, 14, TBTokens.c("smoke") if not TBTokens.is_hc() else TBTokens.c("ink_1")))
	for it in items:
		var sev: int = int(it["sev"])
		var row := HBoxContainer.new(); row.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_theme_constant_override("separation", 12)
		var mark := Control.new(); mark.custom_minimum_size = Vector2(4, 0); mark.mouse_filter = Control.MOUSE_FILTER_IGNORE; mark.set_meta("severity", sev); row.add_child(mark)
		var tone: Color = TBTokens.c("neg") if sev >= 2 else (TBTokens.c("warn") if sev == 1 else (TBTokens.P_EDGE if not TBTokens.is_hc() else TBTokens.c("ink_1")))
		mark.draw.connect(func(): mark.draw_rect(Rect2(0, 1, 4, mark.size.y - 2.0), tone))
		var rv := BoxContainer.new(); rv.vertical = K.narrow() or K.text_scale >= 1.4; rv.add_theme_constant_override("separation", 8 if rv.vertical else 16); rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(rv)
		var words := K.para_bz(String(it["quote"]), 16.5, 1.35, TBTokens.ink_for(TBTokens.BZ_IVORY)); words.size_flags_horizontal = Control.SIZE_EXPAND_FILL; words.size_flags_vertical = Control.SIZE_SHRINK_CENTER; rv.add_child(words)
		var cb: Callable = it["cb"]
		if String(it["btn"]) != "" and cb.is_valid():
			var b: Button = K.button(String(it["btn"]), cb, false, true); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if rv.vertical else Control.SIZE_SHRINK_END; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if not rv.vertical: b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, 132.0)
			rv.add_child(b)
		box.add_child(row)
	return card

## a goal: its sign, its name with where it stands under it, how far along it is as a large figure at the right edge, and a bar under all of it
class GoalCard extends PanelContainer:
	var frac := 0.0
	var on_press := Callable()                                  # a card that leads somewhere (an ambition to form a name opens the Realm page)
	var _hot := false
	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER: _hot = true; queue_redraw()
		elif what == NOTIFICATION_MOUSE_EXIT: _hot = false; queue_redraw()
	func _gui_input(ev: InputEvent) -> void:
		if on_press.is_valid() and ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			accept_event(); on_press.call()
	func _init(icon: String, title: String, sub: String, f: float, tip: String = "") -> void:
		if not TBTokens.on_paper(): set_meta("tb_dark", true)           # a dark well keeps its cream text; in high contrast light the card is paper
		frac = clampf(f, 0.0, 1.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tooltip_text = tip
		var sb := StyleBoxEmpty.new(); sb.content_margin_left = 14.0; sb.content_margin_right = 16.0; sb.content_margin_top = 10.0; sb.content_margin_bottom = 9.0
		add_theme_stylebox_override("panel", sb)
		var all := VBoxContainer.new(); all.add_theme_constant_override("separation", 6); all.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(all)
		var slim: bool = K.narrow()                                  # an upright phone: a long Russian word of the name has to fit between the sign and the figure
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 9 if slim else 14); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE; all.add_child(hb)
		var ri: Control = K.ring_icon(icon, 32 if slim else 38); ri.size_flags_vertical = Control.SIZE_SHRINK_CENTER; ri.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(ri)
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.size_flags_vertical = Control.SIZE_SHRINK_CENTER; v.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(v)
		var t := TBBz.TLabel.new(K.titling(700), 15.0 if slim else 17.0, 0.0, 0.0, true); t.text = title; t.add_theme_color_override("font_color", TBTokens.ink_for(TBTokens.BZ_IVORY)); t.wrap_ok = true; t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.refit(); t.custom_minimum_size.x = 40; v.add_child(t)
		v.add_child(K.para_bz(sub, 15.0, 1.25))
		var done: bool = frac >= 1.0; var tone: Color = TBIns.green() if done else TBTokens.ink_for(TBTokens.BZ_IVORY)
		var n := TBBz.TLabel.new(K.titling(700), 18.0 if slim else 22.0, 0.0, 0.0, true); n.text = "%d%%" % int(roundf(frac * 100.0)); n.add_theme_color_override("font_color", tone); n.refit()
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; n.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(n)
		all.add_child(TBIns.Thin.new(frac, TBIns.green() if done else TBIns.gold(), 6.0))
	func _draw() -> void:
		var ht: float = TBLife.follow(self, "hot", _hot and on_press.is_valid())
		TBBz.draw_well(get_canvas_item(), size.x, size.y, TBTokens.BZ_WELL.lerp(TBTokens.BZ_BTN_A, 0.45 * ht), (TBTokens.c("rule") if TBTokens.on_paper() else TBTokens.BZ_WELL_LINE).lerp(TBTokens.c("brass_lt"), 0.8 * ht))
