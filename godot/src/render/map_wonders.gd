## The wonders of the world on the map: each stands where it stands in the world, in the state it was in that year, and only while it stood (src/engine/wonders.gd). Close in they are pictures as large as a town;
## they fade before whole continents come into view. Shown on the political map and on the map of buildings. Under the pointer a wonder tells its name; the card of its province leads to its page (TBWonderView).
## Pictures: data/wonders.pic, and one large one each in data/wonders/ for their pages (tools/forge3d/wonders.py). Nothing is drawn while nothing changes.
class_name TBMapWonders
extends Control

const CELL := 256.0; const COLS := 8
const FOOT := 0.93
static var SHOWS: Array = ["political", "buildings"]
## the second state of some: wonder -> [cell, from, to]: that picture is used in those years
static var PIC: Dictionary = {"parthenon": [36, 1687, 9999], "colosseum": [37, 1349, 9999], "sophia": [38, 1453, 9999], "registan": [39, 1420, 1660]}
## how large each is drawn against the others
static var SIZE: Dictionary = {"stonehenge": 0.80, "colossus": 0.90, "pisa": 0.86, "redeemer": 0.94, "liberty": 1.06, "eiffel": 1.18, "burj": 1.20, "pharos": 1.08, "giza": 1.14, "greatwall": 1.14, "goldengate": 1.10, "registan": 1.12, "angkor": 1.10, "zimbabwe": 0.9, "djenne": 0.96}
static var _tex: Texture2D = null; static var _task := -1; static var _img: Image = null; static var _failed := false

var map: TBMapView
var g: TBGame
var side := {}                           # province -> how far to the right of its middle the wonder reaches, and where its foot is: the army stands beside it
var low := {}                            # province -> how far below its middle the wonder reaches (the name and the army stand under it)
var rects: Array = []                    # [-1, Rect2]: where the names of other provinces do not go
var hot := -1                            # the wonder under the pointer
var _sig := 0
var _low_sig := 0
var _shown: Array = []                   # [wonder, Rect2 of its picture, alpha]
var _plate: Plate
static var draws := 0                    # tests

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(Control.PRESET_FULL_RECT)

func attach(view: TBMapView) -> void: map = view
func set_game(game: TBGame) -> void: g = game; _sig = 0; hot = -1; queue_redraw()

static func _load() -> void:
	var raw := FileAccess.get_file_as_bytes("res://data/wonders.pic"); var im := Image.new()
	if raw.is_empty() or im.load_webp_from_buffer(raw) != OK: return
	im.convert(Image.FORMAT_RGBA8); im.generate_mipmaps(); _img = im
## the pictures, decoded on a worker thread; null until they are there. wait = true: a window needs them now
static func atlas(wait := false) -> Texture2D:
	if _tex != null or _failed: return _tex
	if _task < 0: _task = WorkerThreadPool.add_task(_load)
	if not wait and not WorkerThreadPool.is_task_completed(_task): return null
	WorkerThreadPool.wait_for_task_completion(_task)
	if _img != null: _tex = ImageTexture.create_from_image(_img)
	_failed = _img == null; _img = null
	return _tex
static func cell_of(i: int, year: int) -> int:
	var v: Array = PIC.get(TBWonders.id_of(i), [])
	return int(v[0]) if not v.is_empty() and year >= int(v[1]) and year < int(v[2]) else i
static func region(i: int, year: int) -> Rect2: var c := cell_of(i, year); return Rect2((c % COLS) * CELL + 0.5, (c / COLS) * CELL + 0.5, CELL - 1.0, CELL - 1.0)
## the large picture of one wonder (512, data/wonders/<name>.pic) for its own page; the last two stay in memory
static var _large: Dictionary = {}
static var STATES: Array = ["parthenon_ruin", "colosseum_ruin", "sophia_minarets", "registan_first"]          # cells 36 to 39
static func large(i: int, year: int) -> Texture2D:
	var c := cell_of(i, year); var id: String = TBWonders.id_of(c) if c < TBWonders.LIST.size() else String(STATES[c - TBWonders.LIST.size()])
	if _large.has(id): return _large[id]
	var raw := FileAccess.get_file_as_bytes("res://data/wonders/%s.pic" % id); var im := Image.new()
	if raw.is_empty() or im.load_webp_from_buffer(raw) != OK: return null
	im.convert(Image.FORMAT_RGBA8); var tiny: Image = im.duplicate(); tiny.resize(64, 64, Image.INTERPOLATE_BILINEAR); var lo := Vector2i(64, 64); var hi := Vector2i.ZERO
	for y in 64:
		for x in 64:
			if tiny.get_pixel(x, y).a > 0.62: lo = lo.min(Vector2i(x, y)); hi = hi.max(Vector2i(x + 1, y + 1))
	im.generate_mipmaps()
	if _large.size() >= 2: _large.erase(_large.keys()[0])
	var t := ImageTexture.create_from_image(im); t.set_meta("full", Rect2(lo, hi - lo) if hi.x > lo.x else Rect2(0, 0, 64, 64)); _large[id] = t; return t
## the large picture as large as a box allows: the building itself, not the empty air round it, reaches the edges
static func stage(ci: CanvasItem, i: int, year: int, box: Rect2, tint: Color = Color.WHITE) -> void:
	var t := large(i, year)
	if t == null: return
	var f: Rect2 = t.get_meta("full"); var u := Rect2(f.position / 64.0, f.size / 64.0); var s: float = minf(box.size.x / u.size.x, box.size.y / u.size.y)
	ci.draw_texture_rect(t, Rect2(box.position.x + box.size.x * 0.5 - (u.position.x + u.size.x * 0.5) * s, box.end.y - u.end.y * s, s, s), false, tint)
## a wonder's picture in a window: it stands with its foot on the lower edge of the box
static func paint(ci: CanvasItem, i: int, year: int, box: Rect2, tint: Color = Color.WHITE) -> void:
	var t := atlas(true)
	if t != null: ci.draw_texture_rect_region(t, box, region(i, year), tint)

## 1 close in, 0 when the world is too small for them
func fade() -> float:
	if g == null or g.human_id <= 0 or map == null or not map.relief_look() or (map.lenses != null and not SHOWS.has(map.lenses.mode)): return 0.0
	return 1.0 - smoothstep(0.70, 0.92, _far())
func _far() -> float:
	var near: float = 14.0 if map.mode == 0 else 24.0; var far: float = map.labels.name_switch() if map.labels != null else 5.2
	return clampf(log(near / maxf(0.1, map.zoom)) / log(near / far), 0.0, 1.0)

func _process(_d: float) -> void:
	if g == null or map == null or not is_visible_in_tree(): return
	if fade() <= 0.0:
		if _sig != 0:
			_sig = 0; _shown.clear(); _hot(-1); queue_redraw()
			if not low.is_empty() or not rects.is_empty(): low.clear(); rects.clear(); _low_sig = 0; map.names_again()
		return
	if atlas() == null: return
	var sig: int = hash([g.year, g.human_id, map.lenses.mode if map.lenses != null else "", map.lon0, map.lat0, map.zoom, map.size, map.mode])
	if sig != _sig: _sig = sig; queue_redraw()
	_hot(_under_pointer())

func _under_pointer() -> int:
	if map.hover < 0 or map.calm or OS.has_feature("mobile"): return -1
	return at(get_local_mouse_position())
## the wonder whose picture covers a point of the map (-1: none)
func at(pos: Vector2) -> int:
	for k in range(_shown.size() - 1, -1, -1):
		var r: Rect2 = _shown[k][1]
		if float(_shown[k][2]) > 0.5 and Rect2(r.position + Vector2(r.size.x * 0.14, r.size.y * 0.10), r.size * Vector2(0.72, 0.84)).has_point(pos): return int(_shown[k][0])
	return -1
func _hot(i: int) -> void:
	if i == hot: return
	hot = i; queue_redraw()
	if hot < 0:
		if _plate != null: _plate.visible = false
		return
	if _plate == null: _plate = Plate.new(); add_child(_plate)
	for s in _shown: if int(s[0]) == hot: _plate.tell(g, hot, s[1], size)

func _draw() -> void:
	var al := fade(); var tex := atlas()
	_shown.clear(); low.clear(); side.clear(); rects.clear()
	if al <= 0.0 or tex == null: return
	draws += 1
	var near: float = 1.0 - _far(); var w0: float = lerpf(40.0, 112.0, smoothstep(0.15, 1.0, near)); var built: bool = map.lenses != null and map.lenses.mode == "buildings"
	var spot := TBWonders.places(g.world); var put: Array = []
	var all := TBWonders.standing(g.year)
	for i in all:
		var pt: Vector3 = map.project(float(TBWonders.LIST[i][1]), float(TBWonders.LIST[i][2]))
		if map.mode == 0 and pt.z < 0.25: continue
		var pos := Vector2(pt.x, pt.y)
		if pos.x < -90.0 or pos.y < -20.0 or pos.x > map.size.x + 90.0 or pos.y > map.size.y + 130.0: continue
		var w: float = w0 * float(SIZE.get(TBWonders.id_of(i), 1.0)); var a: float = al * (clampf((pt.z - 0.25) * 5.0, 0.0, 1.0) if map.mode == 0 else 1.0)
		var mid := _middle(spot[i])
		if built and mid.distance_to(pos) < w * 0.7: pos.y -= w * 0.34                       # the town has the ground there: the wonder stands behind it
		for j in all:                                                                                      # two in one place stand side by side, the western one to the west
			if j == i or spot[j] != spot[i]: continue
			var o: Vector3 = map.project(float(TBWonders.LIST[j][1]), float(TBWonders.LIST[j][2])); var gap2: float = (w + w0 * float(SIZE.get(TBWonders.id_of(j), 1.0))) * 0.40
			if absf(o.x - pt.x) < gap2: pos.x = (o.x + pt.x) * 0.5 + gap2 * (0.5 if float(TBWonders.LIST[i][1]) > float(TBWonders.LIST[j][1]) else -0.5)
		for q in put:                                                                                      # two near each other: the older one until the camera comes closer
			if spot[int(q[0])] == spot[i]: continue
			var d := Vector2(q[1]) - pos; var gap: float = (float(q[2]) + w) * 0.42
			if absf(d.y) < w * 0.55 and absf(d.x) < gap: a *= smoothstep(0.30, 0.62, maxf(absf(d.x) / gap, absf(d.y) / (w * 0.55)))
		if a <= 0.02: continue
		put.append([i, pos, w, a])
	put.sort_custom(func(x, y): return (x[1] as Vector2).y < (y[1] as Vector2).y)
	for e in put:
		var i: int = e[0]; var pos: Vector2 = e[1]; var w: float = e[2]; var a: float = e[3]
		var r := Rect2(pos.x - w * 0.5, pos.y - w * FOOT + w * 0.10, w, w)
		var k: float = 1.14 if i == hot else 1.0
		draw_texture_rect_region(tex, r, region(i, g.year), Color(k, k, k, a)); _shown.append([i, r, a])
		if i == hot and _plate != null: _plate.place(r, size)
		if a < 0.5: continue
		var body := Rect2(r.position.x + w * 0.16, r.position.y + w * 0.22, w * 0.68, w * 0.74); rects.append([-1, body])
		var p: int = spot[i]; var mid := _middle(p)
		if p >= 0 and body.grow_individual(16.0, 8.0, 16.0, 22.0).has_point(mid): low[p] = maxf(float(low.get(p, 0.0)), body.end.y - mid.y + 1.0)
		if p >= 0 and body.grow_individual(34.0, 8.0, 34.0, 60.0).has_point(mid): var sd: Vector2 = side.get(p, Vector2(-9999, -9999)); side[p] = Vector2(maxf(sd.x, body.end.x - mid.x), maxf(sd.y, body.end.y - mid.y))
	for e in put:                                                                                          # a second wonder of that province: the army goes past it too
		var p: int = spot[int(e[0])]
		if side.has(p) and float(e[3]) >= 0.5: side[p].x = maxf(float(side[p].x), (e[1] as Vector2).x + float(e[2]) * 0.34 - _middle(p).x)
	var ls := hash([low.keys(), rects.size()])
	if ls != _low_sig: _low_sig = ls; map.names_again.call_deferred()

func _middle(p: int) -> Vector2:
	if p < 0: return Vector2(-9999, -9999)
	var v: Vector3 = map.project(g.world.vlon[p], g.world.vlat[p]); return Vector2(v.x, v.y)

## the name of the wonder under the pointer, with its year, over its picture
class Plate extends Control:
	var head := ""; var sub := ""
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; z_index = 2
	func tell(g: TBGame, i: int, r: Rect2, room: Vector2) -> void:
		head = TBI18n.T("wd_" + TBWonders.id_of(i)); var o := TBWonders.holder(g, i)
		sub = TBI18n.T("wd_since", {"y": TBI18n.year(int(TBWonders.LIST[i][3]))}) + ("" if o == 0 else ", " + g.dname(o))
		var w: float = maxf(TBBz.tw(TBIns.fb(), head, TBKit.fsf(16.0)), TBBz.tw(TBIns.fr(), sub, TBKit.fsf(13.0))) + 26.0
		size = Vector2(ceilf(w), ceilf((TBKit.fsf(16.0) + TBKit.fsf(13.0)) * 1.32 + 13.0))
		place(r, room); visible = true; queue_redraw(); TBFx.tween(self, {"modulate:a": 1.0}, 0.14, TBFx.LIGHT, {"modulate:a": 0.0})
	func place(r: Rect2, room: Vector2) -> void:
		position = Vector2(roundf(clampf(r.get_center().x - size.x * 0.5, 6.0, maxf(6.0, room.x - size.x - 6.0))), roundf(maxf(74.0, r.position.y - size.y + r.size.y * 0.04)))
	func _draw() -> void:
		var ci := get_canvas_item(); var z1: float = TBKit.fsf(16.0); var z2: float = TBKit.fsf(13.0)
		TBBz.draw_plate(ci, Rect2(Vector2.ZERO, size), 6.0, true)
		TBIns.say(ci, TBIns.fb(), 13.0, 6.5 + z1 * 0.66, head, z1, TBTokens.P_BONE); TBIns.say(ci, TBIns.fr(), 13.0, 6.5 + z1 * 1.32 + z2 * 0.66, sub, z2, TBTokens.P_DIM)
