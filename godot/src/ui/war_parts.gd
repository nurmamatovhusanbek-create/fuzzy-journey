## The war declaration (Path B3, docs/screens/popup_mocks/sheet_A_war_event.png): the face-off row (both flags, a war disc between them), the hold-to-declare **seal**
## (the existing hold rule: 0.6 s, or Enter twice) and the "War" moment that plays after the command is given. The look is permanent; the motion goes through TBFx.
class_name TBWarParts
extends RefCounted

static var T: Callable = TBI18n.T

static func rust() -> Color: return TBTokens.BZ_DNG_B
static func rust_hi() -> Color: return TBTokens.BZ_NOTICE_BAD

## "1815 AD" / "218 BC"
static func year_text(y: int) -> String:
	return TBI18n.year(y)

static func ruler_line(g: TBGame, n: int) -> String:
	if g.r_name[n] != "": return "%s %s" % [T.call(TBRulers.title_key(g, n)), TBRulers.display_name(g, n)]
	return ""

# ================================================================================================================================ face-off row
class FaceOff extends Control:
	var g: TBGame
	var a := 0                      # you
	var b := 0                      # them
	var pa: Texture2D               # the two rulers, when both have a portrait: they face each other, the flags at their feet
	var pb: Texture2D
	var ph := 136.0                 # how tall the portraits are: less on a low screen, where the whole question has to fit
	func _init(game: TBGame, me: int, them: int, room: float = 900.0) -> void:
		ph = 72.0 if room < 640.0 else (112.0 if room < 820.0 else 136.0)
		g = game; a = me; b = them; pa = TBPortrait.likeness(g, a); pb = TBPortrait.likeness(g, b)
		if pa == null or pb == null: pa = null; pb = null
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, (ph + 30.0 if pa != null else 96.0) + 54.0 * maxf(1.0, TBKit.text_scale))
	func _draw() -> void:
		var w := size.x
		var cy: float = ph * 0.5 + 6.0 if pa != null else 46.0
		var r: float = 36.0
		var ca := Vector2(w * 0.19, cy); var cb := Vector2(w * 0.81, cy); var cm := Vector2(w * 0.5, cy)
		var rustc: Color = TBWarParts.rust(); var hi: Color = TBWarParts.rust_hi()
		# the line between the two flags and the war disc
		for side in [-1, 1]:
			var x0: float = cm.x + side * 36.0
			var x1: float = (ca.x + r + 6.0) if side < 0 else (cb.x - r - 6.0)
			var steps := 10
			for i in steps:
				var t0: float = float(i) / steps; var t1: float = float(i + 1) / steps
				draw_line(Vector2(lerpf(x0, x1, t0), cy), Vector2(lerpf(x0, x1, t1), cy), TBTokens.with_a(rustc, 0.9 * (1.0 - t0)), 1.2)
		for k in 6:                                                               # soft glow behind the disc
			draw_circle(cm, 44.0 - k * 5.0, TBTokens.with_a(hi, 0.05 + 0.02 * k))
		TBBz.icon_medal(self, "war", cm, 56.0, 0.3)
		if pa != null:
			var pw: float = minf(ph * 104.0 / 136.0, w * 0.36); var hh: float = pw * 136.0 / 104.0               # a narrow card: smaller frames, the same feet
			for e in [[ca, pa, a], [cb, pb, b]]:
				TBPortrait.hang(self, Rect2((e[0] as Vector2) + Vector2(-pw * 0.5, ph * 0.5 - hh), Vector2(pw, hh)), e[1])
				TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, int(e[2])), (e[0] as Vector2) + Vector2(0, ph * 0.5 + 2.0), 34.0 if ph > 100.0 else 26.0)
		else:
			TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, a), ca, r * 2.0)
			TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, b), cb, r * 2.0)
		var f := TBKit.titling(800)
		var fsz := TBKit.fs(20)
		var sf := TBKit.body_i()
		var ssz := TBKit.fs(14)
		for e in [[ca, a], [cb, b]]:
			var nm: String = g.dname(int(e[1]))
			var nz: int = TBTitleParts.fit(f, nm, fsz, w * 0.42); var tw: float = minf(f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nz).x, w * 0.42)
			var y1: float = cy + (ph * 0.5 + 22.0 if pa != null else r + 6.0) + 20.0 * maxf(1.0, TBKit.text_scale)
			draw_string(f, Vector2(roundf((e[0] as Vector2).x - tw * 0.5), y1), nm, HORIZONTAL_ALIGNMENT_LEFT, w * 0.42, nz, TBTokens.paper_or("cream", "ink_0"), TextServer.JUSTIFICATION_NONE)
			var rl: String = TBWarParts.ruler_line(g, int(e[1]))
			if rl != "":
				var rz: int = TBTitleParts.fit(sf, rl, ssz, w * 0.42); var rw: float = minf(sf.get_string_size(rl, HORIZONTAL_ALIGNMENT_LEFT, -1, rz).x, w * 0.42)
				draw_string(sf, Vector2(roundf((e[0] as Vector2).x - rw * 0.5), y1 + 20.0 * maxf(1.0, TBKit.text_scale)), rl, HORIZONTAL_ALIGNMENT_LEFT, w * 0.42, rz, TBTokens.paper_or("smoke", "ink_1"), TextServer.JUSTIFICATION_NONE)

# ================================================================================================================================ the seal
## Hold to declare: a wax seal with a progress ring and its caption to the left. `confirmed` fires after HOLD_T (or Enter twice); `progress(0..1)` while held.
class Seal extends Button:
	signal confirmed
	signal progress(f: float)
	const HOLD_T := 0.6
	var caption := ""
	var stacked := false                  # the disc on the card's axis with its caption beneath it (an announcement dialog); otherwise the caption sits left of the disc
	var _hold := 0.0
	var _holding := false
	var _armed := false
	func _init(caption_text: String) -> void:
		caption = caption_text
		text = ""; flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		var f := TBKit.titling(800)
		var cw: float = f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(17)).x
		custom_minimum_size = Vector2(minf(cw, 340.0) + 24.0 + 84.0, maxf(84.0, float(TBKit.touch())))
		_cw = cw
		tooltip_text = TBI18n.T("hold_confirm")
		TBKit.a11y(self, caption, "button", TBI18n.T("hold_confirm"))
		set_process(false)
		mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw); focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
	func _gui_input(e: InputEvent) -> void:
		if disabled: return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if e.pressed: _holding = true; _hold = 0.0; set_process(true)
			else:
				if _holding and _hold < HOLD_T: _flash_hint()
				_reset()
		elif e is InputEventScreenTouch:
			accept_event()
		elif e.is_action_pressed("ui_accept") and not e.is_echo():
			accept_event()
			if _armed: _armed = false; caption = _cap0; confirmed.emit()
			else:
				_cap0 = caption; _armed = true; caption = TBI18n.T("press_again"); queue_redraw()
				get_tree().create_timer(3.0).timeout.connect(func():
					if is_instance_valid(self) and _armed: _armed = false; caption = _cap0; queue_redraw())
	var _cap0 := ""
	var _cw := 0.0
	## where the caption is drawn, in global coordinates (the test measures it against the disc), and the centre of the disc
	func caption_rect() -> Rect2:
		var f := TBKit.titling(800)
		var fsz: int = TBTitleParts.fit(f, caption, TBKit.fs(17), size.x if stacked else size.x - 100.0, 12)
		var tw: float = minf(f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x, size.x if stacked else size.x - 100.0)
		var x0: float = (size.x - tw) * 0.5 if stacked else size.x - 92.0 - tw
		return Rect2(global_position + Vector2(x0, 88.0 if stacked else (size.y - f.get_height(fsz)) * 0.5), Vector2(tw, f.get_height(fsz)))
	func disc_center_x() -> float: return global_position.x + (size.x * 0.5 if stacked else size.x - 42.0)
	## the stacked form: a square disc box with the caption under it, centred
	func stack() -> void:
		stacked = true
		custom_minimum_size = Vector2(maxf(minf(_cw, 220.0 if TBKit.narrow() else 380.0) + 24.0, 170.0), 84.0 + 44.0)          # room under the caption: the Cancel button below it never touches the text
	func _reset() -> void:
		_holding = false; _hold = 0.0; progress.emit(0.0); queue_redraw()
	func _flash_hint() -> void:
		_cap0 = caption; caption = TBI18n.T("hold_confirm"); queue_redraw()
		get_tree().create_timer(1.4).timeout.connect(func():
			if is_instance_valid(self) and not _armed: caption = _cap0; queue_redraw())
	func _process(delta: float) -> void:
		if not _holding: set_process(false); return
		_hold += delta
		progress.emit(clampf(_hold / HOLD_T, 0.0, 1.0))
		queue_redraw()
		if _hold >= HOLD_T:
			_holding = false; _hold = 0.0; set_process(false); progress.emit(0.0); queue_redraw(); confirmed.emit()
	func _draw() -> void:
		var w := size.x; var h := size.y
		var c := Vector2(w - 42.0, h * 0.5)
		if stacked: c = Vector2(w * 0.5, 42.0)
		var f_hold: float = clampf(_hold / HOLD_T, 0.0, 1.0)
		var hot: bool = (is_hovered() or has_focus()) and not disabled
		var rustc: Color = TBWarParts.rust(); var hi: Color = TBWarParts.rust_hi()
		# caption
		var f := TBKit.titling(800)
		var fsz: int = TBTitleParts.fit(f, caption, TBKit.fs(17), w if stacked else w - 100.0, 12)
		var txt: String = caption
		var tw: float = minf(f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x, w if stacked else w - 100.0)          # stacked: the caption has the whole width, so it centres under the disc
		var cap_col: Color = TBTokens.c("neg") if TBTokens.on_paper() else TBTokens.with_a(TBTokens.BZ_NOTICE_BAD.lerp(TBTokens.c("cream"), 0.25), 1.0)
		if stacked:
			draw_string(f, Vector2(roundf((w - tw) * 0.5), roundf(88.0 + f.get_ascent(fsz) + 4.0)), txt, HORIZONTAL_ALIGNMENT_LEFT, w, fsz, cap_col, TextServer.JUSTIFICATION_NONE)
		else:
			draw_string(f, Vector2(w - 92.0 - tw, roundf(c.y + f.get_ascent(fsz) * 0.5 - 2.0)), txt, HORIZONTAL_ALIGNMENT_LEFT, w - 100.0, fsz, cap_col, TextServer.JUSTIFICATION_NONE)
		# ring: track, progress
		draw_arc(c, 39.0, 0.0, TAU, 64, TBTokens.with_a(rustc, 0.35), 3.0, true)
		if f_hold > 0.0: draw_arc(c, 39.0, -PI * 0.5, -PI * 0.5 + TAU * f_hold, 64, hi, 3.5, true)
		elif hot: draw_arc(c, 39.0, 0.0, TAU, 64, TBTokens.with_a(hi, 0.6), 1.5, true)
		# wax disc
		var down: float = 2.0 if f_hold > 0.0 else 0.0
		draw_circle(c + Vector2(0, 2.0), 31.0, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.5))
		var ht: float = TBLife.follow(self, "hot", hot)
		var cc: Vector2 = c + Vector2(0, down); var sq: float = 1.0 - 0.06 * f_hold + 0.04 * ht
		TBBz.medallion(get_canvas_item(), cc, 64.0 * sq, TBTokens.enamel("war"), maxf(0.8 * ht, f_hold))
		var wc: Color = TBTokens.c("neg") if TBTokens.on_paper() else TBTokens.BZ_DNG_TX
		if not TBEmblem.draw(self, "war", cc, 34.0 * sq, wc, true): TBBzIcons.draw(self, "war", cc, 32.0 * sq, wc, 1.8)
		if has_focus() and TBFrame.kbd_nav: draw_arc(c, 45.0, 0.0, TAU, 64, TBTokens.c("brass_lt"), 2.0, true)

# ================================================================================================================================ the "War" moment
## Letterbox bars, a rust vignette, both flags with the war disc, "War" and "A declares war on B". Plays once after the command; any click or key ends it.
class Moment extends Control:
	var g: TBGame
	var a := 0
	var b := 0
	var t := 0.0                      # 0..1 over the whole moment
	var full := true
	var scene: Texture2D
	var _tw: Tween
	func _init(game: TBGame, me: int, them: int, is_full: bool) -> void:
		g = game; a = me; b = them; full = is_full
		set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
		set_meta("tb_closing", true)                    # never counts as an open modal
		z_index = 90
		focus_mode = Control.FOCUS_ALL
		if not TBTokens.is_hc(): scene = TBScenes.pic("war", g); texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	func play() -> void:
		var secs: float = 2.3 if full else 1.2
		_tw = TBFx.run(self, secs, func(v: float):
			t = v; queue_redraw(), func(): queue_free(), TBFx.LIGHT)
		grab_focus.call_deferred()
	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed): _end()
	func _end() -> void:
		if _tw != null and _tw.is_valid(): _tw.kill()
		queue_free()
	static func _ease_out(x: float) -> float: return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)
	func _draw() -> void:
		var sz := size
		var env: float = TBFx.smooth(minf(t / 0.12, 1.0)) * (1.0 - TBFx.smooth((t - 0.86) / 0.14))         # everything fades in at the start and out at the end
		if env <= 0.001: return
		var cx: float = sz.x * 0.5
		var cy: float = sz.y * 0.5
		var rustc: Color = TBWarParts.rust(); var hi: Color = TBWarParts.rust_hi()
		# veil with a rust vignette
		draw_rect(Rect2(Vector2.ZERO, sz), TBTokens.with_a(TBTokens.BZ_SHADOW, 0.74 * env))
		if scene != null:                                                                            # the two armies, drawing slowly nearer, darkest where the words stand
			var band := Rect2(0, sz.y * 0.13, sz.x, sz.y * 0.74)
			TBScenes.cover(self, band, scene, TBTokens.with_a(Color.WHITE, 0.92 * env), 1.0 + (0.10 * t if full else 0.0))
			draw_rect(band, TBTokens.with_a(TBTokens.BZ_SHADOW, 0.34 * env))
			TBScenes.shade(self, Rect2(0, band.position.y, sz.x, band.size.y * 0.5), TBTokens.BZ_SHADOW, 0.55 * env, 0.0)
			TBScenes.shade(self, Rect2(0, cy, sz.x, band.end.y - cy), TBTokens.BZ_SHADOW, 0.10 * env, 0.72 * env)
		for k in 7:
			draw_circle(Vector2(cx, cy), maxf(sz.x, sz.y) * (0.70 - k * 0.07), TBTokens.with_a(rustc, 0.035 * env))
		if full:                                                                                      # letterbox bars slide in
			var bh: float = sz.y * 0.13 * TBFx.smooth(minf(t / 0.16, 1.0)) * (1.0 - TBFx.smooth((t - 0.86) / 0.14))
			draw_rect(Rect2(0, 0, sz.x, bh), TBTokens.BZ_SHADOW); draw_rect(Rect2(0, sz.y - bh, sz.x, bh), TBTokens.BZ_SHADOW)
			draw_line(Vector2(0, bh), Vector2(sz.x, bh), TBTokens.with_a(rustc, 0.5 * env), 1.0); draw_line(Vector2(0, sz.y - bh), Vector2(sz.x, sz.y - bh), TBTokens.with_a(rustc, 0.5 * env), 1.0)
		var u: float = sz.y / 720.0
		var pop: float = _ease_out((t - 0.10) / 0.22)
		var r: float = 58.0 * u * (0.7 + 0.3 * pop)
		var ca := Vector2(cx - 190.0 * u, cy - 58.0 * u); var cb := Vector2(cx + 190.0 * u, cy - 58.0 * u); var cm := Vector2(cx, cy - 58.0 * u)
		var fa: float = env * pop
		for k in 8:
			draw_circle(cm, (70.0 - k * 7.0) * u, TBTokens.with_a(hi, (0.05 + 0.02 * k) * fa))
		draw_circle(cm, 38.0 * u, TBTokens.with_a(TBTokens.BZ_FACE, fa))
		draw_arc(cm, 38.0 * u, 0.0, TAU, 48, TBTokens.with_a(hi, fa), 2.0, true)
		TBBzIcons.draw(self, "war", cm, 40.0 * u, TBTokens.with_a(hi, fa), 1.8)
		draw_set_transform(ca, 0.0, Vector2.ONE)
		TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, a), Vector2.ZERO, r * 2.0)
		draw_set_transform(cb, 0.0, Vector2.ONE)
		TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, b), Vector2.ZERO, r * 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# the word
		var tt: float = _ease_out((t - 0.26) / 0.24)
		var f := TBKit.tracked(TBKit.wordmark(), int(22.0 * u * (1.4 - 0.4 * tt)))
		var fsz := int(84.0 * u)                       # the one word of this moment, off the type scale
		var word: String = TBWarParts.T.call("war_moment_t").to_upper()
		var ww: float = f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var wc: Color = TBTokens.BZ_DNG_TX
		draw_string_outline(f, Vector2(roundf(cx - ww * 0.5), cy + 80.0 * u), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, int(10.0 * u), TBTokens.with_a(rustc.darkened(0.7), 0.8 * env * tt))
		draw_string(f, Vector2(roundf(cx - ww * 0.5), cy + 80.0 * u), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, TBTokens.with_a(wc, env * tt))
		var sub: String = TBWarParts.T.call("war_moment_sub", {"a": g.dname(a), "b": g.dname(b)})
		var sf := TBKit.body_i()
		var ssz := TBKit.fs(26.0 * u)
		var sw: float = minf(sf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ssz).x, sz.x * 0.8)
		var st: float = _ease_out((t - 0.42) / 0.2)
		draw_string(sf, Vector2(roundf(cx - sw * 0.5), cy + 128.0 * u), sub, HORIZONTAL_ALIGNMENT_LEFT, sz.x * 0.8, ssz, TBTokens.with_a(TBTokens.c("cream").lerp(hi, 0.25), env * st), TextServer.JUSTIFICATION_NONE)
		var date: String = "%s %d · %s" % [TBWarParts.T.call("turn"), g.turn, TBWarParts.year_text(g.year)]
		var df := TBKit.tracked(TBKit.wordmark(), 3)
		var dsz := TBKit.fs(14.0 * u)
		var dw: float = df.get_string_size(date.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, dsz).x
		draw_line(Vector2(cx - 280.0 * u * st, cy + 150.0 * u), Vector2(cx + 280.0 * u * st, cy + 150.0 * u), TBTokens.with_a(hi, 0.8 * env), 1.0)
		draw_string(df, Vector2(roundf(cx - dw * 0.5), cy + 178.0 * u), date.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, dsz, TBTokens.with_a(TBTokens.c("smoke"), env * st))
