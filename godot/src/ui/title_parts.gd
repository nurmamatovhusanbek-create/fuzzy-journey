## The new title screen's parts (docs/screens/title_mocks, layout B "Orrery" with button style 4): the star field + instrument ring with the thirteen era years, the Continue card,
## the quiet rows, the one selection bracket that glides to the focused entry, the campaign card and the wordmark. Everything is drawn in the Bezel palette (TBTokens.BZ_* / atlas tokens).
## Motion goes through TBFx: with Effects Off the bracket jumps, nothing twinkles and the Continue dive is a plain cut.
class_name TBTitleParts
extends RefCounted


## notched plate outline (cut top-left and bottom-right), clockwise
static func notch(w: float, h: float, c: float, inset: float = 0.0) -> PackedVector2Array:
	var i := inset
	return PackedVector2Array([Vector2(i + c, i), Vector2(w - i, i), Vector2(w - i, h - i - c), Vector2(w - i - c, h - i), Vector2(i, h - i), Vector2(i, i + c)])

## the largest size <= `size` at which `text` fits `maxw` in font `f` (large text settings must not cut a line)
static func fit(f: Font, text: String, size: int, maxw: float, min_size: int = 8) -> int:
	var s := size
	while s > min_size and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > maxw: s -= 1
	return s

# ================================================================================================================================ ring, stars, atmosphere
## The title's instrument: stars, the soft atmosphere, the brass ring with its 72 ticks and (wide layout) the thirteen era years. `open` 0..1 is the dive: the ring widens and fades.
class Orrery extends Control:
	var map: TBMapView
	var dim := 1.0                          # 0.35 while a panel is open
	var wide := true                        # wide layout: ring far from the globe with era years, no dimming disc (the menu is beside the globe, not on it)
	var open := 0.0
	var ring_k := -1.0                      # the ring's radius in globe radii while a title stage sets it (the first stage's big corner globe, the morph between stages); -1 = this layout's own
	var era_a := 1.0                        # how much of the era years show
	var head := -PI * 0.5                   # where on the ring the chosen age stands: the top, or up at the left beside the menu
	var ends := 1.0                         # 1 = the ring of ages: every year around it, the name over the chosen one; 0 = the title: the chosen age written large beside the ring
	var note := ""                          # the line under the age on the title ("94 nations")
	var eras: Array = []                    # [[id, "1804", "Napoleonic Era"], ...] sorted by year
	var cur_era := ""
	var top_f := -1.0                       # which era sits at the top of the ring (a float while the ring turns); -1 = take it from cur_era
	var interactive := false                # the era picker: the years are buttons (hover, click)
	var hover_i := -1
	var rim_col: Color = TBTokens.BZ_RIM       # the atmosphere's colour (the era screen tints it by era, F1)
	var _turn: Tween
	var _rim_tw: Tween
	signal era_clicked(id: String)
	signal land_hovered(p: int)             # the ring of ages: the province under the pointer (-1: none), and one that was pressed
	signal land_clicked(p: int)
	var _grip := Vector2.INF                # the globe is held by the pointer since here
	var _pulled := false
	var stars := PackedVector2Array()       # x, y in 0..1
	var star_a := PackedFloat32Array()
	var _spin0 := INF                       # the globe's turn when the title appeared: stars drift relative to it, so a still title looks the same whatever the effects setting
	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
		var r := RandomNumberGenerator.new(); r.seed = 20260611
		for i in 170:
			stars.append(Vector2(r.randf(), r.randf())); star_a.append(0.12 + r.randf() * r.randf() * 0.7)
	func native_scale() -> float: return 1.34 if wide else 1.052          # the second stage's own ring radius, in globe radii
	func ring_scale() -> float: return ring_k if ring_k > 0.0 else native_scale()
	func _era_index(id: String) -> int:
		for i in eras.size():
			if eras[i][0] == id: return i
		return 0
	## choose the era at the top of the ring; the ring turns the short way round (Light / Full), or jumps
	func set_era(id: String, animate: bool = true, secs: float = 0.4) -> void:
		cur_era = id
		var to_i: float = float(_era_index(id))
		var from_i: float = top_f if top_f >= 0.0 else to_i
		if _turn != null and _turn.is_valid(): _turn.kill()
		var n: float = float(eras.size())
		var d: float = fposmod(to_i - from_i + n * 0.5, n) - n * 0.5          # shortest signed distance
		if not animate or not TBFx.on(TBFx.LIGHT) or not is_inside_tree() or absf(d) < 0.001:
			top_f = to_i; queue_redraw(); return
		_turn = TBFx.run(self, secs, func(t: float):
			top_f = fposmod(from_i + d * (1.0 - pow(1.0 - t, 3.0) if secs < 0.6 else TBFx.smooth(t)), n); queue_redraw(), func(): top_f = to_i; queue_redraw(), TBFx.LIGHT)
	func set_rim(col: Color, animate: bool = true) -> void:
		if _rim_tw != null and _rim_tw.is_valid(): _rim_tw.kill()
		var from := rim_col
		if not animate or not TBFx.on(TBFx.LIGHT) or not is_inside_tree(): rim_col = col; queue_redraw(); return
		_rim_tw = TBFx.run(self, 0.5, func(t: float): rim_col = from.lerp(col, t); queue_redraw(), Callable(), TBFx.LIGHT)
	func _gap(R: float) -> float: return lerpf(size.y * 0.05, R * 0.15, ends)          # how far outside the ring the years stand
	func _label_pos(i: int, top: float, c: Vector2, R: float, rs: float) -> Vector2:
		var ang: float = head + (float(i) - top) * TAU / float(eras.size())
		return c + Vector2(cos(ang), sin(ang)) * (R * rs + _gap(R))
	func _gui_input(e: InputEvent) -> void:
		if not interactive or map == null or eras.is_empty() or not (e is InputEventMouse): return
		var pos: Vector2 = (e as InputEventMouse).position
		var is_motion: bool = e is InputEventMouseMotion
		var btn: bool = e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		var c := _globe_c(); var R := map.radius_px()
		if _grip != Vector2.INF:                                              # the globe is in hand: it turns with the pointer, and a short press is a choice
			if is_motion:
				if not _pulled and pos.distance_to(_grip) > 7.0: _pulled = true; land_hovered.emit(-1)
				if _pulled: map.drag_by((e as InputEventMouseMotion).relative); queue_redraw()
			elif btn and not e.pressed:
				var press := not _pulled; _grip = Vector2.INF; _pulled = false
				if press: land_clicked.emit(map.pick_at(pos - (map.global_position - global_position)))
			accept_event(); return
		if not (is_motion or (btn and e.pressed)): return
		var best := -1
		if pos.distance_to(c) <= R:
			if btn: _grip = pos; accept_event()
			else: land_hovered.emit(map.pick_at(pos - (map.global_position - global_position)))
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			if is_motion: land_hovered.emit(-1)
			var top: float = top_f if top_f >= 0.0 else float(_era_index(cur_era))
			var bd: float = 1.0e9
			var reach: float = maxf(R * 0.16, 36.0)
			for i in eras.size():
				var d: float = pos.distance_to(_label_pos(i, top, c, R, ring_scale()))
				if d < bd and d <= reach: bd = d; best = i
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if best >= 0 else Control.CURSOR_ARROW
		if is_motion:
			if best != hover_i: hover_i = best; queue_redraw()
		elif best >= 0:
			accept_event(); era_clicked.emit(String(eras[best][0]))
	func _globe_c() -> Vector2: return map.global_position - global_position + map.view_centre()
	func _draw() -> void:
		if map == null: return
		var c := _globe_c()
		var R := map.radius_px()
		var spin := -map.lon0
		var a: float = dim * (1.0 - open)
		var gold := TBTokens.c("brass_lt")
		var lo := TBTokens.BZ_LO
		# stars: fixed, a hair of parallax with the globe's turn on Full; none inside the ring
		if _spin0 == INF: _spin0 = spin
		var par: float = (spin - _spin0) * size.x * 0.012 if TBFx.level >= TBFx.FULL else 0.0
		var clear2: float = pow(R * (ring_scale() + 0.12), 2.0)
		var sc: float = maxf(1.0, size.y / 720.0 * 0.8)
		var pic: bool = map.get("_drop") != null                                # a painting stands behind: no stars, and brighter scales and years
		for i in (0 if pic else stars.size()):
			var p := Vector2(fposmod(stars[i].x * size.x + par * (0.4 + star_a[i]), size.x), stars[i].y * size.y)
			if p.distance_squared_to(c) < clear2: continue
			draw_rect(Rect2(p, Vector2(sc, sc) * (1.4 if star_a[i] > 0.6 else 1.0)), TBTokens.with_a(TBTokens.BZ_IVORY, star_a[i] * (0.55 + 0.45 * (1.0 - open))))
		# a soft skin of light just outside the limb
		var rim: Color = rim_col
		var nk: int = clampi(int(R / 26.0), 9, 30)                                 # a big globe needs more steps, or the glow shows its rings
		for k in nk:
			var f: float = float(k) / float(nk - 1)
			draw_arc(c, R * (1.004 + f * 0.075), 0.0, TAU, 128, TBTokens.with_a(rim, 0.10 * pow(1.0 - f, 2.0) * dim), maxf(R * 0.108 / float(nk), 1.0), true)
		var rs: float = ring_scale() * (1.0 + 0.30 * open)
		if not wide:                                                           # compact: the dark annulus and the dimming disc keep the text readable on the globe
			var ink := TBTokens.c("table")
			draw_arc(c, R * 1.026, 0.0, TAU, 180, TBTokens.with_a(ink, 0.97 * a), R * 0.056, true)
			draw_circle(c, R * 1.0, TBTokens.with_a(ink, 0.50 * a))
		# the graduated limb of the instrument, the same scale that runs along every edge of the interface: a hairline and its ticks; brass only at the index
		draw_arc(c, R * rs, 0.0, TAU, 180, TBTokens.with_a(TBTokens.P_BONE if pic else TBTokens.P_DIM, 0.70 * a), 1.2, true)
		var r_in: float = R * rs
		for i in 180:                                                          # one tick every 2 degrees, a longer one every 10, turning with the globe
			if not wide and i % 5 != 0: continue
			var ang := i * TAU / 180.0 + spin
			var d := Vector2(cos(ang), sin(ang))
			var long := i % 5 == 0
			draw_line(c + d * r_in, c + d * (r_in + R * (0.034 if long else 0.016)), TBTokens.with_a(TBTokens.P_BONE if pic else (TBTokens.P_DIM if long else TBTokens.P_EDGE), (0.85 if long else 0.70) * a), 1.2 if long else 1.0, true)
		if wide:
			if not eras.is_empty() and era_a > 0.01: _draw_eras(c, R, rs, a * era_a)
		else:
			for q in 4:                                                        # N / E / S / W lubber marks
				var ang2 := q * PI * 0.5 - PI * 0.5
				var d2 := Vector2(cos(ang2), sin(ang2))
				var p := c + d2 * R * (rs + 0.043)
				var t := d2.orthogonal()
				draw_colored_polygon(PackedVector2Array([p, p + d2 * R * 0.03 + t * R * 0.014, p + d2 * R * 0.03 - t * R * 0.014]), TBTokens.with_a(gold, a))
	## the thirteen worlds around the ring, the chosen one at the top with a brass diamond (and its name under the year; also the hovered one)
	func _draw_eras(c: Vector2, R: float, rs: float, a: float) -> void:
		var pic: bool = map.get("_drop") != null
		var f := TBKit.mono_b()
		var fsz := TBKit.fs(11.0 * size.y / 720.0 * 0.9)
		var nf := TBKit.titling(700)
		var nsz := TBKit.fs(12.0 * size.y / 720.0)
		var n := eras.size()
		var top: float = top_f if top_f >= 0.0 else float(_era_index(cur_era))
		for i in n:
			var ang: float = head + (float(i) - top) * TAU / float(n)
			var d := Vector2(cos(ang), sin(ang))
			var is_top: bool = absf(fposmod(float(i) - top + float(n) * 0.5, float(n)) - float(n) * 0.5) < 0.5
			var is_hov: bool = i == hover_i and not is_top
			var pd: Vector2 = c + d * R * rs
			var col: Color = TBTokens.c("brass") if is_top else (TBTokens.c("cream") if is_hov else TBTokens.P_DIM)
			var rk: float = minf(R, size.y * 0.42)                                 # marks keep their size on the great globe of the title
			var s: float = rk * (0.045 if is_top else 0.014)
			var t := d.orthogonal()
			var dia := PackedVector2Array([pd + d * rk * 0.05 + t * s * 0.6, pd + d * rk * 0.004, pd + d * rk * 0.05 - t * s * 0.6]) if is_top else PackedVector2Array([pd + d * s, pd + t * s, pd - d * s, pd - t * s])        # the index over the chosen world
			draw_colored_polygon(dia, TBTokens.with_a(col, a * (1.0 if (is_top or is_hov) else 0.8)))
			if is_top and ends < 1.0: _draw_age(pd + d * (rk * 0.05 + 10.0), a * pow(1.0 - ends, 2.0), i, top)
			var a0: float = a
			if is_top: a *= ends * ends
			if a <= 0.01: a = a0; continue
			var txt: String = eras[i][1]
			var lp0: Vector2 = c + d * (R * rs + _gap(R))
			var fs2: int = fsz + (2 if (is_top or is_hov) else 0)
			var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
			var at := lp0 - Vector2(tw * 0.5, -f.get_ascent(fs2) * 0.35)
			if pic: draw_string_outline(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 5, TBTokens.with_a(TBTokens.P_NIGHT, 0.72 * a))
			draw_string(f, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, TBTokens.with_a(TBTokens.P_BONE if (is_top or is_hov or pic) else TBTokens.P_OFF, a))
			if (interactive or is_top) and (is_top or is_hov) and eras[i].size() > 2:
				var nm: String = String(eras[i][2])
				var nw: float = nf.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nsz).x
				# the name goes on the outer side of the year (above it in the top half, below it in the bottom half) and is nudged outwards until it clears the ring: under the year it lay on the ring line
				var base := Vector2(lp0.x - nw * 0.5, lp0.y + f.get_ascent(fs2) * 0.35 + (-nsz * 1.5 if d.y <= 0.0 else nsz * 1.9))
				var clear: float = R * rs + 16.0
				for _k in 80:
					var rect := Rect2(base.x, base.y - nsz, nw, nsz * 1.2)
					var cp := Vector2(clampf(c.x, rect.position.x, rect.end.x), clampf(c.y, rect.position.y, rect.end.y))          # the point of the name's box nearest the ring's centre
					if cp.distance_to(c) >= clear: break
					base += d * 2.0
				if pic: draw_string_outline(nf, base, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nsz, 5, TBTokens.with_a(TBTokens.P_NIGHT, 0.72 * a))
				draw_string(nf, base, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nsz, TBTokens.with_a(TBTokens.P_BONE if is_top else TBTokens.P_DIM, a))
			a = a0
	## the age on the globe, written at the ring's index on the title: its year (the figures run while the ring turns), its name, how many countries share it
	func _draw_age(at: Vector2, a: float, i: int, top: float) -> void:
		if a <= 0.01: return
		var u: float = size.y / 720.0; var n := eras.size(); var i0 := int(floorf(top)) % n; var i1 := (i0 + 1) % n; var k: float = top - floorf(top)
		var far: bool = i1 < i0                                                 # from the last age back to the first there is no running backwards through two thousand years
		var y: int = int(eras[i][3]) if k < 0.001 or k > 0.999 or far else int(roundf(lerpf(float(eras[i0][3]), float(eras[i1][3]), k)))
		if y == 0: y = 1
		var off: float = absf(fposmod(float(i) - top + float(n) * 0.5, float(n)) - float(n) * 0.5); var la: float = a * clampf(1.0 - off * 2.4, 0.0, 1.0)     # the words change at the half way point
		var rows: Array = [[TBKit.titling(700), String(eras[i][2]), TBKit.fs(17.0 * u), TBTokens.P_BONE, la], [TBKit.titling(800), TBI18n.year(y), roundi(50.0 * u * TBKit.text_scale), TBTokens.P_BONE, a], [TBKit.body_i(), note, TBKit.fs(16.0 * u), TBTokens.P_BONE, la]]
		var hs: Array = [0.95, 0.86, 1.1]; var tot := 0.0
		for j in 3: tot += (rows[j][0] as Font).get_height(rows[j][2]) * float(hs[j])
		var yy: float = maxf(at.y - tot * 0.62, 14.0 * u); var c := _globe_c(); var rr: float = map.radius_px() * ring_scale() + 20.0 * u
		var foot: float = yy + tot - c.y                                        # the block stands clear of the ring, which comes nearer the lower a line stands
		if absf(foot) < rr: at.x = minf(at.x, c.x - sqrt(rr * rr - foot * foot))
		for j in 3:
			var f: Font = rows[j][0]; var z: int = rows[j][2]; var h: float = f.get_height(z) * float(hs[j]); var w: float = f.get_string_size(rows[j][1], HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
			var bp := Vector2(roundf(at.x - w), roundf(yy + (h + f.get_ascent(z) - f.get_descent(z)) * 0.5)); yy += h
			draw_string_outline(f, bp, rows[j][1], HORIZONTAL_ALIGNMENT_LEFT, -1, z, 6, TBTokens.with_a(TBTokens.P_NIGHT, 0.55 * float(rows[j][4])))
			draw_string(f, bp, rows[j][1], HORIZONTAL_ALIGNMENT_LEFT, -1, z, TBTokens.with_a(rows[j][3], float(rows[j][4])))

# ================================================================================================================================ the Continue card (style 4)
## A notched card: flag medal (or a globe glyph), title in tracked caps, an italic line below and a chevron. `kind`: "continue" shows the flag, "new" the globe.
class CardBtn extends Button:
	var title := ""
	var sub := ""
	var flag: Texture2D
	var glyph := ""
	var u := 1.0                          # design scale (screen height / 720)
	var _press := false
	signal chosen(btn: CardBtn)
	func _init(title_text: String, sub_text: String, flag_tex: Texture2D, glyph_name: String, scale_u: float, cb: Callable, a11y: String = "") -> void:
		title = title_text; sub = sub_text; flag = flag_tex; glyph = glyph_name; u = scale_u
		text = ""; flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		custom_minimum_size = Vector2(270.0 * u, maxf(maxf(78.0 * u, 30.0 * u + float(TBKit.fs(23.0 * u) + TBKit.fs(13.5 * u)) * 1.2), float(TBKit.touch())))
		if cb.is_valid(): pressed.connect(cb)
		TBKit.a11y(self, title_text, "button", sub_text if a11y == "" else a11y)
		mouse_entered.connect(_enter); focus_entered.connect(func(): chosen.emit(self)); button_down.connect(queue_redraw); button_up.connect(queue_redraw)
		mouse_exited.connect(queue_redraw); focus_exited.connect(queue_redraw)
	func _enter() -> void:
		if not has_focus() and not OS.has_feature("mobile"): grab_focus()
		queue_redraw()
	func _draw() -> void:
		var w := size.x; var h := size.y
		var hot: bool = is_hovered() or has_focus()
		var down: bool = get_draw_mode() == BaseButton.DRAW_PRESSED
		var ht: float = TBLife.follow(self, "hot", hot); var dn: float = TBLife.follow(self, "down", down, 0.05, 0.16)
		var ci := get_canvas_item()
		if TBTokens.is_hc(): TBBz.bar_plate(ci, Rect2(0, 0, w, h), 0.0)
		else:
			var lum: float = (1.0 + 0.18 * ht) * (1.0 - 0.18 * dn); TBForge.nine(ci, "btn_hot", Rect2(0, 0, w, h), 2.0, 9.0, 1.0, Color(lum, lum, lum)); TBForge.nine(ci, "frame", Rect2(-5, -5, w + 10, h + 10), 14.0, 58.0, 0.72, Color(lum, lum, lum), true)
		if not TBTokens.is_hc() and TBForge._ui("btn_hot").is_empty():
			var o := TBBz.scoop(0, 0, w, h, 11.0)                                      # the one thing to press here: a large plaque with a brass rim
			TBBz.poly(ci, TBBz.scoop(0, 4.0, w, h + 4.0, 11.0), TBTokens.with_a(TBTokens.P_NIGHT, 0.55 * (1.0 - dn)))
			TBBz.poly_g(ci, o, TBBz.vgrad(o, 0.0, h, TBTokens.P_HOVER.lerp(TBTokens.P_BRASS_LO, 0.38 + 0.22 * ht), TBTokens.P_RAISED.darkened(0.22 * dn)))
			TBBz.grain(ci, Rect2(11, 11, w - 22.0, h - 22.0), 0.6)
			TBBz.moulding(ci, w, h, 11.0, TBTokens.P_BRASS.lerp(TBTokens.P_BRASS_HI, ht))
		var cy: float = h * 0.5 + dn
		var cx: float = 16.0 * u + 26.0 * u
		var md: float = 54.0 * u * (1.0 + 0.04 * ht)
		if flag != null: TBFlags.draw_flag_medal(self, flag, Vector2(cx, cy), md)
		else: TBBz.icon_medal(self, glyph if glyph != "" else "globe", Vector2(cx, cy), md, ht, false, true)
		var tx: float = cx + 27.0 * u + 14.0 * u
		var maxw: float = w - tx - 38.0 * u
		var f := TBKit.alegreya(700) if TBKit.readable_fonts else TBKit.titling(800)
		var fsz := TBTitleParts.fit(f, title, TBKit.fs(23.0 * u), maxw)
		var ink: Color = TBTokens.c("cream")
		var two := sub != ""
		var ty: float = cy - (9.0 * u if two else 0.0) + (f.get_ascent(fsz) - f.get_descent(fsz)) * 0.5
		draw_string(f, Vector2(tx, roundf(ty)), title, HORIZONTAL_ALIGNMENT_LEFT, maxw, fsz, ink, TextServer.JUSTIFICATION_NONE)
		if two:
			var sf := TBKit.body_i()
			var ssz := TBTitleParts.fit(sf, sub, TBKit.fs(13.5 * u), maxw)
			draw_string(sf, Vector2(tx, roundf(cy + 14.0 * u + (sf.get_ascent(ssz) - sf.get_descent(ssz)) * 0.5)), sub, HORIZONTAL_ALIGNMENT_LEFT, maxw, ssz, TBTokens.c("smoke").lerp(TBTokens.c("cream"), 0.6 * ht), TextServer.JUSTIFICATION_NONE)
		# the arrow head steps forward under the pointer
		var chx: float = w - (24.0 - 5.0 * ht) * u
		var s: float = 5.5 * u
		draw_polyline(PackedVector2Array([Vector2(chx - s * 0.5, cy - s), Vector2(chx + s * 0.5, cy), Vector2(chx - s * 0.5, cy + s)]), TBTokens.P_DIM.lerp(TBTokens.P_BRASS_HI, ht), 2.0, true)

# ================================================================================================================================ the quiet rows
## A row: brass diamond, caps text, a hairline below. Disabled rows are dimmed (and say why in the tooltip).
class RowBtn extends Button:
	var title := ""
	var u := 1.0
	var tag := ""                          # a small plate at the right edge ("Coming soon")
	var emblem := "":                      # the icon of the entry, on its enamel
		set(v): emblem = v; queue_redraw()
	signal chosen(btn: RowBtn)
	func _init(title_text: String, scale_u: float, cb: Callable, why_disabled: String = "", tag_text: String = "") -> void:
		title = title_text; u = scale_u; tag = tag_text
		text = ""; flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		custom_minimum_size = Vector2(270.0 * u, maxf(42.0 * u, float(TBKit.touch())))
		if why_disabled != "": disabled = true; tooltip_text = why_disabled
		if cb.is_valid(): pressed.connect(cb)
		TBKit.a11y(self, title_text, "button", why_disabled)
		mouse_entered.connect(_enter); focus_entered.connect(func(): chosen.emit(self)); mouse_exited.connect(queue_redraw); focus_exited.connect(queue_redraw)
		button_down.connect(queue_redraw); button_up.connect(queue_redraw)
	func _enter() -> void:
		if disabled: return
		if not has_focus() and not OS.has_feature("mobile"): grab_focus()
		queue_redraw()
	func _draw() -> void:
		var w := size.x; var h := size.y
		var hot: bool = (is_hovered() or has_focus()) and not disabled
		var down: bool = get_draw_mode() == BaseButton.DRAW_PRESSED and not disabled
		var dim: float = 0.45 if disabled else 1.0
		var ht: float = TBLife.follow(self, "hot", hot)
		if ht > 0.0: draw_rect(Rect2(0, 0, w, h), TBTokens.with_a(TBTokens.P_BONE, 0.05 * ht)); draw_rect(Rect2(0, 0, 3.0, h), TBTokens.with_a(TBTokens.c("brass"), ht))
		draw_rect(Rect2(0, h - 1.0, w, 1.0), TBTokens.with_a(TBTokens.P_LINE, dim))
		var cy: float = h * 0.5 + (1.0 if down else 0.0)
		var dx: float = 26.0 * u
		if emblem != "": TBBz.icon_medal(self, emblem, Vector2(24.0 * u, cy), (36.0 + 3.0 * ht) * u, ht, disabled, true)
		else:
			dx = 14.0 * u
			var s: float = (3.6 + 2.2 * ht) * u
			draw_colored_polygon(PackedVector2Array([Vector2(dx, cy - s), Vector2(dx + s, cy), Vector2(dx, cy + s), Vector2(dx - s, cy)]), TBTokens.with_a(TBTokens.BZ_LO.lerp(TBTokens.BZ_HI, ht), dim))
		var f := TBKit.alegreya(700) if TBKit.readable_fonts else TBKit.titling(700)
		var tf := TBKit.tracked(TBKit.alegreya(700), 0.5)
		var tsz := TBKit.fs(11.0 * u)                                                    # the tag is read at a glance: big enough to say "coming soon"
		tsz = TBTitleParts.fit(tf, tag, tsz, w * 0.26)                                    # at the largest text the tag gives way, not the name of the entry
		var tag_tw: float = tf.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, tsz).x if tag != "" else 0.0
		var tag_w: float = tag_tw + 16.0 * u if tag != "" else 0.0
		var fsz := TBTitleParts.fit(f, title, TBKit.fs(18.5 * u), w - dx - 30.0 * u - 22.0 * u - (tag_w + 2.0 * u if tag != "" else 0.0))
		var ink: Color = TBTokens.c("cream") if down else TBTokens.c("smoke").lerp(TBTokens.c("cream"), 0.35 + 0.65 * ht)
		draw_string(f, Vector2(dx + (20.0 + 5.0 * ht) * u, roundf(cy + (f.get_ascent(fsz) - f.get_descent(fsz)) * 0.5)), title, HORIZONTAL_ALIGNMENT_LEFT, w - dx - 30.0 * u, fsz, TBTokens.with_a(ink, dim), TextServer.JUSTIFICATION_NONE)
		if tag != "":
			var th: float = tsz + 11.0 * u
			var tr := Rect2(w - 8.0 * u - tag_w, cy - th * 0.5, tag_w, th)
			var tcol: Color = TBTokens.P_OFF if not TBTokens.is_hc() else TBTokens.P_DIM
			draw_string(tf, Vector2(roundf(tr.position.x + (tag_w - tag_tw) * 0.5), roundf(cy + tf.get_ascent(tsz) * 0.5 - 1.0)), tag, HORIZONTAL_ALIGNMENT_LEFT, tag_tw + 2.0, tsz, tcol, TextServer.JUSTIFICATION_NONE)

# ================================================================================================================================ the one selection bracket
## Four corner brackets drawn over the menu; it glides to the focused entry (jumps with Effects Off). `flash()` is the press feedback.
class SelFrame extends Control:
	var u := 1.0
	var rect := Rect2()                   # current drawn rectangle, in this control's space
	var _tw: Tween
	var _boost := 0.0
	var _has := false
	func _init(scale_u: float) -> void:
		u = scale_u; mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT)
	## target: global rectangle of the entry
	func go_to(global_rect: Rect2) -> void:
		var r := Rect2(global_rect.position - global_position, global_rect.size).grow(6.0 * u)
		if _tw != null and _tw.is_valid(): _tw.kill()
		if not _has or not TBFx.on(TBFx.LIGHT) or not is_inside_tree():
			rect = r; _has = true; queue_redraw(); return
		var from := rect
		_tw = TBFx.run(self, 0.20, func(t: float):
			var e: float = 1.0 - pow(1.0 - t, 3.0)
			rect = Rect2(from.position.lerp(r.position, e), from.size.lerp(r.size, e)); queue_redraw(), Callable(), TBFx.LIGHT)
	func flash() -> void:
		if not TBFx.on(TBFx.LIGHT): return
		TBFx.run(self, 0.28, func(t: float): _boost = 1.0 - t; queue_redraw(), Callable(), TBFx.LIGHT)
		_boost = 1.0
	func _draw() -> void:
		if not _has: return
		var r := rect.grow(-_boost * 3.0 * u)
		var ci := get_canvas_item()
		var k: float = 11.0 * u; var col: Color = TBTokens.c("brass") if not TBTokens.is_hc() else TBTokens.c("cream")
		for sx in [0.0, 1.0]:                                                    # four corners, as a surveyor marks a sheet
			for sy in [0.0, 1.0]:
				var c := Vector2(lerpf(r.position.x, r.end.x, sx), lerpf(r.position.y, r.end.y, sy)); var ix: float = 1.0 - 2.0 * sx; var iy: float = 1.0 - 2.0 * sy
				RenderingServer.canvas_item_add_rect(ci, Rect2(c, Vector2(k * ix, 1.5 * iy)).abs(), col); RenderingServer.canvas_item_add_rect(ci, Rect2(c, Vector2(1.5 * ix, k * iy)).abs(), col)

# ================================================================================================================================ the campaign card (right side)
## the realm you left: its flag, name, ruler and date, and under a rule its provinces, soldiers and treasury (saves made before 1.6.2 have no figures: the card is shorter)
class Campaign extends Control:
	var u := 1.0
	var flag: Texture2D
	var nation := ""
	var line1 := ""
	var line2 := ""
	var head := ""
	var figs: Array = []                   # [[icon, "62"], ...]
	func _init(scale_u: float, flag_tex: Texture2D, nation_name: String, l1: String, l2: String, head_text: String, figures: Array) -> void:
		u = scale_u; flag = flag_tex; nation = nation_name; line1 = l1; line2 = l2; head = head_text; figs = figures
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(270.0 * u, (172.0 if not figs.is_empty() else 124.0) * u)
	func _draw() -> void:
		var ci := get_canvas_item(); var w := size.x; var h := size.y; var hc: bool = TBTokens.is_hc()
		if hc: TBBz.bar_plate(ci, Rect2(0, 0, w, h), 11.0 * u)
		else: TBBz.draw_plate(ci, Rect2(0, 0, w, h), 11.0 * u, true)
		var cy: float = 62.0 * u; var cx: float = 50.0 * u
		if flag != null:
			TBFlags.draw_flag_medal(self, flag, Vector2(cx, cy), 72.0 * u); TBBz.glass(ci, Vector2(cx, cy), 32.0 * u, 0.22)
		var tx: float = 98.0 * u; var maxw: float = w - tx - 12.0 * u
		# four lines set one under another by their own heights, so the largest text does not run them together; a block too tall for the card is set smaller as a whole
		var lines: Array = [[TBKit.alegreya(700), head, 12.5, TBTokens.c("smoke"), 1.0], [TBKit.titling(800), nation, 25.0, TBTokens.c("cream"), 0.95], [TBKit.body_i(), line1, 13.5, TBTokens.c("smoke"), 1.05], [TBKit.body_i(), line2, 12.5, TBTokens.c("smoke"), 1.05]]
		var zs := PackedInt32Array(); var tot := 0.0
		for l in lines:
			var z: int = TBTitleParts.fit(l[0], l[1], TBKit.fs(float(l[2]) * u), maxw); zs.append(z); tot += (l[0] as Font).get_height(z) * float(l[4])
		var room: float = 88.0 * u; var kf: float = minf(1.0, room / maxf(tot, 1.0))
		var y0: float = cy - minf(tot, room) * 0.5
		for i in lines.size():
			var f: Font = lines[i][0]; var z2: int = maxi(8, int(zs[i] * kf)); var lh: float = f.get_height(z2) * float(lines[i][4])
			draw_string(f, Vector2(tx, roundf(y0 + (lh + f.get_ascent(z2) - f.get_descent(z2)) * 0.5)), String(lines[i][1]), HORIZONTAL_ALIGNMENT_LEFT, maxw, z2, lines[i][3], TextServer.JUSTIFICATION_NONE)
			y0 += lh
		if figs.is_empty(): return
		var y: float = 118.0 * u; var x0: float = 18.0 * u; var x1: float = w - 18.0 * u
		var lc := TBTokens.with_a(TBTokens.BZ_LO, 0.8); var l0 := TBTokens.with_a(TBTokens.BZ_LO, 0.0)
		draw_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x1, y), Vector2(x1, y + 1.0), Vector2(x0, y + 1.0)]), PackedColorArray([lc, l0, l0, lc]))
		var step: float = (x1 - x0) / float(figs.size()); var ff := TBKit.alegreya(700); var fz: int = TBKit.fs(16.0 * u)
		for fg in figs: fz = mini(fz, TBTitleParts.fit(ff, String(fg[1]), fz, step - 36.0 * u))                        # the three figures share one size
		for i in figs.size():
			var c := Vector2(x0 + step * i + 13.0 * u, y + 27.0 * u)
			TBBz.icon_medal(self, String(figs[i][0]), c, 25.0 * u, 0.0, false, true)
			draw_string(ff, Vector2(c.x + 19.0 * u, roundf(c.y + (ff.get_ascent(fz) - ff.get_descent(fz)) * 0.5)), String(figs[i][1]), HORIZONTAL_ALIGNMENT_LEFT, step - 32.0 * u, fz, TBTokens.c("cream"), TextServer.JUSTIFICATION_NONE)

# ================================================================================================================================ the wordmark
## the name of the game: bone, cut plain like the names on the map. (It used to be a gradient of gold; colour is the world's, not the lettering's.)
static func cast(l: Label) -> void:
	l.add_theme_color_override("font_color", TBTokens.c("cream"))

## the rule under the wordmark: a length of the graduated limb with its brass index
class Flourish extends Control:
	var left := true
	func _init(from_left: bool) -> void:
		left = from_left; custom_minimum_size = Vector2(0, 12); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _draw() -> void:
		var w: float = size.x
		if TBTokens.is_hc(): draw_rect(Rect2(0, 6, w, 2), TBTokens.c("rule")); return
		if not TBTokens.is_hc() and TBForge.piece(get_canvas_item(), "flourish", Vector2(minf(w, 300.0) * 0.5 if left else w * 0.5, size.y * 0.5 - 2.0), minf(w, 300.0) / 260.0): return
		TBBz.limb(get_canvas_item(), 0.0, w, 9.0, -1.0, 0.0 if left else w * 0.5 - 28.0, 56.0 if left else w * 0.5 + 28.0)
