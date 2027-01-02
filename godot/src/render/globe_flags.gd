## The arms of the nations on the globe: a small medal at each capital, on the title, the ring of ages and the nation pick (never in a game). The greatest are set first and take their
## room; a smaller one appears wherever there is space left, so that closing in on a part of the world opens up the countries in it. A medal turns with the globe, comes up and
## goes down softly, and a click on it is a click on its country.
class_name TBGlobeFlags
extends Control

const UP := 4.0                            # alpha per second
var map: TBMapView
var g: TBGame
var shown := false:                        # whether the medals are wanted at all
	set(v):
		if v != shown: shown = v; queue_redraw()
var hold := false                          # an age is turning: no new ones yet
var most := 60                             # how many at once
var room := 1.0                            # the free space around each, as a factor
var hot := 0                               # the nation under the pointer: drawn larger
var chosen := 0
var _rank: PackedInt32Array = PackedInt32Array()       # nations, the greatest first
var _big: PackedInt32Array = PackedInt32Array()        # and their provinces
var _unit: PackedVector3Array = PackedVector3Array()
var _a: Dictionary = {}                    # nation -> how far it has come up
var _old: Array = []                       # medals of the age before, going down: [sheet, nation, unit, size, alpha]
var _spots: Array = []                     # what the last drawing put down: [nation, centre, radius]
var _sig: Array = []

# ---- the sheets: every nation of an age in the order the age lists them (tools/flags/sheets.py), one picture for the lot
const CELL := 72.0
const COLS := 16
static var _sheets: Dictionary = {}        # age -> texture, oldest first
static func read(age: String) -> Image:
	var raw := FileAccess.get_file_as_bytes("res://data/medals/%s.pic" % age); var im := Image.new()
	if raw.is_empty() or im.load_webp_from_buffer(raw) != OK: return null
	im.generate_mipmaps(); return im
static func give(age: String, im: Image) -> void:
	if im == null or _sheets.has(age): return
	_sheets[age] = ImageTexture.create_from_image(im)
	if _sheets.size() > 5: _sheets.erase(_sheets.keys()[0])
static func sheet(age: String) -> Texture2D:
	if not _sheets.has(age): give(age, read(age))
	return _sheets.get(age)
## the quad is a little larger than the medal: outside the flag lie the rim (brass when the medal is lit: red channel 1) and a soft shadow
const CODE := "shader_type canvas_item; render_mode unshaded;
uniform vec4 lo : source_color; uniform vec4 hi : source_color; uniform vec4 night : source_color;
varying vec4 v;
void vertex() { v = COLOR; }
void fragment() {
	vec2 cells = 1.0 / (TEXTURE_PIXEL_SIZE * 72.0); vec2 c = UV * cells; vec2 l = fract(c) - 0.5; float d = length(l); float w = fwidth(c.x) * 0.7;
	vec3 flag = texture(TEXTURE, (floor(c) + 0.5 + clamp(l / 0.80, -0.48, 0.48)) / cells).rgb;
	float shade = smoothstep(0.5, 0.36, length(l - vec2(0.0, 0.02))) * 0.6;
	float in_flag = 1.0 - smoothstep(0.375 - w, 0.375 + w, d); float in_rim = 1.0 - smoothstep(0.415 - w, 0.415 + w, d);
	flag *= mix(1.06, 0.84, smoothstep(-0.4, 0.4, l.y));
	vec3 col = mix(night.rgb, mix(lo.rgb, hi.rgb, v.r), in_rim); col = mix(col, flag, in_flag);
	COLOR = vec4(col, max(shade, in_rim) * v.a);
}"

func attach(m: TBMapView) -> void:
	map = m; mouse_filter = Control.MOUSE_FILTER_IGNORE; set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var sh := Shader.new(); sh.code = CODE; var mt := ShaderMaterial.new(); mt.shader = sh; material = mt
	mt.set_shader_parameter("lo", TBTokens.P_BRASS_LO.lerp(TBTokens.P_BONE, 0.35)); mt.set_shader_parameter("hi", TBTokens.P_BRASS_HI); mt.set_shader_parameter("night", TBTokens.P_NIGHT)

func set_game(game: TBGame) -> void:
	g = game; _a.clear(); _old.clear(); hot = 0; chosen = 0; _sig = []; _count(); queue_redraw()

func turn_game(game: TBGame) -> void:
	var gone: Array = []
	for i in _rank.size():
		var n: int = _rank[i]
		if float(_a.get(n, 0.0)) > 0.02: gone.append([sheet(g.era_id), n, _unit[i], _size(i), _a[n]])
	set_game(game); hold = true; _old = gone

## peoples without a state of their own carry no arms
static func state(name: String) -> bool:
	var low := name.to_lower()
	for w in ["hunter", "gatherer", "farmers", "pastoral", "cultures", "minor", "peoples", "nomads"]: if low.contains(w): return false
	return true

func _count() -> void:
	_rank.clear(); _big.clear(); _unit.clear()
	var c := PackedInt32Array(); c.resize(g.N1)
	for p in g.P: c[g.owner[p]] += 1
	var l: Array = []
	for n in range(1, g.N1):
		if g.alive[n] != 0 and n != g.rebel and c[n] > 0 and g.capital_of[n] >= 0 and state(g.nat_name[n]): l.append(n)
	l.sort_custom(func(a: int, b: int) -> bool: return c[a] > c[b] if c[a] != c[b] else a < b)
	for n in l:
		var p: int = g.capital_of[n]; var la := deg_to_rad(g.world.vlat[p]); var lo := deg_to_rad(g.world.vlon[p])
		_rank.append(n); _big.append(c[n]); _unit.append(Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo)))
func nations() -> PackedInt32Array: return _rank

func _size(i: int) -> float:
	var k: float = clampf(map.size.y / 1180.0, 0.62, 1.25)
	return (clampf(21.0 + sqrt(float(_big[i])) * 1.9, 24.0, 40.0)) * k * lerpf(1.0, TBKit.text_scale, 0.5)

func moved() -> void:
	if shown or not _a.is_empty() or not _old.is_empty(): queue_redraw()

func _process(dt: float) -> void:
	if g == null or not is_visible_in_tree() or (not shown and _a.is_empty() and _old.is_empty()): return
	var still := true; var motion := TBKit.motion_ok()
	var want := {}
	for s in _spots: want[s[0]] = true
	for n in _a.keys():
		var t: float = 1.0 if shown and not hold and want.has(n) else 0.0; var a: float = _a[n]
		if a == t and t > 0.0: continue
		a = move_toward(a, t, dt * UP) if motion else t
		if a <= 0.0 and t <= 0.0: _a.erase(n)
		else: _a[n] = a
		still = false
	for o in _old: o[4] = float(o[4]) - dt * UP; still = false
	_old = _old.filter(func(o: Array) -> bool: return float(o[4]) > 0.0 and motion)
	if not still: queue_redraw()

var _wall_h := 0
var _names_h := 0
## the names have been laid out: the small medals look for their places once more if that moved any name
func names_laid() -> void:
	if not shown or hold: return
	var h := hash(map.labels._nl_rects)
	if h != _names_h: _names_h = h; queue_redraw.call_deferred()
## the room the greatest powers' medals take: the names on the map go round them
func wall() -> Array:
	var out: Array = []
	for i in mini(_spots.size(), 14):
		var r: float = float(_spots[i][2]) + 1.0; out.append(Rect2((_spots[i][1] as Vector2) - Vector2(r, r), Vector2(r, r) * 2.0))
	return out

## the medal under a place of the map, or 0
func at(pos: Vector2) -> int:
	if not shown or hold: return 0
	for s in _spots:
		if (s[1] as Vector2).distance_squared_to(pos) <= pow(float(s[2]) + 2.0, 2.0): return s[0]
	return 0

func _proj(v: Vector3, cam: PackedFloat32Array, c: Vector2, r: float) -> Vector3:
	if map.mode != 0:
		var q := map.project(rad_to_deg(atan2(v.x, v.z)), rad_to_deg(asin(v.y))); return q
	var z0: float = v.x * cam[3] + v.z * cam[2]
	return Vector3(c.x + r * (v.x * cam[2] - v.z * cam[3]), c.y - r * (v.y * cam[0] - z0 * cam[1]), v.y * cam[1] + z0 * cam[0])

func _draw() -> void:
	_spots.clear()
	if g == null or map == null or (not shown and _a.is_empty() and _old.is_empty()): return
	var cam := PackedFloat32Array([cos(map.lat0), sin(map.lat0), cos(map.lon0), sin(map.lon0)]); var c := map.view_centre(); var r := map.radius_px()
	for o in _old:
		var q := _proj(o[2], cam, c, r)
		if q.z > 0.2: _medal(o[0], o[1], Vector2(q.x, q.y), float(o[3]), float(o[4]) * _edge(q.z), false)
	if hold or not shown or map.flags_on_land(): return                     # (the land itself is the flag)
	var vs := map.size; var used := 0; var tex := sheet(g.era_id)
	for i in _rank.size():
		if used >= most: break
		var n: int = _rank[i]; var q := _proj(_unit[i], cam, c, r)
		if q.z < 0.24: continue
		var d: float = _size(i); var at_c := Vector2(q.x, q.y); var keep: float = 0.0 if _a.has(n) else 5.0
		if at_c.x < -d or at_c.y < -d or at_c.x > vs.x + d or at_c.y > vs.y + d: continue
		var free := true
		for s in _spots:
			var need: float = (float(s[2]) + d * 0.5) * room + 3.0 + keep
			if (s[1] as Vector2).distance_squared_to(at_c) < need * need: free = false; break
		if free and used >= 14:                                                # the small ones leave the written names alone
			for nr in map.labels._nl_rects:
				if (nr as Rect2).grow(d * (0.44 if _a.has(n) else 0.5)).has_point(at_c): free = false; break
		if not free and n != chosen and n != hot: continue
		_spots.append([n, at_c, d * 0.5, q.z]); used += 1
		if not _a.has(n): _a[n] = 0.0 if TBKit.motion_ok() else 1.0
	var wh := hash(wall())                                                   # names and medals agree in one round: the great medals stand first, the names go round them, the small medals keep off the names
	if wh != _wall_h: _wall_h = wh; map.labels.queue_redraw.call_deferred()
	for j in range(_spots.size() - 1, -1, -1):
		var s: Array = _spots[j]; var n: int = s[0]; var al: float = _a.get(n, 0.0)
		if al <= 0.0: continue
		var on: bool = n == hot or n == chosen
		_medal(tex, n, s[1], float(s[2]) * 2.0 * (1.22 if on else 1.0) * lerpf(0.7, 1.0, al), al * _edge(s[3]), on)

## one medal of an age's sheet drawn by any control (the ring of ages, the nation rail): `cell` is the nation's place in the sheet, n - 1
static func draw_cell(ci: CanvasItem, age: String, cell: int, c: Vector2, d: float, hot: float = 0.0) -> void:
	var tex := sheet(age)
	if tex == null: return
	var r: float = d * 0.5; var pts := PackedVector2Array(); var uvs := PackedVector2Array(); var ts := tex.get_size(); var o := Vector2(float(cell % COLS) + 0.5, float(cell / COLS) + 0.5) * CELL
	for i in 48:
		var v := Vector2.from_angle(TAU * i / 48.0); pts.append(c + v * (r - 2.0)); uvs.append((o + v * CELL * 0.48) / ts)
	ci.draw_circle(c, r, TBTokens.P_NIGHT, true, -1.0, true)
	ci.draw_colored_polygon(pts, Color.WHITE, uvs, tex)
	ci.draw_arc(c, r - 1.2, 0.0, TAU, 48, TBTokens.P_BRASS_LO.lerp(TBTokens.P_BONE, 0.3).lerp(TBTokens.P_BRASS_HI, hot), 1.6 + hot * 0.8, true)

static func _edge(z: float) -> float: return clampf((z - 0.22) / 0.16, 0.0, 1.0)

func _medal(tex: Texture2D, n: int, at_c: Vector2, d: float, al: float, lit: bool) -> void:
	if tex == null or al <= 0.01: return
	var q: float = d / 0.83; var i: int = n - 1
	draw_texture_rect_region(tex, Rect2(at_c - Vector2(q, q) * 0.5, Vector2(q, q)), Rect2(float(i % COLS) * CELL, float(i / COLS) * CELL, CELL, CELL), Color(1.0 if lit else 0.0, 0.0, 0.0, al))
