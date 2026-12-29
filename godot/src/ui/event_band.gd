## Event pop-up parts (Path B2, docs/screens/popup_mocks/sheet_A_war_event.png): the illustration band with the engraved glyph of the event class, and the strength comparison bar
## of an ultimatum. Pure drawing; the entrance motion comes from the dialog staging (B1).
class_name TBEventBand
extends Control

var glyph := "warn"
var tone := Color.WHITE
var wash := Color.WHITE
var scene: Texture2D                     # the painted picture (TBScenes); without one the band is engraved as before
var near := 0.0                         # 1..0 while the picture settles as the window opens

func _init(g: String, tone_col: Color) -> void:
	glyph = g; tone = tone_col; wash = tone_col
	custom_minimum_size = Vector2(0, 104)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true

## the band as a painting with the medallion of the event class on its lower edge
func paint(tex: Texture2D, high: float) -> TBEventBand:
	if tex == null: return self
	scene = tex; custom_minimum_size.y = high
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if TBScenes.caption(tex) != "": TBKit.a11y(self, TBScenes.caption(tex, true), "image")
	ready.connect(func():
		if TBFx.on(TBFx.FULL): near = 1.0; TBFx.run(self, 1.6, func(v: float): near = 1.0 - TBFx.smooth(v); queue_redraw(), Callable(), TBFx.FULL))
	return self

func _painted() -> void:
	var r := Rect2(0, 0, size.x, size.y)
	draw_rect(r, TBTokens.BZ_PLATE_BOT)
	TBScenes.cover(self, r, scene, Color.WHITE, 1.0 + 0.09 * near)
	TBScenes.signed(self, r, scene)
	draw_rect(Rect2(0, r.end.y - 2.0, r.size.x, 2.0), tone if tone == TBTokens.BZ_NOTICE_BAD else TBTokens.P_EDGE)       # the foot of the picture: red when it is a loss

## without a picture: the sign of the event on the bare surface
func _draw() -> void:
	if scene != null: _painted(); return
	draw_rect(Rect2(Vector2.ZERO, size), TBTokens.with_a(TBTokens.P_NIGHT, 0.6))
	var col: Color = tone if tone == TBTokens.BZ_NOTICE_BAD else TBTokens.P_BONE
	var c := size * 0.5
	if not TBEmblem.draw(self, glyph, c, 56.0, col, true): TBGlyph.draw_ic(self, glyph, c, 52.0, col, 1.5)
	draw_rect(Rect2(0, size.y - 2.0, size.x, 2.0), col if col != TBTokens.P_BONE else TBTokens.P_EDGE)

## tone of an event class: what hurts is rust, what pays is brass; trade and diplomacy read blue
static func tone_of(cat: String, bad: bool) -> Color:
	var c := cat.to_lower()
	if c in ["trade", "diplomacy"]: return TBTokens.BZ_INFO
	if bad: return TBTokens.BZ_NOTICE_BAD
	return TBTokens.c("brass_lt")

## "Their strength 0 [======|--] Yours 2699": your share in brass, theirs in rust
class Versus extends Control:
	var theirs := 0
	var mine := 0
	var l_text := ""
	var r_text := ""
	func _init(their: int, my: int, left_text: String, right_text: String) -> void:
		theirs = their; mine = my; l_text = left_text; r_text = right_text
		custom_minimum_size = Vector2(0, 30); mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TBKit.a11y(self, "%s %d, %s %d" % [left_text, their, right_text, my], "image")
	func _draw() -> void:
		var f := TBKit.body()
		var fsz := TBKit.fs(15)
		var lt := "%s %s" % [l_text, TBKit.fmt(theirs)]
		var rt := "%s %s" % [r_text, TBKit.fmt(mine)]
		var lw: float = f.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var rw: float = f.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var cy: float = size.y * 0.5
		var ty: float = cy + f.get_ascent(fsz) * 0.5 - 2.0
		draw_string(f, Vector2(0, ty), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, TBTokens.BZ_DIM if theirs <= mine else TBTokens.BZ_NOTICE_BAD)
		draw_string(f, Vector2(size.x - rw, ty), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, TBTokens.c("cream"))
		var x0: float = lw + 14.0; var x1: float = size.x - rw - 14.0
		if x1 - x0 < 40.0: return
		draw_rect(Rect2(x0, cy - 5.0, x1 - x0, 10.0), TBTokens.BZ_TRACK_BG)
		draw_rect(Rect2(x0, cy - 5.0, x1 - x0, 10.0), TBTokens.BZ_TRACK_LINE, false, 1.0)
		var tot: float = float(maxi(theirs + mine, 1))
		var mw: float = (x1 - x0 - 2.0) * float(mine) / tot
		draw_rect(Rect2(x0 + 1.0, cy - 4.0, mw, 8.0), TBTokens.BZ_SLIDER_FILL_A)
		draw_rect(Rect2(x0 + 1.0 + mw, cy - 4.0, (x1 - x0 - 2.0) - mw, 8.0), TBTokens.BZ_DNG_B)
