## The province card: what is chosen on the map, and what can be done there. One slab beside the province, tied to it by a short pointer, so the land itself is never covered:
## the land as a picture with its name carved over it (a press opens the dossier), three facts as instruments (the army against what the land can feed, the calm of its people, its worth against
## your best province), and the verbs as buttons of one size, the first of them brass. Everything arrives in one movement: the channels fill, the figures run up, the buttons rise in turn.
## It mirrors the inspector's verb list (same ids, same costs, same hotkeys): a press runs the panel's own verb. Pure view over TBProvincePanel.
class_name TBProvinceCard
extends Control

signal pressed(idx: int)
signal hovered(idx: int)
signal dossier_requested(p: int)
signal wonder_requested(i: int)                  # the line of a wonder of the world that stands here was pressed

const K = preload("res://src/ui/ui_kit.gd")
const P = preload("res://src/ui/hud_parts.gd")
const HEAD := -2                                 # _hover: the pointer is on the name
const PER_ROW := 4
const LAND := 0.75                               # seconds until everything on the card has arrived

var map: TBMapView
var g: TBGame
var avoid_fn: Callable = Callable()              # () -> Array of global Rect2 the card keeps clear of (inspector, rail, bar)
var subject := -1
var verbs: Array = []                            # [{id, glyph, label, can, why, primary, danger, hot}]
var sel := -1                                    # the selected province
var _hover := -1
var _tip: Control                                # the verb's tooltip, 220 ms after the pointer rests on it
var _tip_wait := 0.0
var _t := 0.0
var _draw_key: Array = []
var _side := -1                                  # which side of the province the card stands on: 0 below, 1 above, 2 right, 3 left. Kept while it fits, so the card does not jump about under a moving map
var _at := Vector2.INF                           # the province, local
var _pic: Texture2D                              # the picture of the land (none on a low screen and in high contrast)
var _best := 1.0                                 # the worth of your best province
var _r := Rect2()                                # the card, local
var _head := Rect2()
var _cells: Array = []                           # Rect2 per verb, local
var _wd: PackedInt32Array = PackedInt32Array()   # the wonders that stand here, each with its own line; _hover = WONDER - its place in the list
var _wd_r: Array = []
const WONDER := -10

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

## the card on the screen (global; empty when it is not up): map names, pickers and lists keep clear of it
func box() -> Rect2:
	if not visible: return Rect2()
	_layout()
	return Rect2() if _at == Vector2.INF else Rect2(get_global_position() + _r.position, _r.size)

## the pointer's own strip (global): a country's name does not run through it
func stem() -> Rect2:
	var b := box()
	return Rect2() if b.size == Vector2.ZERO else stem_of(_at + get_global_position(), b)
static func stem_of(at: Vector2, r: Rect2) -> Rect2: return Rect2(at, Vector2.ZERO).expand(at.clamp(r.position, r.end)).grow(9.0)

func show_verbs(p: int, list: Array) -> void:
	var same: bool = p == subject and visible and _same_ids(list)         # a rebuild of the same card (a hover, a refresh) must not replay its entrance
	if p != subject or not same:
		_best = 1.0
		if g != null and p >= 0 and p < g.P:
			_pic = TBScenes.small(TBScenes.province_key(g, p)) if not TBTokens.is_hc() else null; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			if _pic != null and is_inside_tree(): _sharpen(p)
			for q in g.owned(g.controller(p)): _best = maxf(_best, g.province_value(q))
	if p != subject: _side = -1
	subject = p; verbs = list
	if not same: _t = 0.0
	visible = _want()
	_hover = -1
	set_process(p >= 0); queue_redraw()

## on a sharp screen the small picture is spread over more pixels than it has: once the card has come to rest the large one takes its place (it is not loaded while a finger runs over the map)
func _sharpen(p: int) -> void:
	await get_tree().create_timer(0.35).timeout
	if p != subject or not visible or _pic == null or g == null: return
	if box().size.x * get_viewport().get_final_transform().get_scale().x < _pic.get_width() * 1.15: return
	var full: Texture2D = TBScenes.of_province(g, p)
	if full != null: _pic = full; queue_redraw()

func _same_ids(list: Array) -> bool:
	if list.size() != verbs.size(): return false
	for i in list.size():
		if String(list[i]["id"]) != String(verbs[i]["id"]): return false
	return true

func clear() -> void:
	subject = -1; verbs = []; visible = false; _tip_hide(); set_process(false)

## the selection (any province); its verbs arrive in show_verbs
func set_selection(p: int) -> void:
	sel = p
	visible = _want()
	set_process(p >= 0 or subject >= 0); queue_redraw()

## land of another nation: its country opens as the country plate, there is no card for it
func _nation_mode() -> bool:
	if g == null or sel < 0 or sel >= g.P or g.human_id <= 0: return false
	var o: int = g.owner[sel]
	return o != 0 and o != g.human_id and g.controller(sel) != g.human_id         # land you hold (occupied) gets the card like your own

func _want() -> bool:
	return not _nation_mode() and subject >= 0 and not verbs.is_empty() and not (map != null and map.labels != null and map.labels.order_committed())          # while an order is aimed the army's own pill on the map speaks

func _process(d: float) -> void:
	var want: bool = _want()
	if want != visible: visible = want; _t = 0.0
	_t += d
	if _tip_wait > 0.0:
		_tip_wait -= d
		if _tip_wait <= 0.0 and _hover >= 0: _tip_show(_hover)
	if _hover < 0 or not visible: _tip_hide()
	# redrawn only when it can look different: the entrance, a hover, the camera moving it, a changed order
	var key: Array = [_anchor(), _hover, visible, size, subject, sel, verbs.size(), has_focus(), TBKit.text_scale]
	if key != _draw_key or _t <= LAND + 0.1: _draw_key = key; queue_redraw()

# ---- layout ----------------------------------------------------------------------------------------------------------------------
func _small() -> bool: return size.y < 560.0

## where the province sits on screen (local), or Vector2.INF when it is on the far side of the globe or off the screen
func _anchor() -> Vector2:
	if g == null or map == null or subject < 0 or subject >= g.P: return Vector2.INF
	var pr: Vector3 = map.project(g.world.vlon[subject], g.world.vlat[subject])
	if pr.z <= 0.05: return Vector2.INF
	var a := Vector2(pr.x, pr.y) + map.global_position - global_position
	return a if Rect2(Vector2.ZERO, size).grow(40.0).has_point(a) else Vector2.INF

func _facts() -> Array:                          # [figure, what it is, trend, sign, how full, colour]
	var w := K.fmt(float(int(roundf(g.province_value(subject))))); var men: float = float(g.army[subject]); var sup: float = float(g.supply_limit(subject)); var st: float = g.stab[subject] / 100.0
	var worn: int = g.tired[subject] if men > 0.0 else 0
	return [[K.fmt(men), TBI18n.T("tired_n", {"k": worn, "m": TBTactics.TIRED_MAX}) if worn > 0 else TBI18n.T("army"), 0.0, "army", men / maxf(maxf(men, sup), 1.0), TBIns.red() if men > sup else TBIns.gold()],
		["%d%%" % g.stab[subject], TBI18n.T("stability"), 0.0, "scales", st, TBIns.green() if st >= 0.5 else TBIns.red()],
		[w, TBI18n.T("card_worth"), g.worth_trend(subject), "coins", g.province_value(subject) / _best, TBIns.gold()]]
## the line under the name: the land, and that it is a capital
func _about() -> String:
	var s: String = TBI18n.T("t_" + String(TBData.TERRAIN_ID[g.terrain[subject]]))
	return "%s · %s" % [TBI18n.T("capital"), s.to_lower()] if g.owner[subject] != 0 and g.capital_of[g.owner[subject]] == subject else s
func _painted() -> bool: return _pic != null and not _small() and size.y >= 700.0 and not TBTokens.is_hc()
func _fig_x() -> float: return 0.0 if _small() else 38.0          # the sign stands before figure and name

func _z(px: float) -> int: return P.fs(px * (0.84 if _small() else 1.0))
func _pad() -> float: return 11.0 if _small() else 16.0
func _name() -> String: return TBI18n.place_short(g.pname(subject))

## the size of the card, and its parts from its own corner: {size, head, facts_y, cells}
func _measure() -> Dictionary:
	var sm := _small(); var pad := _pad(); var gap := 6.0 if sm else 8.0
	var lf: Font = K.titling(700); var lz := _z(15.0); var room: float = size.x - 24.0
	var n: int = verbs.size(); var per: int = n if n <= PER_ROW else ceili(n * 0.5); var rows: int = ceili(float(n) / per)
	var cw: float = 76.0 if sm else 92.0
	for v in verbs: cw = maxf(cw, P.tw(lf, String(v["label"]), lz) + (16.0 if sm else 24.0))
	var w: float = per * cw + (per - 1) * gap
	w = maxf(w, minf(P.tw(K.titling(700), _name(), _z(21.0)) + 34.0, 420.0))
	var fw := 0.0
	for f in _facts(): fw = maxf(fw, maxf(P.tw(K.titling(700), f[0], _z(19.0)) + 14.0, P.tw(K.body(), f[1], _z(14.0))) + 16.0 + _fig_x())
	w = minf(maxf(w, fw * 3.0), room - pad * 2.0)
	cw = (w - (per - 1) * gap) / per
	var hh: float = _z(21.0) * 1.35; var fh: float = _z(19.0) * 1.12 + _z(14.0) * 1.3 + (9.0 if sm else 15.0); var ch: float = maxf((26.0 if sm else 32.0) + lz * 1.35 + (12.0 if sm else 18.0), P.touch() if sm else 0.0)
	var y: float = pad - 3.0
	var head := Rect2(pad, y, w, hh)
	if _painted(): head = Rect2(pad, 56.0, w, 46.0); y = head.end.y + 12.0
	else: y += hh + (5.0 if sm else 9.0)
	var fy: float = y; y += fh + (7.0 if sm else 12.0)
	var wd: Array = []; var wh: float = maxf(34.0 if sm else 44.0, _z(16.0) * 1.5 + 8.0)
	for i in TBWonders.of(g, subject): wd.append(Rect2(pad, y, w, wh)); y += wh + 6.0
	if not wd.is_empty(): y += 2.0 if sm else 4.0
	var cells: Array = []
	for i in n: cells.append(Rect2(pad + (i % per) * (cw + gap), y + (i / per) * (ch + gap), cw, ch))
	y += rows * ch + (rows - 1) * gap + pad
	return {"size": Vector2(w + pad * 2.0, y).ceil(), "head": head, "facts_y": fy, "cells": cells, "wonders": wd}

var _facts_y := 0.0
func _layout() -> void:
	_cells.clear(); _wd_r.clear(); _at = Vector2.INF
	if verbs.is_empty(): return
	var a := _anchor()
	if a == Vector2.INF: return
	var m := _measure(); var sz: Vector2 = m["size"]
	# the room: under the top bar, over the bottom row, clear of the turn dial, the minimap and the rail
	var top := 8.0; var rects: Array = []
	if avoid_fn.is_valid():
		for r in avoid_fn.call():
			var rc := Rect2((r as Rect2).position - global_position, (r as Rect2).size)
			if rc.size.x <= 0.0 or rc.size.y <= 0.0: continue
			if rc.get_center().y < 150.0 and rc.size.y < 140.0 and rc.position.y < 60.0: top = maxf(top, rc.end.y + 16.0)
			else: rects.append(rc)
	var lo := Vector2(10.0, top); var hi := Vector2(size.x - sz.x - 10.0, size.y - sz.y - (52.0 if _small() else 66.0)); hi = Vector2(maxf(lo.x, hi.x), maxf(lo.y, hi.y))
	var gp: float = clampf(map.labels.prov_px() * 0.5 + 16.0, 30.0, 84.0) if map.labels != null else 40.0          # clear of the province, however large it is drawn
	if _small(): gp = minf(gp, 40.0)
	var got := place(a, sz, gp, lo, hi, rects, _side)
	_side = got[1]; _at = a; _r = Rect2(got[0], sz)
	_head = Rect2(_r.position + (m["head"] as Rect2).position, (m["head"] as Rect2).size); _facts_y = _r.position.y + float(m["facts_y"])
	_wd = TBWonders.of(g, subject)
	for c2 in m["wonders"]: _wd_r.append(Rect2(_r.position + (c2 as Rect2).position, (c2 as Rect2).size))
	for c2 in m["cells"]: _cells.append(Rect2(_r.position + (c2 as Rect2).position, (c2 as Rect2).size))

## where a card of size `sz` stands beside the point `a` (the country plate asks the same): below it, over it, right or left of it, `gp` away, whichever has to give way least to the room (lo..hi) and to
## the parts of the screen in `rects`; the side it already stands on (`side`, -1: none) is kept unless another is much better. -> [corner, side]
static func place(a: Vector2, sz: Vector2, gp: float, lo: Vector2, hi: Vector2, rects: Array, side: int = -1) -> Array:
	var spots: Array = [Vector2(a.x - sz.x * 0.5, a.y + gp), Vector2(a.x - sz.x * 0.5, a.y - gp - sz.y), Vector2(a.x + gp, a.y - sz.y * 0.5), Vector2(a.x - gp - sz.x, a.y - sz.y * 0.5)]
	var best := Vector2.INF; var bc := INF; var bs := 0
	for i in 4:
		var q: Vector2 = _clear_of(spots[i], sz, lo, hi, rects)
		var c: float = q.distance_to(spots[i]) + i * 12.0
		if i == side: c -= 60.0
		var rr := Rect2(q, sz)
		if rr.grow(8.0).has_point(a): c += 600.0
		for rc in rects: if rr.intersects(rc): c += 2000.0
		if c < bc: bc = c; best = q; bs = i
	return [best.floor(), bs]

## the nearest place to `q` inside the room and off the parts of the screen in `rects`
static func _clear_of(q: Vector2, sz: Vector2, lo: Vector2, hi: Vector2, rects: Array) -> Vector2:
	var c := q.clamp(lo, hi)
	for pass_i in 4:
		var moved := false
		for rc in rects:
			if not Rect2(c, sz).intersects(rc): continue
			var best := Vector2.INF; var bd := INF
			for v in [Vector2(rc.position.x - sz.x - 6.0, c.y), Vector2(rc.end.x + 6.0, c.y), Vector2(c.x, rc.position.y - sz.y - 6.0), Vector2(c.x, rc.end.y + 6.0)]:
				if v.x < lo.x or v.x > hi.x or v.y < lo.y or v.y > hi.y: continue
				if (v as Vector2).distance_to(c) < bd: bd = (v as Vector2).distance_to(c); best = v
			if best != Vector2.INF: c = best; moved = true
		if not moved: break
	return c

# ---- input -----------------------------------------------------------------------------------------------------------------------
func _has_point(pt: Vector2) -> bool: return visible and _at != Vector2.INF and _r.has_point(pt)

func _idx_at(pt: Vector2) -> int:
	for i in _cells.size(): if (_cells[i] as Rect2).grow(3.0).has_point(pt): return i
	for i in _wd_r.size(): if (_wd_r[i] as Rect2).grow(2.0).has_point(pt): return WONDER - i
	return HEAD if _at != Vector2.INF and _r.has_point(pt) and not _cells.is_empty() and pt.y < (_cells[0] as Rect2).position.y - 4.0 else -1

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var i := _idx_at((e as InputEventMouseMotion).position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if i != -1 else Control.CURSOR_ARROW
		if i != _hover:
			_hover = i; hovered.emit(maxi(i, 0)); queue_redraw()
			_tip_hide(); _tip_wait = 0.22 if i >= 0 else 0.0
	elif e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:                       # the wheel goes on to the map: the card must not stop a zoom that began beside it
			var w: InputEventMouseButton = b.duplicate(); w.position = b.position + global_position - map.global_position; map._gui_input(w); accept_event(); return
		if b.button_index != MOUSE_BUTTON_LEFT: return
		accept_event()
		if b.pressed: return
		var j := _idx_at(b.position)
		_tip_hide(); _tip_wait = 0.0
		if j >= 0: pressed.emit(j)
		elif j == HEAD and subject >= 0: dossier_requested.emit(subject)
		elif j <= WONDER and WONDER - j < _wd.size(): wonder_requested.emit(_wd[WONDER - j])

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1; _tip_hide(); _tip_wait = 0.0; queue_redraw()

func _tip_hide() -> void:
	if _tip != null and is_instance_valid(_tip): _tip.queue_free()
	_tip = null

## what the verb does and what it needs: under the card, or over it where there is no room; never on the buttons
func _tip_show(i: int) -> void:
	_tip_hide()
	if i < 0 or i >= _cells.size() or i >= verbs.size(): return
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
	var y: float = _r.end.y + 8.0 if _r.end.y + 8.0 + sz.y <= size.y - 6.0 else _r.position.y - sz.y - 8.0
	_tip.position = Vector2(clampf((_cells[i] as Rect2).get_center().x - sz.x * 0.5, 6.0, maxf(6.0, size.x - sz.x - 6.0)), maxf(4.0, y)).floor()

# ---- drawing ---------------------------------------------------------------------------------------------------------------------
func _draw() -> void:
	if g == null or map == null or not visible: return
	_layout()
	if _at == Vector2.INF: return
	var ci := get_canvas_item(); var hc: bool = TBTokens.is_hc(); var sm := _small()
	var k: float = 1.0 if not K.motion_ok() else 1.0 - pow(1.0 - clampf(_t / 0.18, 0.0, 1.0), 3.0)
	modulate.a = k
	pointer(self, _at, _r)
	draw_set_transform(((_r.get_center() - _at).normalized() * -8.0 * (1.0 - k)).round())                       # it comes out from the province
	TBBz.draw_plate(ci, _r, 8.0, true)
	# the name: a press on it opens the dossier
	var tf: Font = K.titling(700); var ht: float = TBLife.follow(self, "head", _hover == HEAD); var ivory: Color = TBTokens.c("ink_0") if hc else TBTokens.P_BONE; var dim: Color = TBTokens.c("ink_1") if hc else TBTokens.P_DIM
	var go: float = 1.0 if not K.motion_ok() else clampf(_t / LAND, 0.0, 1.0); var on: float = TBIns.ease3(go)
	if _painted():
		var pr := Rect2(_r.position + Vector2(6.5, 6.5), Vector2(_r.size.x - 13.0, _head.end.y - _r.position.y)); var o := TBBz.scoop(pr.position.x, pr.position.y, pr.end.x, pr.end.y, 5.0)
		TBScenes.cover_shape(self, pr, o, _pic, TBTokens.CAST_LIT.lerp(Color.WHITE, 1.0 - ht), -1.0, 1.10 - 0.06 * on + 0.03 * ht)
		TBScenes.veil(self, o, Rect2(pr.position + Vector2(0, pr.size.y * 0.25), Vector2(pr.size.x, pr.size.y * 0.75 + 1.0)), TBTokens.P_GROUND, 0.0, 1.0)
		var nz2: float = float(_z(26.0)); var fd := 40.0; var nx: float = _head.position.x + fd + 13.0; var cy: float = _head.position.y + 15.0
		TBFlags.draw_flag_medal(self, TBFlags.medal_of(g, g.controller(subject)), Vector2(_head.position.x + fd * 0.5, _head.get_center().y), fd)
		for off in [Vector2(0, 1.6), Vector2.ZERO]: TBIns.say(ci, tf, nx + off.x, cy + off.y, _name(), nz2, TBTokens.P_NIGHT if off.y > 0.0 else TBTokens.P_BRASS_HI.lerp(ivory, 0.45), 0.0, _head.size.x - fd - 46.0)
		TBIns.say(ci, K.alegreya(400, true), nx, cy + nz2 * 0.5 + _z(15.0) * 0.72, _about(), float(_z(15.0)), ivory.lerp(dim, 0.4))
		TBBz.round_btn(ci, Vector2(_head.end.x - 13.0, _head.get_center().y), 27.0, dim, ht); _chevron(Vector2(_head.end.x - 12.5, _head.get_center().y), dim.lerp(TBTokens.P_BRASS_HI, 0.3 + 0.7 * ht))
	else:
		var nz := _z(21.0); var nm: String = P.fit(tf, _name(), nz, _head.size.x - 26.0)
		draw_string(tf, Vector2(_head.position.x, P.base(tf, nz, _head.get_center().y)), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nz, ivory)
		_chevron(Vector2(_head.end.x - 7.0 + 3.0 * ht, _head.get_center().y), dim.lerp(TBTokens.c("brass"), ht))
		var ly: float = roundf((_head.end.y + _facts_y) * 0.5) - 0.5
		draw_line(Vector2(_head.position.x, ly), Vector2(_head.end.x, ly), TBTokens.c("rule") if hc else TBTokens.P_LINE, 1.0)
		if ht > 0.0: draw_line(Vector2(_head.position.x, ly), Vector2(_head.position.x + _head.size.x * ht, ly), TBTokens.c("brass"), 1.0)
	# three facts on one grid, each with its channel
	var fs := _facts(); var fw: float = _head.size.x / 3.0; var vz: float = float(_z(19.0)); var cz: float = float(_z(14.0)); var bf: Font = K.body(); var fx: float = _fig_x()
	for i in 3:
		var x: float = _head.position.x + (fw + 5.0) * i; var cw: float = fw - 10.0; var y1: float = _facts_y + vz * 0.56; var y2: float = _facts_y + vz * 1.12 + cz * 0.62; var k2: float = TBIns.ease3(clampf(go * 1.5 - 0.2 * i, 0.0, 1.0))
		if fx > 0.0: TBBz.icon_medal(self, String(fs[i][3]), Vector2(x + 15.0, (y1 + y2) * 0.5), 30.0)
		var vw: float = TBIns.say(ci, TBIns.fb(), x + fx, y1, TBIns.roll(fs[i][0], k2), vz, ivory, 0.0, cw - fx)
		var tr: float = fs[i][2]
		if absf(tr) >= 0.05:                                                     # the worth moved since last turn
			var ax: float = x + fx + vw + 9.0; var aw: float = 4.0 * (1.0 if tr > 0.0 else -1.0)
			draw_colored_polygon(PackedVector2Array([Vector2(ax, y1 - aw), Vector2(ax + 4.0, y1 + aw * 0.8), Vector2(ax - 4.0, y1 + aw * 0.8)]), TBTokens.BZ_GOOD if tr > 0.0 else TBTokens.BZ_BAD_TXT)
		TBIns.say(ci, bf, x + fx, y2, fs[i][1], cz, dim, 0.0, cw - fx)
		TBIns.tube(ci, Rect2(x, y2 + cz * 0.62 + (3.0 if sm else 5.0), cw, 5.0 if sm else 6.0), float(fs[i][4]) * k2, fs[i][5])
	for i in mini(_wd.size(), _wd_r.size()): _wonder(ci, _wd_r[i], _wd[i], TBLife.follow(self, "wd%d" % i, _hover == WONDER - i), hc, sm, ivory, dim)
	for i in verbs.size():
		var k3: float = TBIns.ease3(clampf(go * 2.2 - 0.25 * i, 0.0, 1.0)); var base: Vector2 = ((_r.get_center() - _at).normalized() * -8.0 * (1.0 - k)).round()
		if k3 < 1.0: draw_set_transform(base + Vector2(0, 10.0 * (1.0 - k3)))
		_verb(ci, i, hc, sm)
		if k3 < 1.0: draw_set_transform(base)

## a wonder of the world stands here: its picture, its name; pressed, its page opens
func _wonder(ci: RID, r: Rect2, i: int, ht: float, hc: bool, sm: bool, ivory: Color, dim: Color) -> void:
	if hc: draw_rect(r, TBTokens.c("ink_0"), false, 1.0 + ht)
	else: draw_style_box(TBBz.well_box(TBTokens.BZ_WELL_LINE.lerp(TBTokens.c("brass"), 0.35 + 0.65 * ht), 0.0, 0.0), r)
	var d: float = r.size.y + (6.0 if not sm else 0.0); TBMapWonders.paint(self, i, g.year, Rect2(r.position.x + 5.0, r.end.y - d - 2.0, d, d))
	var x: float = r.position.x + d + 12.0; var z: float = float(_z(16.0)); var c: float = r.get_center().y; var room: float = r.end.x - x - 24.0
	TBIns.say(ci, TBIns.fb(), x, c, TBI18n.T("wd_" + TBWonders.id_of(i)), z, ivory.lerp(TBTokens.P_BRASS_HI, 0.6 * ht) if not hc else ivory, 0.0, room)
	_chevron(Vector2(r.end.x - 13.0 + 3.0 * ht, c), dim.lerp(TBTokens.c("brass"), ht))

func _chevron(c: Vector2, col: Color) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(-2.7, -4.5), c + Vector2(1.8, 0), c + Vector2(-2.7, 4.5)]), col, 1.8, true)

## one verb: its sign over its name on a slab, every one the same size
func _verb(ci: RID, i: int, hc: bool, sm: bool) -> void:
	var v: Dictionary = verbs[i]; var r: Rect2 = _cells[i]
	var ok: bool = bool(v["can"]["ok"]); var danger: bool = bool(v.get("danger", false)); var prim: bool = bool(v.get("primary", false)) and i == 0
	var ht: float = TBLife.follow(self, "v%d" % i, i == _hover and ok)
	var kind: String = "btn_off" if not ok else ("btn_dng" if danger else ("btn_pri" if prim else "btn_sec"))
	var ink: Color = TBTokens.P_NIGHT if kind == "btn_pri" else TBTokens.P_BONE
	if hc:
		draw_rect(r, TBTokens.c("act") if kind == "btn_pri" else TBTokens.c("paper_1")); draw_rect(r.grow(-1.0), TBTokens.c("rule") if ok else TBTokens.c("ink_off"), false, 2.0)
		ink = TBTokens.c("on_act") if kind == "btn_pri" else TBTokens.c("ink_0")
		if ht > 0.0: draw_rect(r.grow(-4.0), TBTokens.with_a(ink, ht), false, 2.0)
	else:
		TBForge.plate(ci, r, kind)
		if ht > 0.0: TBForge.plate(ci, r, "card_on", TBTokens.with_a(Color.WHITE, ht))
	if not ok: ink = TBTokens.c("ink_off") if hc else TBTokens.with_a(TBTokens.P_BONE, 0.42)
	var lf: Font = K.titling(700); var lz := _z(15.0); var ic: float = 24.0 if sm else 30.0; var lab: String = P.fit(lf, String(v["label"]), lz, r.size.x - 8.0)
	var ink_h: float = lf.get_ascent(lz) * 0.72; var gap: float = 6.0 if sm else 9.0
	var y0: float = r.get_center().y - (ic + gap + ink_h) * 0.5                                    # the sign and the name are centred together, by what is seen of them
	ic *= 1.0 + 0.14 * ht; y0 -= 1.5 * ht                                                                 # under the pointer the thing comes nearer
	var ename: String = "host" if String(v["id"]) == "move" and TBForge.thing_on("host") else String(v["id"]) if TBEmblem.id_of(String(v["id"])) != "" else String(v["glyph"])
	var c := Vector2(r.get_center().x, y0 + ic * 0.5)
	if ok and TBForge.thing_on(TBEmblem.id_of(ename)): TBForge.thing(ci, TBEmblem.id_of(ename), c, ic * 1.14, Color.WHITE.lerp(TBTokens.CAST_LIT, ht))
	elif not TBEmblem.draw(self, ename, c, ic, ink, true): P.icon(self, String(v["glyph"]), c, ic, ink, 2.0)
	var ib: Rect2 = K.ink_box(lf, lz, lab)
	draw_string(lf, Vector2(r.get_center().x - ib.get_center().x, y0 + ic + gap + ink_h), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, lz, ink)
	if not ok: TBHudParts.icon(self, "lock", Vector2(r.end.x - 13.0, r.position.y + 13.0), 13.0, TBTokens.c("neg_bar"), 1.4)
	if has_focus() and i == _hover: P.focus_ring(self, r)

## the pointer: a mark on the province and a line from it to the card
static func pointer(ci: CanvasItem, at: Vector2, r: Rect2) -> void:
	var col: Color = TBTokens.c("brass") if TBTokens.is_hc() else TBTokens.P_BRASS_HI; var shade: Color = TBTokens.with_a(TBTokens.P_NIGHT, 0.75)
	var e := at.clamp(r.position + Vector2(14, 14), r.end - Vector2(14, 14)); var d := e - at
	if d.length() > 10.0:
		var dir := d.normalized(); var q := at + dir * 7.0
		ci.draw_line(q, e, shade, 4.5, true); ci.draw_line(q, e, col, 1.6, true)
	if not TBTokens.is_hc() and TBForge.piece(ci.get_canvas_item(), "knob", at, 0.66): return          # a turned pin in the land
	ci.draw_circle(at, 8.0, shade); ci.draw_arc(at, 6.0, 0.0, TAU, 28, col, 2.0, true); ci.draw_circle(at, 2.2, col)
