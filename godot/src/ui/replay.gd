## The campaign replay (Annals > Watch the campaign, and the result screen): the real map runs through every turn of the story, over a chart of who held how much.
## The map shows a throwaway copy of the game with the borders of the turn in view; the running game is not touched. The camera stays the player's. Nothing draws while it is paused.
class_name TBReplay
extends Control

const K = preload("res://src/ui/ui_kit.gd")
const POWERS := 6                         # bands of the chart: the player and the five nations that held most land over the whole story
const STORY_S := 45.0                     # a long story is shown in about this many seconds at speed 1
static var T: Callable = TBI18n.T
static var opener: Callable = Callable()  # set by main: (on_close: Callable); the Annals and the result screen call it

static func available(g: TBGame) -> bool: return opener.is_valid() and g != null and g.hist.size() >= 1

var g: TBGame                             # the running game (read only)
var ghost: TBGame
var map: TBMapView
var fr: Dictionary
var at := 0
var playing := false
var speed := 1.0
var powers: Array = []                    # [{n, col}]
var marks: Array = []                     # [[frame, text, tone]]: the turning points on the chart
var _lines := {}                          # frame -> what happened then
var _renames := false
var _acc := 0.0
var _plate: PanelContainer
var _year: Label
var _turn: Label
var _play: Button
var _legend: HFlowContainer
var _keys: Array = []
var _chart: Chart
var _line: Label

func _init(game: TBGame, view: TBMapView) -> void:
	g = game; map = view
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE                      # the map under it still turns and zooms
	fr = TBHistory.frames(g)
	var d := TBSave.to_dict(g)
	for k in d:
		if typeof(d[k]) >= TYPE_PACKED_BYTE_ARRAY: d[k] = d[k].duplicate()      # packed arrays are shared by reference: the copy must own its own
	ghost = TBSave.from_dict(g.world, d)
	if ghost == null: return
	ghost.rel.fill(0)                                               # today's wars and pacts say nothing about the past
	for e in g.log: if String(e.get("kind", "")) == "formed": _renames = true
	_pick_powers(); _read_log()

func ok() -> bool: return ghost != null

func _pick_powers() -> void:
	var sum := PackedInt64Array(); sum.resize(g.N1)
	for c in fr["n"]:
		for n in range(1, g.N1): sum[n] += c[n]
	var order: Array = []
	for n in range(1, g.N1):
		if n != g.human_id and n != g.rebel and sum[n] > 0: order.append(n)
	order.sort_custom(func(a: int, b: int) -> bool: return sum[a] > sum[b] if sum[a] != sum[b] else a < b)
	if g.human_id > 0: order.push_front(g.human_id)
	var used := {}
	for n in order.slice(0, POWERS):
		var c := Color.hex((map.lenses.nat_rgb[n] << 8) | 0xFF); c = Color.from_hsv(c.h, minf(c.s * 1.1, 1.0), minf(c.v * 1.4, 1.0))      # the colour the nation has on the map ...
		var k := c.to_rgba32()
		while used.has(k): c = c.lightened(0.28); k = c.to_rgba32()       # ... a step lighter where two of them share one
		used[k] = true
		powers.append({"n": n, "col": c})

## which entry of a turn is worth telling: the higher the better, 0 = not told
func _weight(e: Dictionary) -> int:
	var mine: bool = TBChron.involves(e, g.human_id)
	match String(e.get("kind", "")):
		"formed": return 9 if mine else 6
		"eliminated": return 9 if mine else 5
		"war": return 8 if mine else 3
		"vassal", "union", "independence", "ceded": return 7 if mine else 2
		"annexed", "peace": return 6 if mine else 1
		"coalition": return 5 if mine else 2
		"ally", "inst_born", "ruler", "era", "reform": return 3 if mine else 1
	return 0

## between two events of a kind the one between greater states is told: 0 to 0.9 by the land of the smaller party
func _size_of(e: Dictionary) -> float:
	var a: int = int(e.get("a", 0)); var b: int = int(e.get("b", 0))
	var cnt: PackedInt32Array = fr["n"][0]
	var la: int = cnt[a] if a > 0 and a < cnt.size() else 0
	var lb: int = cnt[b] if b > 0 and b < cnt.size() else la
	return minf(0.9, sqrt(float(mini(la, lb))) * 0.08)

func _read_log() -> void:
	var by_turn := {}
	for i in (fr["t"] as PackedInt32Array).size(): by_turn[int(fr["t"][i])] = i
	var best := {}
	for e in g.log:
		var w: float = _weight(e)
		if w < 1.0: continue
		w += _size_of(e)
		var f: int = by_turn.get(int(e.get("turn", -1)), -1)
		if f < 0: continue
		if best.has(f) and float(best[f][0]) >= w: continue
		var tx := TBChron.text(g, e)
		if tx != "": best[f] = [w, tx, String(e["kind"])]
	for f in best:
		_lines[f] = best[f][1]
		if float(best[f][0]) >= 6.0: marks.append([f, best[f][1], best[f][2] in ["war", "ceded", "independence"]])
	marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])

func _ready() -> void:
	if ghost == null: return
	_build()
	resized.connect(_fit)
	var idx: PackedInt32Array = map.lenses._dk_idx.duplicate()
	_put(0)
	map.setup(ghost)
	map.lenses._dk_idx = idx; map.labels.quiet = true               # every nation keeps the colour it has in the game; no army counters
	map.repaint_all()
	_fit()
	set_process(false)
	play.call_deferred()

func _build() -> void:
	_plate = PanelContainer.new(); _plate.mouse_filter = Control.MOUSE_FILTER_STOP
	_plate.add_theme_stylebox_override("panel", TBBz.plate_box(12.0))
	add_child(_plate)
	var m := MarginContainer.new()
	for side in ["left", "right"]: m.add_theme_constant_override("margin_" + side, 18)
	m.add_theme_constant_override("margin_top", 12); m.add_theme_constant_override("margin_bottom", 12)
	_plate.add_child(m)
	var v := K.vbox(8); m.add_child(v)
	var top := HFlowContainer.new(); top.add_theme_constant_override("h_separation", 14); top.add_theme_constant_override("v_separation", 6); v.add_child(top)
	_play = K.button(T.call("rp_play"), toggle, true); _play.custom_minimum_size.x = 104.0; _play.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(_play)
	_year = K.title("", 28, TBTokens.c("cream")); _year.custom_minimum_size.x = 104.0; _year.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(_year)
	_turn = K.label("", 13, K.DIM); _turn.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(_turn)
	var sp := K.segmented([["1", "1×"], ["2", "2×"], ["4", "4×"]], "1", func(id: String): speed = float(id), true)
	sp.custom_minimum_size.x = 200.0; sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER; sp.tooltip_text = T.call("rp_speed"); top.add_child(sp)
	_speed = sp
	var x := K.button(T.call("rp_close"), func(): closed_by_player.emit(), false); _close = x; x.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(x)
	_legend = HFlowContainer.new(); _legend.add_theme_constant_override("h_separation", 18); _legend.add_theme_constant_override("v_separation", 2); v.add_child(_legend)
	for p in powers:
		var key := LegendKey.new(p["col"], g.dname(int(p["n"])), int(p["n"]) == g.human_id)
		_legend.add_child(key); _keys.append(key)
	_chart = Chart.new(self); v.add_child(_chart)
	_line = K.label("", 14, TBTokens.c("cream")); _line.clip_text = true; _line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; _line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_line)

var _speed: Control
var _close: Button
signal closed_by_player

func _fit() -> void:
	if _plate == null: return
	var w := minf(1080.0, size.x - 24.0)
	var tall := size.x < 640.0                                       # an upright phone: the counts move into the chart's press-and-hold note, the plate stays under a third of the screen
	_legend.visible = not tall; _turn.visible = not tall
	_speed.custom_minimum_size.x = 150.0 if tall else 200.0; _close.text = T.call("close") if tall else T.call("rp_close")
	_line.custom_minimum_size = Vector2(maxf(120.0, w - 60.0), 40.0) if tall else Vector2.ZERO; _line.max_lines_visible = 2 if tall else -1
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if tall else TextServer.AUTOWRAP_OFF; _line.clip_text = not tall
	_line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if tall else TextServer.OVERRUN_TRIM_ELLIPSIS
	_chart.custom_minimum_size.y = 84.0 if size.y < 620.0 else 138.0
	_plate.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)            # grows upward from the bottom edge as its rows wrap
	_plate.grow_horizontal = Control.GROW_DIRECTION_BOTH; _plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_plate.offset_left = -w * 0.5; _plate.offset_right = w * 0.5; _plate.offset_top = -14.0; _plate.offset_bottom = -14.0

func count() -> int: return (fr["t"] as PackedInt32Array).size()

## put the borders of frame i into the ghost; returns the provinces that changed
func _put(i: int) -> PackedInt32Array:
	var st: PackedInt32Array = fr["s"][i]
	var ch := PackedInt32Array()
	for p in g.P:
		var c: int = st[p]
		var o: int = c % TBHistory.OCC; var q: int = c / TBHistory.OCC
		if ghost.owner[p] != o or ghost.occupier[p] != q:
			ghost.owner[p] = o; ghost.occupier[p] = q; ch.append(p)
	ghost.own_dirty = true
	ghost.turn = int(fr["t"][i]); ghost.year = int(fr["y"][i])
	var cnt: PackedInt32Array = fr["n"][i]
	for n in range(1, g.N1):
		ghost.alive[n] = 1 if cnt[n] > 0 else 0
		var cp: int = g.capital_of[n]
		ghost.capital_of[n] = cp if cp >= 0 and st[cp] % TBHistory.OCC == n else -1
	if _renames: ghost.nat_name = TBHistory.names_at(g, ghost.turn)
	return ch

func seek(i: int) -> void:
	i = clampi(i, 0, count() - 1)
	var ch := _put(i)
	at = i
	if not ch.is_empty(): map.repaint(ch)
	_show()

func _show() -> void:
	var y: int = fr["y"][at]
	_year.text = TBChron.year_text(y)
	_turn.text = T.call("rp_turn", {"n": int(fr["t"][at])})
	var cnt: PackedInt32Array = fr["n"][at]
	for i in powers.size():
		(_keys[i] as LegendKey).put(g.dname(int(powers[i]["n"])) if not _renames else TBI18n.nation(ghost.nat_name[int(powers[i]["n"])]), cnt[int(powers[i]["n"])])
	var f := at                                                    # the last thing that happened stays until the next one
	while f > 0 and not _lines.has(f): f -= 1
	_line.text = "%s: %s" % [TBChron.date(g, int(fr["t"][f])), _lines[f]] if _lines.has(f) else T.call("rp_begins", {"a": g.dname(g.human_id)})
	_chart.queue_redraw()

func play() -> void:
	if at >= count() - 1: seek(0)
	else: _show()
	playing = true; _acc = 0.0; set_process(true); _play.text = T.call("rp_pause")
func pause() -> void:
	playing = false; set_process(false); _play.text = T.call("rp_play") if at < count() - 1 else T.call("rp_again")
func toggle() -> void:
	if playing: pause()
	else: play()

func step_s() -> float: return clampf(STORY_S / float(maxi(count(), 1)), 0.15, 0.9) / speed

func _process(delta: float) -> void:
	_acc += delta
	if _acc < step_s(): return
	_acc = 0.0
	if at >= count() - 1: pause(); return
	seek(at + 1)
	if at >= count() - 1: pause()

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not (e as InputEventKey).pressed: return
	var used := true
	match (e as InputEventKey).keycode:
		KEY_SPACE: if not e.is_echo(): toggle()
		KEY_LEFT: pause(); seek(at - 1)
		KEY_RIGHT: pause(); seek(at + 1)
		KEY_HOME: pause(); seek(0)
		KEY_END: seek(count() - 1); pause()
		_: used = false
	if used: get_viewport().set_input_as_handled()

## one entry of the legend: the band's colour, the nation, the provinces it holds at the turn in view
class LegendKey extends HBoxContainer:
	var col: Color
	var _n: Label
	var _v: Label
	func _init(c: Color, nm: String, me: bool) -> void:
		col = c; add_theme_constant_override("separation", 7); mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sw := Control.new(); sw.custom_minimum_size = Vector2(11, 11); sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sw.draw.connect(func(): sw.draw_rect(Rect2(0, 0, 11, 11), col)); add_child(sw)
		_n = K.label(nm, 13, TBTokens.c("cream") if me else TBTokens.c("ink_1")); add_child(_n)
		_v = K.num("0", 13, TBTokens.c("cream")); add_child(_v)
	func put(nm: String, n: int) -> void:
		_n.text = nm; _v.text = str(n); modulate.a = 1.0 if n > 0 else 0.45

## land held by the leading powers, stacked, turn by turn; also the scrubber: press or drag anywhere on it
class Chart extends Control:
	const AXIS := 18.0
	const TOP := 12.0
	var r: TBReplay
	var peak := 1
	var hover := -1
	var _drag := false
	func _init(owner_: TBReplay) -> void:
		r = owner_; custom_minimum_size = Vector2(0, 96); size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; focus_mode = Control.FOCUS_NONE
		for c in r.fr["n"]:
			var s := 0
			for p in r.powers: s += c[int(p["n"])]
			peak = maxi(peak, s)
		mouse_exited.connect(func(): hover = -1; tooltip_text = ""; queue_redraw())
		TBKit.a11y(self, r.T.call("rp_chart"), "slider")
	func plot() -> Rect2: return Rect2(0.0, TOP, size.x, maxf(10.0, size.y - AXIS - TOP))
	func x_of(i: int) -> float: return plot().size.x * float(i) / float(maxi(r.count() - 1, 1))
	func frame_at(x: float) -> int: return clampi(roundi(x / maxf(plot().size.x, 1.0) * float(r.count() - 1)), 0, r.count() - 1)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			if e.pressed: r.pause(); r.seek(frame_at(e.position.x)); r.pause()
			accept_event()
		elif e is InputEventMouseMotion:
			var f := frame_at(e.position.x)
			if _drag:
				if f != r.at: r.seek(f); r.pause()
			if f != hover:
				hover = f; tooltip_text = _tip(f); queue_redraw()
	func _tip(f: int) -> String:
		var y: int = r.fr["y"][f]
		var out := PackedStringArray(["%d BC" % -y if y < 0 else str(y)])
		for p in r.powers: out.append("%s: %d" % [r.g.dname(int(p["n"])), r.fr["n"][f][int(p["n"])]])
		for m in r.marks:
			if int(m[0]) == f: out.append(String(m[1]))
		return "\n".join(out)
	func _draw() -> void:
		var b := plot(); var n := r.count()
		if b.size.x < 20.0: return
		var step: int = maxi(1, n / 260)                              # never more points than the eye can part
		var idx: Array = range(0, n, step)
		if int(idx[idx.size() - 1]) != n - 1: idx.append(n - 1)
		if idx.size() == 1: idx.append(0)
		var base := PackedFloat32Array(); base.resize(idx.size())
		for p in r.powers:
			var up := PackedVector2Array(); var down := PackedVector2Array(); var widest := 0.0; var at_i := 0
			for k in idx.size():
				var h: float = float(r.fr["n"][idx[k]][int(p["n"])]) / float(peak) * b.size.y
				var x: float = x_of(idx[k]) if n > 1 else b.size.x * float(k)
				var y0: float = b.end.y - base[k]
				up.append(Vector2(x, y0 - maxf(h - 1.5, 0.0))); down.append(Vector2(x, y0))       # the 1.5 px left out is the gap between two bands
				base[k] += h
				if h > widest and x > b.size.x * 0.08 and x < b.size.x * 0.85: widest = h; at_i = k
			for k in idx.size() - 1:                                   # one quad per step: a band may close to nothing and open again
				var q := PackedVector2Array([up[k], up[k + 1], down[k + 1], down[k]])
				if q[3].y - q[0].y < 0.3 and q[2].y - q[1].y < 0.3: continue
				if q[3].y - q[0].y < 0.3: q = PackedVector2Array([up[k + 1], down[k + 1], down[k]])
				elif q[2].y - q[1].y < 0.3: q = PackedVector2Array([up[k], down[k + 1], down[k]])
				draw_colored_polygon(q, p["col"])
			if widest > 17.0:                                          # the name inside the band where it is thickest, if it fits
				var f: Font = K.body_b(); var fs := K.fs(12); var nm: String = r.g.dname(int(p["n"]))
				var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				if w < b.size.x * 0.3:
					var c := Vector2(up[at_i].x, (up[at_i].y + down[at_i].y) * 0.5)
					var ink: Color = TBTokens.c("bar_0") if (p["col"] as Color).get_luminance() > 0.45 else TBTokens.c("cream")
					draw_string(f, Vector2(clampf(c.x - w * 0.5, 4.0, b.size.x - w - 4.0), c.y + fs * 0.34), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
		var px := x_of(r.at) if n > 1 else 0.0
		draw_rect(Rect2(px, b.position.y, b.size.x - px, b.size.y), TBTokens.with_a(TBTokens.BZ_PLATE_BOT, 0.62))       # what is still to come
		draw_line(Vector2(0, b.end.y + 0.5), Vector2(b.size.x, b.end.y + 0.5), TBTokens.c("rule"), 1.0)
		var f2 := K.mono(); var s2 := K.fs(12); var last := -999.0; var shown := ""
		var ticks: int = clampi(int(b.size.x / 130.0), 2, 8)
		for i in ticks + 1:
			var fi: int = roundi(float(n - 1) * float(i) / float(ticks))
			var yy: int = r.fr["y"][fi]; var lab := TBChron.year_text(yy)
			var lw := f2.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, s2).x
			var lx := clampf(x_of(fi) - lw * 0.5, 0.0, b.size.x - lw)
			if lx < last + 14.0 or lab == shown: continue                    # a short story has several turns in one year
			last = lx + lw; shown = lab
			draw_string(f2, Vector2(lx, size.y - 3.0), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, s2, K.DIM)
		for m in r.marks:
			TBBezel.diamond(self, Vector2(clampf(x_of(int(m[0])), 4.0, b.size.x - 4.0), 5.0), 5.5, TBTokens.BZ_BAD if m[2] else TBTokens.BZ_BRASS)
		if hover >= 0 and hover != r.at: draw_line(Vector2(x_of(hover), b.position.y), Vector2(x_of(hover), b.end.y), TBTokens.with_a(TBTokens.c("cream"), 0.35), 1.0)
		draw_line(Vector2(px, 0.0), Vector2(px, b.end.y), TBTokens.c("cream"), 2.0)
		draw_circle(Vector2(clampf(px, 5.0, b.size.x - 5.0), b.end.y), 5.0, TBTokens.c("cream"))
