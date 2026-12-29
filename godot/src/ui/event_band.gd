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
	var o := TBBz.scoop(0.5, 0.5, r.size.x - 0.5, r.size.y - 0.5, 9.0)
	TBScenes.cover_shape(self, r, o, scene, Color.WHITE, -1.0, 1.0 + 0.09 * near)
	TBScenes.signed(self, r, scene, o)
	TBPic.rim(get_canvas_item(), r, 9.0)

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
		var ci := get_canvas_item(); var z: float = TBKit.fsf(15.0); var cy: float = size.y * 0.5
		var lw: float = TBIns.say(ci, TBKit.alegreya(500), 0.0, cy, "%s %s" % [l_text, TBKit.fmt(theirs)], z, TBTokens.BZ_DIM if theirs <= mine else TBTokens.BZ_NOTICE_BAD)
		var rw: float = TBIns.say(ci, TBKit.alegreya(500), size.x, cy, "%s %s" % [r_text, TBKit.fmt(mine)], z, TBTokens.c("cream"), 1.0)
		var x0: float = lw + 14.0; var x1: float = size.x - rw - 14.0
		if x1 - x0 < 40.0: return
		TBIns.tube(ci, Rect2(x0, cy - 5.5, x1 - x0, 11.0), 1.0, TBIns.gold(), -1.0, 0.0)                       # yours lies behind, theirs in red before it from their side
		if theirs > 0: TBIns.tube(ci, Rect2(x0, cy - 5.5, maxf(11.0, (x1 - x0) * float(theirs) / float(maxi(theirs + mine, 1))), 11.0), 1.0, TBIns.red())
