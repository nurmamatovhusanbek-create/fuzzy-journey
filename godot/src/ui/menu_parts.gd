## Title-screen and setup parts (main-menu.md, nation-pick.md): the turning bezel ring around the globe, entry plates, the tools row,
## the language switch, the three-step pips and the era chronology rail. Light-on-dark text sits directly on the dimmed globe (no paper card).
class_name TBMenuParts
extends RefCounted


## graduated bezel (like an armillary / compass ring) that turns with the globe; a dark disc (alpha ~0.55) dims the globe under the text but keeps it visible
class Bezel extends Control:
	var map: TBMapView
	var dim := 1.0                          # 0.35 while a panel is open
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if map == null: return
		var c := map.global_position - global_position + map.view_centre()      # the globe's own centre, whatever the overlay insets are
		var R := map.radius_px()
		var spin := -map.lon0
		var a: float = dim
		var ink := TBTokens.c("table")
		# a clean black annulus swallows the shader's blue limb glow; the brass instrument ring sits exactly concentric with the globe
		draw_arc(c, R * 1.026, 0.0, TAU, 180, TBTokens.with_a(ink, 0.97 * a), R * 0.056, true)      # the annulus between globe limb and ring
		draw_circle(c, R * 1.0, TBTokens.with_a(ink, 0.50 * a))                 # dims the globe under the text; the continents stay visible
		var gold := TBTokens.c("brass_lt")
		draw_arc(c, R * 1.052, 0.0, TAU, 180, TBTokens.with_a(gold, 0.95 * a), 1.5, true)
		draw_arc(c, R * 1.092, 0.0, TAU, 180, TBTokens.with_a(gold, 0.40 * a), 1.0, true)
		for i in 72:                                                           # one tick every 5 degrees, a long one every 30
			var ang := i * TAU / 72.0 + spin
			var d := Vector2(cos(ang), sin(ang))
			var long := i % 6 == 0
			var r0 := R * 1.052
			var r1 := R * (1.092 if long else 1.072)
			draw_line(c + d * r0, c + d * r1, TBTokens.with_a(gold, (0.9 if long else 0.55) * a), 2.0 if long else 1.0, true)
		for q in 4:                                                            # fixed N / E / S / W lubber marks, so the turning ring reads as an instrument
			var ang2 := q * PI * 0.5 - PI * 0.5
			var d2 := Vector2(cos(ang2), sin(ang2))
			var p := c + d2 * R * 1.095
			var t := d2.orthogonal()
			draw_colored_polygon(PackedVector2Array([p, p + d2 * R * 0.03 + t * R * 0.014, p + d2 * R * 0.03 - t * R * 0.014]), TBTokens.with_a(gold, a))

## light text with a dark outline so it reads on any part of the globe
static func glow_text(ci: Control, f: Font, pos: Vector2, t: String, w: float, fsz: int, col: Color) -> void:
	ci.draw_string_outline(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, w, fsz, 5, TBTokens.ca("table", 0.9))
	ci.draw_string(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, w, fsz, col, TextServer.JUSTIFICATION_NONE)

## title entry: a plain text row on the dimmed globe (cream, outlined). Only the primary / focused / hovered entry is brass; the primary also gets a 3 px brass bar.
class Plate extends Button:
	var primary := false
	var subline := ""
	var reason := ""
	var _ttl := ""
	var compact := false
	func _init(title_text: String, sub: String, is_primary: bool, cb: Callable, why_disabled: String = "", compact_mode: bool = false) -> void:
		_ttl = title_text; subline = sub; primary = is_primary; reason = why_disabled; compact = compact_mode
		text = ""; flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		var two: bool = sub != "" or why_disabled != ""
		var hh: int = (58 if two else 40) if compact_mode else (66 if two else 52)
		custom_minimum_size = Vector2(240, maxi(hh, TBKit.touch() if not two else 0))
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		if why_disabled != "":
			disabled = true; tooltip_text = why_disabled
		if cb.is_valid(): pressed.connect(cb)
		TBKit.a11y(self, title_text, "button", sub if why_disabled == "" else why_disabled)
		mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw); focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
	func _draw() -> void:
		var w := size.x; var h := size.y
		var hot := (is_hovered() or (has_focus() and TBFrame.kbd_nav)) and not disabled
		var lit: bool = (primary or hot) and not disabled
		var pressed_now := get_draw_mode() == BaseButton.DRAW_PRESSED
		var ink: Color = TBTokens.c("smoke") if disabled else (TBTokens.c("brass_lt") if lit else TBTokens.c("cream"))
		if pressed_now: ink = TBTokens.c("brass_hover")
		var f := TBKit.body_b()
		var fsz := TBKit.fs(20 if compact else 22)
		var maxw: float = w - 24.0
		var tw: float = minf(f.get_string_size(_ttl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x, maxw)
		var sub: String = reason if reason != "" else subline
		var two := sub != ""
		var ty: float = roundf(h * 0.5 - (8.0 if two else 0.0) + f.get_ascent(fsz) * 0.5 - 2.0)
		TBMenuParts.glow_text(self, f, Vector2(roundf((w - tw) * 0.5), ty), _ttl, maxw, fsz, ink)
		if two:
			var sf := TBKit.body()
			var ssz := TBKit.fs(13)
			var sw: float = minf(sf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ssz).x, maxw)
			TBMenuParts.glow_text(self, sf, Vector2(roundf((w - sw) * 0.5), roundf(h * 0.5 + 12.0 + sf.get_ascent(ssz) * 0.5 - 2.0)), sub, maxw, ssz, TBTokens.c("smoke"))
		if primary and not disabled:                                           # the one brass element: a 3 px bar under the primary entry
			draw_rect(Rect2(roundf((w - tw) * 0.5) - 6.0, h - 4.0, tw + 12.0, 3.0), TBTokens.c("brass_lt"))
		elif hot:
			draw_rect(Rect2(roundf((w - tw) * 0.5) - 6.0, h - 3.0, tw + 12.0, 1.0), TBTokens.c("brass_lt"))
		if has_focus() and TBFrame.kbd_nav:
			draw_style_box(TBFrame.focus(true, 4, 0), Rect2(0, 0, w, h))

## tools row entry: a small text button (glyph + label), cream on the dark ground, outlined
class ToolChip extends Button:
	var glyph := ""
	var _lbl := ""
	func _init(g: String, label_text: String, cb: Callable) -> void:
		glyph = g; _lbl = label_text; text = ""; flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		var f := TBKit.body_b()
		var w: float = f.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(14)).x + (54.0 if g != "" else 20.0)
		custom_minimum_size = Vector2(maxf(w, 64.0), TBKit.touch())
		if cb.is_valid(): pressed.connect(cb)
		TBKit.a11y(self, label_text, "button")
		mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var hot := is_hovered() or get_draw_mode() == BaseButton.DRAW_PRESSED
		var col: Color = TBTokens.c("brass_lt") if hot else TBTokens.c("cream")
		var x0: float = 10.0
		if glyph != "":
			TBBz.icon_medal(self, glyph, Vector2(20, roundf(size.y * 0.5)), 25.0, TBLife.follow(self, "hot", hot), false, true); x0 = 40.0
		var f := TBKit.body_b()
		var fsz := TBKit.fs(14)
		TBMenuParts.glow_text(self, f, Vector2(x0, roundf(size.y * 0.5 + f.get_ascent(fsz) * 0.5 - 2.0)), _lbl, size.x - x0 - 6.0, fsz, col)
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(true, 4, 0), Rect2(0, 0, size.x, size.y))

## EN, RU, UZ: the game's segmented control, one tap, live
static func lang_switch(cur: String, cb: Callable) -> Control:
	var s := TBKit.segmented([["en", "EN"], ["ru", "RU"], ["uz", "UZ"]], cur, cb, true)
	s.custom_minimum_size.x = 156.0 * maxf(1.0, TBKit.text_scale); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return s

## three steps joined by a line: Era - Nation - Play (the steps behind you filled, the current one in brass)
class Steps extends Control:
	var step := 0
	var compact := false
	const LINK := 26.0
	var on_sea := false                    # it stands on the dark sea, not on a card: the light colours stay in high contrast too
	func _init(current: int, compact_mode: bool = false, dark_ground: bool = false) -> void:
		step = current; compact = compact_mode; on_sea = dark_ground
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		custom_minimum_size = Vector2(_w(), 28)
	func _f() -> Font: return TBKit.alegreya(700)
	func _z() -> int: return TBKit.fs(14)
	func _tw(i: int) -> float: return 0.0 if compact else _f().get_string_size(_name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, _z()).x + 6.0
	func _w() -> float:
		var w := 0.0
		for i in 3: w += 18.0 + _tw(i)
		return w + 2.0 * LINK
	func _name(i: int) -> String: return [TBI18n.T("step_era"), TBI18n.T("step_nation"), TBI18n.T("step_play")][i]
	func _draw() -> void:
		var f := _f(); var x := 0.0; var cy := roundf(size.y * 0.5)
		var brass: Color = TBTokens.c("brass_lt") if on_sea else TBTokens.ink_for(TBTokens.c("brass_lt"))
		var dim: Color = TBTokens.BZ_DIM2 if not TBTokens.is_hc() else (TBTokens.c("smoke") if on_sea else TBTokens.c("ink_1"))
		for i in 3:
			var cur: bool = i == step; var done: bool = i < step
			var c := Vector2(x + 8.0, cy); var r: float = 6.0 if cur else 4.6
			var p := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
			if cur or done: draw_colored_polygon(p, brass if cur else TBTokens.with_a(brass, 0.6))
			p.append(p[0]); draw_polyline(p, brass if cur or done else dim, 1.2, true)
			x += 18.0
			if not compact:
				draw_string(f, Vector2(x, cy + (f.get_ascent(_z()) - f.get_descent(_z())) * 0.5), _name(i), HORIZONTAL_ALIGNMENT_LEFT, -1, _z(), brass if cur else dim)
				x += _tw(i)
			if i < 2: draw_rect(Rect2(x + 3.0, cy - 0.5, LINK - 6.0, 1.0), TBTokens.with_a(brass, 0.6) if done else TBTokens.with_a(dim, 0.6))
			x += LINK

## one stop on the era timeline: rail, diamond node, year, name. Focusable, 36 (pointer) / 48 (touch) high.
class EraRow extends Button:
	var year_text := ""
	var name_text := ""
	var selected := false:
		set(v): selected = v; queue_redraw()
	var first := false
	var last := false
	func _init(y: String, name_value: String) -> void:
		year_text = y; name_text = name_value; text = ""; focus_mode = Control.FOCUS_ALL; flat = true
		action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(0, maxf(TBKit.touch() if OS.has_feature("mobile") else 38, 24.0 * TBKit.text_scale))
		name = "Era"
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		TBKit.a11y(self, "%s, %s" % [y, name_value], "button")
		mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var hc: bool = TBTokens.is_hc(); var on: float = TBLife.follow(self, "on", selected, 0.16, 0.2); var ht: float = TBLife.follow(self, "hot", is_hovered())
		var brass: Color = TBTokens.ink_for(TBTokens.c("brass_lt")); var ink: Color = TBTokens.c("ink_0"); var line: Color = TBTokens.with_a(brass, 0.45)
		if hc:
			if selected: draw_rect(Rect2(24, 1, size.x - 24, size.y - 2), TBTokens.c("paper_2")); draw_rect(Rect2(24, 1, 3, size.y - 2), brass)
			elif is_hovered(): draw_rect(Rect2(24, 1, size.x - 24, size.y - 2), TBTokens.c("paper_1"))
		elif maxf(on, ht) > 0.01:                                       # the era under the pointer lights up, the chosen one is edged in brass
			var a := TBTokens.with_a(TBTokens.c("brass_lt"), 0.05 * ht + 0.17 * on); var b := TBTokens.with_a(a, 0.0)
			draw_polygon(PackedVector2Array([Vector2(26, 2), Vector2(size.x, 2), Vector2(size.x, size.y - 2), Vector2(26, size.y - 2)]), PackedColorArray([a, b, b, a]))
			draw_rect(Rect2(26, 2, 2.0, size.y - 4), TBTokens.with_a(brass, on))
		var cx := 12.0; var cy := roundf(size.y * 0.5); var r: float = 4.0 + 2.0 * on
		if not first: draw_line(Vector2(cx, 0), Vector2(cx, cy - r - 2.0), line, TBBz.hair_w)
		if not last: draw_line(Vector2(cx, cy + r + 2.0), Vector2(cx, size.y), line, TBBz.hair_w)
		var dia := PackedVector2Array([Vector2(cx, cy - r), Vector2(cx + r, cy), Vector2(cx, cy + r), Vector2(cx - r, cy)])
		if selected: draw_colored_polygon(dia, brass)
		dia.append(dia[0]); draw_polyline(dia, brass if selected or is_hovered() else TBTokens.with_a(brass, 0.65), 1.2, true)
		var fb := TBKit.alegreya(700); var z: int = TBKit.fs(14); var ty: float = cy + (fb.get_ascent(z) - fb.get_descent(z)) * 0.5; var yw: float = 78.0 * maxf(1.0, TBKit.text_scale)
		draw_string(fb, Vector2(38, ty), year_text, HORIZONTAL_ALIGNMENT_LEFT, yw, TBTitleParts.fit(fb, year_text, z, yw), brass if selected else TBTokens.c("ink_1"), TextServer.JUSTIFICATION_NONE)
		var nf := TBKit.titling(700); var nz: int = TBTitleParts.fit(nf, name_text, TBKit.fs(16), size.x - 50.0 - yw)
		draw_string(nf, Vector2(44.0 + yw, cy + (nf.get_ascent(nz) - nf.get_descent(nz)) * 0.5), name_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48.0 - yw, nz, ink, TextServer.JUSTIFICATION_NONE)
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 0, 2), Rect2(0, 0, size.x, size.y))
