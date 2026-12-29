## Pictures in a window (docs/DESIGN_SYSTEM.md: one to a window): the painted head of the chosen step of the history tree, and whose land it is (a portrait with its flag). Everything else is a plain card.
## Cut with the hollow corners of the plaques, under a shade, so words on them can always be read. Without a picture (high contrast, large text) they fold away.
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
		TBScenes.veil(self, o, Rect2(0, size.y * 0.16, size.x, size.y * 0.84), TBTokens.P_NIGHT, 0.0, 0.86)
		TBPic.rim(get_canvas_item(), r, k)

## a choice as a card: its emblem and its name, a sentence, and the button. No picture: a window has one, in its head
class Card extends PanelContainer:
	func _init(icon: String, title: String, desc: String, action: Control, on: bool = false) -> void:
		add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.c("brass") if on else TBTokens.BZ_WELL_LINE, 13.0, 12.0))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := TBKit.vbox(8); add_child(v)
		var hb := TBKit.hbox(11); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(hb)
		hb.add_child(TBKit.ring_icon(icon, 38))
		var t := TBKit.label(title, 18, TBTokens.c("ink_0")); t.add_theme_font_override("font", TBKit.titling(700)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(t)
		var d := TBKit.label(desc, 15, TBTokens.c("smoke") if not TBTokens.is_hc() else TBTokens.c("ink_0")); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(d)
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
