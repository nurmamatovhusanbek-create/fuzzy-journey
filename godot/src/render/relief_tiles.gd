class_name TBReliefTiles extends RefCounted
## The ground close up: hill shading and snow twice as fine as the world picture, in tiles, of which only those under the camera are in memory (data/relief_hi.bin, tools/gen_relief_tiles.py).
## One texture array holds LAYERS tiles for every map view; a small index picture tells the shader which layer a tile lies in and how far it has faded in. Tiles are decoded on a worker thread, one after the other.
const TW := 32                              # tiles round the world
const TH := 16
const PX := 520                             # 512 and four of the neighbours' on each side; a layer is two of them, the light above the snow
const LAYERS := 24
const PATH := "res://data/relief_hi.bin"
const DPP := 0.066                          # degrees per logical px under which the tiles are worth having
const FADE := 0.28

static var _off := PackedInt32Array()
static var _tex: Texture2DArray
static var _index: ImageTexture
static var _index_img: Image
static var _slot := {}                      # tile -> layer
static var _used := {}                      # tile -> tick it was last wanted
static var _born := {}                      # tile -> seconds since it arrived (only while it fades in)
static var _free: Array = []
static var _tick := 0
static var _task := -1
static var _job := -1                       # the tile the worker has
static var _got: Image
static var gen := 0                          # counts the changes: a view draws itself again when it moved

## the store is opened the first time a view comes close enough
static func open() -> bool:
	if _tex != null: return true
	if _off.size() == 1: return false                                      # looked for and not there
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: _off = PackedInt32Array([0]); return false
	_off = f.get_buffer(4 * (TW * TH + 1)).to_int32_array()
	var blank := Image.create_empty(PX, PX * 2, true, Image.FORMAT_L8); blank.fill(Color8(128, 128, 128))
	var all: Array[Image] = []
	for i in LAYERS: all.append(blank); _free.append(i)
	_tex = Texture2DArray.new(); _tex.create_from_images(all)
	_index_img = Image.create_empty(TW, TH, false, Image.FORMAT_RG8)
	_index = ImageTexture.create_from_image(_index_img)
	return true

static func bind(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("hi_tex", _tex); mat.set_shader_parameter("hi_index", _index)

## the tiles a view needs, those nearest its middle first. `at`: screen place -> [lon, lat] in degrees, or an empty array off the map
static func wanted(size: Vector2, at: Callable) -> PackedInt32Array:
	var near := {}
	for gy in 7:
		for gx in 9:
			var q := Vector2(gx / 8.0, gy / 6.0)
			var ll: Array = at.call(q * size)
			if ll.is_empty(): continue
			var tx: int = posmod(floori((float(ll[0]) + 180.0) / 360.0 * TW), TW); var ty: int = clampi(floori((90.0 - float(ll[1])) / 180.0 * TH), 0, TH - 1)
			var t: int = ty * TW + tx; var d: float = (q - Vector2(0.5, 0.5)).length_squared()
			if _off[t + 1] > _off[t] and d < float(near.get(t, 9.0)): near[t] = d
	var ks: Array = near.keys()
	ks.sort_custom(func(a, b): return near[a] < near[b])
	return PackedInt32Array(ks.slice(0, LAYERS))

## asks for a view's tiles; called every frame while the view is close (it does nothing once they are all there)
static func want(list: PackedInt32Array, delta: float, soft: bool) -> void:
	_tick += 1
	var next := -1
	for t in list:
		_used[t] = _tick
		if next < 0 and not _slot.has(t): next = t
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
		if _got != null: _place(_job, _got, soft)
		_got = null; _job = -1
		next = -1
		for t in list:
			if not _slot.has(t): next = t; break
	if _task < 0 and next >= 0:
		_job = next
		_task = WorkerThreadPool.add_task(_decode.bind(next))
	if not _born.is_empty():
		for t in _born.keys():
			_born[t] += delta
			var k: float = clampf(float(_born[t]) / FADE, 0.0, 1.0) if soft else 1.0
			_mark(t, k)
			if k >= 1.0: _born.erase(t)
		_index.update(_index_img); gen += 1

static func _mark(t: int, k: float) -> void: _index_img.set_pixel(t % TW, t / TW, Color8(int(_slot[t]) if _slot.has(t) else 0, int(k * 255.0), 0))

static func _place(t: int, img: Image, soft: bool) -> void:
	var layer: int
	if not _free.is_empty(): layer = _free.pop_back()
	else:                                                                   # the tile nobody has looked at for longest makes room
		var old := -1
		for o in _slot:
			if old < 0 or int(_used.get(o, 0)) < int(_used.get(old, 0)): old = o
		layer = _slot[old]; _mark(old, 0.0); _slot.erase(old); _born.erase(old)
	_tex.update_layer(img, layer); _slot[t] = layer; _born[t] = 0.0

static func _decode(t: int) -> void:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return
	f.seek(_off[t])
	var img := Image.new()
	if img.load_webp_from_buffer(f.get_buffer(_off[t + 1] - _off[t])) != OK: return
	img.convert(Image.FORMAT_L8); img.generate_mipmaps()
	_got = img
