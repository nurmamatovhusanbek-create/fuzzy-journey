## One row of a "systems" list (government forms, institutions, estates): an icon, a title, a sentence under it that wraps, up to two meters with a caption, and an action on the right.
## Built from kit labels, so the text size setting and the type scale apply and nothing is clipped; the meters are drawn in token colours.
class_name TBInfoRow
extends HBoxContainer

const K = preload("res://src/ui/ui_kit.gd")

## meters: [{frac: 0..1, tone: token name, thick: bool, mark: 0..1 or -1}] drawn in order; caption: the small line under them
static func make(icon: String, icon_tone: String, title: String, desc: String, meters: Array, caption: String, action: Control, tex: Texture2D = null) -> TBInfoRow:
	var r := TBInfoRow.new()
	r.add_theme_constant_override("separation", 12); r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ic: Control = IconCell.new(icon, icon_tone) if tex == null else TBPic.Cell.new(tex, icon, 74.0 if K.narrow() else 108.0, 56.0 if K.narrow() else 68.0); r.add_child(ic)          # the thing itself, painted, with its emblem on a coin
	var pm := MarginContainer.new(); pm.add_theme_constant_override("margin_top", 9); pm.add_theme_constant_override("margin_bottom", 10); pm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pm.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(pm)
	var v := K.vbox(2); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pm.add_child(v)
	var t := K.label(title, 17, TBTokens.c("ink_0")); t.add_theme_font_override("font", K.body_b()); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(t)
	if desc != "":
		var d := K.label(desc, 14, TBTokens.c("smoke")); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(d)
	if not meters.is_empty():
		v.add_child(Meters.new(meters))
		if caption != "":
			var c := K.label(caption, 12, TBTokens.c("smoke")); c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(c)
	if action != null:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if K.narrow():                                                                     # a phone held upright: the button stands under the text
			action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			var am := MarginContainer.new(); am.add_theme_constant_override("margin_top", 6); am.add_child(action); v.add_child(am)
		else: r.add_child(action)
	return r

func _draw() -> void:                                                                  # a fine line under each row, fading out to the right
	var y: float = size.y - 0.5
	var c: Color = TBTokens.BZ_PANE_LINE if not TBTokens.is_hc() else TBTokens.c("rule")
	draw_polygon(PackedVector2Array([Vector2(0, y - 0.5), Vector2(size.x, y - 0.5), Vector2(size.x, y + 0.5), Vector2(0, y + 0.5)]), PackedColorArray([c, TBTokens.with_a(c, 0.15), TBTokens.with_a(c, 0.15), c]))

class IconCell extends Control:
	var icon := ""
	var tone := "brass_lt"
	func _init(i: String, t: String) -> void:
		icon = i; tone = t; custom_minimum_size = Vector2(44, 44); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if TBTokens.is_hc() or not TBFrame.bezel: TBBzIcons.draw(self, icon, Vector2(22, 22), 28.0, TBTokens.c(tone)); return
		var col: Color = TBTokens.BZ_BAD_TXT if tone.begins_with("neg") else TBTokens.BZ_IVORY                  # the sign alone; an angry or lagging one is red
		TBBz.coin(get_canvas_item(), Vector2(22, 22), 42.0)
		if not TBEmblem.draw(self, icon, Vector2(22, 22), 24.0, col, true): TBBzIcons.draw(self, icon, Vector2(22, 22), 22.0, col)

class Meters extends Control:
	var items: Array
	func _init(m: Array) -> void:
		items = m; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var h := 3.0
		for it in items: h += (8.0 if bool(it.get("thick", false)) else 4.0) + 2.0
		custom_minimum_size = Vector2(180 if K.narrow() else 300, h)
	var _k := 1.0                                              # the bars fill from the left when the page opens
	func _ready() -> void: TBFx.run(self, 0.55, func(k: float): _k = 1.0 - pow(1.0 - k, 3.0); queue_redraw())
	func _draw() -> void:
		var y := 2.0
		var ci := get_canvas_item()
		for it in items:
			var th: float = 8.0 if bool(it.get("thick", false)) else 4.0
			var r: float = th * 0.5
			TBBz.poly(ci, TBBzParts.rrect(0, y, size.x, y + th, r), TBTokens.BZ_TRACK if not TBTokens.is_hc() else TBTokens.c("hair"))
			var bw: float = size.x * clampf(float(it["frac"]), 0.0, 1.0) * _k
			if bw > 1.0:
				var bc: Color = TBTokens.with_a(TBTokens.c(String(it.get("tone", "brass_lt"))), float(it.get("alpha", 1.0)))
				TBBz.poly(ci, TBBzParts.rrect(0, y, maxf(bw, th), y + th, r), bc.darkened(0.12))
				TBBz.poly(ci, TBBzParts.rrect(r * 0.6, y + 0.8, maxf(bw, th) - r * 0.6, y + th * 0.45, th * 0.18), TBTokens.with_a(TBTokens.BZ_WHITE, 0.22))
			var mk: float = float(it.get("mark", -1.0))
			if mk >= 0.0: draw_rect(Rect2(size.x * mk - 0.75, y - 2.0, 1.5, th + 4.0), Color(TBTokens.c("smoke"), 0.85))
			y += th + 2.0
