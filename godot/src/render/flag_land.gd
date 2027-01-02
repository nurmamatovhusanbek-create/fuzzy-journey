## Countries filled with their own flags: on the globe of the title, of the ages and of the nation pick the land of every state is its flag, cut out by its borders, with the hills
## and rivers of the ground showing through. Each connected piece of a country (islands within a short crossing belong to it) carries one whole flag fitted to its size; the painting
## itself is done by globe.gdshader, which reads the place of each flag from three rows of the palette and the flags from the slot of the relief tiles (never needed at the same time).
class_name TBFlagLand

const W := 192
const H := 128
const COLS := 16
const ROW := 4                             # the first palette row used here
const NEAR := 0.05                         # radians (320 km): islands this near share one flag
const KEEP := 2
static var _sheets: Dictionary = {}        # age -> Texture2DArray, the oldest first

## the flags of an age, one picture each with its smaller sizes (slow: call it on a worker)
static func read(age: String) -> Array:
	var raw := FileAccess.get_file_as_bytes("res://data/medals/%s.land.pic" % age); var im := Image.new(); var out: Array = []
	if raw.is_empty() or im.load_webp_from_buffer(raw) != OK: return out
	im.convert(Image.FORMAT_RGB8)
	for y in im.get_height() / H:
		for x in COLS:
			var f := im.get_region(Rect2i(x * W, y * H, W, H)); f.generate_mipmaps(); out.append(f)
	return out

static func give(age: String, ims: Array) -> void:
	if ims.is_empty() or _sheets.has(age): return
	var l: Array[Image] = []; l.assign(ims.slice(0, 256)); var t := Texture2DArray.new()
	if t.create_from_images(l) != OK: return
	_sheets[age] = t
	while _sheets.size() > KEEP: _sheets.erase(_sheets.keys()[0])

static func sheet(age: String) -> Texture2DArray:
	if not _sheets.has(age): give(age, read(age))
	return _sheets.get(age)
static func drop() -> void: _sheets.clear()                                  # a game has begun: 24 MB of picture memory

## the place of every flag, written into the palette: (x, y) the middle, (w, h) the size, both as shares of the world picture, and the flag's number. `box` = x0 y0 x1 y1 of each province in id texels
static func write(g: TBGame, pal: PackedByteArray, pal_w: int, box: PackedInt32Array) -> void:
	var iw := float(g.world.W); var ih := float(g.world.H); var unit := PackedVector3Array(); unit.resize(g.P)
	for p in g.P:
		var la := deg_to_rad(g.world.vlat[p]); var lo := deg_to_rad(g.world.vlon[p]); unit[p] = Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))
	for row in 3:
		for i in pal_w: pal.encode_u32((((ROW + row) * pal_w) + i) * 4, 0)
	var seen := PackedByteArray(); seen.resize(g.P)
	for p0 in g.P:
		var n: int = g.owner[p0]
		if n <= 0 or n == g.rebel or seen[p0] != 0 or n > 256 or not TBGlobeFlags.state(g.nat_name[n]): continue
		var part := PackedInt32Array([p0]); seen[p0] = 1; var i := 0
		while i < part.size():
			var p: int = part[i]; i += 1
			for k in range(g.nb_off[p], g.nb_off[p + 1]):
				var q: int = g.nb[k]
				if seen[q] != 0 or g.owner[q] != n or (g.nb_sea[k] != 0 and unit[p].distance_to(unit[q]) > NEAR): continue
				seen[q] = 1; part.append(q)
		var f := _fit(g, part, box, iw, ih)
		var x: int = clampi(roundi(fposmod(f.position.x, 1.0) * 65535.0), 0, 65535); var y: int = clampi(roundi(f.position.y * 65535.0), 0, 65535)
		var w: int = clampi(roundi(f.size.x * 32767.0), 1, 65535); var h: int = clampi(roundi(f.size.y * 32767.0), 1, 65535)
		for p in part:
			pal.encode_u32((ROW * pal_w + p + 1) * 4, x | (y << 16)); pal.encode_u32(((ROW + 1) * pal_w + p + 1) * 4, w | (h << 16)); pal.encode_u32(((ROW + 2) * pal_w + p + 1) * 4, (n - 1) | 0xFF00)

## the middle and the size of the flag over a piece of land: it covers the land's box without the last scraps at its edges, pulled out of its own shape only so far that it is still that flag
static func _fit(g: TBGame, part: PackedInt32Array, box: PackedInt32Array, iw: float, ih: float) -> Rect2:
	var c0: float = (g.world.vlon[part[0]] / 360.0 + 0.5) * iw; var lo: Array = []; var hi: Array = []; var top: Array = []; var low: Array = []; var all := 0.0; var mx := 0.0; var my := 0.0
	for p in part:
		var a: float = maxf(1.0, float(g.world.area[p])); var px: float = (g.world.vlon[p] / 360.0 + 0.5) * iw; var py: float = (0.5 - g.world.vlat[p] / 180.0) * ih
		var b: int = p * 4; var x0 := px - 2.0; var x1 := px + 2.0; var y0 := py - 2.0; var y1 := py + 2.0
		if b + 3 < box.size() and box[b + 2] >= 0 and box[b + 2] - box[b] < iw * 0.5: x0 = box[b]; x1 = box[b + 2] + 1.0; y0 = box[b + 1]; y1 = box[b + 3] + 1.0
		var s: float = wrapf((x0 + x1) * 0.5 - c0, -iw * 0.5, iw * 0.5) + c0 - (x0 + x1) * 0.5; x0 += s; x1 += s                    # round the back of the world
		lo.append([x0, a]); hi.append([-x1, a]); top.append([y0, a]); low.append([-y1, a]); all += a; mx += (x0 + x1) * 0.5 * a; my += (y0 + y1) * 0.5 * a
	var xa: float = _edge(lo, all); var xb: float = -_edge(hi, all); var ya: float = _edge(top, all); var yb: float = -_edge(low, all); mx /= all; my /= all
	var w: float = maxf(xb - xa, 2.0); var h: float = maxf(yb - ya, 2.0); var sq: float = cos((0.5 - (ya + yb) * 0.5 / ih) * PI); var cx := (xa + xb) * 0.5; var cy := (ya + yb) * 0.5
	var shape: float = w * sq / h
	if shape > 2.1: var nh: float = w * sq / 2.1; cy = clampf(my, yb - nh * 0.5, ya + nh * 0.5); h = nh                                                  # a long land: a band out of the middle of the flag
	elif shape < 0.95: var nw: float = h * 0.95 / maxf(sq, 0.1); cx = clampf(mx, xb - nw * 0.5, xa + nw * 0.5); w = nw                                       # a tall one: its middle part
	return Rect2(cx / iw, cy / ih, w * 1.02 / iw, h * 1.02 / ih)

static func _edge(l: Array, all: float) -> float:
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); var s := 0.0
	for e in l:
		s += e[1]
		if s > all * 0.012: return e[0]
	return l[-1][0]
