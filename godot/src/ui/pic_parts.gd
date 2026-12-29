## Pictures on the cards of a window: the painted head of a card, the picture cell of a row, the picture that fades into a card from its right side.
## All of them are cut with the hollow corners of the plaques and stand under a shade, so words on them can always be read. Without a picture (high contrast, large text) they fold away.
class_name TBPic
extends RefCounted

## the frame of a small picture: sunk into the sheet
static func rim(ci: RID, r: Rect2, k: float, lit: float = 0.0) -> void:
	var o := TBBz.scoop(r.position.x, r.position.y, r.end.x, r.end.y, k, 0.4)
	TBBz.bevel(ci, o, TBTokens.with_a(TBTokens.P_NIGHT, 0.9).lerp(TBTokens.P_BRASS_HI, lit), TBTokens.P_EDGE.lerp(TBTokens.P_BRASS, lit), 1.4)

## the painted head of a card: put the emblem and the title into it; they stand at its foot
class Head extends PanelContainer:
	var tex: Texture2D
	var off := false                      # a card that cannot be used yet: its picture is dimmed
	var k := 6.0
	func _init(t: Texture2D, high: float = 70.0) -> void:
		tex = t; mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var sb := StyleBoxEmpty.new()
		if t != null:
			custom_minimum_size.y = high
			sb.content_margin_left = 9.0; sb.content_margin_right = 9.0; sb.content_margin_bottom = 5.0; sb.content_margin_top = high * 0.36
		add_theme_stylebox_override("panel", sb)
	func _draw() -> void:
		if tex == null: return
		var r := Rect2(Vector2.ZERO, size); var o := TBBz.scoop(0, 0, size.x, size.y, k)
		TBScenes.cover_shape(self, r, o, tex, Color.WHITE if not off else TBTokens.with_a(TBTokens.P_OFF, 0.7))
		var y0: float = size.y * 0.16
		TBScenes.shade(self, Rect2(0, y0, size.x, size.y - k - y0), TBTokens.P_NIGHT, 0.0, 0.80)
		TBScenes.shade(self, Rect2(k + 1.0, size.y - k, size.x - 2.0 * k - 2.0, k), TBTokens.P_NIGHT, 0.80, 0.86)
		TBPic.rim(get_canvas_item(), r, k)

## a picture in a row of a list, with the emblem of the thing on a small coin at its corner
class Cell extends Control:
	var tex: Texture2D
	var icon := ""
	var lit := 0.0
	func _init(t: Texture2D, ic: String, w: float = 108.0, h: float = 66.0) -> void:
		tex = t; icon = ic; custom_minimum_size = Vector2(w, h); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	func _draw() -> void:
		var r := Rect2(0, 0, size.x, size.y)
		TBScenes.cover_shape(self, r, TBBz.scoop(0, 0, size.x, size.y, 6.0), tex)
		TBPic.rim(get_canvas_item(), r, 6.0, lit)
		if icon != "": TBBz.icon_medal(self, icon, Vector2(size.x - 16.0, size.y - 13.0), 32.0, lit)

## the picture of a whole card: it stands at the right side and fades into the dark towards the words. Call it from the card's own _draw, after its ground
static func side(ci: CanvasItem, w: float, h: float, tex: Texture2D, part: float = 0.52, k: float = 6.0) -> void:
	if tex == null or w < 60.0 or h < 20.0: return
	var pw: float = w * part; var x0: float = w - pw; var o := TBBz.scoop(x0 - 40.0, 1.0, w - 1.0, h - 1.0, k); var s := PackedVector2Array()
	s.append(Vector2(x0, 1.0))
	for q in o: if q.x >= x0: s.append(q)
	s.append(Vector2(x0, h - 1.0))
	TBScenes.cover_shape(ci, Rect2(x0, 1.0, pw, h - 2.0), s, tex)
	TBScenes.shade_x(ci, Rect2(x0, 1.0, pw * 0.72, h - 2.0), TBTokens.P_NIGHT, 0.97, 0.30)
	TBScenes.shade_x(ci, Rect2(x0 + pw * 0.72, 1.0, pw * 0.28 - k - 1.0, h - 2.0), TBTokens.P_NIGHT, 0.30, 0.12)

## a choice as a picture card: the painting with the emblem and the name at its foot, a sentence, and the button
class Card extends PanelContainer:
	func _init(tex: Texture2D, icon: String, title: String, desc: String, action: Control, on: bool = false, off: bool = false) -> void:
		var pad: float = 5.0 if tex != null else 11.0
		add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.c("brass") if on else TBTokens.BZ_WELL_LINE, pad, pad))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := TBKit.vbox(0); add_child(col)
		var head := Head.new(tex, 92.0); head.off = off; col.add_child(head)
		var hb := TBKit.hbox(10); hb.size_flags_vertical = Control.SIZE_SHRINK_END; hb.mouse_filter = Control.MOUSE_FILTER_IGNORE; head.add_child(hb)
		hb.add_child(TBKit.ring_icon(icon, 38))
		var t := TBKit.label(title, 18, TBTokens.P_BONE if tex != null else TBTokens.c("ink_0")); t.add_theme_font_override("font", TBKit.titling(700)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(t)
		var m := MarginContainer.new(); m.add_theme_constant_override("margin_left", int(11.0 - pad + 2.0)); m.add_theme_constant_override("margin_right", int(11.0 - pad)); m.add_theme_constant_override("margin_top", 7); m.add_theme_constant_override("margin_bottom", 4)
		m.size_flags_vertical = Control.SIZE_EXPAND_FILL; col.add_child(m)
		var v := TBKit.vbox(6); m.add_child(v)
		var d := TBKit.label(desc, 14, TBTokens.c("smoke") if not TBTokens.is_hc() else TBTokens.c("ink_0")); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(d)
		if action != null: action.size_flags_horizontal = Control.SIZE_SHRINK_END; v.add_child(action)

## whose land it is: the ruler's portrait in a frame with the flag on a coin at its corner; the flag alone, large, when nobody painted them
class Face extends Control:
	var tex: Texture2D
	var flag: Texture2D
	func _init(g: TBGame, n: int, high: float = 88.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tex = TBPortrait.likeness(g, n) if not TBTokens.is_hc() else null; flag = TBFlags.medal_of(g, n)
		custom_minimum_size = Vector2(roundf(high * 0.8), high) if tex != null else Vector2(64, 64)
	func _draw() -> void:
		if tex == null: TBFlags.draw_flag_medal(self, flag, size * 0.5, minf(size.x, size.y)); return
		TBPortrait.hang(self, Rect2(0, 0, size.x, size.y - 4.0), tex)
		TBFlags.draw_flag_medal(self, flag, Vector2(size.x - 9.0, size.y - 12.0), 30.0)
