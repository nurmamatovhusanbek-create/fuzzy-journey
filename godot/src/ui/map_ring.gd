## The command ring (Bezel): the selected province's verbs as brass medallions on a graduated ring around it, the army in the middle.
## It mirrors the inspector's verb list (same ids, same costs, same hotkeys): a press runs the panel's own verb. Pure view over TBProvincePanel.
class_name TBMapRing
extends Control

signal pressed(idx: int)
signal hovered(idx: int)
signal dossier_requested(p: int)
signal nation_requested(n: int)

const K = preload("res://src/ui/ui_kit.gd")
const P = preload("res://src/ui/hud_parts.gd")

var map: TBMapView
var g: TBGame
var avoid_fn: Callable = Callable()              # () -> Array of global Rect2 the ring keeps clear of (inspector, rail, bar)
var subject := -1
var verbs: Array = []                            # [{id, glyph, label, can, why, primary, danger, hot}]
var armed := false                               # false while an order is being previewed / confirmed: the ring steps aside
var sel := -1                                    # the selected province (a foreign one shows the nation ring and its tag card)
var tag: TBTagCard
var _tag_key := ""
var _tag_off := 118.0
var _hover := -1
var _tip: Control                                  # the verb tooltip (the demo's showTip: 220 ms after the pointer rests on a verb)
var _tip_wait := 0.0
var _t := 0.0
var _draw_key: Array = []
var _draw_ms := 0
var _c := Vector2.ZERO                           # ring centre, local
var _spots: Array = []                           # [{p: Vector2, r: float}] per verb, local

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

## the screen rectangle the ring and its labels fill (empty when no ring is up): what a picker that opens from it must keep clear of
func ring_rect() -> Rect2:
	if not visible or _c == Vector2.INF: return Rect2()
	var r: Vector2 = Vector2(_rect_off + 40.0, _rect_off + 40.0)
	return Rect2(get_global_position() + _c - r, r * 2.0)

## a province name on one line, or on two at the space that makes the wider line shortest; a line still too wide ends in an ellipsis
func _split_name(f: Font, nm: String, z: int, maxw: float) -> PackedStringArray:
	if P.tw(f, nm, z) <= maxw or not nm.contains(" "): return PackedStringArray([P.fit(f, nm, z, maxw)])
	var words: PackedStringArray = nm.split(" ")
	var best_a := nm; var best_b := ""; var best_w := INF
	for i in range(1, words.size()):
		var a: String = " ".join(words.slice(0, i)); var b: String = " ".join(words.slice(i))
		var wd: float = maxf(P.tw(f, a, z), P.tw(f, b, z))
		if wd < best_w: best_w = wd; best_a = a; best_b = b
	return PackedStringArray([P.fit(f, best_a, z, maxw), P.fit(f, best_b, z, maxw)])

## the ring with the verbs' names around it (global), for map names to keep out of; empty when no ring is up
func label_rect() -> Rect2:
	if not visible or _c == Vector2.INF or _is_armed() or _spots.is_empty(): return Rect2()
	var R: float = _radius()
	var l: float = maxf(R + 34.0, _lab_l) + 4.0
	var r: float = maxf(R + 34.0, _lab_r) + 4.0
	var v: float = R + 50.0
	return Rect2(get_global_position() + _c - Vector2(l, v), Vector2(l + r, v * 2.0))

func show_verbs(p: int, list: Array) -> void:
	var same: bool = p == subject and visible and _same_ids(list)         # a rebuild of the same ring (a hover, a refresh) must not replay the pop-in
	subject = p; verbs = list
	if not same: _t = 0.0
	visible = _want()
	_hover = -1
	set_process(p >= 0); queue_redraw()

func _tip_hide() -> void:
	if _tip != null and is_instance_valid(_tip): _tip.queue_free()
	_tip = null

## showTip(): centred under the verb, 10 units below its label (above it when that does not fit), kept 6 from the edges
func _tip_show(i: int) -> void:
	_tip_hide()
	if i < 0 or i >= _spots.size() or i >= verbs.size() or _is_armed(): return
	var v: Dictionary = verbs[i]
	var id: String = String(v["id"])
	var key := "vt_" + id.trim_prefix("cmd:")
	var body: String = TBI18n.T(key) if TBI18n.has_key(key) else ""
	var hot: String = String(TBProvincePanel.HOT.get(id, ""))
	var rows: Array = []                                                    # what the order needs, with its state; a refused order says why
	var cn: Dictionary = v["can"]
	if cn.has("needs"):
		for nd in cn["needs"]: rows.append([String(TBI18n.T(String(nd[1]), nd[2])), "✓" if bool(nd[0]) else "✕", "pos" if bool(nd[0]) else "neg"])
	elif not bool(cn["ok"]) and String(v.get("why", "")) != "":
		rows.append([String(v["why"]), "✕", "neg"])
	_tip = TBHudParts.tip_box(String(v.get("label", "")).split("  ")[0], body, 190.0 if rows.is_empty() else 300.0, rows, hot)
	_tip.z_index = 20
	add_child(_tip)
	var sz: Vector2 = _tip.get_combined_minimum_size()
	_tip.size = sz
	var sp: Dictionary = _spots[i]
	var c: Vector2 = sp["p"]; var r: float = float(sp["r"])
	var below: float = c.y + r + (16.0 if (size.y >= 560.0 and c.y > _c.y + 40.0) else 0.0) + 10.0        # only the bottom verb has its label under the medallion
	var y: float = below if below + sz.y <= size.y - 6.0 else c.y - r - sz.y - 10.0
	_tip.position = Vector2(clampf(c.x - sz.x * 0.5, 6.0, maxf(6.0, size.x - sz.x - 6.0)), maxf(4.0, y)).floor()

func _same_ids(list: Array) -> bool:
	if list.size() != verbs.size(): return false
	for i in list.size():
		if String(list[i]["id"]) != String(verbs[i]["id"]): return false
	return true

func clear() -> void:
	subject = -1; verbs = []; visible = false; set_process(false); _drop_tag()

## the selection (any province): foreign land shows the nation ring and tag card, own land the verb ring (its verbs arrive in show_verbs)
func set_selection(p: int) -> void:
	sel = p
	_tag_key = ""
	visible = _want()
	set_process(p >= 0 or subject >= 0); queue_redraw()
	if p < 0: _drop_tag()

func _nation_mode() -> bool:
	if g == null or sel < 0 or sel >= g.P or g.human_id <= 0: return false
	var o: int = g.owner[sel]
	return o != 0 and o != g.human_id and g.controller(sel) != g.human_id         # land you hold (occupied) gets the verb ring like your own

func _want() -> bool:
	if _nation_mode(): return false                                              # foreign land: no ring (its nation opens as the country plate); the ring is only where there is something to do
	return subject >= 0 and (not verbs.is_empty() or _is_armed())

func _drop_tag() -> void:
	if tag != null and is_instance_valid(tag): tag.queue_free()
	tag = null; _tag_key = ""


func _process(d: float) -> void:
	var want: bool = _want()                                                        # while an order is previewed the panel sends no verbs: the armed medallion stays
	if want != visible: visible = want; _t = 0.0
	_t += d
	if _tip_wait > 0.0:
		_tip_wait -= d
		if _tip_wait <= 0.0 and _hover >= 0: _tip_show(_hover)
	if _hover < 0 or not visible: _tip_hide()
	_sync_tag()
	# redrawn only when it can look different: the pop-in, a hover, the camera moving it, a changed order; the armed medallion's dots turn, at 15 frames a second
	var key: Array = [_anchor(), _hover, visible, size, armed, subject, sel, verbs.size(), has_focus(), TBKit.text_scale]
	var still: bool = key == _draw_key and _t > 0.8
	if still and _is_armed() and K.motion_ok() and Time.get_ticks_msec() - _draw_ms >= 66: still = false
	if not still:
		_draw_key = key; _draw_ms = Time.get_ticks_msec()
		queue_redraw()

## the demo's ring metrics (desktop stage: R 88; phone stage: rs .66, no verb labels)
func _rs() -> float: return 0.66 if size.y < 560.0 else 1.0
func _radius() -> float: return 92.0 * _rs()
## orders armed (a target is being chosen / previewed): the ring becomes the demo's instrument medallion
func _is_armed() -> bool: return armed or (map != null and map.labels != null and map.labels.order_committed())

## the province the ring is drawn at: the selection, or (armed medallion) the army that is ordered
func _subj() -> int:
	if _is_armed() and map != null and map.labels != null:
		var f: int = map.labels.order_from()
		if f >= 0: return f
	return subject if subject >= 0 else sel

## where the province sits on screen (ring-local coordinates), or Vector2.INF when it is on the far side of the globe
func _anchor() -> Vector2:
	var sj: int = _subj()
	if g == null or map == null or sj < 0 or sj >= g.P: return Vector2.INF
	var pr: Vector3 = map.project(g.world.vlon[sj], g.world.vlat[sj])
	if pr.z <= 0.05: return Vector2.INF
	return Vector2(pr.x, pr.y) + map.global_position - global_position

## the tag card: built when the selection or its numbers change, shown beside the ring (never while an order is armed)
func _sync_tag() -> void:
	if g == null or not visible or _is_armed() or sel < 0 or sel >= g.P:
		if tag != null: tag.visible = false
		return
	var key: String
	if _nation_mode(): key = "n%d:%d" % [g.owner[sel], g.turn]
	else: key = "p%d:%d:%d:%d" % [sel, g.stab[sel], g.happy[sel], g.pop[sel]]
	if key == _tag_key and tag != null and is_instance_valid(tag): tag.visible = _c != Vector2.INF; return
	_drop_tag(); _tag_key = key
	var me: int = g.human_id
	var o: int = g.owner[sel]
	if _nation_mode():
		var army := 0
		for q in g.P:
			if g.controller(q) == o: army += g.army[q]
		var op: int = TBNationsScreen.opinion(g, me, o)
		var ruler := ""
		if g.r_name[o] != "": ruler = "%s %s" % [TBI18n.T(TBRulers.title_key(g, o)), TBRulers.display_name(g, o)]
		tag = TBTagCard.new().build_nation({"state": TBNationsScreen.rel_text(g, me, o, op), "name": g.dname(o), "ruler": ruler,
			"army": K.fmt(float(army)), "rel": ("+%d" % op) if op > 0 else str(op), "rel_col": TBNationsScreen.rel_color(op)})
		tag.link_pressed.connect(func(): nation_requested.emit(o))
	else:                                                              # no floating province card: the ring's centre opens the dossier
		if tag != null: tag.visible = false
		return
	tag.size = tag.get_combined_minimum_size(); tag.z_index = 5
	add_child(tag)

func _place_tag(off: float, rect_off: float = -1.0) -> void:
	if tag == null or not is_instance_valid(tag):
		return
	if _c == Vector2.INF:
		tag.visible = false
		return
	tag.visible = true
	tag.size = tag.get_combined_minimum_size()
	var w: float = tag.size.x
	var h: float = tag.size.y
	var x: float = _c.x + off + 34.0
	var flip: bool = x + w > size.x - 28.0
	if flip: x = _c.x - off - 34.0 - w
	var y: float = clampf(_c.y - h * 0.45, 150.0, maxf(150.0, size.y - h - 110.0))
	tag.position = Vector2(x, y).floor()
	_tag_off = off; _tag_flip = flip
	_rect_off = rect_off if rect_off >= 0.0 else off

var _tag_flip := false
var _lab_l := 0.0                         # how far the verbs' names reach left / right of the centre (map names keep out of this)
var _lab_r := 0.0
var _rect_off := 118.0                    # the ring's own reach (what pickers keep clear of): not the card's offset, which also makes room for the verbs' names
func _draw_connector() -> void:
	if tag == null or not is_instance_valid(tag) or not tag.visible or _c == Vector2.INF: return
	var y: float = _c.y
	if _tag_flip: draw_line(Vector2(tag.position.x, y), Vector2(_c.x - _tag_off - 4.0, y), TBTokens.BZ_BRASS, 1.2)
	else: draw_line(Vector2(_c.x + _tag_off + 4.0, y), Vector2(tag.position.x, y), TBTokens.BZ_BRASS, 1.2)

func _layout() -> void:
	_spots.clear()
	var a: Vector2 = _anchor()
	if a == Vector2.INF: _c = Vector2.INF; return
	var R: float = _radius()
	var n: int = verbs.size()
	var reach: float = R + 60.0
	if a.x < -40.0 or a.y < -40.0 or a.x > size.x + 40.0 or a.y > size.y + 40.0:          # the province is not on screen: no ring for it
		_c = Vector2.INF; return
	var c: Vector2 = a
	# keep the whole ring and the words around it on screen: below the top bar, above the bottom row, clear of the turn dial, the minimap and the rail
	var lx: float = maxf(reach, _lab_l + 10.0); var rx: float = maxf(reach, _lab_r + 10.0)          # the verbs' names reach further than the ring (from the last draw)
	var xlo: float = lx; var xhi: float = size.x - rx
	if xhi < xlo: xlo = size.x * 0.5; xhi = xlo
	var ylo: float = minf(reach + 70.0, size.y * 0.5); var yhi: float = maxf(ylo, size.y - reach - 20.0)
	c.x = clampf(c.x, xlo, xhi); c.y = clampf(c.y, ylo, yhi)
	if avoid_fn.is_valid():
		var rects: Array = []
		for r in avoid_fn.call():
			var rc := Rect2((r as Rect2).position - global_position, (r as Rect2).size)
			if rc.size.x <= 0.0 or rc.size.y <= 0.0 or rc.get_center().y < 150.0 and rc.size.y < 140.0: continue          # the top bar's chips are passed under, as before
			rects.append(rc)
		for pass_i in 4:
			var moved := false
			for rc2 in rects:
				var box := Rect2(c - Vector2(lx, reach), Vector2(lx + rx, reach * 2.0))
				if not box.intersects(rc2): continue
				var cands: Array = [Vector2(rc2.position.x - rx - 4.0, c.y), Vector2(rc2.end.x + lx + 4.0, c.y), Vector2(c.x, rc2.position.y - reach - 4.0), Vector2(c.x, rc2.end.y + reach + 4.0)]
				var best := Vector2.INF; var bd := INF
				for cd in cands:
					var v: Vector2 = cd
					if v.x < xlo or v.x > xhi or v.y < ylo or v.y > yhi: continue
					var d: float = v.distance_to(c)
					if d < bd: bd = d; best = v
				if best != Vector2.INF: c = best; moved = true
			if not moved: break
	_c = c
	for i in n:
		var ang: float = -PI * 0.5 + TAU * float(i) / maxf(1.0, float(n))
		var prim: bool = bool(verbs[i].get("primary", false)) and i == 0
		var rr: float = (29.0 if prim else 26.0) * _rs()
		_spots.append({"p": c + Vector2(cos(ang), sin(ang)) * R, "r": rr, "a": ang})

func _in_centre(pt: Vector2) -> bool:
	return visible and _c != Vector2.INF and not _is_armed() and not _nation_mode() and pt.distance_to(_c) <= 60.0 * _rs()

func _has_point(pt: Vector2) -> bool:
	if not visible or _c == Vector2.INF or _is_armed(): return false
	if _in_centre(pt): return true
	for i in _spots.size():
		var s: Dictionary = _spots[i]
		if pt.distance_to(s["p"]) <= maxf(float(s["r"]), P.touch() * 0.5): return true
	return false

func _idx_at(pt: Vector2) -> int:
	var best := -1; var bd := 1e9
	if _is_armed(): return -1
	for i in _spots.size():
		var s: Dictionary = _spots[i]
		var d: float = pt.distance_to(s["p"])
		if d <= maxf(float(s["r"]), P.touch() * 0.5) and d < bd: bd = d; best = i
	return best

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var i := _idx_at((e as InputEventMouseMotion).position)
		if i != _hover:
			_hover = i; hovered.emit(i if i >= 0 else 0); queue_redraw()
			_tip_hide(); _tip_wait = 0.22 if i >= 0 else 0.0
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (e as InputEventMouseButton).pressed:
		var j := _idx_at((e as InputEventMouseButton).position)
		if j >= 0: _tip_hide(); _tip_wait = 0.0; pressed.emit(j); accept_event()
		elif _in_centre((e as InputEventMouseButton).position) and sel >= 0: dossier_requested.emit(sel); accept_event()
	elif e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if _idx_at((e as InputEventMouseButton).position) >= 0 or _in_centre((e as InputEventMouseButton).position): accept_event()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1; _tip_hide(); _tip_wait = 0.0; queue_redraw()

## the demo's ring icons (IC.move / recruit / build / fortify / attack, 24 box, stroke 2 round): true when drawn, false for a verb the demo has no icon for
func _demo_icon(id: String, c: Vector2, px: float, col: Color, w: float) -> bool:
	var u := px / 24.0
	var paths: Array = []                         # polylines in 24-box coordinates
	match id:
		"move": paths = [[Vector2(3, 12), Vector2(19, 12)], [Vector2(13, 6), Vector2(19, 12), Vector2(13, 18)]]
		"attack": paths = [[Vector2(4, 20), Vector2(16, 8)], [Vector2(16, 8), Vector2(12, 8)], [Vector2(16, 8), Vector2(16, 12)], [Vector2(20, 20), Vector2(8, 8)], [Vector2(8, 8), Vector2(12, 8)], [Vector2(8, 8), Vector2(8, 12)]]
		"recruit":
			draw_arc(c, 9.0 * u, 0.0, TAU, 32, col, w, true)
			paths = [[Vector2(12, 7.5), Vector2(12, 16.5)], [Vector2(7.5, 12), Vector2(16.5, 12)]]
		"build":
			paths = [[Vector2(4, 20), Vector2(4, 10), Vector2(12, 4), Vector2(20, 10), Vector2(20, 20), Vector2(4, 20)], [Vector2(10, 20), Vector2(10, 14), Vector2(14, 14), Vector2(14, 20)]]
		"fortify":
			paths = [[Vector2(4, 20), Vector2(4, 7), Vector2(7, 7), Vector2(7, 10), Vector2(9.5, 10), Vector2(9.5, 7), Vector2(14.5, 7), Vector2(14.5, 10), Vector2(17, 10), Vector2(17, 7), Vector2(20, 7), Vector2(20, 20), Vector2(4, 20)], [Vector2(10, 20), Vector2(10, 16), Vector2(14, 16), Vector2(14, 20)]]
		_: return false
	for pl in paths:
		var pts := PackedVector2Array()
		for q in pl: pts.append(c + (q - Vector2(12, 12)) * u)
		draw_polyline(pts, col, w, true)
		draw_circle(pts[0], w * 0.5, col); draw_circle(pts[pts.size() - 1], w * 0.5, col)
	return true

const BRASS_A := TBTokens.MAP_BRASS_A; const BRASS_B := TBTokens.MAP_BRASS_MID; const BRASS_C := TBTokens.MAP_BRASS_C

## the demo's gBrass: a linear gradient from the top left (#EBCF85) through #B38F3E to the bottom right (#6F5A27) over the ring's bounding box
static func _gbrass(a: float) -> Color:
	var t: float = (2.0 + cos(a) + sin(a)) * 0.25
	return BRASS_A.lerp(BRASS_B, t * 2.0) if t < 0.5 else BRASS_B.lerp(BRASS_C, (t - 0.5) * 2.0)

## graduated marks (the demo's tickMarks): `n` marks from radius r inwards, every `major`-th 1.7 x longer
func _ticks(c: Vector2, r: float, n: int, len_px: float, major: int, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n) - PI * 0.5
		var l: float = len_px * (1.7 if i % major == 0 else 1.0)
		var d := Vector2(cos(a), sin(a))
		pts.append(c + d * r); pts.append(c + d * (r - l))
	draw_multiline(pts, col, w)

## dotted circle (stroke-dasharray "1 5"): dashes of 1 unit every 6 along the circumference, starting at `rot`
func _dots(c: Vector2, r: float, col: Color, w: float, dash: float, gap: float, rot: float = 0.0) -> void:
	var n: int = int(TAU * r / (dash + gap))
	var da: float = dash / r
	for i in n:
		var a: float = rot + float(i) * (dash + gap) / r
		draw_arc(c, r, a, a + da, 2, col, w, true)

func _draw() -> void:
	if g == null or map == null or not visible: return
	_layout()
	if _c == Vector2.INF: return
	var rs: float = _rs()
	var R: float = _radius()
	var n: int = verbs.size()
	if _nation_mode() and not _is_armed():                              # a foreign nation: a small instrument ring with the nations icon (the demo's `nat` selection)
		draw_circle(_c, 26.0 * rs + 6.0, TBTokens.MAP_SHADE)
		TBBezel.ring(self, _c, 24.0 * rs, 36, Color.TRANSPARENT, true, false, 1.0)
		TBBzIcons.draw(self, "nations", _c, 24.0 * 1.17 * rs, TBTokens.MAP_HI, 1.7)
		_place_tag(26.0 * rs); _draw_connector()
		return
	var grow: float = 1.0 if not K.motion_ok() else 1.0 - pow(1.0 - clampf(_t / 0.22, 0.0, 1.0), 3.0)
	var army: int = g.army[_subj()] if _subj() >= 0 and _subj() < g.P else 0
	var fb: Font = K.body_b()
	var tx: String = K.fmt(float(army))
	if _is_armed():
		# orders armed: a dark disc, the instrument medallion (r 40) with the army, and a dashed ring turning once per 12 s
		draw_circle(_c, 54.0 * rs * grow, TBTokens.MAP_SHADE45)
		var mr: float = 40.0 * rs * grow
		draw_circle(_c, mr + 2.0, TBTokens.MAP_SHADOW)
		draw_circle(_c, mr, TBTokens.MAP_FACE)
		draw_arc(_c, mr - 0.7, 0.0, TAU, 64, Color(TBTokens.BZ_BRASS, 0.85), 1.3, true)
		_ticks(_c, mr - 3.0, 36, 3.2, 5, TBTokens.MAP_TICK, 0.7)
		var z2: int = P.fs(26.0 * rs)
		if grow > 0.5: draw_string(fb, Vector2(_c.x - P.tw(fb, tx, z2) * 0.5, _c.y + 8.0 * rs), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, z2, TBTokens.c("cream"))
		_dots(_c, 50.0 * rs * grow, TBTokens.MAP_HI, 1.0, 2.0, 5.0, (Time.get_ticks_msec() / 12000.0 * TAU) if K.motion_ok() else 0.0)
		return
	# the dial: a broad band of bronze with an engraved scale, a field of dark leather in it
	var hcr: bool = TBTokens.is_hc(); var rin: float = 76.0 * rs * grow
	if hcr:
		draw_circle(_c, (R + 22.0 * rs) * grow, TBTokens.MAP_SHADE); draw_circle(_c, rin * 0.7, TBTokens.MAP_FACE92); draw_arc(_c, rin * 0.7, 0.0, TAU, 48, TBTokens.P_EDGE, 1.2, true)
	else:
		TBBz.disc(get_canvas_item(), _c, (R + 62.0 * rs) * grow, _c, TBTokens.with_a(TBTokens.P_NIGHT, 0.95), TBTokens.with_a(TBTokens.P_NIGHT, 0.0), (R + 62.0 * rs) * grow, 72)
		TBBz.disc(get_canvas_item(), _c, rin + 2.0, _c - Vector2(rin, rin) * 0.35, TBTokens.with_a(TBTokens.P_HOVER, 0.97), TBTokens.with_a(TBTokens.P_NIGHT, 0.97), rin * 1.35, 64)
		TBForge.put(get_canvas_item(), "dial", _c, R / 0.8315 * 2.0 / 0.955 * grow, Color.WHITE.darkened(0.26))
	# the centre: the province
	if grow > 0.5:                                                           # the centre says which province this is, and what stands in it
		var nf: Font = K.titling(700)
		var nz: int = maxi(9, P.fs(19.0 * rs))
		var nm: String = TBI18n.place_short(g.pname(_subj())) if (_subj() >= 0 and _subj() < g.P) else ""
		var lines: PackedStringArray = _split_name(nf, nm, nz, 104.0 * rs)
		while nz > 7 and (lines[0].ends_with("…") or (lines.size() > 1 and lines[1].ends_with("…"))):           # a long name is set smaller before it is cut
			nz -= 1; lines = _split_name(nf, nm, nz, 104.0 * rs)
		var lh: float = nf.get_height(nz)
		fb = K.titling(700)
		var z: int = P.fs(25.0 * rs)
		var num_h: float = float(z) * 0.78
		var gap: float = 9.0 * rs
		var block: float = lines.size() * lh + gap + num_h
		var y0: float = _c.y - block * 0.5
		for li in lines.size():
			draw_string(nf, Vector2(_c.x - P.tw(nf, lines[li], nz) * 0.5, y0 + li * lh + nf.get_ascent(nz)), lines[li], HORIZONTAL_ALIGNMENT_LEFT, -1, nz, TBTokens.c("cream"))
		var ry: float = y0 + lines.size() * lh + gap * 0.5
		draw_line(Vector2(_c.x - 26.0 * rs, ry), Vector2(_c.x + 26.0 * rs, ry), TBTokens.P_BRASS_LO, 1.0)
		var ic: float = 18.0 * rs
		var wtx: String = K.fmt(float(int(roundf(g.province_value(_subj()))))) if (_subj() >= 0 and _subj() < g.P) else "0"          # what the province is worth (development, economy, people; the capital counts for more): the army is on the map
		var tw_: float = P.tw(fb, wtx, z)
		var gx: float = _c.x - (ic + 4.0 * rs + tw_) * 0.5
		TBEmblem.draw(self, "treasury", Vector2(gx + ic * 0.5, y0 + lines.size() * lh + gap + num_h * 0.5), ic, TBTokens.P_DIM, true)
		draw_string(fb, Vector2(gx + ic + 4.0 * rs, y0 + lines.size() * lh + gap + num_h), wtx, HORIZONTAL_ALIGNMENT_LEFT, -1, z, TBTokens.c("cream"))
		var tr: float = g.worth_trend(_subj()) if (_subj() >= 0 and _subj() < g.P) else 0.0       # rules 4: the worth moved since last turn: a small arrow after the figure
		if absf(tr) >= 0.05:
			var ax: float = gx + ic + 4.0 * rs + tw_ + 6.0 * rs
			var ay: float = y0 + lines.size() * lh + gap + num_h * 0.5
			var aw: float = 4.0 * rs
			var up: bool = tr > 0.0
			var tri := PackedVector2Array([Vector2(ax, ay - aw * (1.0 if up else -1.0)), Vector2(ax + aw, ay + aw * (1.0 if up else -1.0) * 0.8), Vector2(ax - aw, ay + aw * (1.0 if up else -1.0) * 0.8)])
			draw_colored_polygon(tri, TBTokens.BZ_GOOD if up else TBTokens.BZ_BAD_TXT)
	var tag_off: float = R + 30.0 * rs
	_lab_l = 0.0; _lab_r = 0.0
	if rs >= 1.0:                                                            # the verbs' names stand beside their medallions: the card starts clear of the longest one on either side
		var lf2: Font = K.titling(700)
		var lz2: int = P.fs(17.0)
		for i in n:
			var d2 := Vector2(cos(float(_spots[i]["a"])), sin(float(_spots[i]["a"])))
			if absf(d2.x) < 0.3: continue
			var lab2: String = String(verbs[i]["label"])
			lab2 = P.fit(lf2, lab2, lz2, 170.0)
			var edge2: float = R * absf(d2.x) + 74.0 + P.tw(lf2, lab2, lz2)
			tag_off = maxf(tag_off, edge2 - 26.0)
			if d2.x > 0.0: _lab_r = maxf(_lab_r, edge2)
			else: _lab_l = maxf(_lab_l, edge2)
	_place_tag(tag_off, R + 30.0 * rs); _draw_connector()
	for i in n:
		var st: float = clampf((_t - 0.04 * i) / 0.2, 0.0, 1.0) if K.motion_ok() else 1.0
		var k: float = 1.0 - pow(1.0 - st, 3.0)
		if k <= 0.0: continue
		var v: Dictionary = verbs[i]
		var s: Dictionary = _spots[i]
		var pp: Vector2 = _c + (Vector2(s["p"]) - _c) * k
		var rr: float = float(s["r"]) * (0.5 + 0.5 * k)
		var ok: bool = bool(v["can"]["ok"])
		var prim: bool = bool(v.get("primary", false)) and i == 0
		var danger: bool = bool(v.get("danger", false))
		var hot: bool = i == _hover
		var ht: float = TBLife.follow(self, "v%d" % i, hot and ok)
		rr *= 1.0 + 0.10 * ht
		var ename: String = String(v["id"]) if TBEmblem.id_of(String(v["id"])) != "" else String(v["glyph"])      # the verb's own emblem (spread, muster, hire...), else its glyph
		var med: Array = TBTokens.enamel("ink") if not ok else (TBTokens.enamel("war") if danger else TBEmblem.enamel(ename))
		if prim and ok and not danger: med = [TBTokens.BZ_PRI_B, TBTokens.BZ_PRI_HA, Color.WHITE]                   # the first thing to do here is of brass
		if hcr: draw_circle(pp, rr + 4.0, TBTokens.MAP_DISC_EDGE); TBBz.medallion(get_canvas_item(), pp, rr * 2.0 - 2.0, med, 0.8 * ht)
		else:
			TBForge.coin(get_canvas_item(), pp, rr * 2.0, "off" if not ok else ("red" if danger else "on"))
		var ink: Color = TBTokens.BZ_IVORY
		if TBTokens.is_hc(): ink = TBTokens.c("ink_0")
		if not ok: ink = TBTokens.c("ink_off") if hcr else TBTokens.with_a(TBTokens.P_BONE, 0.45)
		var ipx: float = 28.0 * (1.12 if prim else 1.0) * rs * (1.0 + 0.10 * ht)
		if not TBEmblem.draw(self, ename, pp, ipx, ink, true) and not _demo_icon(String(v["id"]), pp, ipx, ink, 2.0 * 1.0): P.icon(self, String(v["glyph"]), pp, ipx, ink, 2.0)
		if has_focus() and hot: draw_arc(pp, rr + 5.5, 0.0, TAU, 36, TBTokens.c("cream"), 1.6, true)
		if not ok: TBHudParts.icon(self, "lock", pp + Vector2(rr * 0.68, rr * 0.68), 14.0 * rs, TBTokens.c("neg_bar"), 1.4)
		# labels (desktop stage only): Cinzel 700 12 / ls 2.4, #EFE6CF over a 4 wide #05070a stroke, outside the medallion on the side facing away from the centre
		if st >= 0.6 and rs >= 1.0:
			var lf: Font = K.titling(700)
			var lz: int = P.fs(17.0)
			var lab: String = String(v["label"])
			lab = P.fit(lf, lab, lz, 170.0 * clampf(K.text_scale, 1.0, 2.0))                  # the room grows with the text size (a verb cut to 'MOVE AR…' says nothing)
			var lw: float = P.tw(lf, lab, lz)
			var dir := Vector2(cos(float(s["a"])), sin(float(s["a"])))
			var lp: Vector2
			var ph_: float = float(lz) + 14.0; var pad := 13.0                              # each verb's name on a slip of lacquer beside its medallion
			if absf(dir.x) < 0.3: lp = Vector2(pp.x - lw * 0.5, pp.y - rr - 12.0 - ph_ * 0.5 if dir.y < 0.0 else pp.y + rr + 12.0 + ph_ * 0.5)
			elif dir.x > 0.0: lp = Vector2(pp.x + rr + 8.0 + pad + 3.0 * ht, pp.y)
			else: lp = Vector2(pp.x - rr - 8.0 - pad - lw - 3.0 * ht, pp.y)
			var sr := Rect2(lp.x - pad, lp.y - ph_ * 0.5, lw + 2.0 * pad, ph_)
			if hcr:
				TBBz.poly(get_canvas_item(), TBBz.scoop(sr.position.x, sr.position.y, sr.end.x, sr.end.y, 6.0), TBTokens.c("bar_0"))
				if ht > 0.0: draw_rect(Rect2(sr.position.x, sr.end.y - 2.0, sr.size.x * ht, 2.0), TBTokens.c("brass"))
			else:
				TBForge.plate(get_canvas_item(), sr, "btn_sec" if ok else "btn_off")
				if ht > 0.0: TBForge.plate(get_canvas_item(), sr, "card_on", TBTokens.with_a(Color.WHITE, ht))
			lp.y = P.base(lf, lz, lp.y)
			var col: Color = TBTokens.MAP_IVORY.lerp(Color.WHITE, ht) if ok else TBTokens.c("ink_off")
			if ok and not hcr: draw_string(lf, lp + Vector2(0, 1), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, lz, TBTokens.with_a(TBTokens.P_NIGHT, 0.85))
			draw_string(lf, lp, lab, HORIZONTAL_ALIGNMENT_LEFT, -1, lz, col)
