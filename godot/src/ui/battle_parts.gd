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
		custom_minimum_size = Vector2(0, 166.0 if TBKit.narrow() else 140.0); mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TBKit.a11y(self, "%s %d → %d, %s %d → %d" % [g.dname(int(r["me_n"])), int(r["my0"]), maxi(int(r["my0"]) - int(r["my_loss"]), 0), g.dname(int(r["foe_n"])), int(r["foe0"]), maxi(int(r["foe0"]) - int(r["foe_loss"]), 0)], "image")
	## one army: its flag and name at the outer edge, then its men, its loss and its bar
	func _side(mid: float, cw: float, n: int, before: int, lost: int, scale_max: float, mine: bool, role: String) -> void:
		var ci := get_canvas_item(); var e: float = TBFx.smooth(t); var after: int = maxi(before - lost, 0); var shown: float = lerpf(float(before), float(after), e)
		var sg: float = -1.0 if mine else 1.0; var out: float = mid + sg * cw; var al: float = 0.0 if mine else 1.0; var hc: bool = TBTokens.is_hc()
		var slim: bool = cw < 200.0; var y: float = 117.0 if slim else 91.0                          # an upright phone: the name stands under the flag, over the whole side
		if slim:
			TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, n), Vector2(out - sg * 24.0, 26.0), 46.0)
			TBIns.say(ci, TBKit.titling(700), out, 65.0, g.dname(n), TBKit.fsf(17.0), TBTokens.ink_for(TBTokens.BZ_IVORY), al, cw)
			TBIns.say(ci, TBKit.alegreya(400, true), out, 84.0, role, TBKit.fsf(15.0), TBIns.dim(), al, cw)
		else:
			TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, n), Vector2(out - sg * 28.0, 32.0), 56.0)
			TBIns.say(ci, TBKit.titling(700), out - sg * 68.0, 22.0, g.dname(n), TBKit.fsf(21.0), TBTokens.ink_for(TBTokens.BZ_IVORY), al, cw - 74.0)
			TBIns.say(ci, TBKit.alegreya(400, true), out - sg * 68.0, 45.0, role, TBKit.fsf(16.0), TBIns.dim(), al, cw - 74.0)
		TBIns.say(ci, TBKit.titling(800), out, y, TBKit.fmt(roundf(shown)), TBKit.fsf(21.0 if slim else 25.0) * 1.12, TBIns.ink(), al)
		TBIns.say(ci, TBKit.titling(700), mid, 30.0 if slim else y, "−%s" % TBKit.fmt(float(lost) * e), TBKit.fsf(17.0 if slim else 19.0), TBTokens.P_RED_HI if not hc else TBTokens.c("neg"), 1.0 - al)
		var top: float = maxf(scale_max, 1.0); var by: float = y + 24.0; var th := 14.0; var bw: float = cw - 6.0
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D(Vector2(sg, 0), Vector2(0, 1), Vector2(mid, by)))
		TBIns.tube(ci, Rect2(0, 0, bw, th), float(before) / top, TBIns.red(), -1.0, 0.0)
		if shown >= 1.0:
			var r := Rect2(0, 0, maxf(th, bw * shown / top), th)
			if hc: RenderingServer.canvas_item_add_rect(ci, r, TBIns.gold() if mine else TBTokens.P_DIM)
			else: TBForge.rod(ci, r, TBIns.gold() if mine else TBTokens.P_SLATE)
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)
	func _draw() -> void:
		var w := size.x; var gap: float = 40.0 if w >= 440.0 else 22.0; var cw: float = (w - gap) * 0.5; var mx: float = maxf(float(r["my0"]), float(r["foe0"]))
		_side(cw, cw, int(r["me_n"]), int(r["my0"]), int(r["my_loss"]), mx, true, TBI18n.T("br_role_att"))
		_side(cw + gap, cw, int(r["foe_n"]), int(r["foe0"]), int(r["foe_loss"]), mx, false, TBI18n.T("br_role_def"))

## the result band: "VICTORY" / "DEFEAT" between two small medals, a brass or rust wash behind
class Ribbon extends Control:
	var g: TBGame
	var win := true
	var text := ""
	var t := 1.0
	func _init(game: TBGame, is_win: bool, label: String) -> void:
		g = game; win = is_win; text = label
		custom_minimum_size = Vector2(0, 62); mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _draw() -> void:
		var w := size.x; var h := size.y
		var tone: Color = TBTokens.ink_for(TBTokens.BZ_IVORY) if win else TBTokens.ink_for(TBTokens.BZ_NOTICE_BAD)
		var a: float = TBFx.smooth(t)
		var f := TBKit.titling(800)
		var fsz := TBKit.fs(24)
		if not TBTokens.is_hc():                                              # a broad band of the result's colour that runs out at both ends, the word large on it
			var ci := get_canvas_item(); var z: float = TBKit.fsf(25.0) * 1.3; var base: Color = TBTokens.P_BRASS if win else TBTokens.P_RED; var y0: float = (h - 48.0) * 0.5
			for sd in [[0.0, w * 0.5, 0.0, 0.26], [w * 0.5, w, 0.26, 0.0]]:
				var c0 := TBTokens.with_a(base, float(sd[2]) * a); var c1 := TBTokens.with_a(base, float(sd[3]) * a)
				TBBz.poly_g(ci, PackedVector2Array([Vector2(sd[0], y0), Vector2(sd[1], y0), Vector2(sd[1], y0 + 48.0), Vector2(sd[0], y0 + 48.0)]), PackedColorArray([c0, c1, c1, c0]))
			TBIns.say(ci, f, w * 0.5, h * 0.5, text, z, TBTokens.with_a(TBTokens.P_BRASS_HI if win else TBTokens.P_RED_HI, a), 0.5, w - 40.0)
			return
		var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		draw_string(f, Vector2(roundf((w - tw) * 0.5), roundf(h * 0.5 + f.get_ascent(fsz) * 0.5 - 2.0)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, TBTokens.with_a(tone, a))
		var y: float = roundf(h * 0.5); var hw: float = (w * 0.5 - tw * 0.5 - 18.0) * a
		draw_rect(Rect2(w * 0.5 - tw * 0.5 - 18.0 - hw, y, hw, 1.0), TBTokens.P_LINE); draw_rect(Rect2(w * 0.5 + tw * 0.5 + 18.0, y, hw, 1.0), TBTokens.P_LINE)
