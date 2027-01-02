## Overlay drawn above the GPU map (art bible 5 and 6.3): zoom-disclosed army markers (dot / pennant / gonfalon) with
## affiliation outlines, general stars, capital rings, order arrows with casing, the keyboard cursor, nation and province names and
## battle effects. Redraws only when the view or game state changed; hidden while dragging. Polygons are cached (no per-frame
## PackedVector2Array allocation in _draw). Never calls g.owned() (a turn may be running on the worker thread).
class_name TBMapLabels
extends Control

var map: TBMapView
var g: TBGame
var max_labels := 90
var _unit := PackedVector3Array()
var _fx: Array = []          # {kind, from, to, col, t0, dur}
var hidden_while_dragging := false
var _tracked: Font
var _tracked_own: Font
var _tracked_for := -1       # readable-fonts state the cached faces were built for

# ---------------------------------------------------------------- order arrow (set by TBOrderFlow)
var _order := {}             # {from, to, attack, dashed, label, hover}
var _path := PackedVector2Array()
var _path_key := ""
var _push_p := -1            # the order's target marker is slid away from the source so the shaft stays visible between them
var _push_v := Vector2.ZERO
var _push_sp := -1           # ... and, when the order is committed or previewed (not on hover), the source marker slides back by a share
var _push_sv := Vector2.ZERO
var last_shaft := 0.0        # visible shaft length of the current order arrow (px; tests assert it)
var _order_box := Rect2()    # screen bounds of the arrow + label + source marker (the preview chip keeps out of it)
const SHAFT_MIN := 30.0      # visible shaft between the two marker rims (px)

func set_order(from: int, to: int, attack: bool, dashed: bool, label: String = "", hover: bool = false, via: PackedInt32Array = PackedInt32Array(), sides: PackedInt32Array = PackedInt32Array()) -> void:
	if _order.is_empty() or int(_order["from"]) != from or int(_order["to"]) != to:
		_leave_order(); _order_t0 = Time.get_ticks_msec()                        # a new one runs out from the army, the one before it fades where it lay
	_order = {"from": from, "to": to, "attack": attack, "dashed": dashed, "label": label, "hover": hover, "via": via, "sides": sides}
	_path_key = ""
	queue_redraw()

## price tags on provinces (the peace table: tap a tagged province to ask for it). Each mark is {p, text, on}; `on` = chosen. They do not select anything.
var _marks: Array = []
var mark_rects: Array = []             # where each tag was drawn last (control-local): [{p, rect, on}]; the tests measure the type inside the plate
var _marks_set := {}                   # the provinces that carry a price: their army counters step aside while the tags are up (a tag takes the middle of the province)
func set_marks(list: Array) -> void:
	_marks = list
	_marks_set = {}
	for m in list: _marks_set[int(m["p"])] = true
	queue_redraw()
func marks_count() -> int: return _marks.size()
func _draw_marks(c0: float, s0: float, sl: float, cl: float, R: float, cx: float, cy: float) -> void:
	mark_rects = []
	if _marks.is_empty() or not pills_fit(): return                           # the same rule as the army counters: nothing at country scale, a province must be wide enough to carry one
	var f: Font = TBKit.mono_b()
	var fs := TBKit.fs(13.0 * minf(1.0, amk()))                              # and the same size: it follows the counters' scale
	var brass := TBTokens.c("brass")
	var plates: Array = []
	for m in _marks:
		var pr := _screen(int(m["p"]), c0, s0, sl, cl, R, cx, cy)
		if map.mode == 0 and pr.z < 0.15: continue
		var txt: String = String(m["text"])
		var ink: Rect2 = TBKit.ink_box(f, fs, txt)                            # the plate is cut to the type's ink and the ink is centred in it, both ways
		var cw := ink.size.x + 20.0; var ch := float(fs) + 10.0
		var mid := Vector2(pr.x, pr.y)                                         # the middle of the province's own outline on screen (its bounding box), not the anchor its army counter hangs from
		var pb: Rect2 = map._prov_rect(int(m["p"]))
		if pb.size.x > 4.0 and pb.size.y > 4.0: mid = pb.get_center()
		plates.append({"p": int(m["p"]), "txt": txt, "on": bool(m["on"]), "ink": ink, "r": Rect2(_snap(mid - Vector2(cw, ch) * 0.5), Vector2(cw, ch)), "moved": false})
	for it in 8:                                                               # two tags never overlap: when provinces are close on screen the later one steps aside (a tag that is not crowded stays exactly in the middle)
		var any := false
		for i in plates.size():
			for j in range(i + 1, plates.size()):
				var ri: Rect2 = plates[i]["r"]; var rj: Rect2 = plates[j]["r"]
				if not ri.grow(4.0).intersects(rj): continue
				any = true
				var dx: float = minf(ri.end.x, rj.end.x) - maxf(ri.position.x, rj.position.x) + 4.0
				var dy: float = minf(ri.end.y, rj.end.y) - maxf(ri.position.y, rj.position.y) + 4.0
				var d: Vector2 = rj.get_center() - ri.get_center()
				if dy <= dx: rj.position.y += (dy if d.y >= 0.0 else -dy)
				else: rj.position.x += (dx if d.x >= 0.0 else -dx)
				plates[j]["r"] = rj.abs(); plates[j]["moved"] = true
		if not any: break
	for pl in plates:
		var r: Rect2 = pl["r"]
		var on: bool = pl["on"]
		var ch := r.size.y
		if on: draw_style_box(TBHudParts.sbox(Color(brass, 1.0), TBTokens.PAPER_100, ch * 0.5, 2), r)
		else: draw_style_box(TBHudParts.sbox(TBTokens.INK_700, brass, ch * 0.5, 1), r)
		var ink2: Rect2 = pl["ink"]
		var pen := _snap(r.get_center() - (ink2.position + ink2.size * 0.5))
		draw_string(f, pen, String(pl["txt"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TBTokens.INK_700 if on else TBTokens.PAPER_100)
		mark_rects.append({"p": int(pl["p"]), "rect": r, "on": on, "moved": bool(pl["moved"])}); _frame_rects.append(r.grow(1.0))          # names keep off the price

## to whole device pixels (the layer is laid out in units that the window scales): a figure snapped to units would sit up to half a device pixel's worth of a unit off its plate
func _snap(v: Vector2) -> Vector2:
	var sc: float = maxf(0.01, get_global_transform_with_canvas().get_scale().x)
	return (v * sc).round() / sc

func clear_order() -> void:
	if _order.is_empty(): return
	_leave_order()
	_order = {}
	_push_p = -1; _order_box = Rect2()
	queue_redraw()

func _leave_order() -> void:
	if TBKit.motion_ok() and not _order.is_empty() and _order.has("s1") and _path.size() > 2: _ghost = {"path": _path.duplicate(), "at": _path_at.duplicate(), "s0": _order["s0"], "s1": _order["s1"], "attack": _order["attack"], "t0": Time.get_ticks_msec()}

## true while an order is previewed / committed (not a mere hover): the card of the province steps back
func order_from() -> int: return int(_order["from"]) if not _order.is_empty() else -1
func order_committed() -> bool: return not _order.is_empty() and not bool(_order.get("hover", false))

func attach(m: TBMapView) -> void:
	map = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	names = NamesLayer.new(); names.owner_labels = self; names.show_behind_parent = true
	add_child(names)

## The names (nations and districts) are drawn by their own layer, every frame the camera moves, from anchors worked out by the (throttled) layout: a name follows the map exactly instead of
## trailing it in steps. The layout decides which names show and where; it keeps what it decided last time while that still fits (a name does not hop between two places as the map turns),
## and a name that stops fitting fades out instead of blinking.
class NamesLayer extends Control:
	var owner_labels: TBMapLabels
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		if owner_labels != null: owner_labels._draw_names(self)
	func _process(delta: float) -> void:
		if owner_labels != null and owner_labels._step_names(delta): queue_redraw()

var names: NamesLayer
var _nc := {}                      # nation -> a placed name {v: anchor (unit vector), lines, font, fs, lh, w, gw, atlas, ha, mine, rel, a: alpha, t: target alpha}
var _pc := {}                      # province -> a placed district name {p, txt, ff, fs, tw, ha, a, t}
var _nstate := {}                  # nation -> {ci, vi, fs}: the place, wording and size chosen last time (tried first next time)
const FADE_PER_S := 6.0
## the zoom where country names give way to province names: zooming out, the province names leave early (they were still crowding the map at country level)
const NAME_SWITCH_GLOBE := 5.2
const NAME_SWITCH_FLAT := 6.9
func name_switch() -> float: return NAME_SWITCH_GLOBE if map.mode == 0 else NAME_SWITCH_FLAT

## redraw the names at the camera's current place (cheap: no layout)
func refresh_names() -> void:
	if names != null and (not _nc.is_empty() or not _pc.is_empty()): names.queue_redraw()

const GRACE_FRAMES := 12           # a name whose place is blocked for a moment keeps it this long before it fades (a passing collision is not a reason to blink)
func _grace() -> int: return 2 if map != null and map.flags != null and map.flags.shown else GRACE_FRAMES            # (beside its arms a country is known without its name)
func _fade_unseen(cache: Dictionary, seen: Dictionary, grace: bool = true) -> void:
	var now := Engine.get_process_frames()
	for k in cache:
		if seen.has(k): continue
		var e: Dictionary = cache[k]
		if grace and float(e["t"]) > 0.5 and TBKit.motion_ok():
			if not e.has("miss"): e["miss"] = now
			if now - int(e["miss"]) < _grace(): continue
		e["t"] = 0.0

## alphas toward their targets; true while any is still moving (the layer keeps redrawing)
func _step_names(delta: float) -> bool:
	_refresh_keepout()                                          # a card or a window that opened since the last layout is covered from this frame on
	var moving := false
	var motion := TBKit.motion_ok()
	for cache in [_nc, _pc]:
		var dead: Array = []
		for k in cache:
			var e: Dictionary = cache[k]
			var t: float = e["t"]
			var a: float = e["a"]
			if t > 0.0 and e.has("miss"):                                                 # its grace runs out here too: when the camera has stopped, no further layout would ever end it
				if Engine.get_process_frames() - int(e["miss"]) >= _grace(): t = 0.0; e["t"] = 0.0
				else: moving = true
			if t > 0.0 and cache == _nc and _name_hidden_now(e): t = 0.0                  # between two layouts a name that the camera has carried under the HUD or to the globe's edge fades out at once
			if a != t:
				a = move_toward(a, t, delta * (FADE_PER_S if t <= 0.0 or not e.has("cv") else 3.2)) if motion else t
				e["a"] = a
				moving = true
			if e.has("qo") and float(e["qo"]) != 0.0:
				e["qo"] = float(e["qo"]) * (exp(-delta * 7.0) if motion else 0.0) if absf(float(e["qo"])) > 0.004 else 0.0; moving = true
			if e.has("so") and (float(e["so"]) != 0.0 or float(e["lo"]) != 0.0):
				var kk: float = exp(-delta * 7.0) if motion else 0.0
				e["so"] = float(e["so"]) * kk if absf(float(e["so"])) > 0.0004 else 0.0
				e["lo"] = float(e["lo"]) * kk if absf(float(e["lo"])) > 0.0004 else 0.0
				moving = true
			if e.has("off"):
				var o: Vector2 = e["off"]
				if o != Vector2.ZERO:
					o *= exp(-delta * 11.0) if motion else 0.0
					e["off"] = o if o.length() > 0.5 else Vector2.ZERO
					moving = true
			if a <= 0.0 and float(e["t"]) <= 0.0: dead.append(k)
		for k in dead: cache.erase(k)
	return moving

## where a nation name stands this frame is under a HUD part, or so near the globe's edge that it is squeezed to a sliver
func _name_hidden_now(e: Dictionary) -> bool:
	var pr := _proj_vec(e["v"])
	if e.has("cv"): return map.mode == 0 and pr.z < 0.30
	if map.mode == 0 and pr.z < 0.45: return true
	var pos := Vector2(pr.x, pr.y) + (e["off"] as Vector2 if e.has("off") else Vector2.ZERO)
	var lines: Array = e["lines"]
	var r := Rect2(pos - Vector2((float(e["w"]) + float(e["gw"])) * 0.5, float(e["lh"]) * lines.size() * 0.5), Vector2(float(e["w"]) + float(e["gw"]), float(e["lh"]) * lines.size()))
	return _blocked(r)

## another age comes over the globe (TBMapView.turn_age): the old names fade where they stand, the new ones wait for `hold` to end
var hold := false
func turn_game(game: TBGame) -> void:
	var gone := {}
	for k in _nc:
		var e: Dictionary = _nc[k]
		if float(e["a"]) > 0.02: e["t"] = 0.0; e.erase("miss"); gone["x%d_%s" % [game.get_instance_id(), str(k)]] = e
	set_game(game)
	_nc = gone

func set_game(game: TBGame) -> void:
	g = game
	var w := g.world
	_unit.resize(g.P)
	for p in g.P:
		var lon := deg_to_rad(w.vlon[p]); var lat := deg_to_rad(w.vlat[p])
		var cl := cos(lat)
		_unit[p] = Vector3(cl * sin(lon), sin(lat), cl * cos(lon))   # x east, y north, z toward lon=0
	_order = {}; _ghost = {}; _coming.clear()
	_core_sig = -1
	_nc.clear(); _pc.clear(); _nstate.clear()
	queue_redraw()

## C3: the clash marker over a province where a battle was just fought: a pill with crossed swords and the losses, a short shake on arrival (Full / Light; nothing with Effects Off)
func add_clash(to: int, win: bool, text: String) -> void:
	if not TBFx.on(TBFx.LIGHT): return
	_fx.append({"kind": "clash", "from": to, "to": to, "col": TBTokens.c("pos_bar") if win else TBTokens.c("neg_bar"), "t0": Time.get_ticks_msec(), "dur": 1500, "text": text})
	queue_redraw()

## C1: an army pill glides from the province it left to the one it reached (0.7 s), landing on the marker that already shows the new count (Full / Light)
func add_glide(from: int, to: int, nation: int, count: int) -> void:
	if not TBFx.on(TBFx.LIGHT) or from == to: return
	_fx.append({"kind": "glide", "from": from, "to": to, "col": TBTokens.c("brass_lt"), "t0": Time.get_ticks_msec(), "dur": 850, "nation": nation, "count": count})
	queue_redraw()

## attacks that stay on the map until the player acts again: a red arrow from the attacker's province to the one attacked, and a ring where it fell. [[from, to], ...]
var _alerts: Array = []
func set_alerts(arr: Array) -> void:
	_alerts = arr.duplicate(); queue_redraw()
func clear_alerts() -> void:
	if _alerts.is_empty(): return
	_alerts.clear(); queue_redraw()
func has_alerts() -> bool: return not _alerts.is_empty()

func _draw_alerts() -> void:
	if g == null: return
	var red: Color = _arrow_col(true)
	var t: float = Time.get_ticks_msec() / 1000.0
	for al in _alerts:
		var pt := map.project(g.world.vlon[al[1]], g.world.vlat[al[1]])
		var pf := map.project(g.world.vlon[al[0]], g.world.vlat[al[0]])
		if pt.z <= 0.0: continue
		var to2 := Vector2(pt.x, pt.y)
		var pulse: float = 0.5 + 0.5 * sin(t * 4.0) if TBKit.motion_ok() else 0.6
		_ring(to2, red, 0.55 + 0.45 * pulse)
		if pf.z <= 0.0:                                                  # the attacker is beyond the horizon: the arrow comes in curving from the rim of the globe, where it lies
			if map.mode == 0: _draw_horizon_arrow(to2, Vector2(pf.x, pf.y), red)
			continue
		var from2 := Vector2(pf.x, pf.y)
		var dist: float = from2.distance_to(to2)
		if dist < 2.0: continue
		if dist < 90.0: from2 = to2 - (to2 - from2) / dist * 90.0        # next-door provinces stand close together: the shaft still comes from the attacker's side, long enough to read
		var line := TBMapArrow.bow(from2, to2)
		TBMapArrow.draw(self, line, 4.0, TBMapArrow.length(line) - 17.0 * mk(), red, {"w": _arrow_w(), "weigh": true, "phase": t * 22.0 if TBKit.motion_ok() else 10.0})

## a curved red arrow from the limb of the globe (in the direction of a place on the far side) to the target on the near side
func _draw_horizon_arrow(to2: Vector2, far_xy: Vector2, red: Color) -> void:
	var c := map.view_centre()
	var r: float = map.radius_px()
	var v := far_xy - c
	if v.length() < r * 0.12: v = c - to2                              # straight behind the centre: any rim point will do, away from the target
	if v.length() < 1.0: v = Vector2(0.0, -1.0)
	var rim := c + v.normalized() * (r * 0.985)
	var span: float = rim.distance_to(to2)
	if span < 40.0: return
	var mid := rim.lerp(to2, 0.5)
	var perp := (to2 - rim).normalized().orthogonal()
	var ctrl := mid + perp * span * 0.30                                # the bow of the curve
	var tan_end := (to2 - ctrl).normalized()
	var end := to2 - tan_end * 26.0
	var pts := PackedVector2Array()
	var n := 28
	for i in n + 1:
		var t := float(i) / float(n)
		pts.append(rim * (1.0 - t) * (1.0 - t) + ctrl * 2.0 * (1.0 - t) * t + end * t * t)
	TBMapArrow.draw(self, pts, 0.0, TBMapArrow.length(pts), red, {"w": _arrow_w()})          # its tail is clear: it comes out of the horizon

func add_fx(kind: String, from: int, to: int, col: Color, delay_ms: int = 0) -> void:
	_fx.append({"kind": kind, "from": from, "to": to, "col": col, "t0": Time.get_ticks_msec() + delay_ms, "dur": 950 if kind == "atk" else (1900 if kind == "march" else 900)})
	queue_redraw()

static func tk(name: String) -> Color: return TBTokens.c(name)
static func _a(c: Color, al: float) -> Color:
	c.a *= al
	return c

## relation / selection patterns are subtle in the standard look and strong in colour-vision or high-contrast modes
static func strong() -> bool: return TBLenses.cvd != "off" or TBTokens.is_hc()
## marker geometry follows the text size up to 1.5x (labels follow it fully)
static func mk() -> float: return clampf(TBKit.text_scale, 1.0, 1.5)
## the army marker's own scale: the text-size scale times the shrink that comes with closing in past province scale (set once per layout from the map)
## province width (logical px, the same measure as `prov_px`) from which army pills show: your own, wars and allies first, everybody once a province is wide enough for a pill without hiding it
const ARMY_PSZ_OWN := 100.0     # was 64: at a regional view on a phone (about a hundred counters at once) the numbers are not needed; they come when you are closer
const ARMY_PSZ_ALL := 130.0     # was 84
## the one rule for army pills on the map: the borders show and a province is wide enough to carry a pill
func pills_fit() -> bool: return map != null and map.prov_lines_shown() and prov_px() >= ARMY_PSZ_OWN
var _shrink := 1.0
func amk() -> float: return mk() * _shrink


var _core_sig := -1
var _core_v := PackedVector3Array()
var _core_n := PackedInt32Array()
var _ax_dir := PackedVector3Array()      # unit tangent along each nation's long axis at its core
var _ax_ext := PackedFloat32Array()      # angular half extent (radians) along that axis

## Where the names stand. A nation's land falls into bodies: provinces joined by land, or over a narrow strait. Its name stands on its home (the body that holds the capital) and again on every
## large body far from there: FRANCE on France and on the Sahara, never in the sea between. Within a body the anchor is the centroid of its densest part (a window of about 30 degrees). Also each
## body's long axis and extent: a colliding label slides along the axis. Rebuilt only when ownership changed.
const STRAIT := 0.032                    # radians (200 km): a sea link up to this long joins two shores into one body
const FAR_BODY := 0.24                   # radians (14 degrees): a body this far from home carries the name again ...
const FAR_BODY_N := 6                    # ... when it is this many provinces
const FAR_BODIES := 5                    # and at most this many times
var _b_n := PackedInt32Array()           # body -> nation (bodies count from 1)
var _b_cnt := PackedInt32Array()         # body -> provinces
var _b_key := PackedInt32Array()         # body -> its name's key in _nc: the nation for its home, nation + N1 * k for the k-th body abroad
func _bodies() -> PackedInt32Array:
	var P := g.P; var n1 := g.N1
	var comp := PackedInt32Array(); comp.resize(P)
	var c_n: Array = [0]; var c_cnt: Array = [0]; var c_sum: Array = [Vector3.ZERO]
	var of_n := {}
	var stack := PackedInt32Array()
	for p0 in P:
		var o: int = g.owner[p0]
		if o == 0 or comp[p0] != 0: continue
		var c: int = c_n.size(); var k := 0; var sum := Vector3.ZERO
		comp[p0] = c; stack.append(p0)
		while not stack.is_empty():
			var p: int = stack[stack.size() - 1]; stack.resize(stack.size() - 1)
			k += 1; sum += _unit[p]
			for i in range(g.nb_off[p], g.nb_off[p + 1]):
				var q: int = g.nb[i]
				if comp[q] != 0 or g.owner[q] != o: continue
				if g.nb_sea[i] != 0 and _unit[p].distance_to(_unit[q]) > STRAIT: continue
				comp[q] = c; stack.append(q)
		c_n.append(o); c_cnt.append(k); c_sum.append(sum)
		if not of_n.has(o): of_n[o] = []
		(of_n[o] as Array).append(c)
	_core_n = PackedInt32Array(); _core_n.resize(n1)
	_b_n = PackedInt32Array([0]); _b_cnt = PackedInt32Array([0]); _b_key = PackedInt32Array([0])
	var to_body := PackedInt32Array(); to_body.resize(c_n.size())
	for n in of_n:
		var cs: Array = of_n[n]
		for c in cs: _core_n[n] += int(c_cnt[c])
		cs.sort_custom(func(a, b): return int(c_cnt[a]) > int(c_cnt[b]) if int(c_cnt[a]) != int(c_cnt[b]) else a < b)
		var home: int = cs[0]
		var cap: int = g.capital_of[n]
		if cap >= 0 and g.owner[cap] == n and int(c_cnt[comp[cap]]) >= 3: home = comp[cap]
		var b: int = _b_n.size()
		if int(c_cnt[home]) < 3:                                                     # islands and scraps only: all of it is one body, the window finds the densest part
			for c in cs: to_body[c] = b
			_b_n.append(n); _b_cnt.append(_core_n[n]); _b_key.append(n)
			continue
		to_body[home] = b
		_b_n.append(n); _b_cnt.append(int(c_cnt[home])); _b_key.append(n)
		var hv: Vector3 = (c_sum[home] as Vector3).normalized()
		var k2 := 0
		for c in cs:
			if c == home or int(c_cnt[c]) < FAR_BODY_N or k2 >= FAR_BODIES: continue
			if (c_sum[c] as Vector3).normalized().angle_to(hv) < FAR_BODY: continue
			k2 += 1
			to_body[c] = _b_n.size()
			_b_n.append(n); _b_cnt.append(int(c_cnt[c])); _b_key.append(n + n1 * k2)
	for p in P: comp[p] = to_body[comp[p]]
	return comp

func _rebuild_cores() -> void:
	var sig: int = hash(g.owner)                         # native: one pass over the owner array, not a GDScript loop over every province
	if sig == _core_sig and _core_n.size() == g.N1: return
	_core_sig = sig
	var body := _bodies()
	var n1 := _b_n.size()
	var sum := PackedVector3Array(); sum.resize(n1)
	for p in g.P:
		var o := body[p]
		if o == 0: continue
		sum[o] += _unit[p]
	var best := PackedInt32Array(); best.resize(n1); best.fill(-1)
	var bd := PackedFloat32Array(); bd.resize(n1); bd.fill(-2.0)
	for n in range(1, n1):
		sum[n] = sum[n].normalized() if sum[n].length() > 0.0001 else Vector3.ZERO
	for p in g.P:
		var o := body[p]
		if o == 0 or sum[o] == Vector3.ZERO: continue
		var d := _unit[p].dot(sum[o])
		if d > bd[o]: bd[o] = d; best[o] = p
	for _it in 3:                                       # mean shift: overseas lands (Alaska, Hawaii, colonies) pull the overall centroid off the body of the realm, so the window slides to the densest part
		var shifted := PackedVector3Array(); shifted.resize(n1)
		for p in g.P:
			var o := body[p]
			if o == 0 or best[o] < 0: continue
			if _unit[p].dot(_unit[best[o]]) > 0.866: shifted[o] += _unit[p]
		var nbest := PackedInt32Array(); nbest.resize(n1); nbest.fill(-1)
		bd.fill(-2.0)
		for p in g.P:
			var o := body[p]
			if o == 0 or shifted[o] == Vector3.ZERO: continue
			var d := _unit[p].dot(shifted[o].normalized())
			if d > bd[o]: bd[o] = d; nbest[o] = p
		for n in range(1, n1):
			if nbest[n] >= 0: best[n] = nbest[n]
	var core := PackedVector3Array(); core.resize(n1)
	for p in g.P:
		var o := body[p]
		if o == 0 or best[o] < 0: continue
		if _unit[p].dot(_unit[best[o]]) > 0.866: core[o] += _unit[p]
	for n in range(1, n1):
		core[n] = core[n].normalized() if core[n].length() > 0.0001 else Vector3.ZERO
	_core_v = core
	# principal axis of the core provinces in the tangent plane at the core
	var east := PackedVector3Array(); east.resize(n1)
	var north := PackedVector3Array(); north.resize(n1)
	var sxx := PackedFloat32Array(); sxx.resize(n1)
	var syy := PackedFloat32Array(); syy.resize(n1)
	var sxy := PackedFloat32Array(); sxy.resize(n1)
	var cn := PackedInt32Array(); cn.resize(n1)
	for n in range(1, n1):
		if core[n] == Vector3.ZERO: continue
		var e := Vector3(0, 1, 0).cross(core[n])
		e = e.normalized() if e.length() > 0.001 else Vector3(1, 0, 0)
		east[n] = e; north[n] = core[n].cross(e)
	for p in g.P:
		var o := body[p]
		if o == 0 or core[o] == Vector3.ZERO or _unit[p].dot(core[o]) < 0.866: continue
		var a := _unit[p].dot(east[o]); var b := _unit[p].dot(north[o])
		sxx[o] += a * a; syy[o] += b * b; sxy[o] += a * b; cn[o] += 1
	_ax_dir = PackedVector3Array(); _ax_dir.resize(n1)
	_ax_ext = PackedFloat32Array(); _ax_ext.resize(n1)
	for n in range(1, n1):
		if cn[n] < 2: continue
		var th := 0.5 * atan2(2.0 * sxy[n], sxx[n] - syy[n])
		_ax_dir[n] = east[n] * cos(th) + north[n] * sin(th)
		_ax_ext[n] = 1.5 * sqrt(maxf(sxx[n], syy[n]) / float(cn[n]))
	_bend(body, n1)

## The line a name is written along: a shallow arc laid through the body's provinces (weighted by their area), as [middle, half length] in radians along the body's own axis and the arc
## y = a + b x + c x^2 across it. The axis never leans more than MAX_LEAN, so a name always reads from left to right; a tall narrow country gets a level name.
const MAX_LEAN := 0.62                   # radians (35 degrees)
var _cv: Array = []                      # body -> null or {o, x, y: the frame (unit vectors), m, h: middle and half length, a, b, c, t: half thickness}
func _bend(body: PackedInt32Array, n1: int) -> void:
	_cv = []; _cv.resize(n1)
	var mem: Array = []; mem.resize(n1)
	for p in g.P:
		var o := body[p]
		if o == 0 or _core_v[o] == Vector3.ZERO or _unit[p].dot(_core_v[o]) < 0.866: continue
		if mem[o] == null: mem[o] = PackedInt32Array()
		mem[o].append(p)
	for n in range(1, n1):
		if mem[n] == null or mem[n].size() < 3: continue
		var o: Vector3 = _core_v[n]
		var e := Vector3(0, 1, 0).cross(o)
		e = e.normalized() if e.length() > 0.001 else Vector3(1, 0, 0)
		var no := o.cross(e)
		var th: float = atan2(_ax_dir[n].dot(no), _ax_dir[n].dot(e)) if _ax_dir[n] != Vector3.ZERO else 0.0
		th = wrapf(th, -PI * 0.5, PI * 0.5)
		if absf(th) > 1.05: th = 0.0                                                # nearly upright: level
		th = clampf(th, -MAX_LEAN, MAX_LEAN)
		var vx := 0.0; var vy := 0.0; var vc := 0.0; var mx := Vector2.ZERO                  # a round country has no long axis worth leaning to
		for p in mem[n]: mx += Vector2(_unit[p].dot(e), _unit[p].dot(no))
		mx /= float(mem[n].size())
		for p in mem[n]:
			var dx: float = _unit[p].dot(e) - mx.x; var dy: float = _unit[p].dot(no) - mx.y
			vx += dx * dx; vy += dy * dy; vc += dx * dy
		var dd: float = sqrt(maxf(0.0, (vx - vy) * (vx - vy) * 0.25 + vc * vc)); var mm: float = (vx + vy) * 0.5
		th *= smoothstep(0.12, 0.42, 1.0 - sqrt(maxf(0.0, mm - dd) / maxf(mm + dd, 1e-12)))
		var ax := e * cos(th) + no * sin(th); var up := no * cos(th) - e * sin(th)
		var pts: Array = []; var sw := 0.0
		for p in mem[n]:
			var w: float = maxf(4.0, float(g.world.area[p])) * maxf(0.15, cos(deg_to_rad(g.world.vlat[p])))            # id texels -> ground
			pts.append(Vector3(_unit[p].dot(ax), _unit[p].dot(up), w)); sw += w
		pts.sort_custom(func(u, v): return u.x < v.x)
		var acc := 0.0; var x0: float = pts[0].x; var x1: float = pts[pts.size() - 1].x; var lo := false
		for q in pts:                                                               # from the 6th to the 94th hundredth of the land
			acc += q.z
			if not lo and acc >= sw * 0.06: x0 = q.x; lo = true
			if acc >= sw * 0.94: x1 = q.x; break
		var m: float = (x0 + x1) * 0.5; var h: float = maxf((x1 - x0) * 0.5, 0.004)
		var s := [0.0, 0.0, 0.0, 0.0, 0.0]; var r := [0.0, 0.0, 0.0]
		for q in pts:
			var x: float = (q.x - m) / h
			if absf(x) > 1.25: continue
			var xn := 1.0
			for i in 5:
				s[i] += q.z * xn
				if i < 3: r[i] += q.z * xn * q.y
				xn *= x
		var reg: float = s[0] * 0.10                                                 # a pull toward the straight line: a few far provinces must not bend a name into a hook
		var M := Basis(Vector3(s[0], s[1], s[2]), Vector3(s[1], s[2] + reg * 0.3, s[3]), Vector3(s[2], s[3], s[4] + reg))
		if absf(M.determinant()) < 1e-12: continue
		var k: Vector3 = M.inverse() * Vector3(r[0], r[1], r[2])
		var c: float = clampf(k.z, -0.30 * h, 0.30 * h); var b: float = clampf(k.y, -0.35 * h, 0.35 * h)
		var t2 := 0.0; var tw := 0.0; var a0 := 0.0
		for q in pts:
			var x: float = (q.x - m) / h
			if absf(x) > 1.05: continue
			a0 += q.z * (q.y - b * x - c * x * x); tw += q.z
		a0 /= maxf(tw, 1e-9)
		for q in pts:
			var x: float = (q.x - m) / h
			if absf(x) <= 1.05: var d: float = q.y - a0 - b * x - c * x * x; t2 += q.z * d * d
		var cell: float = sqrt(sw / float(pts.size())) / float(g.world.W) * TAU * 0.5       # provinces are areas, not points: half of one on either side
		_cv[n] = {"o": o, "x": ax, "y": up, "m": m, "h": h + cell * 0.7, "k": h, "a": a0, "b": b, "c": c, "t": sqrt(t2 / maxf(tw, 1e-9)) * 1.35 + cell * 0.55}
		var on := 0
		for i in 15: on += int(_owner_at(_on_curve(_cv[n], (float(i) / 7.0 - 1.0) * h * 0.85)) == _b_n[n])
		if on < 10: _land_line(n, o, e, no, pts, h)

func _owner_at(v: Vector3) -> int:
	var w := g.world
	var x := clampi(int((atan2(v.x, v.z) / TAU + 0.5) * w.W), 0, w.W - 1); var y := clampi(int((0.5 - asin(clampf(v.y, -1.0, 1.0)) / PI) * w.H), 0, w.H - 1)
	var i := (y * w.W + x) * 2
	var p: int = (w.ids[i] | (w.ids[i + 1] << 8)) - 1
	return g.owner[p] if p >= 0 else -1

## a realm round a sea, or broken into shores: its fitted line would run over the water. Look for the straight stretch of its own land that carries the largest name (7 leans, 9 lines each).
func _land_line(n: int, o: Vector3, e: Vector3, no: Vector3, pts: Array, h: float) -> void:
	var nation: int = _b_n[n]
	var ems: float = maxf(3.0, 0.78 * float(_core_name(g.dname(nation)).length()))
	var rad: float = 0.0
	for q in pts: rad = maxf(rad, Vector2(q.x, q.y).length())
	rad = minf(rad, 0.5)
	var step: float = maxf(rad / 26.0, 0.004)
	var best := 0.0; var got := {}
	for li in 7:
		var th: float = (float(li) - 3.0) / 3.0 * MAX_LEAN
		var ax := e * cos(th) + no * sin(th); var up := no * cos(th) - e * sin(th)
		for oi in 9:
			var y0: float = (float(oi) - 4.0) / 4.0 * rad * 0.85
			var run := 0; var gap := 0; var from := -1
			for i in range(-26, 28):
				var mine: bool = i <= 26 and _owner_at((o + ax * (float(i) * step) + up * y0).normalized()) == nation
				if mine:
					if from < -90 or run == 0: from = i
					run = i - from + 1; gap = 0
				elif run > 0:
					gap += 1
					if gap <= 2 and i <= 26: continue                                    # a strait or a neighbour's corner
					var len: float = float(run) * step
					if minf(len * 0.8 / ems, 1.0) > best * 0.9 and run >= 4:
						var mid: float = (float(from) + float(run - 1) * 0.5) * step
						var thick := 0.0
						for k in 5:
							var x: float = mid + (float(k) - 2.0) * len * 0.18
							for sd in [-1.0, 1.0]:
								for d in range(1, 9):
									if _owner_at((o + ax * x + up * (y0 + sd * float(d) * step)).normalized()) != nation: break
									thick += step / 10.0
						var size: float = minf(len * 0.8 / ems, (thick * 2.0 + step) * 0.62)
						if size > best: best = size; got = {"o": o, "x": ax, "y": up, "m": mid, "h": len * 0.5, "k": maxf(len * 0.5, 0.004), "a": y0, "b": 0.0, "c": 0.0, "t": thick + step * 0.5}
					run = 0; gap = 0; from = -99
	if not got.is_empty(): _cv[n] = got

## the point of a body's line at distance s (radians) from its middle, and which way the line runs there
func _on_curve(cv: Dictionary, s: float, lift: float = 0.0) -> Vector3:
	var x: float = s / float(cv["k"])
	return ((cv["o"] as Vector3) + (cv["x"] as Vector3) * (float(cv["m"]) + s) + (cv["y"] as Vector3) * (lift + float(cv["a"]) + float(cv["b"]) * x + float(cv["c"]) * x * x)).normalized()

const BIG_MIN := 13.0; const BIG_MAX := 62.0
## how a name lies along its body's line right now: {fs: size on screen, w: its length on screen, sp: extra space between letters, R}; empty when it would be too small to read
func _span(cv: Dictionary, em: float, letters: int) -> Dictionary:
	var R: float = map.radius_px() if map.mode == 0 else map.flat_local()
	var tall: float = R
	var hs: float = minf(float(cv["h"]), 0.35)
	var pa := _proj_vec(_on_curve(cv, -hs)); var pb := _proj_vec(_on_curve(cv, hs))            # as the land lies on the screen: toward the globe's edge it is squeezed
	if map.mode == 0:
		var pm := _proj_vec(_on_curve(cv, 0.0)); var pu := _proj_vec(_on_curve(cv, 0.0, float(cv["t"])))
		var full: float = R
		R = Vector2(pa.x, pa.y).distance_to(Vector2(pb.x, pb.y)) / (2.0 * hs)
		var along := Vector2(pb.x - pa.x, pb.y - pa.y).normalized()
		tall = absf(along.cross(Vector2(pu.x - pm.x, pu.y - pm.y))) / maxf(float(cv["t"]), 1e-5)
		if R < full * 0.42 or tall < full * 0.38 or pb.x < pa.x: return {}
	var len_px: float = float(cv["h"]) * 2.0 * R; var tk_px: float = float(cv["t"]) * 2.0 * tall
	var ts: float = TBKit.text_scale
	var lo: float = maxf(BIG_MIN * ts, float(TBKit.min_font())); var hi: float = (BIG_MAX if map.size.y > 560.0 else 34.0) * ts
	var fs: float = minf(len_px * 0.80 / em, tk_px * 0.62)
	if fs < lo:
		if len_px * 0.96 < lo * em: return {}
		fs = lo
	fs = minf(fs, hi)
	var w: float = fs * em
	var want: float = clampf(len_px * 0.74, w, w * 1.0 + fs * 0.95 * float(maxi(0, letters - 1)))          # the letters stand apart to span the land, never by more than their own width
	return {"fs": fs, "w": want, "sp": (want - w) / float(maxi(1, letters - 1)), "R": R}

## small boxes along the name, for keeping names, markers and windows apart: how many, and the i-th one (a box beyond the globe's edge stands at -9999)
## the longest stretch of a body's line that is on the screen and not under a window (from, to: radians along the line from its middle)
func _in_view(cv: Dictionary) -> Vector2:
	var h: float = cv["h"]; var n := 24; var best := Vector2.ZERO; var from := -1
	for i in n + 2:
		var ok := false
		if i <= n:
			var pr := _proj_vec(_on_curve(cv, lerpf(-h, h, float(i) / float(n))))
			ok = (map.mode != 0 or pr.z >= 0.30) and pr.x > 26.0 and pr.y > 46.0 and pr.x < map.size.x - 26.0 and pr.y < map.size.y - 26.0 and not _blocked(Rect2(pr.x - 7.0, pr.y - 7.0, 14.0, 14.0))
		if ok and from < 0: from = i
		elif not ok and from >= 0:
			if float(i - 1 - from) > (best.y - best.x) * float(n) / maxf(2.0 * h, 1e-6): best = Vector2(lerpf(-h, h, float(from) / float(n)), lerpf(-h, h, float(i - 1) / float(n)))
			from = -1
	return best
func _chip_count(sp: Dictionary) -> int: return clampi(int(ceilf(float(sp["w"]) / (float(sp["fs"]) * 1.6))), 2, 12)

## how far (px, on the globe) the middle of a body may lie outside the view with any of its name still inside: the line's half length, its bend and its thickness, and a letter
func _reach(cv: Dictionary) -> float: return _cam_v[4] * (float(cv["h"]) + float(cv["t"]) + absf(float(cv["b"])) + absf(float(cv["c"]))) + BIG_MAX * TBKit.text_scale * 1.6 + 8.0
func _out_of_view(at: Vector3, reach: float) -> bool:
	return at.x < -reach or at.y < -reach or at.x > map.size.x + reach or at.y > map.size.y + reach

var _nl_rects: Array = []     # nation label rects drawn this frame (province names keep out of them)

## screen position + depth of a unit vector for the current camera
var _cam_v := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
## the camera's sines and cosines and the globe's radius, worked out once per layout (a name tries a dozen places, each one a projection)
func _cam_update() -> void:
	if map.mode == 0: _cam_v = PackedFloat64Array([cos(map.lat0), sin(map.lat0), cos(map.lon0), sin(map.lon0), map.radius_px(), map.view_centre().x, map.view_centre().y])
func _proj_vec(v: Vector3) -> Vector3:
	if map.mode == 0:
		return _project_v(v, _cam_v[0], _cam_v[1], _cam_v[3], _cam_v[2], _cam_v[4], _cam_v[5], _cam_v[6])
	var lon := atan2(v.x, v.z); var lat := asin(clampf(v.y, -1.0, 1.0))
	var pt := map.project(rad_to_deg(lon), rad_to_deg(lat))
	return Vector3(pt.x, pt.y, 1.0)

func _project_v(u: Vector3, c0: float, s0: float, sl: float, cl: float, R: float, cx: float, cy: float) -> Vector3:
	var x := u.x * cl - u.z * sl
	var z0 := u.x * sl + u.z * cl
	var y := u.y * c0 - z0 * s0
	var z := u.y * s0 + z0 * c0
	return Vector3(cx + R * x, cy - R * y, z)


## the demo's label face: Cinzel 500 with 2.4 tracking
static func label_font() -> Font:
	return TBKit.tracked(TBKit._font("display-latin-500-normal", ["display-cyrillic-500-normal"]), 2)

## tests: every name drawn is recorded as [frame, kind, key, position, size] so the smoothness of the names while the camera moves can be measured
static var force_cost_ms := 0.0          # tests: pretend a layout costs this much (a slow phone: the map throttles relayouts while the camera moves)
static var tracing := false
static var trace: Array = []
var phone := false
var ring_c := Vector2(-999.0, -999.0)      # the chosen province (screen px), else far away

## text widths are shaped once per (font, text, size): get_string_size is called dozens of times per name per layout
var _wcache := {}
func _sw(font: Font, s: String, fs: int) -> float:
	var k := "%d|%d|%s" % [font.get_instance_id(), fs, s]
	var v: Variant = _wcache.get(k)
	if v == null:
		if _wcache.size() > 4000: _wcache.clear()
		v = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_wcache[k] = v
	return v

## cost of the last full layout (EMA, ms): the map throttles relayouts while the camera moves on a slow CPU
var last_cost_ms := 0.0

## true when the hovered province changes what is laid out (only the middle zoom tier adds a marker for it)
func hover_matters() -> bool:
	if map == null or g == null: return false
	var psz := prov_px()
	return map.prov_lines_shown() and psz >= 14.0 and psz < 40.0

## on-screen length (logical px) of a body of land along its long axis; falls back to a count-based guess for round nations
func _nation_px(n: int, cnt: int) -> float:
	var ext := _ax_ext[n] if n < _ax_ext.size() else 0.0
	var sc: float = map.radius_px() if map.mode == 0 else map.flat_local()
	if ext > 0.001: return 2.0 * ext * sc
	return sqrt(float(cnt)) * 0.02 * sc

## roughly how far a nation's land reaches from its middle on the screen (logical px): a card beside it stands this far off
func half_height_px(n: int) -> float:
	var ext := _ax_ext[n] if n >= 0 and n < _ax_ext.size() else 0.0
	return ext * 0.8 * (map.radius_px() if map.mode == 0 else map.flat_local())

## a name does not stand on the mark of the chosen province (the card itself is kept clear of by map.keepout_fn)
func pos_hidden_by_ring(core: Vector3) -> bool:
	var pr := _proj_vec(core)
	return Vector2(pr.x, pr.y).distance_to(ring_c) < 26.0

func _label_fonts() -> void:
	var rf := (1 if TBKit.readable_fonts else 0) + (2 if TBKit.serif else 0) + (4 if TBFrame.bezel else 0)
	if _tracked != null and _tracked_for == rf: return
	_tracked_for = rf
	if TBKit.readable_fonts:
		_tracked = TBKit.heavy(); _tracked_own = TBKit.heavy()
	elif TBFrame.bezel:
		_tracked = TBKit.tracked(TBKit.map_face(), 2); _tracked_own = TBKit.tracked(TBKit.map_face(), 2)
	else:
		_tracked = TBKit.tracked(TBKit.heavy(), 1); _tracked_own = TBKit.tracked(TBKit.heavy(), 1)

## halo alpha chosen from the land under the label: pale land gets the full halo, dark land a lighter one (CON-006). Opaque in high contrast.
func _halo_alpha(pos: Vector2) -> float:
	if TBTokens.is_hc(): return 1.0
	var p := map.pick_at(pos)
	if p < 0 or map.lenses == null: return 0.9
	var l := TBLenses.lum(map.lenses.color(p))
	return lerpf(0.78, 1.0, smoothstep(0.08, 0.4, l))

const GENERIC_FIRST := ["Kingdom", "Republic", "Empire", "United", "Grand", "Holy", "Duchy", "Sultanate", "Emirate", "Khanate", "Principality", "Confederation", "Democratic", "Central", "South", "North", "West", "East", "Federal", "Islamic", "People's", "Federated", "Commonwealth", "State", "Free", "New", "Papal", "Sacred"]
const NAME_PREFIXES := ["People's Republic of ", "Islamic Republic of ", "Federal Republic of ", "United Republic of ", "Kingdom of the ", "Kingdom of ", "Republic of the ", "Republic of ", "Empire of ", "Grand Duchy of ", "Duchy of ", "Sultanate of ", "Emirate of ", "Principality of ", "Confederation of "]
func _core_name(txt: String) -> String:
	if txt.begins_with("Democratic Republic of the "): return "DR " + txt.substr(27)             # "DR Congo", not a second "Congo"
	for pre in NAME_PREFIXES:
		if txt.begins_with(pre) and txt.length() > pre.length() + 2: return txt.substr(pre.length())
	return txt

func _two_lines(txt: String) -> PackedStringArray:
	var out := PackedStringArray()
	if txt.length() <= 14 or not txt.contains(" "): return out
	var words := txt.split(" ")
	var best := 0; var bd := 999
	for i in range(1, words.size()):
		var a := " ".join(words.slice(0, i)); var b := " ".join(words.slice(i))
		var d := absi(a.length() - b.length())
		if d < bd: bd = d; best = i
	out.append(" ".join(words.slice(0, best))); out.append(" ".join(words.slice(best)))
	return out

## nation names (Cinzel 700 cream, 2 px halo, never faded, own realm in the heavier face): bigger nations get bigger text; a name that
## collides with a marker, a HUD panel, the order arrow or a higher-priority name slides along the nation's axis, wraps to two lines,
## drops to its first word, and is dropped only when none of that fits.
## armies are drawn in the lenses about armies (the plain political map, Military, Wars); every other lens is about something else and keeps them off the map
const ARMY_LENSES := ["political", "military", "wars"]
var quiet := false                    # the campaign replay: names only, no army counters
func armies_shown() -> bool: return not quiet and (map.lenses == null or ARMY_LENSES.has(map.lenses.mode))
## in the Routes lens only the countries a route leads to carry a name, and nothing else is lettered
func _routes_lens() -> bool: return map.lenses != null and map.lenses.mode == "routes"
func _on_a_route(n: int) -> bool:
	var me := g.human_id
	if n == me: return true
	if map.lenses.route_kind != "": return map.lenses.route_lit(n)                  # a picked kind: only its countries
	return g.get_rel(me, n) != 0 or (TBTrade.has(g, me, n))

var _var_cache := {}
## the everyday name of a realm whose full name begins with an adjective: "Russia" where "Russian Empire" has no room, never "Russian"
static var SHORT: Dictionary = {"Austrian Empire": ["Austria", "Австрия", "Avstriya"], "British Empire": ["Britain", "Британия", "Britaniya"], "Russian Empire": ["Russia", "Россия", "Rossiya"], "Russian Federation": ["Russia", "Россия", "Rossiya"],
	"Ottoman Empire": ["Ottomans", "Османы", "Usmonlilar"], "German Empire": ["Germany", "Германия", "Germaniya"], "German Confederation": ["Germany", "Германия", "Germaniya"], "Byzantine Empire": ["Byzantium", "Византия", "Vizantiya"],
	"Roman Empire": ["Rome", "Рим", "Rim"], "Parthian Empire": ["Parthia", "Парфия", "Parfiya"], "Mongol Empire": ["Mongols", "Монголы", "Moʻgʻullar"], "Ptolemaic Kingdom": ["Egypt", "Египет", "Misr"], "Nabatean Kingdom": ["Nabatea", "Набатея", "Nabateya"],
	"Dutch Republic": ["Netherlands", "Нидерланды", "Niderlandiya"], "Batavian Republic": ["Batavia", "Батавия", "Bataviya"], "Helvetic Republic": ["Helvetia", "Гельвеция", "Gelvetsiya"], "Icelandic Commonwealth": ["Iceland", "Исландия", "Islandiya"],
	"Mauryan Empire": ["Maurya", "Маурьи", "Maurya"], "Teutonic Knights": ["Teutons", "Тевтоны", "Tevtonlar"], "Austria-Hungary": ["Austria", "Австрия", "Avstriya"],
	"United Kingdom": ["Britain", "Британия", "Britaniya"], "United States of America": ["United States", "США", "AQSh"], "Central Asian Khanates": ["Khanates", "Ханства", "Xonliklar"],
	"Timurid Empire": ["Timurids", "Тимуриды", "Temuriylar"], "Timurid Emirates": ["Timurids", "Тимуриды", "Temuriylar"], "Mughal Empire": ["Mughals", "Моголы", "Boburiylar"], "Safavid Empire": ["Safavids", "Сефевиды", "Safaviylar"],
	"Seljuk Empire": ["Seljuks", "Сельджуки", "Saljuqiylar"], "Seleucid Kingdom": ["Seleucids", "Селевкиды", "Salavkiylar"], "Fatimid Caliphate": ["Fatimids", "Фатимиды", "Fotimiylar"], "Ghaznavid Emirate": ["Ghaznavids", "Газневиды", "Gʻaznaviylar"],
	"Mamluke Sultanate": ["Mamluks", "Мамлюки", "Mamluklar"], "Qing Empire": ["Qing", "Цин", "Szin"], "Ming Empire": ["Ming", "Мин", "Min"], "Spanish Netherlands": ["Netherlands", "Нидерланды", "Niderlandiya"]}
var _short_of := {}                   # full name in the language of the map -> its short form
var _short_lang := ""
func _short(txt: String) -> String:
	if _short_lang != TBI18n.lang:
		_short_lang = TBI18n.lang; _short_of.clear(); _var_cache.clear()
		var li: int = maxi(0, ["en", "ru", "uz"].find(TBI18n.lang))
		for k in SHORT: _short_of[TBI18n.nation(k)] = SHORT[k][li]
	return String(_short_of.get(txt, ""))

## can a realm be called by its first word alone? "Khmer Empire": yes. "Costa Rica", "French Guiana", "Golden Horde", or any name in Russian or Uzbek ("Папская область"): no
const REALM_WORDS := ["empire", "khanate", "khanates", "caliphate", "sultanate", "emirate", "emirates", "shogunate", "confederacy", "dynasty", "states", "kingdom"]
func _first_says_it(txt: String) -> bool:
	if TBI18n.lang != "en": return false
	var w := txt.split(" ")
	return w.size() == 2 and REALM_WORDS.has(w[1].to_lower()) and not GENERIC_FIRST.has(w[0]) and not (w[0].ends_with("ish") or w[0].ends_with("ese") or w[0].ends_with("ern") or w[0].ends_with("an") and w[0] != "Han" or w[0].ends_with("id") or w[0].ends_with("al"))

func _name_variants(txt: String, atlas: bool) -> Array:
	var short := _short(txt)
	var key := txt + ("|A" if atlas else "|N")
	var cached: Variant = _var_cache.get(key)
	if cached != null: return cached
	var variants: Array = [[txt]]
	var two := _two_lines(txt)
	if not two.is_empty(): variants.append([two[0], two[1]])
	var core_name := _core_name(txt)
	if core_name != txt: variants.append([core_name])                      # "Kingdom of the Two Sicilies" -> "Two Sicilies"
	if short != "": variants.append([short])
	elif _first_says_it(txt): variants.append([txt.split(" ")[0]])
	if atlas:
		for vi in variants.size(): variants[vi] = (variants[vi] as Array).map(func(t: String) -> String: return t.to_upper())
	if _var_cache.size() > 800: _var_cache.clear()
	_var_cache[key] = variants
	return variants

## TBVision.sees_fast, with the answer for a whole nation (friendly, spied on, an ally...) worked out once per layout instead of once per province
var _fog_n := PackedByteArray()
func _sees(p: int, me: int) -> bool:
	if g.human_id <= 0: return true
	var c: int = g.occupier[p] if g.occupier[p] != 0 else g.owner[p]
	if c == me or c == 0: return true
	var m: int = _fog_n[c]
	if m == 0:
		m = 1 if TBVision.nation_seen(g, me, c) else 2
		_fog_n[c] = m
	if m == 1: return true
	return p < TBVision._mask.size() and TBVision._mask[p] != 0

var _chip_n: Array = []            # the boxes of the curved names placed so far
## Write a name along its land. The whole name if it fits at a readable size, else a shorter form; it may run a little off the screen or under a window, but it keeps off other names.
func _place_curved(bd: int, key: int, txt: String, variants: Array, font: Font, prev: Dictionary, mine: bool, rel: int, seen: Dictionary) -> bool:
	var cv: Dictionary = _cv[bd]; var arms: bool = map.flags != null and map.flags.shown
	var mid := _proj_vec(_on_curve(cv, 0.0))
	if map.mode == 0 and (mid.z < 0.42 or _out_of_view(mid, _reach(cv))): return false             # a name wholly off the screen: no place along its line can bring it in
	var tries: Array = []
	for vi in variants.size():
		if (variants[vi] as Array).size() == 1: tries.append(vi)
	var pv: int = int(prev.get("cvi", -1))
	if pv >= 0 and tries.has(pv): tries.erase(pv); tries.push_front(pv)
	var psh: float = float(prev.get("csh", 0.0)); var plf: float = float(prev.get("clf", 0.0)); var pq: float = float(prev.get("cq", 1.0))
	var see := _in_view(cv)                                                              # the stretch of its line that the player can see (radians from the middle)
	if see.y <= see.x: return false
	var whole: bool = see.x <= -float(cv["h"]) + 0.0001 and see.y >= float(cv["h"]) - 0.0001
	if whole and tries.size() > 1:                                                         # all of the country is in view: the full name, unless a shorter one can stand there much larger ("AUSTRIA")
		var fs_of: Array = [0.0, 0.0]
		for j in 2:
			var tj: String = variants[tries.max() if j == 1 else 0][0]; var sj := _span(cv, _sw(font, tj, 100) / 100.0, tj.length())
			if not sj.is_empty(): fs_of[j] = sj["fs"]
		var full_first: bool = float(fs_of[0]) >= float(fs_of[1]) * (0.62 if pv == 0 else 0.80)
		tries.sort(); if not full_first: tries.reverse()
	var plan: Array = []                                                                 # [form, scale]: whole and full size, then a shorter form, then a little smaller
	for q in [1.0, 0.8, 0.64]:
		for vi in tries: plan.append([vi, q])
	if pv >= 0 and pq < 1.0 and tries.has(pv): plan.push_front([pv, pq])
	for step in plan:
		var vi: int = step[0]; var q_s: float = step[1]
		var tx: String = variants[vi][0]
		var em: float = _sw(font, tx, 100) / 100.0
		var sp := _span(cv, em, tx.length())
		if sp.is_empty() or (vi == 0 and tries.size() > 1 and float(sp["fs"]) <= BIG_MIN * TBKit.text_scale + 0.01 and pv != 0): continue
		if q_s < 1.0:
			if whole or float(sp["fs"]) * q_s < maxf(BIG_MIN + 3.0, float(TBKit.min_font())) * TBKit.text_scale: continue          # smaller only where the land is cut by the edge of the view
			sp["fs"] = float(sp["fs"]) * q_s; sp["w"] = float(sp["w"]) * q_s
		var half_a: float = float(sp["w"]) / float(sp["R"]) * 0.5
		if (see.y - see.x) < half_a * 2.0: continue                                             # it does not fit into what can be seen
		var room: float = maxf(0.0, float(cv["h"]) - float(sp["w"]) / float(sp["R"]) * 0.5)
		var up: float = clampf(float(cv["t"]) - float(sp["fs"]) * 0.5 / float(sp["R"]), 0.0, float(sp["fs"]) * 1.5 / float(sp["R"]))
		var s_lo: float = maxf(-room, see.x + half_a); var s_hi: float = minf(room, see.y - half_a)
		if s_hi < s_lo: continue
		var places: Array = [[clampf(psh, s_lo, s_hi), plf]] if pv == vi else []               # where it stood, as long as that is in view; then it is carried along with the edge
		var mid_s: float = clampf(0.0, s_lo, s_hi)
		for sh in [mid_s, clampf(room * 0.45, s_lo, s_hi), clampf(-room * 0.45, s_lo, s_hi), s_hi * 0.95 + s_lo * 0.05, s_lo * 0.95 + s_hi * 0.05]:
			for lf in [0.0, up * 0.6, -up * 0.6, up, -up]: places.append([sh, lf])
		var n: int = _chip_count(sp); var fsz: float = sp["fs"]; var cw: float = float(sp["w"]) / float(n); var w_ang: float = float(sp["w"]) / float(sp["R"])
		var o: Vector3 = cv["o"]; var ax: Vector3 = cv["x"]; var ay: Vector3 = cv["y"]; var cm: float = cv["m"]; var ck: float = cv["k"]; var ca: float = cv["a"]; var cb: float = cv["b"]; var cc: float = cv["c"]
		var globe: bool = map.mode == 0; var vw: float = map.size.x - 24.0; var vh: float = map.size.y - 24.0
		var c0: float = _cam_v[0]; var s0: float = _cam_v[1]; var cl: float = _cam_v[2]; var sl: float = _cam_v[3]; var gr: float = _cam_v[4]; var gx: float = _cam_v[5]; var gy: float = _cam_v[6]
		var full: Array = []                                                             # the boxes of each place, kept for the second round
		full.resize(places.size())
		for strict in [true, false]:                                                     # first a place clear of every marker, then one that a marker may touch
			for pi in places.size():
				var pl: Array = places[pi]
				var sh: float = pl[0]; var lf: float = pl[1]
				if absf(sh) > room + 0.0001 or absf(lf) > float(cv["t"]): continue
				if full[pi] is bool: continue                                              # the first round found it off the screen or on another name: a marker has nothing to do with it
				var chips: Array = []
				var bad := 0; var hid := 0; var clash := false
				if full[pi] != null: chips = full[pi]
				else:
					for i in n:                                                            # (_on_curve and _project_v written out: this is the hottest loop of the map)
						var ds: float = sh + (float(i) + 0.5 - float(n) * 0.5) / float(n) * w_ang
						var qx: float = ds / ck
						var v: Vector3 = (o + ax * (cm + ds) + ay * (lf + ca + cb * qx + cc * qx * qx)).normalized()
						var r: Rect2
						if globe:
							var z0: float = v.x * sl + v.z * cl
							if v.y * s0 + z0 * c0 < 0.30: r = Rect2(-9999, -9999, 1, 1)
							else: r = Rect2(gx + gr * (v.x * cl - v.z * sl) - cw * 0.5, gy - gr * (v.y * c0 - z0 * s0) - fsz * 0.52, cw, fsz * 1.04)
						else:
							var pr := _proj_vec(v); r = Rect2(pr.x - cw * 0.5, pr.y - fsz * 0.52, cw, fsz * 1.04)
						chips.append(r)
						for sq in _stem: if (sq as Rect2).intersects(r): clash = true
						if clash: break
						if arms and i > 0 and r.position.distance_squared_to((chips[i - 1] as Rect2).position) < cw * cw * 0.72: clash = true; break          # so near the edge of the globe that its letters would run together
						if r.position.x < -9000.0: hid += 1
						elif r.end.x < 24.0 or r.position.x > vw or r.end.y < 40.0 or r.position.y > vh or _blocked(r): hid += 1
						if hid > 0: clash = true; break                                       # a name is read whole: no letter off the screen or under a window
					if not clash:
						for c in chips:
							var r2: Rect2 = c
							if r2.position.x < -9000.0: continue
							if _hits_order(r2): clash = true; break
							for q in _chip_n:
								if (q as Rect2).intersects(r2): clash = true; break
							if not clash:
								for q in _nl_rects:
									if (q as Rect2).intersects(r2): clash = true; break
							if not clash:
								for q in mark_rects:
									if (q["rect"] as Rect2).intersects(r2): clash = true; break
							if clash: break
					full[pi] = false if clash else chips
					if clash: continue
				var lim: int = 0 if strict else n
				for c in chips:
					var r3: Rect2 = c
					if r3.position.x < -9000.0: continue
					if _hits_marker(r3.grow_individual(-r3.size.x * 0.12, -r3.size.y * 0.16, -r3.size.x * 0.12, -r3.size.y * 0.16)):
						bad += 1
						if bad * 4 > lim: break
				if bad * 4 > lim: continue
				for c in chips:
					if (c as Rect2).position.x > -9000.0: _chip_n.append((c as Rect2).grow(2.0)); _nl_rects.append((c as Rect2).grow(2.0))
				var old: Dictionary = _nc.get(key, {})
				var same: bool = old.has("cv") and String(old.get("tx", "")) == tx
				var a0: float = float(old.get("a", 0.0)) if TBKit.motion_ok() else 1.0
				if not old.is_empty() and not same and a0 > 0.05 and TBKit.motion_ok():               # another form of the name: one fades into the other
					var ghost: Dictionary = old.duplicate(); ghost["t"] = 0.0; ghost.erase("miss"); _nc["g%d" % key] = ghost; a0 = 0.0
				var o0: float = float(old["sh"]) + float(old.get("so", 0.0)) - sh if same and TBKit.motion_ok() else 0.0            # it slides along its line to a new place
				var l0: float = float(old["lf"]) + float(old.get("lo", 0.0)) - lf if same and TBKit.motion_ok() else 0.0
				_nc[key] = {"cv": cv, "tx": tx, "em": em, "sh": sh, "so": o0, "lf": lf, "lo": l0, "q": q_s, "qo": (float(old.get("q", 1.0)) + float(old.get("qo", 0.0)) - q_s) if same and TBKit.motion_ok() else 0.0, "v": _on_curve(cv, sh, lf), "font": font, "mine": mine, "rel": rel, "a": a0, "t": 1.0}
				_nstate[key] = {"cvi": vi, "csh": sh, "clf": lf, "cq": q_s}
				seen[key] = true
				return true
	return false

## the letters of a curved name, each standing on the line: their middles in ems from the start (kerned), worked out once per name
var _lcache := {}
func _letters(font: Font, tx: String) -> PackedFloat32Array:
	var k := "%d|%s" % [font.get_instance_id(), tx]
	if _lcache.has(k): return _lcache[k]
	if _lcache.size() > 400: _lcache.clear()
	var out := PackedFloat32Array(); var x := 0.0
	for i in tx.length():
		var nx: float = font.get_string_size(tx.substr(0, i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0
		out.append((x + nx) * 0.5); x = nx
	_lcache[k] = out
	return out

## the glyphs a letter is made of at a size: [font, glyph, offset], shaped once (a letter used to be shaped and looked up again for every pass of every frame)
var _gcache := {}
func _glyphs(font: Font, ch: String, fs: int) -> Array:
	var k := "%d|%s|%d" % [font.get_instance_id(), ch, fs]
	var got: Variant = _gcache.get(k)
	if got != null: return got
	if _gcache.size() > 1200: _gcache.clear()
	var out: Array = []; var ts := TextServerManager.get_primary_interface()
	var line := TextLine.new(); line.add_string(ch, font, fs)
	var x := 0.0
	for gl in ts.shaped_text_get_glyphs(line.get_rid()):
		if (gl["font_rid"] as RID).is_valid(): out.append([gl["font_rid"], int(gl["index"]), Vector2(x, 0.0) + (gl["offset"] as Vector2)])
		x += float(gl["advance"])
	_gcache[k] = out
	return out

const RASTER := [14, 18, 23, 30, 38, 48, 62, 80, 104, 134]          # letters are cut at these sizes and scaled between them: the size may glide with the zoom
func _draw_curved(c: CanvasItem, key: Variant, e: Dictionary, al: float) -> void:
	var cv: Dictionary = e["cv"]; var tx: String = e["tx"]; var font: Font = e["font"]
	var sp := _span(cv, float(e["em"]), tx.length())
	if sp.is_empty(): return
	var qf: float = float(e.get("q", 1.0)) + float(e.get("qo", 0.0)); var coming: bool = float(e["t"]) > 0.0 and al < 1.0
	sp["fs"] = float(sp["fs"]) * qf; sp["sp"] = float(sp["sp"]) * qf; sp["w"] = float(sp["w"]) * qf
	if not coming and al < 1.0:                                                              # leaving: the letters drift a little apart as they fade
		var ex: float = (1.0 - al) * float(sp["fs"]) * 0.12
		sp["sp"] = float(sp["sp"]) + ex; sp["w"] = float(sp["w"]) + ex * float(maxi(0, tx.length() - 1))
	var R: float = sp["R"]; var fs: float = sp["fs"]; var gap: float = sp["sp"]; var sh: float = float(e["sh"]) + float(e["so"]); var lf: float = float(e["lf"]) + float(e["lo"])
	var mids := _letters(font, tx)
	var rs: int = RASTER[RASTER.size() - 1]
	for q in RASTER:
		if float(q) >= fs * 0.98: rs = q; break
	var k: float = fs / float(rs)
	var asc: float = float(rs) * 0.345                                                  # half of a capital's height: the letters straddle the line
	var n: int = tx.length(); var x0: float = -float(sp["w"]) * 0.5
	var pos := PackedVector2Array(); var ang := PackedFloat32Array(); var lit := PackedFloat32Array(); var half := PackedFloat32Array()
	for i in n:
		var s: float = sh + (x0 + mids[i] * fs + gap * float(i)) / R
		var pr := _proj_vec(_on_curve(cv, s, lf)); var p2 := _proj_vec(_on_curve(cv, s + 0.004, lf))
		pos.append(Vector2(pr.x, pr.y)); ang.append(atan2(p2.y - pr.y, p2.x - pr.x)); lit.append(clampf((pr.z - 0.22) * 6.0, 0.0, 1.0) if map.mode == 0 else 1.0)
		half.append(_sw(font, tx[i], rs) * 0.5)
	if tracing: trace.append([Engine.get_frames_drawn(), "n", str(key), pos[n / 2], fs, al])
	if coming:                                                                               # arriving: written from the first letter to the last
		for i in n: lit[i] *= smoothstep(0.0, 1.0, clampf(al * 1.9 - 0.9 * float(i) / float(maxi(1, n - 1)), 0.0, 1.0))
		al = 1.0
	var big: float = clampf((fs - 16.0) / 34.0, 0.0, 1.0)                                      # large names sit in the land, small ones on it
	var face: Color = Color(TBTokens.c("cream"), al * lerpf(0.98, 0.80, big)) if not bool(e["mine"]) else Color(TBTokens.c("cream").lerp(TBTokens.c("brass_lt"), 0.35), al * lerpf(1.0, 0.90, big))
	var ink := TBTokens.c("bar_0")
	var ci := c.get_canvas_item(); var ts := TextServerManager.get_primary_interface()
	var see: Array = []                                                                        # the letters in view: index, glyph runs, where the letter starts
	for i in n:
		if tx[i] == " " or lit[i] <= 0.01: continue
		if pos[i].x < -40.0 or pos[i].y < -40.0 or pos[i].x > map.size.x + 40.0 or pos[i].y > map.size.y + 40.0: continue
		see.append([i, _glyphs(font, tx[i], rs), Transform2D(ang[i], Vector2(k, k), 0.0, pos[i])])
	var o0: int = int(9.0 / k); var o1: int = int(maxf(3.0, 3.6 / k))
	for pass_i in 3:
		for q in see:
			var i: int = q[0]; var at := Vector2(-half[i], asc)
			RenderingServer.canvas_item_add_set_transform(ci, q[2])
			for gl in q[1]:
				if pass_i == 0: ts.font_draw_glyph_outline(gl[0], ci, rs, o0, at + Vector2(0, 1.5 / k) + gl[2], gl[1], Color(ink, 0.22 * al * lit[i]))
				elif pass_i == 1: ts.font_draw_glyph_outline(gl[0], ci, rs, o1, at + gl[2], gl[1], Color(ink, 0.80 * al * lit[i]))
				else: ts.font_draw_glyph(gl[0], ci, rs, at + gl[2], gl[1], Color(face, face.a * lit[i]))
	c.draw_set_transform(Vector2.ZERO)

var _near := {}                    # place -> every place, the nearest first (places: 11 steps along the long axis x 3 across it)
func _places_from(ci: int, steps: Array) -> Array:
	if not _near.has(ci):
		var l: Array = range(steps.size() * 3)
		var off: Array = [0.0, 0.35, -0.35]
		var here := Vector2(float(steps[ci / 3]), float(off[ci % 3]))
		l.sort_custom(func(a, b):
			var da: float = here.distance_squared_to(Vector2(float(steps[a / 3]), float(off[a % 3]))); var db: float = here.distance_squared_to(Vector2(float(steps[b / 3]), float(off[b % 3])))
			return da < db if not is_equal_approx(da, db) else a < b)
		_near[ci] = l
	return _near[ci]

func _place_nation_names() -> void:
	_cam_update()
	_nl_rects.clear()
	if hold or map.names_off(): _fade_unseen(_nc, {}, false); return
	phone = map.size.y < 560.0
	ring_c = Vector2(-999.0, -999.0)
	if map.selected >= 0 and g.human_id != 0:
		var rp := map.project(g.world.vlon[map.selected], g.world.vlat[map.selected])
		if rp.z > 0.0: ring_c = Vector2(rp.x, rp.y)
	var seen := {}
	if map.zoom > name_switch(): _fade_unseen(_nc, seen, false); return
	_label_fonts()
	var N1 := g.N1
	_rebuild_cores()
	var order: Array = []                                                  # of bodies: homes and the lands abroad, the largest first
	var routes_only := _routes_lens() and g.human_id != 0
	var cnt := _b_cnt
	var hn: int = g.human_id
	for b in range(1, _b_n.size()):
		var bn: int = _b_n[b]
		if cnt[b] >= 3 and g.alive[bn] != 0 and bn != g.rebel and (not routes_only or _on_a_route(bn)): order.append(b)
	order.sort_custom(func(a, b):                                                # your own realm is placed first; a home before a land abroad of the same size
		var ha: bool = _b_n[a] == hn; var hb: bool = _b_n[b] == hn
		if ha != hb: return ha
		if cnt[a] != cnt[b]: return cnt[a] > cnt[b]
		return _b_key[a] < _b_key[b])
	var shown := 0
	var lens_wars: bool = map.lenses.mode == "wars"
	var tsc := TBKit.text_scale
	var mnx := 16.0
	var strong_on := strong()
	var steps := [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.2, -1.2, 1.6, -1.6]
	var all_ci: Array = range(steps.size() * 3)
	var curved: bool = map.relief_look() and not strong_on
	var arms: bool = map.flags != null and map.flags.shown                  # the globe of the title and of the ages: a country is known by its arms, so a name stands on its own land or not at all
	_chip_n.clear()
	for bd in order:
		if shown >= 70: break
		var n: int = _b_n[bd]; var key: int = _b_key[bd]
		var core: Vector3 = _core_v[bd]
		if core == Vector3.ZERO: continue
		var prev: Dictionary = _nstate.get(key, {})
		var fs := int(clampf(8.0 + sqrt(float(cnt[bd])) * 0.9 * minf(map.zoom, 2.2), 12.0, 20.0) * tsc)
		fs = clampi(maxi(fs, TBKit.min_font()), TBKit.min_font(), 44)
		var mine: bool = n == g.human_id
		var font: Font = _tracked_own if mine else _tracked
		var txt: String = g.dname(n)
		if lens_wars and map.lenses.war_bloc.size() > n and map.lenses.war_bloc[n] >= 0: txt += " " + char(65 + map.lenses.war_bloc[n] % 26)
		var rel := -1 if mine else g.get_rel(g.human_id, n)
		var atlas: bool = map.atlas_look() and not TBKit.readable_fonts
		var variants: Array = _name_variants(txt, atlas)                     # the ways a name can be written: whole, on two lines, without its "Kingdom of", its first word (worked out once per name)
		if atlas:                                                           # Bezel: Cinzel 500, uppercase, +2.4 tracking, #CFC4A6 over a 4 wide #06080c stroke, .92
			font = label_font()
			var px_w := _nation_px(bd, cnt[bd])
			if px_w < (50.0 if phone else 70.0): continue                   # the demo hides a name once its nation is narrower than 70 units on screen
			fs = int(clampf(px_w / (txt.length() * 0.7), 10.0, 15.0 if phone else (34.0 if map.relief_look() and px_w > 620.0 else 23.0)) * tsc)        # a country larger than the view is written large, wherever its name has to stand
			fs = clampi(maxi(fs, TBKit.min_font()), TBKit.min_font(), 44)
			if ring_c.x > -900.0 and pos_hidden_by_ring(core): continue
			if curved and _cv[bd] != null and _place_curved(bd, key, txt, variants, font, prev, mine, rel, seen): shown += 1; continue
		if prev.has("fs") and absi(fs - int(prev["fs"])) <= 1: fs = int(prev["fs"])     # the size follows the nation's size on screen, but a point either way is not worth a change
		var vinfo: Array = []                                               # what does not depend on where the name goes: measured once per name, not once per try
		for vr in variants:
			var vlines: Array = vr
			var vw := 0.0
			for ln in vlines: vw = maxf(vw, _sw(font, ln, fs))
			vinfo.append([vlines, font.get_height(fs), vw, float(fs) + 4.0 if (strong_on and (mine or rel >= 1)) else 0.0])
		var placed_ok := false
		var ext := _ax_ext[bd]
		var perp := core.cross(_ax_dir[bd]).normalized() if _ax_dir[bd] != Vector3.ZERO else Vector3.ZERO
		var cis: Array = all_ci
		if map.mode == 0 and _out_of_view(_proj_vec(core), _cam_v[4] * 0.36): continue       # no place for it lies further than .22 along and .12 across from here
		var pref_ci := int(prev.get("ci", -1))
		if pref_ci >= 0:                                                    # where it stood and how it was written come first: it stays while it still fits
			cis = _places_from(pref_ci, steps)                                # and when it has to step aside it takes the nearest free place, not the first of a fixed list
		var vorder: Array = range(vinfo.size())
		var pref_vi := int(prev.get("vi", -1))
		if atlas and fs > 23 * tsc and vinfo.size() > 1 and (variants[-1] as Array).size() == 1: vorder.erase(vinfo.size() - 1); vorder.push_front(vinfo.size() - 1)          # a country larger than the view: its everyday name, as it stands along the land when all of it is seen
		if pref_vi >= 2 and pref_vi < vinfo.size(): vorder.erase(pref_vi); vorder.push_front(pref_vi)          # a shortened form it was written in stays
		if vinfo.size() > 1 and (vinfo[1][0] as Array).size() == 2:                                            # a long name goes on two lines when one line is wider than its country shows on screen
			var limit: float = _nation_px(bd, cnt[bd]) * (0.75 if pref_vi == 1 else 0.9)                         # (and returns to one line only once there is clear room: no flicker at the edge)
			if float(vinfo[0][2]) > limit: vorder.erase(1); vorder.push_front(1)
		var roomy: bool = atlas and _nation_px(bd, cnt[bd]) > float(vinfo[vorder[0]][2]) * 1.3
		for at_i in cis.size() * (2 if roomy and not arms else 1):                       # a country with room for its name: first a place where both its ends lie on its own land
			if placed_ok: break
			var ci: int = cis[at_i % cis.size()]; var strict: bool = (roomy or arms) and at_i < cis.size()
			var st: float = steps[ci / 3]
			var ps: float = [0.0, 0.35, -0.35][ci % 3]
			if (st != 0.0 or ps != 0.0) and (ext <= 0.001 or _ax_dir[bd] == Vector3.ZERO): continue
			var a: float = clampf(st * ext, -0.22, 0.22)               # never drift far from the body of the nation
			var v := core
			if st != 0.0 or ps != 0.0:
				v = (core * cos(a) + _ax_dir[bd] * sin(a)).normalized()
				v = (v * cos(clampf(ps * ext, -0.12, 0.12)) + perp * sin(clampf(ps * ext, -0.12, 0.12))).normalized()
			var pr := _proj_vec(v)
			if map.mode == 0 and pr.z < 0.5: continue                      # near the globe's edge a name is squeezed to a sliver and faint: not worth drawing
			if ci != 0:                                                     # a name that has to step aside stays on its own land
				var ow := _owner_at(v)
				if ow != n and (ow > 0 or arms): continue
			if strict:
				var hx: float = float(vinfo[vorder[0]][2]) * 0.36; var ends := true
				var east: Vector3 = Vector3(_cam_v[2], 0.0, -_cam_v[3]) * (hx / maxf(_cam_v[4], 1.0)) if map.mode == 0 else Vector3(v.z, 0.0, -v.x) * (hx / maxf(map.flat_scale(), 1.0))
				for sg in [-1.0, 1.0]:
					var oe := _owner_at((v + east * float(sg)).normalized())
					if oe > 0 and oe != n: ends = false
					elif arms and oe != n and ci != 0: ends = false
				if not ends: continue
			var pos := Vector2(pr.x, pr.y)
			for vi in vorder:
				var vv: Array = vinfo[vi]
				var lines: Array = vv[0]
				var lh: float = vv[1]
				var w: float = vv[2]
				var gw: float = vv[3]
				var rect := Rect2(pos - Vector2((w + gw) * 0.5, lh * lines.size() * 0.5), Vector2(w + gw, lh * lines.size())).grow(3.0)
				if rect.position.x < mnx or rect.position.y < 56.0 or rect.end.x > map.size.x - mnx or rect.end.y > map.size.y - mnx: continue
				if _blocked(rect) or _hits_marker(rect) or _hits_order(rect): continue
				var clash := false
				for r in _nl_rects:
					if (r as Rect2).intersects(rect): clash = true; break
				if clash: continue
				_nl_rects.append(rect); shown += 1; placed_ok = true
				var old: Dictionary = _nc.get(key, {})
				var off: Vector2 = old.get("off", Vector2.ZERO)                     # a glide still running carries on
				var a0: float = float(old.get("a", 0.0 if TBKit.motion_ok() else 1.0))
				if old.has("cv") and a0 > 0.05 and TBKit.motion_ok():
					var gh: Dictionary = old.duplicate(); gh["t"] = 0.0; gh.erase("miss"); _nc["g%d" % key] = gh; a0 = 0.0
				elif not old.is_empty() and a0 > 0.05 and TBKit.motion_ok() and ((old["v"] as Vector3).distance_to(v) > 0.0005 or int((old["lines"] as Array).size()) != lines.size()):
					var op := _proj_vec(old["v"])                                   # where the name stood a moment ago
					var d := Vector2(op.x, op.y) - pos
					if d.length() > 70.0:                                           # a long way: the old name fades out where it stood while the new one fades in
						var ghost: Dictionary = old.duplicate(); ghost["t"] = 0.0; ghost.erase("miss")
						_nc["g%d" % key] = ghost
						a0 = 0.0; off = Vector2.ZERO
					else: off = d + off                                             # a short way: it slides there
				_nc[key] = {"v": v, "lines": lines, "font": font, "fs": fs, "lh": lh, "w": w, "gw": gw, "atlas": atlas, "ha": _halo_alpha(pos), "mine": mine, "rel": rel,
					"a": a0, "t": 1.0, "off": off}
				_nstate[key] = {"ci": ci, "vi": vi, "fs": fs}
				seen[key] = true
				break
	_fade_unseen(_nc, seen)

## this frame's marker rectangles in a coarse grid: a name's try meets only the few markers near it (it was every marker, for every try of every name)
var _mgrid := {}
var _mgrid_n := -1
func _hits_marker(r: Rect2) -> bool:
	if _mgrid_n != _frame_rects.size():
		_mgrid.clear(); _mgrid_n = _frame_rects.size()
		for fr in _frame_rects:
			var q: Rect2 = fr
			for gx in range(int(floor(q.position.x / 48.0)), int(floor(q.end.x / 48.0)) + 1):
				for gy in range(int(floor(q.position.y / 48.0)), int(floor(q.end.y / 48.0)) + 1):
					var key := Vector2i(gx, gy)
					if not _mgrid.has(key): _mgrid[key] = []
					_mgrid[key].append(q)
	for gx in range(int(floor(r.position.x / 48.0)), int(floor(r.end.x / 48.0)) + 1):
		for gy in range(int(floor(r.position.y / 48.0)), int(floor(r.end.y / 48.0)) + 1):
			var cell: Variant = _mgrid.get(Vector2i(gx, gy))
			if cell == null: continue
			for q in cell:
				if (q as Rect2).intersects(r): return true
	return false

func _hits_order(r: Rect2) -> bool:
	return not _order_box.size.is_zero_approx() and _order_box.intersects(r)

## relation glyph beside a nation name in colour-vision / high-contrast modes: swords (war), linked rings (ally), hourglass (truce), ring + square (own)
func _rel_glyph(c: Vector2, rel: int, mine: bool, fs: int, ha: float, ci: CanvasItem = null) -> void:
	var cv: CanvasItem = ci if ci != null else self
	var sz := float(fs)
	cv.draw_circle(c, sz * 0.62, _a(tk("table"), ha))
	if mine:
		cv.draw_arc(c, sz * 0.32, 0.0, TAU, 16, tk("brass_lt"), 1.5, true)
		cv.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), tk("brass_lt"))
	elif rel == 1: TBGlyph.draw(cv, "swords", c, sz * 0.9, tk("neg_bar"), 1.6)
	elif rel == 3 or rel == 4: TBGlyph.draw(cv, "link", c, sz * 0.9, tk("info_bar"), 1.6)
	elif rel == 2: TBGlyph.draw(cv, "hourglass", c, sz * 0.9, tk("cream"), 1.5)

## province names when zoomed in far enough to read them (Alegreya 500 12+, cream, halo; no overlaps, capitals in Alegreya 700)
func _place_province_names() -> void:
	var seen := {}
	if map.zoom < name_switch(): _fade_unseen(_pc, seen, false); return
	var f: Font = TBKit.body()
	var fb: Font = TBKit.body_b()
	var fs0 := TBKit.fs(12.0); var fs1 := TBKit.fs(14.0)
	var ways: Array = map.routes.march_lines() if map.routes != null else []
	var placed: Array = _frame_rects.duplicate()     # markers claim their space first
	placed.append_array(_nl_rects)
	var shown := 0
	var R := map.radius_px(); var cx := map.view_centre().x; var cy := map.view_centre().y
	var c0 := cos(map.lat0); var s0 := sin(map.lat0); var cl := cos(map.lon0); var sl := sin(map.lon0)
	var unit_a := _unit
	var tagged := {}                                   # a province with a price on it carries its name under the price
	for mr in mark_rects: tagged[int(mr["p"])] = mr["rect"]
	var towns_low: Dictionary = map.feet(); var town_rects: Array = map.stood_on()
	var order: Array = []                              # the names shown last time first: they keep their place, new ones take what is left
	var first := {}
	for p in _stars:                                   # a capital's star always has its name by it
		if float(_stars[p]["t"]) > 0.5: order.append(p); first[p] = true
	for p in _pc:
		if float((_pc[p] as Dictionary)["t"]) > 0.5 and not first.has(p): order.append(p); first[p] = true
	for p in g.P:
		if not first.has(p): order.append(p)
	for p in order:
		if shown >= 70: break
		var pos: Vector2
		if map.mode == 0:                                              # the globe's projection inline (the same sums as _project_v)
			var u: Vector3 = unit_a[p]
			var z0 := u.x * sl + u.z * cl
			if u.y * s0 + z0 * c0 < 0.3: continue
			pos = Vector2(cx + R * (u.x * cl - u.z * sl), cy - R * (u.y * c0 - z0 * s0))
		else:
			var pt := map.project(g.world.vlon[p], g.world.vlat[p])
			pos = Vector2(pt.x, pt.y)
		if pos.x < 20 or pos.y < 70 or pos.x > map.size.x - 20 or pos.y > map.size.y - 20: continue
		var txt: String = TBI18n.place(g.pname(p))
		var cap := g.capital[p] != 0
		var ff: Font = fb if cap else f; var fs := fs1 if cap else fs0       # a capital's name is the larger
		var tw := Vector2(_sw(ff, txt, fs), ff.get_height(fs))
		var off := Vector2(0, 8)
		if tagged.has(p):
			var tr: Rect2 = tagged[p]; off = Vector2(tr.get_center().x, tr.end.y + 4.0) - pos
		elif towns_low.has(p): off.y = maxf(8.0, float(towns_low[p]))          # a name stands under its town,
		if _stars.has(p) and float(_stars[p]["t"]) > 0.5: off.y = maxf(off.y, 10.5)                          # its capital star
		if _pl.has(p) and float(_pl[p]["t"]) > 0.5 and not tagged.has(p): off.y = maxf(off.y, float(_pl[p].get("foot", 0.0)) + 2.5)          # and the army before it
		var rect := Rect2(pos + off + Vector2(-tw.x * 0.5, 0), tw).grow(2.0)
		if not ways.is_empty() and _on_a_way(ways, rect):                       # an army's way runs through it: the name steps to one side of the arrow
			var was: float = float((_pc[p]["under"] as Vector2).x) if _pc.has(p) else 0.0; var hit := true
			for sx in ([1.0, -1.0] if was >= 0.0 else [-1.0, 1.0]):
				var o2 := Vector2(float(sx) * (tw.x * 0.5 + 11.0), -tw.y * 0.5); var r2 := Rect2(pos + o2 + Vector2(-tw.x * 0.5, 0), tw).grow(2.0)
				if not _on_a_way(ways, r2): off = o2; rect = r2; hit = false; break
			if hit: continue
		var clash := _blocked(rect) or _hits_order(rect)
		for r in placed:
			if clash: break
			if r.intersects(rect): clash = true
		for q in town_rects:
			if clash: break
			if int(q[0]) != p and (q[1] as Rect2).intersects(rect): clash = true
		if clash: continue
		placed.append(rect); shown += 1
		var old: Dictionary = _pc.get(p, {})
		_pc[p] = {"p": p, "under": off, "txt": txt, "ff": ff, "fs": fs, "own": g.owner[p] == g.human_id, "tw": tw, "ha": float(old["ha"]) if old.has("ha") else _halo_alpha(pos), "a": float(old.get("a", 0.0 if TBKit.motion_ok() else 1.0)), "t": 1.0}
		seen[p] = true
	_fade_unseen(_pc, seen)

## does a standing order's arrow cross this box?
func _on_a_way(ways: Array, r: Rect2) -> bool:
	var b := r.grow(3.0)
	for e in ways:
		var line: PackedVector2Array = e["line"]
		for i in range(1, line.size()):
			var a := line[i - 1]; var z := line[i]
			if not Rect2(a, Vector2.ZERO).expand(z).grow(0.5).intersects(b): continue
			var n := maxi(1, int(a.distance_to(z) / 4.0))
			for k in n + 1:
				if b.has_point(a.lerp(z, float(k) / n)): return true
	return false

## every name, at the camera's place right now (called by the names layer each time it redraws)
static var names_us := 0.0                  # tests: average cost of drawing the names (microseconds)
static var names_draws := 0
func _draw_names(c: CanvasItem) -> void:
	if map == null or g == null: return
	var t0 := Time.get_ticks_usec()
	_draw_names_now(c)
	names_us += float(Time.get_ticks_usec() - t0); names_draws += 1

func _draw_names_now(c: CanvasItem) -> void:
	_cam_update()
	var cream := tk("cream"); var halo := tk("table")
	var hc := TBTokens.is_hc()
	var hsz := 5 if hc else 3
	var rl: bool = map.relief_look()
	var mnx := 16.0
	for n in _nc:
		var e: Dictionary = _nc[n]
		var al: float = e["a"]
		if al <= 0.01: continue
		if e.has("cv"): _draw_curved(c, n, e, al); continue
		var pr := _proj_vec(e["v"])
		if map.mode == 0 and pr.z < 0.2: continue
		var pos := Vector2(pr.x, pr.y) + (e["off"] as Vector2 if e.has("off") else Vector2.ZERO)
		var lines: Array = e["lines"]; var font: Font = e["font"]; var fs: int = e["fs"]
		var lh: float = e["lh"]; var w: float = e["w"]; var gw: float = e["gw"]
		var rect := Rect2(pos - Vector2((w + gw) * 0.5, lh * lines.size() * 0.5), Vector2(w + gw, lh * lines.size())).grow(3.0)
		if rect.position.x < mnx - 8.0 or rect.position.y < 48.0 or rect.end.x > map.size.x - mnx + 8.0 or rect.end.y > map.size.y - mnx + 8.0: continue
		var ha: float = float(e["ha"]) * al
		var tx := rect.position.x + 3.0 + gw
		for li in lines.size():
			var ln: String = lines[li]
			var lw := _sw(font, ln, fs)
			var bp := Vector2(roundf(tx + (w - lw) * 0.5), roundf(rect.position.y + 3.0 + lh * li + font.get_ascent(fs)))
			if tracing: trace.append([Engine.get_frames_drawn(), "n", "%s:%d" % [str(n), li], bp, fs, al])
			if bool(e["atlas"]):
				if rl:                                                                  # over hills and lighter ground: a soft wide shade, a firm rim and brighter letters
					c.draw_string_outline(font, bp + Vector2(0, 1), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color(0.0235, 0.0314, 0.0471, 0.26 * al))
				c.draw_string_outline(font, bp, ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0.0235, 0.0314, 0.0471, 0.92 * al))
				c.draw_string(font, bp, ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.945, 0.910, 0.812, al) if rl else Color(0.812, 0.769, 0.651, 0.92 * al))
			else:
				c.draw_string_outline(font, bp, ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, hsz, _a(halo, ha))
				c.draw_string(font, bp, ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _a(cream, al))
		if gw > 0.0: _rel_glyph(Vector2(rect.position.x + 3.0 + float(fs) * 0.5, rect.get_center().y), int(e["rel"]), bool(e["mine"]), fs, ha, c)
	if _pc.is_empty(): return
	var R := map.radius_px(); var cx := map.view_centre().x; var cy := map.view_centre().y
	var c0 := cos(map.lat0); var s0 := sin(map.lat0); var cl := cos(map.lon0); var sl := sin(map.lon0)
	var unit_a := _unit
	var abroad := cream.lerp(tk("table"), 0.16)               # your own places read first
	for p in _pc:
		var e: Dictionary = _pc[p]
		var al: float = e["a"]
		if al <= 0.01: continue
		var pos: Vector2
		if map.mode == 0:
			var u: Vector3 = unit_a[p]
			var z0 := u.x * sl + u.z * cl
			if u.y * s0 + z0 * c0 < 0.25: continue
			pos = Vector2(cx + R * (u.x * cl - u.z * sl), cy - R * (u.y * c0 - z0 * s0))
		else:
			var pt := map.project(g.world.vlon[p], g.world.vlat[p])
			pos = Vector2(pt.x, pt.y)
		if pos.x < 12 or pos.y < 62 or pos.x > map.size.x - 12 or pos.y > map.size.y - 12: continue
		var ff: Font = e["ff"]; var fs: int = e["fs"]; var tw: Vector2 = e["tw"]
		var off: Vector2 = e["under"]; if al < 1.0: off.y += (1.0 - al) * 4.0
		var bp := Vector2(roundf(pos.x + off.x - tw.x * 0.5), roundf(pos.y + off.y + ff.get_ascent(fs)))
		if tracing: trace.append([Engine.get_frames_drawn(), "p", str(p), bp, fs, al])
		c.draw_string_outline(ff, bp, String(e["txt"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, hsz, _a(tk("table"), float(e["ha"]) * al))
		c.draw_string(ff, bp, String(e["txt"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _a(cream if hc or bool(e["own"]) or p == map.selected else abroad, al))

## true when r overlaps nothing placed so far (and records it)
func _claim(grid: Dictionary, r: Rect2) -> bool:
	var x0 := int(floor(r.position.x / 32.0)); var x1 := int(floor(r.end.x / 32.0))
	var y0 := int(floor(r.position.y / 24.0)); var y1 := int(floor(r.end.y / 24.0))
	for cx in range(x0, x1 + 1):
		for cy in range(y0, y1 + 1):
			var cell: Array = grid.get(Vector2i(cx, cy), [])
			for q in cell:
				if (q as Rect2).intersects(r): return false
	for cx in range(x0, x1 + 1):
		for cy in range(y0, y1 + 1):
			var key := Vector2i(cx, cy)
			if not grid.has(key): grid[key] = []
			grid[key].append(r)
	return true

## screen position + visibility for province p given the map camera
func _project(p: int, c0: float, s0: float, sl: float, cl: float, R: float, cx: float, cy: float) -> Vector3:
	return _project_v(_unit[p], c0, s0, sl, cl, R, cx, cy)

# ---------------------------------------------------------------- army markers (stateful: they fade and count)
var _pl := {}                  # province -> {a: alpha, t: target alpha, shown: displayed army, last: army last seen, pop: 0..1, dn: pending delta, dt: delta timer, x, y, tier, extra, gen}
var _frame_rects: Array = []
var _stars := {}               # province -> {a, t, x, y, limb}: capital rings without an army marker
const TIERS := [25, 60, 140]

func _tier(a: int) -> int:
	var t := 0
	for lim in TIERS:
		if a >= lim: t += 1
	return t

func _state(p: int) -> Dictionary:
	var st: Dictionary = _pl.get(p, {})
	if st.is_empty():
		st = {"a": 0.0, "t": 0.0, "shown": float(g.army[p]), "last": g.army[p], "pop": 0.0, "dn": 0, "dt": 0.0, "x": 0.0, "y": 0.0, "tier": _tier(g.army[p]), "limb": 1.0, "extra": 0, "zt": 2, "tx": 0.0, "ty": 0.0}
		_pl[p] = st
	return st

## advance fades, count roll-ups and pops; ask for a redraw while anything is moving
func _process(delta: float) -> void:
	var busy := not _fx.is_empty() or not _ghost.is_empty() or (not _alerts.is_empty() and TBKit.motion_ok())
	var motion := TBKit.motion_ok()
	if not _order.is_empty() and motion and (bool(_order["dashed"]) or Time.get_ticks_msec() - _order_t0 < int(GROW_MS) + 60): busy = true       # the chevrons walk, the arrow runs out
	if g != null:
		if map != null and map.routes != null and map.routes.march_sig() != _march_seen: _march_seen = map.routes.march_sig(); queue_redraw()
		var dead: Array = []
		for p in _pl:
			var st: Dictionary = _pl[p]
			var a: int = g.army[p]
			if a != st["last"]:
				var d: int = a - int(st["last"])
				if st["a"] > 0.2:                      # only visible markers announce changes
					st["pop"] = 1.0 if motion else 0.0
					st["dn"] = int(st["dn"]) + d if float(st["dt"]) > 0.0 else d
					st["dt"] = 1.3
				st["last"] = a
				st["tier"] = _tier(a)
			if not motion:
				if st["a"] != st["t"]: busy = true
				st["a"] = st["t"]; st["shown"] = float(a)
				st["dt"] = maxf(0.0, st["dt"] - delta)
			else:
				if float(st["t"]) > 0.0 and float(st.get("w", 0.0)) > 0.0: st["w"] = float(st["w"]) - delta; busy = true
				else: st["a"] = move_toward(st["a"], st["t"], delta * (3.4 if float(st["t"]) > 0.0 else 6.5))          # it comes up with some weight and leaves quickly
				st["shown"] += (float(a) - st["shown"]) * (1.0 - exp(-11.0 * delta))
				if absf(float(a) - st["shown"]) < 0.5: st["shown"] = float(a)
				st["pop"] = maxf(0.0, st["pop"] - delta * 3.2)
				st["dt"] = maxf(0.0, st["dt"] - delta)
			if st["a"] != st["t"] or st["pop"] > 0.0 or st["dt"] > 0.0 or int(round(st["shown"])) != a: busy = true
			if st["a"] <= 0.0 and st["t"] <= 0.0: dead.append(p)
		for p in dead: _pl.erase(p)
		var sdead: Array = []
		for p in _stars:
			var ss: Dictionary = _stars[p]
			var sa: float = ss["a"]
			ss["a"] = ss["t"] if not motion else move_toward(ss["a"], ss["t"], delta * 6.0)
			if ss["a"] != ss["t"] or sa != ss["a"]: busy = true
			if ss["a"] <= 0.0 and ss["t"] <= 0.0: sdead.append(p)
		for p in sdead: _stars.erase(p)
	if busy: queue_redraw()

func _screen(p: int, c0: float, s0: float, sl: float, cl: float, R: float, cx: float, cy: float) -> Vector3:
	if map.mode == 0:
		return _project(p, c0, s0, sl, cl, R, cx, cy)
	var pt := map.project(g.world.vlon[p], g.world.vlat[p])
	return Vector3(pt.x, pt.y, 1.0)

## average province size on screen (px): picks the marker tier. Far < 14 (dot), mid 14-40 (pennant), near > 40 (gonfalon)
func prov_px() -> float:
	var k := sqrt(3.7 / float(maxi(1, g.P)))
	return (map.radius_px() if map.mode == 0 else map.flat_local()) * k

## half extent of a marker along direction d (unit) at tier zt, for the arrow trim and the target push
func _ext_tier(zt: int, p: int, d: Vector2, hot: bool = false) -> float:
	var m := amk(); var army: int = maxi(g.army[p], 1)
	if hot: return _ext_tier(zt, p, d) + 4.0 * m
	if zt == 0: return 9.0 * m
	if map.atlas_look():
		var wx: float = _mark_w(p, army) * 0.5 + 3.0; var hy: float = TBArmyMark.H * 0.5 * m + 3.0
		return minf(wx / maxf(absf(d.x), 0.001), hy / maxf(absf(d.y), 0.001))                                    # where a line out of the middle leaves the plaque
	var near := zt >= 2
	var hw := _badge_w(TBKit.body_b(), army, near) * 0.5 + 3.0
	var hh := _badge_h(near) * 0.5 + 3.0
	return (absf(d.x) * hw + absf(d.y) * hh + (maxf(0.0, d.x) * 26.0 if near else 0.0)) * m          # near: + room for a "+n" tab on the right

## claim rectangle of a marker at pos for the tier: covers everything it draws (outline, pip, tab room), so no two markers overlap
func _marker_rect(pos: Vector2, ztier: int, gen: bool, gw: float) -> Rect2:
	var m := amk()
	if ztier > 0 and map.atlas_look():
		var up: float = _men_h() if ztier >= 2 else 0.0; var hh: float = TBArmyMark.H * m * 0.5
		return Rect2(pos.x - gw * 0.5 - 4.0, pos.y - hh - up - 3.0, gw + 8.0, hh * 2.0 + up + 6.0 + (8.0 * m if gen else 0.0))
	match ztier:
		0: return Rect2(pos.x - 8.0 * m, pos.y - 8.0 * m, 16.0 * m, 16.0 * m)
		1: return Rect2(pos.x - (gw * 0.5 + 4.0) * m, pos.y - (_badge_h(false) * 0.5 + 4.0) * m, (gw + 8.0) * m, (_badge_h(false) + 8.0) * m)
	return Rect2(pos.x - (gw * 0.5 + 4.0) * m, pos.y - ((_badge_h(true) * 0.5 + 16.0) if gen else (_badge_h(true) * 0.5 + 5.0)) * m, (gw + 8.0) * m, ((_badge_h(true) + 21.0) if gen else (_badge_h(true) + 10.0)) * m)

func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	_draw_layout()
	last_cost_ms = force_cost_ms if force_cost_ms > 0.0 else lerpf(last_cost_ms, float(Time.get_ticks_usec() - t0) / 1000.0, 0.4)

func _draw_layout() -> void:
	if names != null: names.visible = not hidden_while_dragging
	if map == null or g == null or hidden_while_dragging: return
	_refresh_keepout()
	_cam_update()
	_shrink = map.army_scale()
	_nl_rects.clear()
	if g.human_id == 0:                 # nation-pick screen: names only
		_frame_rects.clear(); _order_box = Rect2()
		_place_nation_names()
		names.queue_redraw()
		if map.flags != null: map.flags.names_laid()
		return
	var me := g.human_id
	var psz := prov_px()
	var ztier := 0 if psz < 14.0 else (1 if psz < 40.0 else 2)
	var atier := maxi(1, ztier) if map.prov_lines_shown() else 0                  # army markers: only while the province borders show (zoomed out to country level the numbers would only be in the way)
	if not pills_fit(): atier = 0                                               # country scale: no army pills at all, a province must be wide enough to carry one
	var army_mine_only := psz < ARMY_PSZ_ALL                                       # in between only your own, wars, allies and the one you point at

	var R := map.radius_px(); var cx := map.view_centre().x; var cy := map.view_centre().y
	var c0 := cos(map.lat0); var s0 := sin(map.lat0); var cl := cos(map.lon0); var sl := sin(map.lon0)
	var sel := map.selected; var hov := map.hover
	# ---- the order's target marker slides away from the source when the two would leave no visible shaft between them
	_push_p = -1; _push_v = Vector2.ZERO; _push_sp = -1; _push_sv = Vector2.ZERO
	if not _order.is_empty():
		var of: int = _order["from"]; var ot: int = _order["to"]
		var pa := _screen(of, c0, s0, sl, cl, R, cx, cy); var pb := _screen(ot, c0, s0, sl, cl, R, cx, cy)
		var dv := Vector2(pb.x - pa.x, pb.y - pa.y)
		var dl := dv.length()
		if dl > 1.0 and (map.mode != 0 or (pa.z > 0.2 and pb.z > 0.2)):
			var dn := dv / dl
			var head := 14.0 if bool(_order["attack"]) else 12.0
			var req := _ext_tier(maxi(1, atier), of, dn, of == sel) + (_ext_tier(maxi(1, atier), ot, -dn) if g.army[ot] > 0 else 5.0) + SHAFT_MIN + head + 4.0
			if dl < req:
				var need := req - dl
				if bool(_order.get("hover", false)): _push_p = ot; _push_v = dn * minf(need, 150.0)
				else:
					var share := minf(need * 0.5, 70.0)
					_push_p = ot; _push_v = dn * share; _push_sp = of; _push_sv = -dn * share
		# ---- candidates: (province, x, y, priority, limb factor, army, wants a marker)
	var vis: Array = []
	TBVision.sync(g)                                                    # fog of war: a foreign army out of sight gets no marker
	var army_lens: bool = armies_shown()
	var routes_lens: bool = _routes_lens()
	var towns_low: Dictionary = map.feet()
	var own_a := g.owner; var occ_a := g.occupier; var arm_a := g.army; var cap_a := g.capital; var unit_a := _unit
	_fog_n = PackedByteArray(); _fog_n.resize(g.N1)
	var relv := PackedInt32Array(); relv.resize(g.N1)                  # the relation to every nation, once (it was a call per province)
	for n in range(1, g.N1): relv[n] = g.get_rel(me, n)
	var scr_w: float = map.size.x + 90.0; var scr_h: float = map.size.y + 90.0
	var order_ends := {}
	if not _order.is_empty(): order_ends[int(_order["from"])] = true; order_ends[int(_order["to"])] = true
	for p in g.P:
		var o := own_a[p]
		if o == 0: continue
		if not _marks_set.is_empty() and _marks_set.has(p): continue    # the peace table's price tag stands in the middle of this province: no army counter under it
		var a := arm_a[p]
		var ctl: int = occ_a[p] if occ_a[p] != 0 else o                 # whose army stands there: the holder of the land (an occupier's men are not the owner's)
		var rel := relv[ctl] if ctl != me else -1
		var war := rel == 1
		var want := false
		if a > 0 and army_lens:                                         # decide on the cheap tests first; fog of war is asked only of a province that could get a marker
			match atier:
				0: want = order_ends.has(p)                               # an order names its two armies even where no others are shown
				1: want = ctl == me or o == me or war or rel == 3 or p == sel or p == hov
				_: want = (not army_mine_only) or ctl == me or o == me or war or rel == 3 or p == sel or p == hov
		var cap := cap_a[p] != 0
		var ring := cap and (_capital_star_shown(o, me, ztier) or p == sel or routes_lens)
		if routes_lens and ring: ring = _on_a_route(o)                  # Routes lens: the capitals the lines run between are marked, nothing else
		if not want and not ring: continue
		if a > 0 and (not army_lens or (ctl != me and o != me and not _sees(p, me))): a = 0
		if a <= 0: want = false
		if not want and not ring: continue
		var pr: Vector3
		if map.mode == 0:                                              # the globe's projection inline (the same sums as _project_v, without a call and a vector per province)
			var u: Vector3 = unit_a[p]
			var z0 := u.x * sl + u.z * cl
			var zz := u.y * s0 + z0 * c0
			if zz < 0.2: continue
			var px: float = cx + R * (u.x * cl - u.z * sl); var py: float = cy - R * (u.y * c0 - z0 * s0)
			if (px < -90.0 or py < -90.0 or px > scr_w or py > scr_h) and p != sel and not order_ends.has(p): continue       # off the screen: it used to take one of the places (max_labels) from an army in view
			pr = Vector3(px, py, zz)
		else:
			pr = _screen(p, c0, s0, sl, cl, R, cx, cy)
		var limb := 1.0
		if map.mode == 0:
			limb = smoothstep(0.2, 0.55, pr.z)                         # nothing near the horizon
		elif pr.x < -24 or pr.y < -24 or pr.x > map.size.x + 24 or pr.y > map.size.y + 24: continue
		if want and map.wonders.side.has(p): pr.x += float(map.wonders.side[p].x) + 30.0 * amk(); pr.y += float(map.wonders.side[p].y) - 2.0        # a wonder keeps its place: the army stands beside it, on the same ground
		elif towns_low.has(p) and p != sel: pr.y += float(towns_low[p]) + 15.0 if want else -float(towns_low[p]) - 26.0       # close in, the army stands before its town and the star of a capital over it
		if p == _push_p: pr.x += _push_v.x; pr.y += _push_v.y
		elif p == _push_sp: pr.x += _push_sv.x; pr.y += _push_sv.y
		var shown_before := _pl.has(p) and float(_pl[p]["t"]) > 0.5
		var pri := 0 if (ctl == me or o == me or p == sel) else (1 if war else (2 if cap else 3))
		if not _order.is_empty() and (p == int(_order["from"]) or p == int(_order["to"])): pri = -1      # the order's two ends always get their markers
		vis.append([p, pr.x, pr.y, pri * 4 + (0 if shown_before else 1), limb, a, want])
	vis.sort_custom(func(a, b): return a[3] < b[3] if a[3] != b[3] else (a[5] > b[5] if a[5] != b[5] else a[0] < b[0]))
	# ---- choose without overlap; stacks that would overlap collapse into one marker with a "+n" tab
	for p in _pl: _pl[p]["t"] = 0.0; _pl[p]["extra"] = 0
	for p in _stars: _stars[p]["t"] = 0.0
	var grid := {}
	_frame_rects.clear()
	var drawn := 0
	var chosen: Array = []
	var chosen_set := {}
	var chosen_rects: Array = []
	var cap_n := mini(max_labels, 60 if ztier == 0 else max_labels)
	var nfont: Font = TBKit.body_b() if map.atlas_look() else TBKit.mono_b()
	for v in vis:
		if drawn >= cap_n: break
		var p: int = v[0]
		var pos := Vector2(v[1], v[2])
		var o := g.owner[p]
		if not v[6]:
			var rr := Rect2(pos - Vector2(9, 9), Vector2(18, 18))
			if not _blocked(rr) and _claim(grid, rr):
				if not _stars.has(p): _stars[p] = {"a": 0.0, "t": 1.0}
				_stars[p]["t"] = 1.0; _stars[p]["x"] = pos.x; _stars[p]["y"] = pos.y; _stars[p]["limb"] = v[4]
				_stars[p]["rate"] = 0
				if ztier == 1 and g.owner[p] > 0 and not quiet and (not map.relief_look() or strong() or map.lenses.mode == "diplomatic"):                       # country level: the standing in five stars sits under the capital, where an army figure would stand (armies stay hidden until agents have looked)
					var prr := Rect2(pos + Vector2(-32, 9), Vector2(64, 17))
					_stars[p]["rate"] = TBStanding.stars(g, g.owner[p]); _frame_rects.append(prr)          # always there with its capital star, never claimed against neighbours: a rating that came and went made the names around it blink
				_frame_rects.append(Rect2(pos - Vector2(8, 8), Vector2(16, 16)))          # names are placed after the markers and keep off them: a star is never printed over a name
				drawn += 1
			continue
		var a: int = v[5]
		if a <= 0: continue
		var st := _state(p)
		var mt: int = maxi(1, atier) if order_ends.has(p) else atier
		var gw := _mark_w(p, maxi(a, int(st["shown"]))) if map.atlas_look() else _badge_w(nfont, maxi(a, int(st["shown"])), atier >= 2)
		var prect := _marker_rect(pos, mt, g.gen[p] != 0, gw)
		if _blocked(prect) and not order_ends.has(p): continue
		if not _claim(grid, prect):
			# collapse into the same nation's marker that already holds this spot
			for i in chosen.size():
				if (chosen_rects[i] as Rect2).intersects(prect) and g.owner[chosen[i]] == o:
					_pl[chosen[i]]["extra"] = int(_pl[chosen[i]]["extra"]) + 1; break
			continue
		_frame_rects.append(prect)
		st["t"] = 1.0; st["x"] = pos.x; st["y"] = pos.y; st["limb"] = v[4]; st["zt"] = mt; st["foot"] = prect.end.y - pos.y
		if float(st["a"]) <= 0.0 and not st.has("w") and TBKit.motion_ok():                  # they do not all come at once: from the middle of the view outward
			st["w"] = 0.0 if order_ends.has(p) else minf(0.22, pos.distance_to(map.size * 0.5) / maxf(map.size.x, 1.0) * 0.42)
		chosen.append(p); chosen_set[p] = true; chosen_rects.append(prect)
		drawn += 1
	# ---- draw: fading markers (underneath), then the chosen, own realm on top
	_coming.clear()
	for fx in _fx:
		if fx["kind"] == "glide": _coming[int(fx["to"])] = clampf(float(Time.get_ticks_msec() - int(fx["t0"])) / float(fx["dur"]), 0.0, 1.0)
	var order: Array = []
	for p in _pl:
		if float(_pl[p]["a"]) > 0.01 and not chosen_set.has(p): order.append(p)
	for i in range(chosen.size() - 1, -1, -1): order.append(chosen[i])
	for p in _stars:
		var ss: Dictionary = _stars[p]
		if float(ss["a"]) > 0.01:
			_capital_mark(Vector2(ss["x"], ss["y"]), float(ss["a"]) * float(ss["limb"]), g.owner[p] == me)
			if int(ss.get("rate", 0)) > 0: _rating_pill(Vector2(ss["x"], ss["y"]) + Vector2(0, 18.0), int(ss["rate"]), float(ss["a"]) * float(ss["limb"]), g.owner[p] == me)
	_draw_order()                                                       # the arrow lies on the land: the armies stand on it
	for p in order:
		var st: Dictionary = _pl[p]
		var al: float = float(st["a"]) * float(st["limb"])
		if al <= 0.01: continue
		var pos := Vector2(st["x"], st["y"])
		if not chosen_set.has(p):               # a fading marker keeps following its province
			var pr2 := _screen(p, c0, s0, sl, cl, R, cx, cy)
			if map.mode == 0 and pr2.z < 0.04: continue
			pos = Vector2(pr2.x, pr2.y)
		_draw_marker(p, pos, st, al, nfont, me, int(st["zt"]))
	for p in order:                             # "+n" tabs last: a neighbouring marker never covers them
		var st2: Dictionary = _pl[p]
		if int(st2["extra"]) > 0 and int(st2["zt"]) == 2 and chosen_set.has(p): _draw_tab(st2, float(st2["a"]) * float(st2["limb"]))
	_draw_march_ends()
	_draw_order_label()
	_draw_marks(c0, s0, sl, cl, R, cx, cy)
	_draw_focus()
	_place_nation_names()
	_place_province_names()
	names.queue_redraw()
	_draw_fx()

## screen areas covered by the interface (dock, seal, ribbon, command card): labels keep out of them. Callable -> Array[Rect2] in global coordinates
var _ko: Array = []

var _stem: Array = []
func _refresh_keepout() -> void:
	_ko.clear(); _stem.clear()
	if map.flags != null and map.flags.shown: _ko.append_array(map.flags.wall())               # a name goes round the arms of the great powers
	if map.stem_fn.is_valid(): for q in map.stem_fn.call(): _stem.append(Rect2((q as Rect2).position - get_global_rect().position, (q as Rect2).size))
	if not map.keepout_fn.is_valid(): return
	var o := get_global_rect().position
	for r in map.keepout_fn.call(): _ko.append(Rect2((r as Rect2).position - o, (r as Rect2).size))

func _blocked(r: Rect2) -> bool:
	for q in _stem:
		if (q as Rect2).intersects(r): return true
	for k in _ko:
		if (k as Rect2).intersects(r): return true
	return false

# ---------------------------------------------------------------- cached marker shapes
var _star_poly := PackedVector2Array()
var _star_line := PackedVector2Array()
## army badge size of the plain (high contrast, other themes) marker, px before the marker scale
func _badge_w(f: Font, n: int, near: bool, flag := true) -> float:
	return (_badge_h(near) * 1.3 + 3.0 + 4.0 if flag else 8.0) + f.get_string_size(TBKit.fmt(n), HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(13.0 if near else 12.0)).x + 6.0
func _badge_h(near: bool) -> float:
	if map != null and map.atlas_look(): return TBArmyMark.H
	return 22.0 if near else 19.0
## the painted map's mark (TBArmyMark): the size of its figures, what stands beside them, and how wide that makes the plaque (px, scale included)
func _mark_fs() -> int: return maxi(11, int(round(float(TBKit.fs(16.0)) * _shrink)))
func _mark_signs(p: int, war: bool, ally: bool) -> Array:
	var out: Array = []
	if g.capital[p] != 0: out.append(["star", TBTokens.P_BRASS_HI if g.controller(p) == g.human_id else TBTokens.P_BONE])
	if war: out.append(["swords", TBTokens.P_RED_HI])
	elif ally: out.append(["link", TBTokens.P_SLATE.lerp(TBTokens.P_BONE, 0.35)])
	return out
func _mark_w(p: int, n: int) -> float:
	var o := g.controller(p); var rel := g.get_rel(g.human_id, o) if o != g.human_id else -1
	var signs: int = (1 if g.capital[p] != 0 else 0) + (1 if rel == 1 or rel == 3 else 0)
	return TBArmyMark.width(TBKit.body_b(), TBKit.fmt(n), _mark_fs(), o != 0, signs, amk())
## how far the men rise above the plaque (px)
func _men_h() -> float: return (TBArmyMark.FIG * TBArmyMark.RISE - 2.0) * amk() if figures() else 0.0

func _ensure_star() -> void:
	if not _star_poly.is_empty(): return
	for i in 10: _star_poly.append(Vector2(sin(i * PI / 5.0), -cos(i * PI / 5.0)) * 4.5 * (1.0 if i % 2 == 0 else 0.42))
	_star_line = _star_poly.duplicate(); _star_line.append(_star_poly[0])

## capital: a five-pointed star (brass for your own, cream for the others) on a dark casing. A general's stars are the small brass ones above its army badge.
## the standing of a country: a dark capsule with five small stars, as many lit as it has
func _rating_pill(c: Vector2, n: int, al: float, mine: bool) -> void:
	_ensure_star()
	var k: float = mk()
	if map.relief_look() and not strong():                              # on the painted map: just the stars it has, small, with a dark edge, like a mark in the atlas
		var on2: Color = tk("brass_lt") if mine else tk("cream")
		for i in n:
			var sc: Vector2 = Vector2(1.0, 1.0) * k * 0.78; var at := Vector2(c.x + (float(i) - float(n - 1) * 0.5) * 8.4 * k, c.y - 4.0 * k)
			draw_set_transform(at, 0.0, sc * 1.45); draw_colored_polygon(_star_poly, _a(tk("table"), 0.75 * al))
			draw_set_transform(at, 0.0, sc); draw_colored_polygon(_star_poly, _a(on2, 0.92 * al))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var w := 60.0 * k; var h := 15.0 * k
	var r := h * 0.5
	draw_rect(Rect2(c.x - w * 0.5 + r, c.y - r, w - 2.0 * r, h), _a(tk("table"), 0.88 * al))
	draw_circle(Vector2(c.x - w * 0.5 + r, c.y), r, _a(tk("table"), 0.88 * al)); draw_circle(Vector2(c.x + w * 0.5 - r, c.y), r, _a(tk("table"), 0.88 * al))
	var on: Color = tk("brass_lt") if mine else tk("cream")
	var step := 10.6 * k
	for i in 5:
		draw_set_transform(Vector2(c.x + (float(i) - 2.0) * step, c.y), 0.0, Vector2(1.0, 1.0) * k)
		draw_colored_polygon(_star_poly, _a(on, al) if i < n else _a(on, 0.28 * al))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _capital_mark(pos: Vector2, al: float, mine: bool) -> void:
	_ensure_star()
	var k: float = 1.3 * mk()                                          # the star's outer radius is 4.5 units in _star_poly: about 5.8 px, small enough to sit beside a name
	draw_set_transform(pos, 0.0, Vector2(k * 1.3, k * 1.3))
	draw_colored_polygon(_star_poly, _a(tk("table"), 0.92 * al))
	draw_set_transform(pos, 0.0, Vector2(k, k))
	draw_colored_polygon(_star_poly, _a(tk("brass_lt") if mine else tk("cream"), al))
	draw_polyline(_star_line, _a(tk("table"), 0.85 * al), 0.7, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## which capitals carry a star at this zoom: none when a whole continent is in view; at country level the capitals of the big countries (and your own); close in, every capital
func _capital_star_shown(o: int, me: int, ztier: int) -> bool:
	if ztier >= 2: return true
	if ztier == 0: return false
	return o == me or _is_big_nation(o)

var _big_key := -1
var _big: Dictionary = {}
const BIG_NATIONS := 22                 # the countries whose capital is starred at country level: the largest by provinces, and any with 20 or more
const BIG_PROVINCES := 20

## (counts come from the owner scan of _rebuild_cores, never from the game's own index: while a turn is being worked out on its thread the game must not be asked to rebuild it)
func _is_big_nation(o: int) -> bool:
	_rebuild_cores()
	if _core_sig != _big_key:
		_big_key = _core_sig; _big.clear()
		var order: Array = []
		for n in range(1, g.N1):
			if _core_n[n] > 0 and g.alive[n] != 0 and n != g.rebel: order.append([_core_n[n], n])
		order.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
		for i in order.size():
			if i < BIG_NATIONS or int(order[i][0]) >= BIG_PROVINCES: _big[int(order[i][1])] = true
	return _big.has(o)


## one army marker for the current zoom tier: dot (far), pennant (mid) or gonfalon (near); affiliation by outline, never by colour alone
func _draw_marker(p: int, pos: Vector2, st: Dictionary, al: float, nfont: Font, me: int, ztier: int) -> void:
	var o := g.controller(p)
	var rel := g.get_rel(me, o) if o != me else -1
	var own := o == me
	var war := rel == 1
	var ally := rel == 3
	var hot := p == map.selected
	var army: int = g.army[p]
	if not own and not war and not ally and not hot and p != map.hover and not map.atlas_look(): al *= 0.7        # quiet foreign stacks recede
	var ease_in: float = float(st["a"])
	var sc := (0.6 + 0.4 * (1.0 - pow(1.0 - ease_in, 3.0))) * amk()                      # out-cubic appear, no overshoot (amk: smaller once you are close in)
	sc *= 1.0 + 0.26 * float(st["pop"]) * float(st["pop"])
	if map.atlas_look() and own and hot and not order_committed() and ztier > 0: return        # the province card shows the army instead
	var ink := tk("ink_0")
	var lift := -4.0 if (hot and ztier == 2) else 0.0
	if ztier == 0: return                                                   # zoomed out: no army dots at all, the army appears by itself when you close in
	# AoC-style army marker: a dark rounded pill with the nation's flag and the strength; own gold, war red, ally blue, others cream
	var txt := TBKit.fmt(int(round(st["shown"])))
	var near: bool = ztier == 2
	var atlas := map.atlas_look()
	var fsz: int = maxi(11, int(round(float(TBKit.fs(15.0 if atlas else (13.0 if near else 12.0))) * _shrink)))
	var bw := _badge_w(nfont, int(round(st["shown"])), near, o != 0)
	var bh: float = _badge_h(near)
	if atlas:
		_draw_mark(p, pos + Vector2(0, lift), st, al, o, own, war, ally, hot, txt, near)
		return
	draw_set_transform(pos + Vector2(0, lift), 0.0, Vector2(sc, sc))
	var r := Rect2(-bw * 0.5, -bh * 0.5, bw, bh)
	var edge := Color.TRANSPARENT
	if own: edge = _a(tk("brass_lt"), 0.9 * al)
	elif war: edge = _a(tk("neg_bar"), 0.95 * al)
	elif ally: edge = _a(tk("info_bar"), 0.95 * al)
	if hot: edge = _a(tk("cream"), al)
	if hot: draw_style_box(TBHudParts.sbox(_a(tk("table"), 0.35 * al), Color.TRANSPARENT, 7.0, 0), r.grow(3.0))
	draw_style_box(TBHudParts.sbox(_a(tk("table"), 0.86 * al), edge, 5.0, 1 if edge.a > 0.0 else 0), r)
	var fl_w := bh * 1.3
	var fl := Rect2(r.position + Vector2(3.0, 3.0), Vector2(fl_w, bh - 6.0))
	if o != 0:
		draw_texture_rect(TBFlags.texture(g.nat_code[o], g.color[o]), fl, false, _a(Color.WHITE, al))
		draw_rect(fl, _a(tk("table"), 0.7 * al), false, 1.0)
	var tcol: Color = tk("cream")
	if own: tcol = tk("brass_lt")
	elif war: tcol = tk("neg_bar")
	elif ally: tcol = tk("info_bar")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var base := pos + Vector2(0, lift)
	draw_string(nfont, base + Vector2(((fl.end.x + 4.0) if o != 0 else (-bw * 0.5 + 5.0)) * sc, (bh * 0.5 - 4.5) * sc), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, _a(tcol, al))
	if not near:
		_pip(base + Vector2((bw * 0.5 + 1.0) * sc, -bh * 0.5 * sc), war, ally, al, 0.8)
		_floater(p, pos, st, o, me, nfont)
		return
	st["tx"] = pos.x + (bw * 0.5 + 3.0) * sc; st["ty"] = pos.y + (-bh * 0.5 + lift) * sc
	if g.gen[p] != 0:                                                                        # general: 1-5 brass stars above the badge
		_ensure_star()
		var n := mini(5, TBGenerals.skill(g, p))
		for i in n:
			var sx := (i - (n - 1) * 0.5) * 9.0
			draw_set_transform(pos + Vector2(sx * sc, (-bh * 0.5 - 8.0 + lift) * sc), 0.0, Vector2(sc, sc))
			draw_colored_polygon(_star_poly, _a(tk("brass_lt"), al))
			draw_polyline(_star_line, _a(ink, al), 1.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_pip(base + Vector2((bw * 0.5 + 1.0) * sc, -bh * 0.5 * sc), war, ally, al, 1.0)
	if g.capital[p] != 0: _capital_mark(base + Vector2((-bw * 0.5 - 8.0) * sc, -bh * 0.5 * sc), al, own)
	_floater(p, pos, st, o, me, nfont)

## the figure of the age that stands on an army's plaque close up (data/soldiers.pic, tools/forge3d/soldiers.py)
var _fig_of := {}                         # nation -> column, for this game
var _fig_g: TBGame; var _fig_y := 0
func figures() -> bool: return map != null and map.atlas_look() and TBKit.text_scale < 1.3
func _figure(o: int) -> int:
	if _fig_g != g or _fig_y != g.year: _fig_g = g; _fig_y = g.year; _fig_of.clear(); _tank_of.clear()
	if not _fig_of.has(o): _fig_of[o] = TBScenes.man_of(g, o)
	return _fig_of[o]
var _tank_of := {}
func _tank(o: int) -> int:
	if not _tank_of.has(o): _tank_of[o] = TBScenes.tank_of(g, o)
	return _tank_of[o]
func _coat(o: int) -> Color:
	var rgb: int = int(map.lenses.nat_rgb[o]) if map.lenses != null and map.lenses.nat_rgb.size() > o else g.color[o]
	return TBScenes.coat_of(rgb)
static func rim_of(own: bool, war: bool, ally: bool) -> Color:
	return TBTokens.P_BRASS if own else (TBTokens.P_RED if war else (TBTokens.P_SLATE if ally else TBTokens.P_EDGE))
## what TBArmyMark needs to draw an army of nation `o`: also for one on the march
func _mark(o: int, txt: String, signs: Array, rim: Color, al: float, men: int) -> Dictionary:
	var f: Font = TBKit.body_b(); var fs := _mark_fs(); var k := amk()
	if texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return {"txt": txt, "fs": fs, "w": TBArmyMark.width(f, txt, fs, o != 0, signs.size(), k), "flag": TBFlags.texture(g.nat_code[o], g.color[o]) if o != 0 else null, "rim": rim, "al": al, "k": k, "signs": signs,
		"men": men if o != 0 and figures() else 0, "column": _figure(o) if o != 0 else 0, "tank": _tank(o) if o != 0 else -1, "coat": _coat(o) if o != 0 else Color.WHITE}

var _coming := {}                         # province -> 0..1: an army is on its way there (add_glide); the mark that waits for it shows itself as it arrives
func _draw_mark(p: int, pos: Vector2, st: Dictionary, al: float, o: int, own: bool, war: bool, ally: bool, hot: bool, txt: String, near: bool) -> void:
	if _coming.has(p):
		al *= smoothstep(0.80, 1.0, float(_coming[p]))
		if al <= 0.01: return
	var e: float = float(st["a"]); var come: bool = float(st["t"]) > 0.0
	var ease_in: float = 1.0 - pow(1.0 - e, 3.0)
	var d := _mark(o, txt, _mark_signs(p, war, ally), rim_of(own, war, ally), al * (smoothstep(0.0, 0.55, e) / maxf(e, 0.01) if come else 1.0), TBArmyMark.men_of(g.army[p]) if near else 0)
	d["up"] = ease_in if come else 1.0; d["pop"] = 1.0 + 0.10 * float(st["pop"]) * float(st["pop"]); d["lit"] = 1.0 if hot else 0.0
	if hot: d["rim"] = TBTokens.P_BRASS_HI
	if near and g.gen[p] != 0: d["stars"] = mini(5, TBGenerals.skill(g, p))
	var at := pos + Vector2(0.0, (1.0 - ease_in) * (7.0 if come else 4.0))
	TBArmyMark.draw(self, TBKit.body_b(), at, d)
	st["tx"] = pos.x + float(d["w"]) * 0.5 - 7.0; st["ty"] = pos.y - TBArmyMark.H * amk() * 0.5 - 11.0
	_floater(p, pos + Vector2(float(d["w"]) * 0.5 + 8.0, 31.0), st, o, g.human_id, TBKit.body_b())

## "+n" tab: stacked armies collapse into one gonfalon (12 px Mono 700, drawn above every marker)
func _draw_tab(st: Dictionary, al: float) -> void:
	var et := "+%d" % int(st["extra"])
	var fs := TBKit.fs(12.0)
	var f: Font = TBKit.body_b()
	var ew := f.get_string_size(et, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0
	var eh := float(fs) + 4.0
	var r := Rect2(float(st["tx"]), float(st["ty"]), ew, eh)
	if map.atlas_look():                                              # count badge: round-cornered ink-700 chip with a hairline
		r.size.x = maxf(ew + 4.0, eh); r.size.y = eh
		draw_style_box(TBHudParts.sbox(_a(TBTokens.P_NIGHT, al), _a(TBTokens.P_EDGE, al), eh * 0.5, 1), r)
		var ik: Rect2 = TBKit.ink_box(f, fs, et)
		draw_string(f, r.get_center() - (ik.position + ik.size * 0.5), et, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _a(TBTokens.P_BONE, al))
		return
	draw_rect(r.grow(1.0), _a(tk("cream"), al))
	draw_rect(r, _a(tk("table"), al))
	draw_string(f, r.position + Vector2(4.0, f.get_ascent(fs) + 2.0), et, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _a(tk("cream"), al))

## affiliation outline in the CURRENT transform. own: 2 px brass + 1 px ink outer; ally: double 1 px info line; war: 2 px neg + ink outer; foreign: 1 px ink
func _outline(line: PackedVector2Array, d: Variant, own: bool, war: bool, ally: bool, hot: bool, al: float, sc: float, wmul: float) -> void:
	var u := 1.0 / maxf(0.5, sc)
	if own or war:
		draw_polyline(line, _a(tk("table"), al), 4.0 * u, true)
		draw_polyline(line, _a(tk("brass_lt") if own else tk("neg_bar"), al), 2.0 * u, true)
	elif ally:
		draw_polyline(line, _a(tk("info_bar"), al), 1.0 * u, true)
		if d != null: draw_polyline((d as Dictionary)["grown"], _a(tk("info_bar"), al), 1.0 * u, true)
		else: draw_polyline(line, _a(tk("info_bar"), al), 3.0 * u, true)
	else:
		draw_polyline(line, _a(tk("table"), al), 1.0 * u, true)
	if hot:
		var ring: PackedVector2Array = (d as Dictionary)["ring"] if d != null else line
		draw_polyline(ring, _a(tk("table"), al), 5.0 * u, true)
		draw_polyline(ring, _a(tk("cream"), al), 3.0 * u, true)

## 6 px affiliation pip at a corner: crossed swords for war, linked rings for allies
func _pip(c: Vector2, war: bool, ally: bool, al: float, k: float) -> void:
	if not (war or ally): return
	draw_circle(c, 5.5 * k, _a(tk("bar_0"), 0.95 * al))
	TBGlyph.draw(self, "swords" if war else "link", c, 8.0 * k, _a(tk("neg_bar") if war else tk("info_bar"), al), 1.2)

func _floater(p: int, pos: Vector2, st: Dictionary, o: int, me: int, nfont: Font) -> void:
	# floating change: +15 / -12 rises and fades (static for the same 1.3 s under reduced motion), signed with a glyph
	if float(st["dt"]) > 0.0 and int(st["dn"]) != 0 and not _coming.has(p) and (o == me or absi(int(st["dn"])) >= 10):
		var k := 1.0 - float(st["dt"]) / 1.3
		var moving := TBKit.motion_ok()
		var fade := (1.0 - k) if moving else 1.0
		var dcol := _a(tk("pos_bar") if int(st["dn"]) > 0 else tk("neg_bar"), fade)
		var dtxt := "%s%s" % ["▲" if int(st["dn"]) > 0 else "▼", TBKit.fmt(absi(int(st["dn"])))]
		var fs := TBKit.fs(12.0)
		var dp := pos + Vector2(-nfont.get_string_size(dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, -26.0 - (16.0 * k if moving else 8.0))
		draw_string_outline(nfont, dp, dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, _a(tk("table"), 0.85 * fade))
		draw_string(nfont, dp, dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, dcol)

## keyboard cursor (A11Y-KBD-004 / CVD-007): a static double ring with corner brackets; never colour-only, never animated
func _draw_focus() -> void:
	var f := map.focus_province
	if f < 0 or f >= g.P: return
	var pt := map.project(g.world.vlon[f], g.world.vlat[f])
	if pt.z <= 0.0: return
	var c := Vector2(pt.x, pt.y)
	var r := 22.0 * mk()
	draw_arc(c, r, 0.0, TAU, 40, _a(tk("table"), 0.95), 6.0, true)
	draw_arc(c, r, 0.0, TAU, 40, tk("cream"), 3.0, true)
	var b := r + 7.0; var l := 9.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := c + Vector2(b * sx, b * sy)
			draw_line(corner, corner - Vector2(l * sx, 0), tk("table"), 5.0, true); draw_line(corner, corner - Vector2(0, l * sy), tk("table"), 5.0, true)
			draw_line(corner, corner - Vector2(l * sx, 0), tk("cream"), 2.0, true); draw_line(corner, corner - Vector2(0, l * sy), tk("cream"), 2.0, true)

# ---------------------------------------------------------------- order arrows (4 px core + 2 px casing, double chevron for attacks, dashed preview)
func _order_path(from: int, to: int) -> int:
	var via: PackedInt32Array = _order.get("via", PackedInt32Array())
	var key := "%d>%d|%.4f|%.4f|%.3f|%d|%d,%d|%d,%d|%d|%d,%d" % [from, to, map.lon0, map.lat0, map.zoom, map.mode, int(_push_v.x * 4.0), int(_push_v.y * 4.0), int(_push_sv.x * 4.0), int(_push_sv.y * 4.0), hash(via), int(map.size.x), int(map.size.y)]
	if key == _path_key: return _path.size()
	_path_key = key
	var way := PackedInt32Array([from]); way.append_array(via); way.append(to)
	_path = _way_line(way); _path_at = PackedFloat32Array()
	if way.size() > 2 and _path.size() > 2:
		var l := 0.0
		for i in range(1, _path.size()):
			l += _path[i - 1].distance_to(_path[i])
			if i % TBMapArrow.PER == 0: _path_at.append(l)
	var n := _path.size()
	if _push_p == to:
		for i in n:
			var t2 := float(i) / float(n - 1)
			_path[i] += _push_v * (t2 * t2) + _push_sv * ((1.0 - t2) * (1.0 - t2))
	return n

## the line of a way on the screen: a smooth one through every province of a march, a bow between two; empty when part of it is beyond the horizon (or across the flat map's seam)
func _way_line(way: PackedInt32Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for wp in way:
		var pq := map.project(g.world.vlon[wp], g.world.vlat[wp])
		if map.mode == 0 and pq.z < 0.05: return PackedVector2Array()
		if poly.size() > 0 and map.mode != 0 and absf(poly[-1].x - pq.x) > map.size.x * 0.6: return PackedVector2Array()
		poly.append(Vector2(pq.x, pq.y))
	return TBMapArrow.march(poly)["line"]

## where a marker's rim is along the arrow: half extent of the marker drawn (or a small allowance when none is)
func _rim(p: int, d: Vector2) -> float:
	if not _pl.has(p) or float(_pl[p]["t"]) < 0.5: return 6.0
	var st: Dictionary = _pl[p]
	return _ext_tier(int(st["zt"]), p, d, p == map.selected)

const GROW_MS := 240.0                     # an arrow runs out from its army to its target in this time
const FADE_MS := 150.0
var _order_t0 := 0
var _ghost := {}                            # the arrow that was there a moment ago: {path, s0, s1, attack, t0}
var _march_seen := 0
var _path_at := PackedFloat32Array()        # where each turn of the order's march ends along its line
var _ol := {}                               # the order's label this frame: {at, dir}

func _arrow_w() -> float: return (15.0 if prov_px() >= ARMY_PSZ_OWN else 12.0) * mk()
static func road_w(near: bool) -> float: return (8.5 if near else 7.0) * mk()
func _arrow_col(attack: bool) -> Color:
	if strong(): return tk("neg_bar") if attack else tk("cream")
	return TBTokens.P_RED if attack else TBTokens.P_BONE

## an order's arrow: the red ribbon of an attack, or the road of a march
func _order_arrow(path: PackedVector2Array, at: PackedFloat32Array, s0: float, s1: float, attack: bool, go: float, al: float, weigh: bool) -> void:
	if attack: TBMapArrow.draw(self, path, s0, lerpf(s0 + 12.0, s1, go), _arrow_col(true), {"w": _arrow_w(), "weigh": weigh, "al": al, "phase": Time.get_ticks_msec() * 0.022 if TBKit.motion_ok() else 10.0})
	else: TBMapArrow.road(self, path, at, s0, s1, {"w": road_w(prov_px() >= ARMY_PSZ_OWN), "weigh": weigh, "al": al, "go": go, "col": _arrow_col(false)})

func _draw_order() -> void:
	_order_box = Rect2(); _ol = {}
	var now := Time.get_ticks_msec()
	if not _ghost.is_empty():
		var gk: float = float(now - int(_ghost["t0"])) / FADE_MS
		if gk >= 1.0: _ghost = {}
		else: _order_arrow(_ghost["path"], _ghost.get("at", PackedFloat32Array()), float(_ghost["s0"]), float(_ghost["s1"]), bool(_ghost["attack"]), 1.0, (1.0 - gk) * 0.8, true)
	if _order.is_empty(): return
	var of: int = _order["from"]; var ot: int = _order["to"]
	var n := _order_path(of, ot)
	if n < 2: return
	var attack := bool(_order["attack"]); var weigh := bool(_order["dashed"])
	var total := TBMapArrow.length(_path)
	var d0 := (_path[mini(3, n - 1)] - _path[0]).normalized()
	var d1 := (_path[n - 1] - _path[maxi(0, n - 4)]).normalized()
	var ta := _rim(of, d0) * 0.72
	var tb := _rim(ot, -d1) + 3.0
	if g.army[ot] <= 0 or not _pl.has(ot): tb = maxf(tb, 16.5 * mk())                      # the head stops at the ring of its goal
	if d1.y > 0.35 and _pl.has(ot) and float(_pl[ot]["t"]) > 0.5 and int(_pl[ot]["zt"]) >= 2: tb = minf(tb + _men_h() * 0.9, total * 0.55)             # coming down on it: the point stops over the men's heads
	if total - ta - tb < 30.0:                                     # no room: keep the arrow, trim the ends less
		var f := clampf((total - 30.0) / maxf(1.0, ta + tb), 0.0, 1.0)
		ta *= f; tb *= f
	var s1 := total - tb
	last_shaft = s1 - ta
	var go: float = clampf(float(now - _order_t0) / GROW_MS, 0.0, 1.0) if TBKit.motion_ok() else 1.0
	go = 1.0 - pow(1.0 - go, 3.0)
	_order["s0"] = ta; _order["s1"] = s1
	if g.army[ot] <= 0 or not _pl.has(ot): _ring(_path[n - 1], _arrow_col(attack), go)
	if attack:
		for q in _order.get("sides", PackedInt32Array()): _flank_arrow(int(q), ot, go)
	_order_arrow(_path, _path_at, ta, s1, attack, go, minf(1.0, go * 2.5), weigh)
	# bounds for the chip placement: the shaft, the head and the source marker
	var bb := Rect2(_path[0], Vector2.ZERO).grow(26.0)
	for q in _path: bb = bb.expand(q)
	_order_box = bb.grow(6.0)
	if String(_order["label"]) != "":
		var mi: int = clampi(int(float(n) * clampf((ta + s1) * 0.5 / maxf(total, 1.0), 0.0, 1.0)), 1, n - 2)
		_ol = {"at": _path[mi], "dir": (_path[mi + 1] - _path[mi - 1]).normalized(), "al": go}

## a slim red stroke from an army that holds the enemy from another side (TBTactics.flanks): it does not march, its weight counts
func _flank_arrow(from: int, to: int, go: float) -> void:
	var p := _way_line(PackedInt32Array([from, to]))
	if p.size() < 4: return
	var n := p.size()
	if _push_p == to:
		for i in n: p[i] += _push_v * pow(float(i) / float(n - 1), 2.0)
	var total := TBMapArrow.length(p); var s0 := _rim(from, (p[3] - p[0]).normalized()) * 0.72; var s1 := total - _rim(to, (p[n - 4] - p[n - 1]).normalized()) - 5.0
	if s1 - s0 < 16.0: s0 = total * 0.3; s1 = total * 0.72                       # two marks side by side: a short stroke between them
	TBMapArrow.draw(self, p, s0, lerpf(s0 + 8.0, s1, go), _arrow_col(true), {"w": _arrow_w() * 0.5, "al": minf(1.0, go * 2.0) * 0.85})

## where an order lands when no army stands there: a thin double ring that closes in
func _ring(c: Vector2, col: Color, go: float = 1.0) -> void:
	var r: float = 13.0 * mk() * lerpf(1.5, 1.0, go)
	draw_arc(c, r, 0.0, TAU, 40, Color(TBTokens.P_NIGHT, 0.75 * go), 4.0, true)
	draw_arc(c, r, 0.0, TAU, 40, Color(col.lerp(TBTokens.P_BONE, 0.25), go), 1.8, true)

## where the turns of a march stand by its goal: to the right, to the left, over it or under it, whichever is clear of the armies and the windows first
func _beside_goal(c: Vector2, dx: float, sz: Vector2, held: bool) -> Rect2:
	var dy: float = (TBArmyMark.H * amk() * 0.5 if held else 15.0 * mk()) + 5.0 + sz.y * 0.5
	for o in [Vector2(dx, 0.0), Vector2(-dx, 0.0), Vector2(0.0, -dy - (_men_h() if held else 0.0)), Vector2(0.0, dy)]:
		var r := Rect2(c + (o as Vector2) - sz * 0.5, sz)
		if not _hits_marker(r) and not _blocked(r): return r
	return Rect2(c + Vector2(dx, 0.0) - sz * 0.5, sz)

## at the end of every standing march: the ring of its goal and the turns to go, on a plate that stands clear of the armies there
func _draw_march_ends() -> void:
	if map.routes == null or g.marches.is_empty() or not pills_fit(): return                     # from afar the road says enough
	var f: Font = TBKit.body_b(); var fs := TBKit.fs(13.0)
	for m in g.marches:
		if int(m["n"]) != g.human_id: continue
		var to: int = int(m["to"]); var td := map.project(g.world.vlon[to], g.world.vlat[to]); var left: int = map.routes.march_way(m).size() - 1
		if td.z <= 0.05: continue
		var c := Vector2(td.x, td.y); var held: bool = _pl.has(to) and float(_pl[to]["t"]) > 0.5
		if not held: _ring(c, _arrow_col(false))
		if left < 2: continue
		var lab: String = TBI18n.T.call("march_eta", {"n": left}); var ik: Rect2 = TBKit.ink_box(f, fs, lab)
		var w: float = ik.size.x + 18.0; var h: float = float(fs) + 8.0; var dx: float = (_mark_w(to, maxi(g.army[to], 1)) * 0.5 if held else 15.0 * mk()) + 6.0 + w * 0.5
		var r := _beside_goal(c, dx, Vector2(w, h), held)
		if _blocked(r): continue
		TBArmyMark.stand(self, _snap(r.get_center()))
		TBArmyMark.plate(self, w, h, TBTokens.P_EDGE, 1.0, 1.0)
		draw_string(f, -(ik.position + ik.size * 0.5), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TBTokens.P_BONE)
		TBArmyMark.stand(self)
		_frame_rects.append(r.grow(2.0)); _frame_rects.append(Rect2(c - Vector2(13, 13), Vector2(26, 26)))

## what the order comes to ("12.4k : 3200", or the turns a march takes), on a small plate beside the arrow, drawn over everything
func _draw_order_label() -> void:
	if _ol.is_empty(): return
	var lab: String = _order["label"]; var mid: Vector2 = _ol["at"]; var dir: Vector2 = _ol["dir"]
	var f: Font = TBKit.body_b(); var fs := TBKit.fs(14.0)
	var cw: float = f.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0; var ch := float(fs) + 9.0
	var nrm := Vector2(-dir.y, dir.x)
	if nrm.y > 0.0: nrm = -nrm                                    # the plate sits on the side of the shaft with the fewer markers (upper first)
	var off := _arrow_w() * 0.5 + 5.0 + absf(nrm.x) * cw * 0.5 + absf(nrm.y) * ch * 0.5
	var r := Rect2(mid + nrm * off - Vector2(cw, ch) * 0.5, Vector2(cw, ch))
	var r2 := Rect2(mid - nrm * off - Vector2(cw, ch) * 0.5, Vector2(cw, ch))
	if not bool(_order["attack"]) and not _path.is_empty():           # a march says its turns beside its goal, where the standing order will write them too
		var ot: int = _order["to"]; var held: bool = _pl.has(ot) and float(_pl[ot]["t"]) > 0.5
		r = _beside_goal(_path[_path.size() - 1], (_mark_w(ot, maxi(g.army[ot], 1)) * 0.5 if held else 15.0 * mk()) + 6.0 + cw * 0.5, Vector2(cw, ch), held); r2 = r
	var bad1 := (4 if _blocked(r) else 0) + (1 if _hits_marker(r) else 0)
	var bad2 := (4 if _blocked(r2) else 0) + (1 if _hits_marker(r2) else 0)
	if bad2 < bad1: r = r2
	var al: float = _ol["al"]
	TBArmyMark.stand(self, _snap(r.get_center()))
	TBArmyMark.plate(self, cw, ch, TBTokens.P_RED if bool(_order["attack"]) else TBTokens.P_EDGE, al, 1.0)
	var ik: Rect2 = TBKit.ink_box(f, fs, lab)
	draw_string(f, -(ik.position + ik.size * 0.5), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(TBTokens.P_BONE, al))
	TBArmyMark.stand(self)
	_order_box = _order_box.merge(r.grow(6.0))

## an army on its way: the mark itself walks along the line, its men with it, and the ground it has covered closes behind it
func _draw_glide(line: PackedVector2Array, k: float, nation: int, count: int) -> void:
	var e: float = k * k * (3.0 - 2.0 * k); var total := TBMapArrow.length(line)
	var at: Vector2 = line[line.size() - 1]; var acc := 0.0
	for i in range(1, line.size()):
		var l: float = line[i - 1].distance_to(line[i])
		if acc + l >= total * e: at = line[i - 1].lerp(line[i], (total * e - acc) / maxf(l, 0.001)); break
		acc += l
	var a: float = minf(k / 0.10, 1.0) * (1.0 - smoothstep(0.88, 1.0, k))
	var bob: float = absf(sin(e * total * 0.10)) * 1.6
	var own: bool = nation == g.human_id
	TBArmyMark.draw(self, TBKit.body_b(), at - Vector2(0.0, bob), _mark(nation, TBKit.fmt(float(count)), [], rim_of(own, not own and g.get_rel(g.human_id, nation) == 1, false), a, TBArmyMark.men_of(count)))

## where a battle was just fought: a plate falls onto the place, swords and the men it cost, and lifts away
func _draw_clash(at: Vector2, k: float, col: Color, text: String, motion: bool) -> void:
	var a: float = minf(k / 0.07, 1.0) * (1.0 - smoothstep(0.78, 1.0, k))
	var hit: float = 1.0 - pow(1.0 - clampf(k / 0.13, 0.0, 1.0), 3.0) if motion else 1.0
	var shake: float = sin(k * 90.0) * 2.5 * maxf(0.0, 1.0 - k * 4.0) if motion else 0.0
	var f := TBKit.body_b(); var fs := TBKit.fs(18)
	var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w: float = tw + 58.0; var h: float = float(fs) + 16.0
	var c := at + Vector2(shake, -40.0 - (10.0 * smoothstep(0.78, 1.0, k) if motion else 0.0))
	if motion and k < 0.30:                                       # the blow: one thin ring runs out over the ground
		var q: float = k / 0.30
		draw_arc(at, 10.0 + 34.0 * (1.0 - pow(1.0 - q, 3.0)), 0.0, TAU, 48, Color(col.lerp(TBTokens.P_BONE, 0.4), 0.7 * (1.0 - q)), 2.4 * (1.0 - q) + 0.4, true)
	var z: float = lerpf(1.35, 1.0, hit)
	TBArmyMark.stand(self, c, z)
	TBArmyMark.plate(self, w, h, col, a, 1.0, 0.4)
	if not TBEmblem.draw(self, "war", Vector2(-w * 0.5 + 22.0, 0.0), h * 0.72, Color(TBTokens.P_BONE, a), true): TBGlyph.draw(self, "swords", Vector2(-w * 0.5 + 22.0, 0.0), 19.0, Color(col, a), 1.8)
	var ik: Rect2 = TBKit.ink_box(f, fs, text)
	draw_string(f, Vector2((w * 0.5 - 12.0 + (-w * 0.5 + 38.0)) * 0.5 - tw * 0.5, -(ik.position.y + ik.size.y * 0.5)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(TBTokens.P_BONE, a))
	TBArmyMark.stand(self)

## battle arrows (same arrow language, solid, fading over 120 ms at the end) and impact rings
func _draw_fx() -> void:
	if not _alerts.is_empty(): _draw_alerts()
	var now := Time.get_ticks_msec()
	var keep: Array = []
	var over: Array = []                                                  # men and plates stand over every arrow
	var motion := TBKit.motion_ok()
	for f in _fx:
		var k: float = float(now - int(f["t0"])) / float(f["dur"])
		if k >= 1.0: continue
		keep.append(f)
		if k < 0.0: continue
		var pt_to := map.project(g.world.vlon[f["to"]], g.world.vlat[f["to"]])
		if pt_to.z <= 0.0: continue
		var col: Color = f["col"]
		var to2 := Vector2(pt_to.x, pt_to.y)
		if f["kind"] == "clash":
			over.append(_draw_clash.bind(to2 - Vector2(0.0, _men_h() if _pl.has(f["to"]) and int(_pl[f["to"]]["zt"]) >= 2 and float(_pl[f["to"]]["t"]) > 0.5 else 0.0), k, col, String(f["text"]), motion))
			continue
		if f["kind"] == "glide":
			var pf := map.project(g.world.vlon[f["from"]], g.world.vlat[f["from"]])
			if pf.z > 0.0 and map.prov_lines_shown(): over.append(_draw_glide.bind(TBMapArrow.bow(Vector2(pf.x, pf.y), to2), k, int(f["nation"]), int(f["count"])))
			continue
		if f["kind"] == "atk" or f["kind"] == "march":
			var pt_from := map.project(g.world.vlon[f["from"]], g.world.vlat[f["from"]])
			if pt_from.z <= 0.0: continue
			var from2 := Vector2(pt_from.x, pt_from.y)
			# it runs out to its end, rests, and its tail follows
			var head: float = 1.0 - pow(1.0 - clampf(k / 0.42, 0.0, 1.0), 3.0) if motion else 1.0
			var tail: float = pow(clampf((k - 0.62) / 0.38, 0.0, 1.0), 2.0) if motion else 0.0
			if from2.distance_to(to2) > 26.0:
				var line := TBMapArrow.bow(from2, to2); var total := TBMapArrow.length(line); var a0: float = minf(8.0, total * 0.15); var a1: float = total - minf(16.0, total * 0.2)
				TBMapArrow.draw(self, line, lerpf(a0, a1, tail), lerpf(a0 + 8.0, a1, head), _arrow_col(f["kind"] == "atk"), {"w": _arrow_w(), "al": 1.0 - smoothstep(0.86, 1.0, k)}) if f["kind"] == "atk" else TBMapArrow.road(self, line, PackedFloat32Array(), lerpf(a0, a1, tail), lerpf(a0 + 8.0, a1, head), {"w": road_w(prov_px() >= ARMY_PSZ_OWN), "al": 1.0 - smoothstep(0.86, 1.0, k), "col": _arrow_col(false)})
		else:
			col.a = 1.0 - k
			var rk := 1.0 - pow(1.0 - k, 2.0) if motion else 0.5
			draw_arc(to2, 6.0 + rk * 28.0, 0.0, TAU, 28, col, 2.5 * (1.0 - rk * 0.6), true)
			if rk < 0.35:
				var c3 := col; c3.a = (0.35 - rk) / 0.35 * 0.6
				draw_circle(to2, 5.0 + rk * 20.0, c3)
	for q in over: (q as Callable).call()
	_fx = keep
