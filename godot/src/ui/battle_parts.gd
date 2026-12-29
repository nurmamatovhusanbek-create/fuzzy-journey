## Battle report parts (Path B4, docs/screens/popup_mocks/sheet_B_battle_treaty_summary_glyphs.png): both armies face to face with bars that drain from "before" to "after" and the
## losses hatched, and the result ribbon. Pure drawing; `t` (0..1) is driven by TBFx.run (Off: 1 at once).
class_name TBBattleParts
extends RefCounted

class Bars extends Control:
	var g: TBGame
	var r: Dictionary
	var t := 1.0
	func _init(game: TBGame, report: Dictionary) -> void:
		g = game; r = report
		custom_minimum_size = Vector2(0, 124); mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TBKit.a11y(self, "%s %d → %d, %s %d → %d" % [g.dname(int(r["me_n"])), int(r["my0"]), maxi(int(r["my0"]) - int(r["my_loss"]), 0), g.dname(int(r["foe_n"])), int(r["foe0"]), maxi(int(r["foe0"]) - int(r["foe_loss"]), 0)], "image")
	## one army: its flag at the outer edge, its men and its loss; the channel fills from the middle outward and the fallen are the red part of it
	func _side(mid: float, cw: float, n: int, before: int, lost: int, scale_max: float, mine: bool, role: String) -> void:
		var ci := get_canvas_item(); var e: float = TBFx.smooth(t); var after: int = maxi(before - lost, 0); var shown: float = lerpf(float(before), float(after), e)
		var sg: float = -1.0 if mine else 1.0; var out: float = mid + sg * cw; var al: float = 0.0 if mine else 1.0
		TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, n), Vector2(out - sg * 28.0, 30.0), 56.0)
		TBIns.say(ci, TBKit.titling(700), out - sg * 68.0, 21.0, g.dname(n), TBKit.fsf(19.0), TBTokens.ink_for(TBTokens.BZ_IVORY), al, cw - 74.0)
		TBIns.say(ci, TBKit.alegreya(400, true), out - sg * 68.0, 43.0, role, TBKit.fsf(14.0), TBIns.dim(), al, cw - 74.0)
		var y: float = 82.0
		TBIns.say(ci, TBIns.fb(), out, y, TBKit.fmt(roundf(shown)), TBKit.fsf(24.0), TBIns.ink(), al)
		TBIns.say(ci, TBIns.fb(), mid, y + 1.0, "−%s" % TBKit.fmt(float(lost) * e), TBKit.fsf(17.0), TBTokens.c("neg"), 1.0 - al)
		var top: float = maxf(scale_max, 1.0); var by := 102.0; var th := 14.0
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D(Vector2(sg, 0), Vector2(0, 1), Vector2(mid, by)))
		TBIns.tube(ci, Rect2(0, 0, cw, th), float(before) / top, TBIns.red(), -1.0, 0.0)
		if shown >= 1.0: TBIns.tube(ci, Rect2(0, 0, maxf(th, cw * shown / top), th), 1.0, TBIns.gold() if mine else TBTokens.P_DIM)
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)
	func _draw() -> void:
		var w := size.x; var gap := 34.0; var cw: float = (w - gap) * 0.5; var mx: float = maxf(float(r["my0"]), float(r["foe0"]))
		_side(cw, cw, int(r["me_n"]), int(r["my0"]), int(r["my_loss"]), mx, true, TBI18n.T("br_role_att"))
		_side(cw + gap, cw, int(r["foe_n"]), int(r["foe0"]), int(r["foe_loss"]), mx, false, TBI18n.T("br_role_def"))
		TBBz.icon_medal(self, "war", Vector2(w * 0.5, 30.0), 44.0)

## the result band: "VICTORY" / "DEFEAT" between two small medals, a brass or rust wash behind
class Ribbon extends Control:
	var g: TBGame
	var win := true
	var text := ""
	var t := 1.0
	func _init(game: TBGame, is_win: bool, label: String) -> void:
		g = game; win = is_win; text = label
		custom_minimum_size = Vector2(0, 54); mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _draw() -> void:
		var w := size.x; var h := size.y
		var tone: Color = TBTokens.ink_for(TBTokens.BZ_IVORY) if win else TBTokens.ink_for(TBTokens.BZ_NOTICE_BAD)
		var a: float = TBFx.smooth(t)
		var f := TBKit.titling(800)
		var fsz := TBKit.fs(24)
		var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		draw_string(f, Vector2(roundf((w - tw) * 0.5), roundf(h * 0.5 + f.get_ascent(fsz) * 0.5 - 2.0)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, TBTokens.with_a(tone, a))
		var y: float = roundf(h * 0.5); var hw: float = (w * 0.5 - tw * 0.5 - 18.0) * a
		draw_rect(Rect2(w * 0.5 - tw * 0.5 - 18.0 - hw, y, hw, 1.0), TBTokens.P_LINE); draw_rect(Rect2(w * 0.5 + tw * 0.5 + 18.0, y, hw, 1.0), TBTokens.P_LINE)
