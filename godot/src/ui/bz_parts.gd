## Bezel kit parts built on TBBz, each a port of one block of the demo (docs/ui_variants/src/bezel.css + b_demo.html):
##   FxRow    `.x2`   leader row: italic caption ...... bold figure          Mark   `.mk` / `.chip`  engraved diamond + italic text
##   RowBox   `.row`  hover / selected row with the 3 unit brass bar          Slider `.slr` + `.stp`   track, hatched zone, ticks, thumb, numerals, steppers
##   Tbl      `.tbl`  ledger table                                           Tip    `#tip`   tooltip plate
##   Notice   `.tz`   notice: instrument medallion on a notched plate         Gauge  gaugeSvg  270 degree arc gauge
## Everything honours the text scale, Readable fonts (no tracking / caps) and high contrast (flat colours, no gradients). K.* in ui_kit.gd are the entry points.
class_name TBBzParts
extends RefCounted

## rounded rectangle polygon (corner radius r, `seg` points per corner)
static func rrect(x0: float, y0: float, x1: float, y1: float, r: float, seg: int = 6) -> PackedVector2Array:
	var p := PackedVector2Array()
	r = minf(r, minf(x1 - x0, y1 - y0) * 0.5)
	var cs := [[x1 - r, y0 + r, -PI * 0.5], [x1 - r, y1 - r, 0.0], [x0 + r, y1 - r, PI * 0.5], [x0 + r, y0 + r, PI]]
	for c in cs:
		for i in seg + 1:
			var a: float = float(c[2]) + (PI * 0.5) * i / seg
			p.append(Vector2(float(c[0]) + cos(a) * r, float(c[1]) + sin(a) * r))
	return p

## a soft round shadow / glow: stacked discs approximating a gaussian of `sigma` around radius r
static func soft_disc(ci: RID, c: Vector2, r: float, sigma: float, col: Color) -> void:
	var n := 8
	for k in n:
		var rad: float = r + sigma * (2.0 - 3.5 * (k + 0.5) / n)
		if rad <= 0.5: continue
		var pts := PackedVector2Array()
		for i in 40: pts.append(c + Vector2(cos(TAU * i / 40.0), sin(TAU * i / 40.0)) * rad)
		TBBz.poly(ci, pts, TBTokens.with_a(col, col.a / n * 1.15))

# =====================================================================================================================================
## `.x2`: padding 2 0, italic 16 dim caption, 2 unit dotted leader (margin 0 8, raised 4), bold 18 figure in the tone colour. 28 units tall.
class Leader extends Control:
	var base_y := 20.0
	func _init(by: float) -> void:
		base_y = by; size_flags_horizontal = Control.SIZE_EXPAND_FILL; custom_minimum_size = Vector2(28, 0); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		pass                                                           # the room between the caption and its figure; the row itself draws the line under both

class FxRow extends HBoxContainer:
	var cap: TBBz.TLabel
	var val: TBBz.TLabel
	var lead: Leader
	var _ph := false
	## `.phone .x2 em{14.5px} b{16px}`: the sizes (and the common baseline) follow the phone state
	func _apply(ph: bool) -> void:
		_ph = ph
		var vf: Font = TBKit.alegreya(700)
		var av: float = roundf(TBBz.ascent(vf, TBKit.fsf(16.0 if ph else 18.0))); var dv: float = roundf(TBBz.descent(vf, TBKit.fsf(16.0 if ph else 18.0)))
		custom_minimum_size.y = 8.0 + av + dv
		var by: float = 4.0 + av
		cap.px = 14.5 if ph else 16.0; cap.base_y = by; cap.refit()
		lead.base_y = by; lead.queue_redraw()
		if val != null: val.px = 16.0 if ph else 18.0; val.base_y = by; val.refit()
	var _wrap_on := false
	## the caption wraps between words (never narrower than its longest word) instead of keeping one line that can be wider than the screen
	func _enable_wrap() -> void:
		if _wrap_on or cap == null: return
		_wrap_on = true
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lw := 0.0
		for wd in cap.text.split(" ", false): lw = maxf(lw, TBBz.tw(TBKit.alegreya(400), wd, TBKit.fsf(16.0)))
		cap.custom_minimum_size.x = maxf(40.0, ceilf(lw) + 2.0)
	## for a narrow card: a caption longer than `w` units wraps
	func fit_narrow(w: float) -> void:
		if cap != null and TBBz.tw(TBKit.alegreya(400), cap.text, TBKit.fsf(16.0)) > w * TBKit.text_scale:
			_enable_wrap(); lead.visible = false
			var drop := StyleBoxEmpty.new(); drop.content_margin_top = 3.0                 # wrapped text is set by the engine: 3 units lower to share the figure's baseline, a shade lighter to match
			cap.add_theme_stylebox_override("normal", drop)
			cap.add_theme_color_override("font_color", TBKit.DIM.lightened(0.18))
	func _draw() -> void:                                          # a fine line under the row, brightest under the figure
		if val == null: return
		var c: Color = TBTokens.P_LINE if not TBTokens.is_hc() else TBTokens.c("rule")
		draw_polygon(PackedVector2Array([Vector2(0, size.y - 1.0), Vector2(size.x, size.y - 1.0), size, Vector2(0, size.y)]), PackedColorArray([TBTokens.with_a(c, 0.25), TBTokens.with_a(c, 0.9), TBTokens.with_a(c, 0.9), TBTokens.with_a(c, 0.25)]))
	func _enter_tree() -> void:
		var ph: bool = TBKit.is_phone(self)
		if ph != _ph and cap != null: _apply(ph)
		if cap != null and not _wrap_on and get_viewport_rect().size.x < 480.0 and TBBz.tw(TBKit.alegreya(400), cap.text, TBKit.fsf(16.0)) > get_viewport_rect().size.x - 130.0: _enable_wrap()    # a phone in portrait: a long caption wraps
	func _init(caption: String, value: String, col: Color, extra: Control = null) -> void:
		add_theme_constant_override("separation", 0)
		var vf: Font = TBKit.alegreya(700)
		var by: float = 20.0
		cap = TBBz.TLabel.new(TBKit.alegreya(400), 16.0, 0.0)             # `.x2 em` is italic in its font shorthand but font-style:normal wins
		cap.base_y = by; cap.text = caption; cap.size_flags_vertical = Control.SIZE_FILL
		cap.add_theme_color_override("font_color", TBKit.DIM)
		if TBKit.text_scale >= 1.4: _enable_wrap()                   # large text in a narrow column: the caption wraps instead of pushing the panel wider
		add_child(cap)
		lead = Leader.new(by); lead.size_flags_vertical = Control.SIZE_FILL
		var ld := lead
		add_child(ld)
		if extra != null: add_child(extra)
		if value != "":
			val = TBBz.TLabel.new(vf, 18.0, 0.0)
			val.base_y = by; val.text = value; val.size_flags_vertical = Control.SIZE_FILL
			val.add_theme_color_override("font_color", col)
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			if TBKit.text_scale >= 1.4:                                   # a long figure wraps too (never narrower than its longest word), a short one keeps its own width
				val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				var lw := 0.0
				for wd in value.split(" ", false): lw = maxf(lw, TBBz.tw(vf, wd, TBKit.fsf(18.0)))
				val.custom_minimum_size.x = maxf(ceilf(lw) + 2.0, clampf(TBBz.tw(vf, value, TBKit.fsf(18.0)) + 2.0, 40.0, 150.0))
			add_child(val)
		else:
			ld.visible = false
		_apply(TBKit.phone_override == 1)

# =====================================================================================================================================
## `.mk` / `.chip`: no capsule, an engraved diamond (7 units, turned 45 degrees) in the tone colour, then the text in italic 15.5. `hollow` = outline only (neutral, zero).
class Mark extends Control:
	var txt := ""
	var col := Color.WHITE
	var hollow := false
	var ink := Color.TRANSPARENT
	var icon := ""                                       # `.chip` with an `ico(x, 13)` child: the icon sits after the 15 unit pad, then a 6 unit gap
	func _init(t: String, c: Color, hol: bool = false, ink_c: Color = Color.TRANSPARENT, ico: String = "") -> void:
		txt = t; col = c; hollow = hol; ink = ink_c; icon = ico
		mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
		custom_minimum_size = _msize()
	func _f() -> Font: return TBKit.alegreya(400, true) if icon == "" else TBKit.alegreya(700)
	func _sz() -> float: return TBKit.fsf(15.5)
	func _lh() -> float: return roundf(TBBz.ascent(_f(), _sz())) + roundf(TBBz.descent(_f(), _sz()))
	func _ix() -> float: return 15.0 if icon == "" else 28.0
	var _lines: PackedStringArray = PackedStringArray()
	## the room a chip's text may take: the window's width less the dialog's margins (a chip is a single line unless the text is longer than that: a phone in portrait)
	func _avail() -> float:
		var vw: float = get_viewport_rect().size.x if is_inside_tree() else 100000.0
		return maxf(140.0, vw - 96.0 - _ix())
	func _wrap() -> void:
		_lines = PackedStringArray()
		var av: float = _avail()
		if TBBz.tw(_f(), txt, _sz()) <= av: _lines.append(txt); return
		var rows: Array = [[]]
		for wd in txt.split(" ", false):
			var cand: Array = (rows[rows.size() - 1] as Array).duplicate(); cand.append(wd)
			if not (rows[rows.size() - 1] as Array).is_empty() and TBBz.tw(_f(), " ".join(PackedStringArray(cand)), _sz()) > av: rows.append([wd])
			else: rows[rows.size() - 1] = cand
		rows = TBTypo.pull_tail(rows, func(ws: Array) -> float: return TBBz.tw(_f(), " ".join(PackedStringArray(ws)), _sz()), av)
		for r in rows:
			if not (r as Array).is_empty(): _lines.append(" ".join(PackedStringArray(r)))
	func _msize() -> Vector2:
		_wrap()
		var w := 0.0
		for l in _lines: w = maxf(w, TBBz.tw(_f(), l, _sz()))
		var n: int = maxi(1, _lines.size())
		return Vector2(_ix() + w, (maxf(_lh(), 23.0) if icon != "" else _lh()) * n + 2.0 * float(n - 1))
	func _enter_tree() -> void:
		var m := _msize()
		if not m.is_equal_approx(custom_minimum_size): custom_minimum_size = m; queue_redraw()
	func _draw() -> void:
		var ci := get_canvas_item()
		var multi: bool = _lines.size() > 1
		var lh: float = _lh()
		var c := Vector2(3.5, (lh * 0.5) if multi else size.y * 0.5)
		var h: float = 4.95
		var o := PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0)])
		if icon != "": pass                                                     # an amount: the emblem in its enamel is the mark
		elif not hollow: TBBz.poly(ci, o, col)
		else:
			var hi: float = 4.95 - 1.5 * 1.4142
			var i := PackedVector2Array([c + Vector2(0, -hi), c + Vector2(hi, 0), c + Vector2(0, hi), c + Vector2(-hi, 0)])
			for s in 4: TBBz.poly(ci, PackedVector2Array([o[s], o[(s + 1) % 4], i[(s + 1) % 4], i[s]]), col)
		var tc: Color = ink if ink.a > 0.0 else TBTokens.c("ink_0")
		if icon != "":
			TBBz.icon_medal(self, icon, Vector2(11.5, c.y), 22.0)
			if col.is_equal_approx(TBTokens.c("neg")): tc = col                                  # more than there is
		for li in maxi(1, _lines.size()):
			var line: String = _lines[li] if li < _lines.size() else txt
			var top: float = float(li) * (lh + 2.0)
			var base: float = TBBz.baseline(_f(), _sz(), 0.0, lh, lh) + top if multi else TBBz.baseline(_f(), _sz(), 0.0, size.y, lh)
			TBBz.text(ci, _f(), Vector2(_ix(), base), line, _sz(), tc)

# =====================================================================================================================================
## `.row`: padding 10 12, radius 3; hover wash rgba(brass, .08), selected wash .15 plus a 3 unit brass bar on the left. Free-form content, one signal.
class RowBox extends PanelContainer:
	signal activated
	var selected := false:
		set(v): selected = v; queue_redraw()
	var preview_state := "":
		set(v): preview_state = v; queue_redraw()
	var interactive := true
	var fill := Color.TRANSPARENT         # inline `background` on a row (an event choice: #100d0a)
	var edge := Color.TRANSPARENT         # inline `box-shadow: inset 0 0 0 1px` on a row (#3a2f1d, brass when advised)
	var wash := true                      # false: the inline background wins over the `.row:hover` wash (a row with a `fill`)
	var _hover := false
	var _down := false
	var _default_pad := false
	func _enter_tree() -> void:                          # `.phone .row{padding:8px 10px}`
		if _default_pad and TBKit.is_phone(self):
			var sb: StyleBoxEmpty = get_theme_stylebox("panel")
			sb.content_margin_left = 10.0; sb.content_margin_right = 10.0; sb.content_margin_top = 8.0; sb.content_margin_bottom = 8.0
	func _init(pad_x: float = 12.0, pad_y: float = 10.0, cb: Callable = Callable(), phone_pad: bool = true) -> void:
		_default_pad = phone_pad and is_equal_approx(pad_x, 12.0) and is_equal_approx(pad_y, 10.0)
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = pad_x; sb.content_margin_right = pad_x; sb.content_margin_top = pad_y; sb.content_margin_bottom = pad_y
		add_theme_stylebox_override("panel", sb)
		focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if cb.is_valid(): activated.connect(cb)
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; _down = false; queue_redraw(); TBLife.press(self, false))
	func _draw() -> void:
		var ci := get_canvas_item()
		var hot: bool = (_hover or preview_state == "hover") and wash
		if fill.a > 0.0 and not TBTokens.is_hc() and size.y >= 34.0:                      # a card of metal and leather; under the pointer its frame turns to gold
			var over: float = TBLife.follow(self, "card", _hover or preview_state == "hover") if preview_state == "" else float(_hover or preview_state == "hover"); var r0 := Rect2(Vector2.ZERO, size)
			TBForge.plate(ci, r0, "card"); var gild: float = maxf(over, 0.75 if edge == TBTokens.c("brass") else (1.0 if selected else 0.0))
			if gild > 0.0: TBForge.plate(ci, r0, "card_on", TBTokens.with_a(Color.WHITE, gild))
		elif fill.a > 0.0 and not TBTokens.is_hc(): TBBz.draw_well(ci, size.x, size.y, fill, edge if edge.a > 0.0 else TBTokens.BZ_WELL_LINE)
		elif edge.a > 0.0: TBBz.outline(ci, TBBz.scoop(0, 0, size.x, size.y, 5.0, 0.5), edge, 1.0)
		if TBTokens.is_hc():
			if selected: draw_rect(Rect2(Vector2.ZERO, size), TBTokens.c("paper_2")); draw_rect(Rect2(0, 0, 4, size.y), TBTokens.c("ink_0"))
			elif hot: draw_rect(Rect2(Vector2.ZERO, size), TBTokens.c("paper_hover"))
		else:
			TBBz.row_light(ci, size.x, size.y, TBLife.follow(self, "hot", hot) if preview_state == "" else float(hot), TBLife.follow(self, "on", selected, 0.16, 0.2))
		if (has_focus() and TBFrame.kbd_nav) or preview_state == "focus":
			var pts := TBBzParts.rrect(-4, -4, size.x + 4, size.y + 4, 6.0)
			pts.append(pts[0])
			RenderingServer.canvas_item_add_polyline(ci, pts, PackedColorArray([TBTokens.c("brass_lt") if not TBTokens.is_hc() else TBTokens.c("ink_0")]), 2.0, true)
	func _gui_input(e: InputEvent) -> void:
		if not interactive: return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: _down = true; TBLife.press(self, true, clampf(1.0 - 6.0 / maxf(60.0, size.x), 0.95, 0.99))
			else:
				TBLife.press(self, false)
				var fire := _down and Rect2(Vector2.ZERO, size).has_point(e.position)
				_down = false
				if fire: activated.emit()
			accept_event()
		elif e.is_action_pressed("ui_accept"):
			activated.emit(); accept_event()

# =====================================================================================================================================
## `.tbl`: rows of dim 14.5 text and a bold ivory figure, 2 unit padding, a 1 unit rule above the sum row. rows: [[label, value], ..., [label, value, true]]
class Tbl extends Control:
	var rows: Array = []
	var gap := 18.0
	var auto_tone := false           # figures starting with + are green, with − red (the demo's rows() in tooltips)
	func _init(r: Array, tone: bool = false) -> void:
		rows = r; auto_tone = tone; mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = _msize()
	func _sz() -> float: return TBKit.fsf(14.5)
	func _rh() -> float: return 4.0 + roundf(TBBz.ascent(TBKit.alegreya(400), _sz())) + roundf(TBBz.descent(TBKit.alegreya(400), _sz()))
	func _msize() -> Vector2:
		var w := 0.0
		for r in rows: w = maxf(w, TBBz.tw(TBKit.alegreya(400), String(r[0]), _sz()) + gap + TBBz.tw(TBKit.alegreya(700), String(r[1]), _sz()))
		return Vector2(w, _rh() * rows.size() + 1.0)
	func _draw() -> void:
		var ci := get_canvas_item()
		var f := TBKit.alegreya(400); var fb := TBKit.alegreya(700)
		var y := 0.0
		for r in rows:
			var sum: bool = r.size() > 2 and bool(r[2])
			if sum:
				draw_rect(Rect2(0, y, size.x, 1), TBTokens.BZ_TRACK_LINE if not TBTokens.is_hc() else TBTokens.c("ink_1")); y += 1.0
			var rh := _rh()
			var bl: float = y + 2.0 + roundf(TBBz.ascent(f, _sz()))
			TBBz.text(ci, f, Vector2(0, bl), String(r[0]), _sz(), TBTokens.c("ink_0") if sum else TBTokens.c("ink_1"))
			var vw: float = TBBz.tw(fb, String(r[1]), _sz())
			var vc: Color = TBTokens.c("ink_0")
			if auto_tone:
				var v0: String = String(r[1])
				if v0.begins_with("+"): vc = TBTokens.c("pos")
				elif v0.begins_with("−") or v0.begins_with("-"): vc = TBTokens.BZ_NEG_SOFT
			TBBz.text(ci, fb, Vector2(size.x - vw, bl), String(r[1]), _sz(), vc)
			y += rh

# =====================================================================================================================================
## `#tip`: a notched plate (notch 6) with a Cinzel 12.5 title in hi, the body in Alegreya 15.5 dim (bold figures allowed through bbcode) and a mono key hint
static func tip(title: String, body: String, key: String = "", bbcode: bool = false) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", TBBz.plate_box(7.0, true))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new(); m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 15); m.add_theme_constant_override("margin_right", 15)
	m.add_theme_constant_override("margin_top", 12); m.add_theme_constant_override("margin_bottom", 11)
	pc.add_child(m)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.custom_minimum_size.x = 160
	m.add_child(v)
	var t := TBKit.title(title, 17, TBTokens.c("ink_0"), 0.0, 0.0)
	if t is TBBz.TLabel: (t as TBBz.TLabel).px = 17.0
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(t as TBBz.TLabel).refit()
	v.add_child(t); v.add_child(FadeRule.new(5.0))
	var pr := Para.new(body, 15.5, 1.3, TBKit.DIM)
	pr.shrink_to = 300.0
	var b: Control = pr
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mt := MarginContainer.new(); mt.add_theme_constant_override("margin_top", 5); mt.mouse_filter = Control.MOUSE_FILTER_IGNORE; mt.add_child(b)
	v.add_child(mt)
	if key != "":
		var k := TBBz.KeyCap.new(key); k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var mk := MarginContainer.new(); mk.add_theme_constant_override("margin_top", 7); mk.mouse_filter = Control.MOUSE_FILTER_IGNORE; mk.add_child(k)
		v.add_child(mk)
	return pc

# =====================================================================================================================================
## a line of brass that fades out to the right (under a heading in a slip)
class FadeRule extends Control:
	func _init(pad: float = 5.0) -> void:
		custom_minimum_size = Vector2(0, pad * 2.0 + 1.0); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_horizontal = Control.SIZE_EXPAND_FILL
	func _draw() -> void:
		var y: float = floorf(size.y * 0.5); var c: Color = TBTokens.P_LINE if not TBTokens.is_hc() else TBTokens.ink_for(TBTokens.c("brass_lt")); var c0: Color = TBTokens.with_a(c, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(size.x, y), Vector2(size.x, y + TBBz.hair_w), Vector2(0, y + TBBz.hair_w)]), PackedColorArray([c, c, c, c]))

## a notice inside a window: the same despatch as on the map (TBBz.despatch), one line high. kind: bad | dip | info | good
class Notice extends Control:
	signal activated
	signal dismissed
	var kind := "info"
	var icon := "info"
	var text := ""
	var closable := true
	var preview_hover := false
	var _hover := false
	var _hover_x := false
	func _init(k: String, ic: String, t: String) -> void:
		kind = k; icon = ic; text = t
		focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; _hover_x = false; queue_redraw())
		custom_minimum_size = _msize()
		TBKit.a11y(self, t, "button")
	func _f() -> Font: return TBKit.alegreya(700)
	func _ph() -> bool: return TBKit.is_phone(self)
	func _sz() -> float: return TBKit.fsf(13.0 if _ph() else 15.0)
	func _cap() -> float: return 38.0 if _ph() else 44.0
	func _tx() -> float: return _cap() + 12.0
	func _msize() -> Vector2: return Vector2(_tx() + TBBz.tw(_f(), text, _sz()) + 10.0 + 18.0 + 12.0, 36.0 if _ph() else 42.0)
	func _enter_tree() -> void: custom_minimum_size = _msize()
	func _tone() -> String: return "war" if kind == "bad" else "ink"
	func _x_rect() -> Rect2: return Rect2(_tx() + TBBz.tw(_f(), text, _sz()) + 10.0, size.y * 0.5 - 9.0, 18.0, 18.0)       # right after the text
	func _draw() -> void:
		var ci := get_canvas_item()
		var ht: float = 1.0 if preview_hover else TBLife.follow(self, "hot", _hover)
		var en: Array = TBTokens.enamel(_tone()); var hc: bool = TBTokens.is_hc()
		TBBz.despatch(ci, Rect2(Vector2.ZERO, size), en, _cap(), ht)
		var c := Vector2(_cap() * 0.5, size.y * 0.5); var z: float = 23.0 if _ph() else 27.0
		if not TBEmblem.draw(self, icon, c, z, TBTokens.BZ_IVORY if not hc else TBTokens.c("cream"), true): TBGlyph.draw_ic(self, icon, c, z * 0.8, TBTokens.BZ_IVORY)
		TBBz.text(ci, _f(), Vector2(_tx(), TBBz.baseline(_f(), _sz(), 0.0, size.y)), text, _sz(), TBTokens.c("cream"))
		if closable: TBGlyph.draw_ic(self, "close", _x_rect().get_center(), 9.0, TBTokens.BZ_WHITE if _hover_x else TBTokens.BZ_DIM2.lerp(TBTokens.c("cream"), ht))
		if has_focus() and TBFrame.kbd_nav: TBBz.draw_notch_focus_at(ci, Rect2(Vector2.ZERO, size), 8.0)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			var hx: bool = _x_rect().grow(4.0).has_point(e.position) and closable
			if hx != _hover_x: _hover_x = hx; queue_redraw()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			if closable and _x_rect().grow(4.0).has_point(e.position): dismissed.emit()
			else: activated.emit()
			accept_event()
		elif e.is_action_pressed("ui_accept"):
			activated.emit(); accept_event()
		elif e.is_action_pressed("ui_cancel") and closable:
			dismissed.emit(); accept_event()

# =====================================================================================================================================
## gaugeSvg: bezel hairline ring, a -135..135 degree track and value arc (round caps), 20 ticks, the figure and a small caption. Size 2 * (r + 12).
class Gauge extends Control:
	var r := 52.0
	var v := "100"
	var d := ""
	var f := 0.5
	var col := Color.WHITE
	func _init(radius: float, value: String, delta: String, frac: float, c: Color) -> void:
		r = radius; v = value; d = delta; f = frac; col = c
		custom_minimum_size = Vector2(2.0 * (r + 12.0), 2.0 * (r + 12.0)); mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var _k := 1.0                                # the hand sweeps from the left stop to its figure when the dial appears
	func _ready() -> void: TBFx.run(self, 0.7, func(k: float): _k = 1.0 - pow(1.0 - k, 3.0); queue_redraw())
	func _draw() -> void:
		var f: float = self.f * _k
		var ci := get_canvas_item()
		var c := Vector2(r + 12.0, r + 12.0)
		var hc: bool = TBTokens.is_hc()
		TBIns.bezel(ci, c, r + 9.0)
		var w: float = clampf(r * 0.15, 4.0, 7.0); var ra: float = r - w * 0.5 + 1.0
		TBIns.arc(ci, c, ra, 0.0, 1.0, w + 2.0, TBTokens.P_NIGHT.darkened(0.55) if not hc else TBTokens.c("ink_1"), TBTokens.P_NIGHT.darkened(0.55) if not hc else TBTokens.c("ink_1"))
		if hc: TBIns.arc(ci, c, ra, 0.0, 1.0, w, TBTokens.c("paper_2"), TBTokens.c("paper_2"))
		TBIns.arc(ci, c, ra, 0.0, maxf(0.004, f), w, col.darkened(0.55) if not hc else col, col.lightened(0.12) if not hc else col)
		var fa: float = deg_to_rad(-225.0 + 270.0 * clampf(f, 0.0, 1.0)); var tip := c + Vector2(cos(fa), sin(fa)) * ra
		if not hc:                                     # the light at the head of the arc
			TBBzParts.soft_disc(ci, tip, w * 0.6, w * 0.9, TBTokens.with_a(col.lightened(0.3), 0.35))
			TBBz.disc(ci, tip, w * 0.62, tip - Vector2(1, 1), col.lightened(0.75), col.lightened(0.25), w, 20)
		var room: float = 2.0 * (r - w) - 6.0
		var vs: float = TBKit.fsf(maxf(12.0, r * 0.56)); var ds: float = TBKit.fsf(maxf(10.0, r * 0.27))
		if d == "": TBIns.say(ci, TBIns.fb(), c.x, c.y, v, vs, TBTokens.c("ink_0"), 0.5, room)                    # the figure stands in the exact middle of its dial
		else:
			TBIns.say(ci, TBIns.fb(), c.x, c.y - ds * 0.45, v, vs, TBTokens.c("ink_0"), 0.5, room)
			TBIns.say(ci, TBIns.fr(), c.x, c.y + vs * 0.62, d, ds, col, 0.5, room * 0.84)

# =====================================================================================================================================
## `.slr`: 44 units tall, track 10 tall at y 12 (inset 1 unit #4a3f28, radius 5) with the gold fill and a hatched danger zone, 1 unit ticks (every 5 %, brass
## at every 25 %), a 24 unit round thumb with an ivory notch and the Cinzel 9.5 numerals under it. It IS an HSlider (value, range, step, signals, keys, wheel);
## the grabber is zero wide, so the value follows the pointer across the full width exactly as the demo does.
class BzSlider extends HSlider:
	var show_nums := true
	var zone_from := -1.0            # value where the hatched zone starts (to the max); < 0 = none
	var num_fmt := Callable()        # what a numeral under the track says for a value (default: the whole number)
	var labels: Array = []           # [{r: position 0..1, t: text, on: bool}] drawn in place of the numerals; a tap on one emits label_picked(index)
	signal label_picked(i: int)
	var en: Array = TBTokens.enamel("gold")          # the enamel of what it sets (its fill and the jewel of its knob)
	var _hot := false
	var _drag := false
	var _sh := -1.0                  # where the knob is shown: it glides to a value set by a button or a preset, and follows the finger at once
	var _to := -1.0
	var _tw: Tween = null
	func _shown(ratio: float) -> float:
		if _to < 0.0 or _drag or not is_inside_tree() or not TBFx.on(TBFx.LIGHT):
			if _to < 0.0 and is_inside_tree() and TBFx.on(TBFx.LIGHT): _sh = 0.0; _to = ratio; _glide.call_deferred(ratio, 0.5); return 0.0
			if _tw != null and _tw.is_valid(): _tw.kill()
			_sh = ratio; _to = ratio
		elif absf(_to - ratio) > 0.0001: _to = ratio; _glide.call_deferred(ratio, 0.22)
		return _sh
	func _glide(to: float, secs: float) -> void:
		if _tw != null and _tw.is_valid(): _tw.kill()
		var from: float = _sh
		_tw = TBFx.run(self, secs, func(k: float): _sh = lerpf(from, to, 1.0 - pow(1.0 - k, 3.0)); queue_redraw())
	func _init() -> void:
		custom_minimum_size = Vector2(0, 44); focus_mode = Control.FOCUS_ALL
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var empty := TBKit._empty
		for st in ["slider", "grabber_area", "grabber_area_highlight", "focus"]: add_theme_stylebox_override(st, empty)
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		var tex := ImageTexture.create_from_image(img)
		for ic in ["grabber", "grabber_highlight", "grabber_disabled"]: add_theme_icon_override(ic, tex)
		mouse_entered.connect(func(): _hot = true; queue_redraw())
		mouse_exited.connect(func(): _hot = false; queue_redraw())
		drag_started.connect(func(): _drag = true; queue_redraw())
		drag_ended.connect(func(_c: bool): _drag = false; queue_redraw())
		value_changed.connect(func(_v: float): queue_redraw())
	func _c(col: Color) -> Color: return TBBz.dim(col, 0.3, 0.4) if not editable else col
	func _enter_tree() -> void:
		custom_minimum_size.y = 40.0 if TBKit.is_phone(self) else 44.0                 # `.phone .slr{height:40px}`
	func _gui_input(e: InputEvent) -> void:
		if labels.is_empty() or not (e is InputEventMouseButton) or not e.pressed or e.button_index != MOUSE_BUTTON_LEFT or e.position.y < 27.0: return
		var best := -1; var bd := 1e9
		for i in labels.size():
			var d: float = absf(e.position.x - size.x * float(labels[i]["r"]))
			if d < bd: bd = d; best = i
		if best >= 0 and bd <= 26.0:
			label_picked.emit(best); accept_event()
	func _draw() -> void:
		var ci := get_canvas_item()
		var w: float = size.x
		var ratio: float = 0.0 if max_value <= min_value else clampf((value - min_value) / (max_value - min_value), 0.0, 1.0)
		ratio = _shown(ratio)
		var hc: bool = TBTokens.is_hc()
		var phn: bool = TBKit.is_phone(self)
		var span: float = maxf(0.0001, max_value - min_value)
		var off: bool = not editable
		var fw: float = w * ratio
		var bar := Rect2(0, 12.0, w, 10.0)
		var zx: float = w * clampf((zone_from - min_value) / span, 0.0, 1.0) if zone_from >= 0.0 else w
		TBIns.tube(ci, bar, 0.0, _c(en[1]))
		if zx < w and not hc:                                                  # the stretch that does harm: the channel itself reddens toward its end
			var zp := Geometry2D.intersect_polygons(TBBzParts.rrect(1.0, 13.0, w - 1.0, 21.0, 4.0), PackedVector2Array([Vector2(zx, 12), Vector2(w, 12), Vector2(w, 22), Vector2(zx, 22)]))
			for pg in zp:
				var cl := PackedColorArray()
				for pt in pg: cl.append(_c(TBTokens.with_a(TBTokens.P_RED_LO.lerp(TBTokens.P_RED, 0.35), lerpf(0.25, 1.0, (pt.x - zx) / maxf(1.0, w - zx)))))
				TBBz.poly_g(ci, pg, cl)
		if fw > 2.0:
			var fc: Color = _c(en[1]) if not hc else TBTokens.c("ink_0")
			if off and hc: fc = TBTokens.c("ink_1")
			var rod := TBBzParts.rrect(1.0, 13.0, w - 1.0, 21.0, 4.0)
			for seg in [[0.0, minf(fw, zx), fc], [zx, fw, TBTokens.P_RED if not hc else fc]]:
				if float(seg[1]) - float(seg[0]) < 1.0: continue
				for pg in Geometry2D.intersect_polygons(rod, PackedVector2Array([Vector2(seg[0], 12), Vector2(seg[1], 12), Vector2(seg[1], 22), Vector2(seg[0], 22)])):
					if hc: TBBz.poly(ci, pg, seg[2])
					else: TBBz.poly_g(ci, pg, TBBz.vgrad(pg, 13.0, 8.0, (seg[2] as Color).lightened(0.25), (seg[2] as Color).darkened(0.45)))
			if not hc and fw > 14.0: RenderingServer.canvas_item_add_rect(ci, Rect2(5.0, 14.6, fw - 8.0, 1.2), TBTokens.with_a(TBTokens.BZ_WHITE, 0.30 if not off else 0.1))
		# the scale: only the places that carry a numeral
		var br: Color = _c(TBTokens.P_EDGE) if not hc else TBTokens.c("ink_0")
		var marks: PackedFloat32Array = []                                     # quarters of the track, moved to the nearest whole value, each once
		for qi in 5:
			var qv: float = float(roundi(min_value + span * qi / 4.0)) if labels.is_empty() else min_value + span * qi / 4.0
			var qr: float = clampf((qv - min_value) / span, 0.0, 1.0)
			if not marks.has(qr): marks.append(qr)
		if labels.is_empty():
			for q in marks: draw_rect(Rect2(clampf(roundf(w * q), 1.0, w - 2.0), 26, 1, 4), br)
		if not labels.is_empty():                                              # preset marks: each stands under the place its value takes on the track
			var lf: Font = TBKit.cinzel(500)
			var lz: float = TBKit.fsf(12.0); var lsp := 0.0
			var lbl: float = TBBz.baseline(lf, lz, 32.0, 13.0, 13.0)
			for lb in labels:
				var tw2: float = TBBz.tw(lf, String(lb["t"]), lz, lsp) - lsp
				var lx: float = clampf(w * float(lb["r"]) - tw2 * 0.5, -10.0, w + 12.0 - tw2)
				var lcol: Color = _c(TBTokens.c("brass_lt")) if bool(lb.get("on", false)) else _c(TBTokens.c("ink_1"))
				TBBz.text(ci, lf, Vector2(lx, lbl), String(lb["t"]), lz, lcol, lsp)
		# numerals: Cinzel 500 9.5 tracked .1em, spread edge to edge
		elif show_nums and not phn:
			var f: Font = TBKit.cinzel(500)
			var z: float = TBKit.fsf(11.5); var sp := 0.0
			var ncol: Color = _c(TBTokens.c("ink_off"))
			var bl: float = TBBz.baseline(f, z, 32.0, 13.0, 13.0)
			var free := -1000.0
			for q in marks:                                                     # every numeral stands centred under its own tick
				var nv: float = min_value + span * q
				var t: String = String(num_fmt.call(nv)) if num_fmt.is_valid() else str(roundi(nv))
				var tw: float = TBBz.tw(f, t, z, sp) - sp
				var nx: float = clampf(w * q - tw * 0.5, -tw * 0.5, w - tw * 0.5)
				if nx < free: continue                                          # a short track: a numeral with no room is left out
				TBBz.text(ci, f, Vector2(nx, bl), t, z, ncol, sp)
				free = nx + tw + 6.0
		# thumb
		var tc := Vector2(w * ratio, 17.0)
		var lit: bool = ((_hot or _drag or (has_focus() and TBFrame.kbd_nav)) and editable)
		var ht: float = TBLife.follow(self, "hot", lit); var dn: float = TBLife.follow(self, "down", _drag, 0.08, 0.2)
		tc.x = clampf(tc.x, 10.0, maxf(10.0, w - 10.0))                          # the knob never hangs over the ends of its channel
		if hc:
			TBBz.disc(ci, tc, 12.0, tc, TBTokens.c("paper_1"), TBTokens.c("paper_1"), 12.0)
			TBBz.ring_stroke(ci, tc, 14.0, 2.0, TBTokens.c("ink_0"))
			draw_rect(Rect2(tc.x - 1.0, 12, 2, 10), TBTokens.c("ink_0"))
		else:                                                                  # a turned brass knob with a grip cut into it; warm under the pointer, pressed in while it is held
			var base: Color = _c(en[1]); var in_zone: bool = zone_from >= 0.0 and value > zone_from
			if in_zone: base = _c(TBTokens.P_RED)
			var kr: float = 11.0 + 0.8 * ht - 0.8 * dn
			var kl: float = (1.0 + 0.18 * ht) * (1.0 if editable else 0.55); var knob_done: bool = TBForge.piece(ci, "knob", tc, kr / 12.5, Color(kl, kl * (0.80 if in_zone else 1.0), kl * (0.72 if in_zone else 1.0)))
			if knob_done and has_focus() and TBFrame.kbd_nav: TBBz.ring_stroke(ci, tc, 18.0, 2.0, TBTokens.c("brass_lt"))
			if knob_done: return
			if ht > 0.01: TBBzParts.soft_disc(ci, tc, kr, 7.0, TBTokens.with_a(base.lightened(0.2), 0.42 * ht))
			TBBz.disc(ci, tc + Vector2(0, 2.4 - dn), kr + 3.0, tc, TBTokens.with_a(TBTokens.P_NIGHT, 0.85), TBTokens.with_a(TBTokens.P_NIGHT, 0.0), kr + 3.5)
			TBBz.disc(ci, tc, kr, tc - Vector2(kr, kr) * 0.62, base.lightened(0.5), base.darkened(0.62), kr * 1.75)
			TBBz.disc(ci, tc, kr - 2.6, tc + Vector2(kr, kr) * 0.55, base.lightened(0.22), base.darkened(0.42), kr * 1.7)
			for gx in [-3.0, 0.0, 3.0]:
				draw_rect(Rect2(tc.x + gx - 0.7, 13.2, 1.4, 7.6), TBTokens.with_a(TBTokens.P_NIGHT, 0.72)); draw_rect(Rect2(tc.x + gx + 0.7, 13.2, 0.7, 7.6), TBTokens.with_a(base.lightened(0.6), 0.55))
		if has_focus() and TBFrame.kbd_nav: TBBz.ring_stroke(ci, tc, 18.0, 2.0, TBTokens.c("brass_lt") if not hc else TBTokens.c("ink_0"))

## an On / Off switch: a round groove and a knob; brass when it is on. on / hot run 0..1
static func draw_switch(c: Control, r: Rect2, on: float, hot: float) -> void:
	var ci := c.get_canvas_item(); var g := r.grow(-1.0); var rad: float = g.size.y * 0.5
	TBBz.poly(ci, rrect(g.position.x, g.position.y, g.end.x, g.end.y, rad), TBTokens.P_NIGHT.lerp(TBTokens.P_BRASS.darkened(0.12), on))
	TBBz.outline(ci, rrect(g.position.x, g.position.y, g.end.x, g.end.y, rad), TBTokens.P_EDGE.lerp(TBTokens.P_BRASS_HI, maxf(on, 0.7 * hot)), 1.2)
	var kc := Vector2(lerpf(g.position.x + rad, g.end.x - rad, on), g.position.y + rad); var kf: Color = TBTokens.P_OFF.lerp(TBTokens.P_BONE, maxf(on, 0.6 * hot))
	TBBz.disc(ci, kc, rad - 3.0, kc, kf, kf, rad)

## `.stp`: a 34 unit round stepper with a figure (− / +) in Alegreya 700 19; ring lo 1.5 outside, hi on hover; scale .94 while pressed
class Stp extends Button:
	var preview_state := ""
	var _txt := ""
	func _init(t: String, cb: Callable = Callable()) -> void:
		_txt = t; custom_minimum_size = Vector2(34, 34); size_flags_vertical = Control.SIZE_SHRINK_CENTER; size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if TBKit.phone_override == 1: custom_minimum_size = Vector2(32, 32)
		focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE; flat = true
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		add_theme_font_size_override("font_size", 1)
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]: add_theme_color_override(fc, Color.TRANSPARENT)
		text = t
		if cb.is_valid(): pressed.connect(cb)
	func _enter_tree() -> void:
		if TBKit.is_phone(self): custom_minimum_size = Vector2(32, 32)                  # `.phone .stp{width:32px;height:32px}`
	func _has_point(p: Vector2) -> bool:
		var grow: float = maxf((float(TBKit.touch()) - 34.0) * 0.5, 0.0)
		return Rect2(-grow, -grow, size.x + 2.0 * grow, size.y + 2.0 * grow).has_point(p)
	func _draw() -> void:
		var ci := get_canvas_item()
		var mode := get_draw_mode()
		if preview_state == "hover": mode = BaseButton.DRAW_HOVER
		elif preview_state == "pressed": mode = BaseButton.DRAW_PRESSED
		var hot: bool = (mode != BaseButton.DRAW_NORMAL and mode != BaseButton.DRAW_DISABLED)
		var ht: float = (1.0 if hot else 0.0) if preview_state != "" else TBLife.follow(self, "hot", hot)
		var prs: bool = mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED
		var c := size * 0.5
		if prs: RenderingServer.canvas_item_add_set_transform(ci, Transform2D(Vector2(0.94, 0), Vector2(0, 0.94), c * 0.06))
		var off: bool = disabled
		var ring: Color = TBTokens.c("rule").lerp(TBTokens.c("brass_lt"), ht)
		TBBz.round_btn(ci, c, minf(size.x, size.y), TBBz.dim(ring, 0.3, 0.4) if off else ring, ht)
		var f: Font = TBKit.alegreya(700)
		var z: float = TBKit.fsf(19.0 * minf(size.x, size.y) / 34.0)
		var ink: Color = TBTokens.BZ_WHITE if hot else TBTokens.P_BONE
		if TBTokens.is_hc(): ink = TBTokens.c("ink_0")
		if off: ink = TBBz.dim(ink, 0.3, 0.4)
		var ib: Rect2 = TBKit.ink_box(f, int(round(z)), _txt)                         # the sign itself, not its line box, sits in the middle of the ring
		TBBz.text(ci, f, c - (ib.position + ib.size * 0.5) + Vector2(0.0, 0.0), _txt, z, ink)
		TBBz.unshift(ci)
		if (has_focus() and TBFrame.kbd_nav) or preview_state == "focus": TBBz.ring_stroke(ci, c, 17.0 + 4.0, 2.0, TBTokens.c("brass_lt") if not TBTokens.is_hc() else TBTokens.c("ink_0"))

## the demo's slider block (`.srow`): ring icon 38, caption (Cinzel 12.5) over an italic effect line, the figure in Alegreya 25; below: [-] slider [+]
class SRow extends MarginContainer:
	signal changed(v: float)
	var slider: BzSlider
	var minus: Stp
	var plus: Stp
	var eff: TBBz.TLabel
	var val: TBBz.TLabel
	var cap_l: TBBz.TLabel
	var ring: TBKit.RingIcon
	var _ph := false
	func _apply(ph: bool) -> void:
		_ph = ph
		ring.custom_minimum_size = Vector2(32, 32) if ph else Vector2(38, 38); ring.icon_px = 16.0 if ph else 19.0; ring.queue_redraw()
		cap_l.px = 11.5 if ph else 12.5; cap_l.refit()
		eff.px = 13.0 if ph else 15.0; eff.refit()
		val.px = 20.0 if ph else 25.0; val.refit()
	func _enter_tree() -> void:
		var ph: bool = TBKit.is_phone(self)
		if ph != _ph and ring != null: _apply(ph)
	var _fmt := Callable()
	var _eff := Callable()
	func _init(icon: String, caption: String, min_v: float, max_v: float, step_v: float, value: float, fmt: Callable = Callable(), effect: Callable = Callable(), zone_from: float = -1.0) -> void:
		_fmt = fmt; _eff = effect
		add_theme_constant_override("margin_top", 2); add_theme_constant_override("margin_bottom", 2)             # `.srow{padding:2px 0}`
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner := VBoxContainer.new(); inner.add_theme_constant_override("separation", 6)
		add_child(inner)
		var top := TBKit.hbox(10)
		ring = TBKit.ring_icon(icon, 38) as TBKit.RingIcon
		top.add_child(ring)
		var col := TBKit.vbox(0); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var cap := TBKit.title(caption, 12, TBTokens.c("ink_0"), 0.14, 0.0)
		cap_l = cap as TBBz.TLabel
		cap_l.px = 12.5; cap_l.refit(); cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cap.custom_minimum_size.x = 40
		col.add_child(cap)
		eff = TBBz.TLabel.new(TBKit.alegreya(400, true), 15.0, 0.0)
		eff.add_theme_color_override("font_color", TBKit.DIM); eff.size_flags_horizontal = Control.SIZE_EXPAND_FILL; eff.custom_minimum_size.x = 40
		eff.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(eff)
		top.add_child(col)
		val = TBBz.TLabel.new(TBKit.alegreya(700), 25.0, 0.0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; val.add_theme_color_override("font_color", TBTokens.c("ink_0"))
		val.custom_minimum_size.x = 56
		top.add_child(val)
		inner.add_child(top)
		var row := TBKit.hbox(8)
		minus = Stp.new("−", func(): _nudge(-step_v))
		plus = Stp.new("+", func(): _nudge(step_v))
		TBKit.a11y(minus, TBI18n.T("step_down", {"s": caption}), "button"); TBKit.a11y(plus, TBI18n.T("step_up", {"s": caption}), "button")
		slider = BzSlider.new(); slider.min_value = min_v; slider.max_value = max_v; slider.step = step_v; slider.value = value; slider.zone_from = zone_from
		TBKit.a11y(slider, caption, "slider")
		var sm := MarginContainer.new(); sm.size_flags_horizontal = Control.SIZE_EXPAND_FILL                       # the thumb at 100 keeps clear of the + plate (demo .slr margin)
		sm.add_theme_constant_override("margin_left", 14); sm.add_theme_constant_override("margin_right", 14)
		sm.add_child(slider)
		row.add_child(minus); row.add_child(sm); row.add_child(plus)
		inner.add_child(row)
		slider.value_changed.connect(func(v: float):
			_sync(v); changed.emit(v))
		_sync(value)
		if TBKit.phone_override == 1: _apply(true)
	func _text(v: float) -> String: return String(_fmt.call(v)) if _fmt.is_valid() else "%d%%" % int(round(v))
	func _sync(v: float) -> void:
		val.text = _text(v); eff.text = String(_eff.call(v)) if _eff.is_valid() else ""
		TBKit.a11y(slider, "%s %s" % [String(slider.get_meta("a11y", {}).get("name", "")).get_slice(" ", 0), _text(v)], "slider")
	func _nudge(d: float) -> void:
		slider.value = clampf(slider.value + d, slider.min_value, slider.max_value)
	func set_value(v: float) -> void:
		slider.set_value_no_signal(v); _sync(v); slider.queue_redraw()

# =====================================================================================================================================
## Wrapped text at the demo's exact size and line-height (Godot Labels only take integer sizes): `[b]..[/b]`, `[i]..[/i]` and `[color=#rrggbb]..[/color]` markup,
## CSS-like line boxes (line-height `lh` x size, baseline floored in the half-leading), greedy wrapping at the control's width.
## shrink_to: > 0 makes the control as wide as its text up to that width (a tooltip's max-width), else it takes whatever width it is given.
class Para extends Control:
	var markup := ""
	var px := 16.0
	var lh := 1.3                    # line-height multiplier (0 = the font's normal line)
	var col := Color.WHITE
	var face_n: Font
	var face_b: Font
	var face_i: Font
	var shrink_to := 0.0
	var align_c := false
	var _pieces: Array = []          # [{t, st, c}] parsed once
	var _lay_w := -1.0
	var _lines: Array = []
	func _init(m: String = "", size_px: float = 16.0, line_mult: float = 1.3, c: Color = Color.TRANSPARENT) -> void:
		px = size_px; lh = line_mult; col = c if c.a > 0.0 else TBKit.DIM
		face_n = TBKit.alegreya(400); face_b = TBKit.alegreya(700); face_i = TBKit.alegreya(400, true)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		set_markup(m)
	func set_markup(m: String) -> void:
		markup = m; _pieces = _parse(m); _lay_w = -1.0; _hw = -1.0; _hh = 0.0
		update_minimum_size(); queue_redraw()
	func _parse(m: String) -> Array:
		var out: Array = []
		var st := 0                  # bit 1 bold, 2 italic
		var colstack: Array = []
		var i := 0
		var cur := ""
		while i < m.length():
			if m[i] == "[":
				var j: int = m.find("]", i)
				if j > 0:
					var tag: String = m.substr(i + 1, j - i - 1)
					var hit := true
					match tag:
						"b": _flush(out, cur, st, colstack); cur = ""; st |= 1
						"/b": _flush(out, cur, st, colstack); cur = ""; st &= ~1
						"i": _flush(out, cur, st, colstack); cur = ""; st |= 2
						"/i": _flush(out, cur, st, colstack); cur = ""; st &= ~2
						"/color": _flush(out, cur, st, colstack); cur = ""; if not colstack.is_empty(): colstack.pop_back()
						_:
							if tag.begins_with("color="):
								_flush(out, cur, st, colstack); cur = ""; colstack.append(Color(tag.substr(6)))
							else: hit = false
					if hit: i = j + 1; continue
			cur += m[i]; i += 1
		_flush(out, cur, st, colstack)
		return out
	func _flush(out: Array, t: String, st: int, cs: Array) -> void:
		if t != "": out.append({"t": t, "st": st, "c": cs[cs.size() - 1] if not cs.is_empty() else Color.TRANSPARENT})
	func _sz() -> float: return TBKit.fsf(px)
	func _face(st: int) -> Font:
		if st & 1: return face_b
		if st & 2: return face_i
		return face_n
	func _lhu() -> float:
		var a: float = roundf(TBBz.ascent(face_n, _sz())); var d: float = roundf(TBBz.descent(face_n, _sz()))
		return lh * _sz() if lh > 0.0 else a + d
	## words = groups of pieces without whitespace between them
	func _words() -> Array:
		var words: Array = []
		var cur: Array = []
		for p in _pieces:
			var t: String = p["t"]
			var buf := ""
			for ch in t:
				if ch == " " or ch == "\n":
					if buf != "": cur.append({"t": buf, "st": p["st"], "c": p["c"]}); buf = ""
					if not cur.is_empty(): words.append({"p": cur, "nl": false}); cur = []
					if ch == "\n": words.append({"p": [], "nl": true})
				else: buf += ch
			if buf != "": cur.append({"t": buf, "st": p["st"], "c": p["c"]})
		if not cur.is_empty(): words.append({"p": cur, "nl": false})
		return words
	func _wlen(w: Dictionary) -> float:
		var x := 0.0
		for p in w["p"]: x += TBBz.tw(_face(int(p["st"])), String(p["t"]), _sz())
		return x
	func natural_w() -> float:
		var x := 0.0
		var sp: float = TBBz.tw(face_n, " ", _sz())
		var first := true
		for w in _words():
			if bool(w["nl"]): continue
			x += (0.0 if first else sp) + _wlen(w); first = false
		return x
	func _layout(width: float) -> void:
		if is_equal_approx(width, _lay_w): return
		_lay_w = width
		_lines = []
		var line: Array = []
		var x := 0.0
		var sp: float = TBBz.tw(face_n, " ", _sz())
		for w in _words():
			if bool(w["nl"]):
				_lines.append({"w": line, "x1": x}); _tail(sp, width); line = []; x = 0.0; continue
			var ww: float = _wlen(w)
			var need: float = ww + (sp if not line.is_empty() else 0.0)
			if not line.is_empty() and x + need > width + 0.01:
				_lines.append({"w": line, "x1": x, "soft": true}); line = []; x = 0.0; need = ww
			var px0: float = x + (sp if not line.is_empty() else 0.0)
			line.append({"w": w, "x": px0})
			x = px0 + ww
		if not line.is_empty(): _lines.append({"w": line, "x1": x}); _tail(sp, width)
	## no widow: the last line of a paragraph holds three words at the least (it takes them from the soft-wrapped line above)
	func _tail(sp: float, width: float) -> void:
		var n: int = _lines.size()
		if n < 2 or not bool((_lines[n - 2] as Dictionary).get("soft", false)): return
		var last: Array = []; var prev: Array = []
		for e in (_lines[n - 1]["w"] as Array): last.append(e["w"])
		for e in (_lines[n - 2]["w"] as Array): prev.append(e["w"])
		var wide := func(ws: Array) -> float:
			var t := 0.0
			for q in ws: t += _wlen(q)
			return t + sp * float(maxi(ws.size() - 1, 0))
		var res: Array = TBTypo.pull_tail([prev, last], wide, width)
		_lines[n - 2] = _pack(res[0], sp, true); _lines[n - 1] = _pack(res[1], sp, false)
	func _pack(ws: Array, sp: float, soft: bool) -> Dictionary:
		var out: Array = []
		var x := 0.0
		for q in ws:
			var px0: float = x + (sp if not out.is_empty() else 0.0)
			out.append({"w": q, "x": px0}); x = px0 + _wlen(q)
		var d := {"w": out, "x1": x}
		if soft: d["soft"] = true
		return d
	var _hw := -1.0                   # the width and height this paragraph last asked for
	var _hh := 0.0
	func _get_minimum_size() -> Vector2:
		var w: float = size.x if size.x > 1.0 else (minf(natural_w(), shrink_to) if shrink_to > 0.0 else maxf(natural_w(), 1.0))
		if shrink_to > 0.0: w = minf(natural_w(), shrink_to)
		_layout(maxf(w, 20.0))
		var h: float = _lhu() * maxf(_lines.size(), 1)
		# a scroll bar that appears takes ~8 units of width, the text then needs fewer lines, the bar goes, the width returns, the lines return ...: within that jitter the height never shrinks
		var near: bool = _hw > 0.0 and absf(w - _hw) <= 14.0
		if near and h < _hh: h = _hh
		_hw = w; _hh = h
		return Vector2(w if shrink_to > 0.0 else 0.0, h)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			if not is_equal_approx(size.x, _lay_w): _lay_w = -1.0; update_minimum_size()
	func _draw() -> void:
		_layout(maxf(size.x, 20.0))
		var ci := get_canvas_item()
		var z: float = _sz()
		var L: float = _lhu()
		var a: float = roundf(TBBz.ascent(face_n, z)); var d: float = roundf(TBBz.descent(face_n, z))
		for i in _lines.size():
			var ln: Dictionary = _lines[i]
			var bl: float = roundf(i * L + floorf(a + (L - (a + d)) * 0.5))
			var off := 0.0
			if align_c: off = (size.x - float(ln["x1"])) * 0.5
			for it in ln["w"]:
				var x: float = float(it["x"]) + off
				for p in it["w"]["p"]:
					var f: Font = _face(int(p["st"]))
					var c: Color = p["c"] if Color(p["c"]).a > 0.0 else col
					TBBz.text(ci, f, Vector2(x, bl), String(p["t"]), z, c)
					x += TBBz.tw(f, String(p["t"]), z)

# =====================================================================================================================================
## the demo's dossier ledger `F()`: caption (Alegreya 400 16 dim) ........ figure (Alegreya 700 17), padding 4 0, a 1 unit dotted rule under every row.
## rows: [[caption, figure], [caption, figure, "pos" | "neg"], ...]
class Ledger extends Control:
	var rows: Array = []
	func _init(r: Array) -> void:
		rows = r; mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = _msize()
	func _lf() -> Font: return TBKit.alegreya(400)
	func _vf() -> Font: return TBKit.alegreya(700)
	func _asc() -> float: return maxf(roundf(TBBz.ascent(_lf(), TBKit.fsf(16.0))), roundf(TBBz.ascent(_vf(), TBKit.fsf(17.0))))
	func _desc() -> float: return maxf(roundf(TBBz.descent(_lf(), TBKit.fsf(16.0))), roundf(TBBz.descent(_vf(), TBKit.fsf(17.0))))
	func _rh() -> float: return 8.0 + _asc() + _desc() + 1.0
	func _msize() -> Vector2:
		var w := 0.0
		for r in rows: w = maxf(w, TBBz.tw(_lf(), String(r[0]), TBKit.fsf(16.0)) + 24.0 + TBBz.tw(_vf(), String(r[1]), TBKit.fsf(17.0)))
		return Vector2(minf(w, 260.0), _rh() * rows.size())          # a row too wide for its window is set a little smaller (see _draw), it never widens the window
	func _draw() -> void:
		var ci := get_canvas_item()
		var rh: float = _rh()
		var dots: Color = TBTokens.BZ_WELL_LINE if not TBTokens.is_hc() else TBTokens.c("ink_1")
		for i in rows.size():
			var r: Array = rows[i]
			var y: float = i * rh
			var bl: float = y + 4.0 + _asc()
			var k: float = 1.0                                              # both texts at a common scale when the row is wider than the window
			var lw0: float = TBBz.tw(_lf(), String(r[0]), TBKit.fsf(16.0)); var vw0: float = TBBz.tw(_vf(), String(r[1]), TBKit.fsf(17.0))
			if lw0 + 14.0 + vw0 > size.x and size.x > 20.0: k = clampf((size.x - 14.0) / (lw0 + vw0), 0.7, 1.0)
			TBBz.text(ci, _lf(), Vector2(0, bl), String(r[0]), TBKit.fsf(16.0) * k, TBTokens.c("ink_1"))
			var vc: Color = TBTokens.c("ink_0")
			if r.size() > 2:
				if String(r[2]) == "pos": vc = TBTokens.c("pos")
				elif String(r[2]) == "neg": vc = TBTokens.BZ_NEG_SOFT
			var vw: float = TBBz.tw(_vf(), String(r[1]), TBKit.fsf(17.0) * k)
			TBBz.text(ci, _vf(), Vector2(size.x - vw, bl), String(r[1]), TBKit.fsf(17.0) * k, vc)
			var x := 0.0
			while x < size.x:
				draw_rect(Rect2(x, y + rh - 1.0, 1, 1), dots)
				x += 2.0
