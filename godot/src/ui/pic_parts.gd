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

## the painting of a card: it comes out of the dark at the right and is whole at the edge; words stand on the left of it. Call it from the card's `draw`
static func side(ci: CanvasItem, tex: Texture2D, part: float = 0.62, off: bool = false) -> void:
	var z: Vector2 = (ci as Control).size
	if z.x < 60.0 or z.y < 30.0: return                                      # not laid out yet
	var o := TBBz.scoop(1.5, 1.5, z.x - 1.5, z.y - 1.5, 6.0); var x0: float = z.x * (1.0 - part)
	TBScenes.fade_x(ci, Rect2(x0, 1.5, z.x - x0 - 1.5, z.y - 3.0), o, tex, [0.0, 0.25, 0.6, 1.0], [0.0, 0.10, 0.52, 0.90], 0.45 if off else 1.0)
	TBScenes.veil(ci, o, Rect2(1.5, z.y * 0.42, z.x - 3.0, z.y * 0.58 - 1.5), TBTokens.P_NIGHT, 0.0, 0.82)                # the button at the foot stands on the dark

## a choice as a card: its emblem and its name, a sentence, and the button. For a choice that shapes the realm a painting stands at its right side
class Card extends PanelContainer:
	func _init(icon: String, title: String, desc: String, action: Control, on: bool = false, tex: Texture2D = null) -> void:
		add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.c("brass") if on else TBTokens.BZ_WELL_LINE, 13.0, 12.0))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if tex != null: draw.connect(func(): TBPic.side(self, tex, 0.66))
		var v := TBKit.vbox(8); add_child(v)
		var hb := TBKit.hbox(11); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(hb)
		hb.add_child(TBKit.ring_icon(icon, 38))
		var t := TBKit.label(title, 18, TBTokens.c("ink_0")); t.add_theme_font_override("font", TBKit.titling(700)); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(t)
		var d := TBKit.label(desc, 15, (TBTokens.c("smoke") if tex == null else TBTokens.P_BONE) if not TBTokens.is_hc() else TBTokens.c("ink_0")); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var foot := TBKit.hbox(10) if tex != null else null                      # beside a painting the sentence keeps to the left two thirds
		if foot != null:
			foot.size_flags_vertical = Control.SIZE_EXPAND_FILL; d.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var dv := TBKit.vbox(0); dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dv.add_child(d); foot.add_child(dv); v.add_child(foot)
			if action != null: action.size_flags_vertical = Control.SIZE_SHRINK_END; foot.add_child(action)
			return
		v.add_child(d)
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
