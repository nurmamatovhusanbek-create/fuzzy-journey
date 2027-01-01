## Weight without ornament (docs/DESIGN_SYSTEM.md). A window has at most ONE crafted piece, a picture from assets/forge (tools/forge/forge.py): the laurel and its frame.
## Everything else here is solid and matt: one fill, one thin edge, no shine. It weighs by its size and its contrast.
class_name TBForge
extends RefCounted

const DIR := "res://assets/forge/%s.png"
static var BINS: Array = [16, 20, 24, 28, 32, 40, 48, 56, 64, 80, 96, 128, 192, 256, 384, 512, 768, 1024]
static var _src: Dictionary = {}                  # name -> Image (as made)
static var _tex: Dictionary = {}                  # "name@bin" -> Texture2D

static func on() -> bool: return not TBTokens.is_hc()

## device pixels to one interface unit
static func dpr() -> float:
	var ml := Engine.get_main_loop() as SceneTree
	return 1.0 if ml == null or ml.root == null else maxf(ml.root.get_final_transform().get_scale().x, 0.25)

static func _image(id: String) -> Image:
	if _src.has(id): return _src[id]
	var p := (DIR % id) if not id.begins_with("obj/") else "res://assets/objects/%s.png" % id.substr(4); var img: Image = null          # "obj/coin", "obj/ui/frame": the modelled parts (tools/forge3d)
	if ResourceLoader.exists(p):
		var t: Texture2D = load(p)
		if t != null: img = t.get_image()
	if img != null:
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
	_src[id] = img
	return img

## the part scaled once to (about) the width it is shown at, so it is as sharp at 20 pixels as at 500
static func tex(id: String, px: float) -> Texture2D:
	var img := _image(id)
	if img == null: return null
	var bin: int = img.get_width()
	for b in BINS:
		if float(b) >= px - 0.5: bin = mini(int(b), bin); break
	var key := "%s@%d" % [id, bin]
	if _tex.has(key): return _tex[key]
	var out: Image = img
	if bin != img.get_width():
		out = img.duplicate(); out.premultiply_alpha(); out.resize(bin, maxi(1, roundi(float(bin) * img.get_height() / img.get_width())), Image.INTERPOLATE_LANCZOS)
		_unpremultiply(out)
	if bin <= 56 and id.begins_with("obj/") and not id.begins_with("obj/ui/"): out = out.duplicate(); out.adjust_bcs(1.14, 1.06, 1.10)          # a small picture of a dark thing on a dark ground: a little more light on it
	var t := ImageTexture.create_from_image(out)
	_tex[key] = t
	return t

static func _unpremultiply(img: Image) -> void:
	var d := img.get_data()
	for i in range(0, d.size(), 4):
		var a: int = d[i + 3]
		if a > 0 and a < 255:
			for k in 3: d[i + k] = mini(255, d[i + k] * 255 / a)
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)

## ---- the modelled parts: things (tools/forge3d/objects.py) and metalwork (chrome.py), rendered in Blender, two pixels to a unit
## the metalwork scaled to the pixels of this screen: [texture, texels per unit]
static func _ui(id: String) -> Array:
	var img := _image("obj/ui/" + id)
	if img == null: return []
	var k: float = clampf(ceilf(dpr() * 4.0) / 4.0, 0.5, 2.0); var key := "ui/%s@%f" % [id, k]
	if not _tex.has(key):
		var out: Image = img
		if k < 2.0:
			out = img.duplicate(); out.premultiply_alpha(); out.resize(maxi(1, roundi(img.get_width() * k * 0.5)), maxi(1, roundi(img.get_height() * k * 0.5)), Image.INTERPOLATE_LANCZOS); _unpremultiply(out)
		_tex[key] = ImageTexture.create_from_image(out)
	return [_tex[key], float((_tex[key] as Texture2D).get_width()) / (img.get_width() * 0.5)]

## a piece whose corners keep their size and whose sides stretch. r = the outer edge of the piece itself; `over` = how much shade the picture carries round it; `cor` = the corner, in units, counted from that edge;
## `s` = the scale of its metal (0.5 = half as heavy); hollow = nothing in the middle
static func nine(ci: RID, id: String, r: Rect2, over: float, cor: float, s: float = 1.0, mod: Color = Color.WHITE, hollow: bool = false) -> bool:
	var u := _ui(id)
	if u.is_empty(): return false
	var t: Texture2D = u[0]; var k: float = u[1]; var tw: float = t.get_width(); var th: float = t.get_height()
	var m: float = over + cor; var fit: float = minf(1.0, minf(r.size.x, r.size.y) * 0.5 / maxf(cor * s, 0.01)); s *= fit
	var o := r.grow(over * s); var d: float = m * s
	var xs: Array = [o.position.x, o.position.x + d, o.end.x - d, o.end.x]; var ys: Array = [o.position.y, o.position.y + d, o.end.y - d, o.end.y]
	var us: Array = [0.0, m * k, tw - m * k, tw]; var vs: Array = [0.0, m * k, th - m * k, th]
	for j in 3:
		for i in 3:
			if hollow and i == 1 and j == 1: continue
			var q := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			if q.size.x <= 0.01 or q.size.y <= 0.01: continue
			RenderingServer.canvas_item_add_texture_rect_region(ci, q, t.get_rid(), Rect2(us[i], vs[j], us[i + 1] - us[i], vs[j + 1] - vs[j]), mod)
	return true

## a whole piece of metalwork laid square on c at `s` times its own size
static func piece(ci: RID, id: String, c: Vector2, s: float = 1.0, mod: Color = Color.WHITE) -> bool:
	var u := _ui(id)
	if u.is_empty(): return false
	var z: Vector2 = (u[0] as Texture2D).get_size() / float(u[1]) * s
	RenderingServer.canvas_item_add_texture_rect(ci, Rect2(c - z * 0.5, z), (u[0] as Texture2D).get_rid(), false, mod)
	return true

## the moulding of the screen's bar: `y` = its middle; dir 1 = its gold bead below, -1 = above
static func rail(ci: RID, x0: float, x1: float, y: float, dir: float = 1.0, s: float = 1.0) -> bool:
	var u := _ui("rail")
	if u.is_empty(): return false
	var t: Texture2D = u[0]; var k: float = u[1]; var h: float = t.get_height() / k * s
	var src := Rect2(40.0 * k, 0.0, 40.0 * k, t.get_height()); if dir < 0.0: src = Rect2(src.position.x, t.get_height(), src.size.x, -float(t.get_height()))
	RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(x0, y - h * 0.5, x1 - x0, h), t.get_rid(), src, Color.WHITE)
	return true

static var _things: Dictionary = {}
## is there a modelled thing for this emblem, and are the icons to be shown as things?
static func thing_on(id: String) -> bool:
	if id == "" or TBTokens.is_hc() or TBEmblem.mode != "colour": return false
	if not _things.has(id): _things[id] = ResourceLoader.exists("res://assets/objects/%s.png" % id)
	return _things[id]
static func thing(ci: RID, id: String, c: Vector2, d: float, mod: Color = Color.WHITE) -> bool: return thing_on(id) and put(ci, "obj/" + id, c, d, mod)

## a part laid square on c, `d` units wide
static func put(ci: RID, id: String, c: Vector2, d: float, mod: Color = Color.WHITE) -> bool:
	var t := tex(id, d * dpr())
	if t == null: return false
	var h: float = d * t.get_height() / t.get_width()
	RenderingServer.canvas_item_add_texture_rect(ci, Rect2(c - Vector2(d, h) * 0.5, Vector2(d, h)), t.get_rid(), false, mod)
	return true

## a round seat for a sign: a flat disc and a hairline. kind: "" dark, "on" lit, "red", "off"
static func coin(ci: RID, c: Vector2, d: float, kind: String = "", mod: Color = Color.WHITE) -> bool:
	var fill: Color = {"": TBTokens.P_RAISED, "on": TBTokens.P_HOVER, "red": TBTokens.P_RED_LO, "gold": TBTokens.P_BRASS, "off": TBTokens.P_GROUND}.get(kind, TBTokens.P_RAISED)
	var edge: Color = {"": TBTokens.P_LINE, "on": TBTokens.P_BRASS, "red": TBTokens.P_RED, "gold": TBTokens.P_BRASS_HI, "off": TBTokens.P_LINE}.get(kind, TBTokens.P_LINE)
	if d >= 17.0 and kind in ["", "on", "off"] and nine_key(ci, c, d, kind == "on", mod): return true
	var r: float = d * 0.5; fill = TBTokens.with_a(fill, mod.a); edge = TBTokens.with_a(edge, mod.a)
	TBBz.disc(ci, c, r, c, fill, fill, r); TBBz.ring_stroke(ci, c, r - 0.5, 1.2, edge)
	return true

static func nine_key(ci: RID, c: Vector2, d: float, hot: bool, mod: Color) -> bool: return piece(ci, "key_hot" if hot else "key", c, d / 50.0, mod)

## a slab with hollow corners. kind: btn_pri brass, btn_sec, btn_dng, btn_off, card, card_on (only the brass edge, laid over a card or a button under the pointer)
static func plate(ci: RID, r: Rect2, kind: String, mod: Color = Color.WHITE) -> bool:
	if r.size.x < 2.0 or r.size.y < 2.0: return true
	match kind:
		"btn_pri", "btn_dng", "btn_sec", "btn_hot": if nine(ci, kind, r, 2.0, 9.0, clampf(r.size.y / 44.0, 0.62, 1.0), mod): return true
		"btn_off": if nine(ci, "btn_sec", r, 2.0, 9.0, clampf(r.size.y / 44.0, 0.62, 1.0), TBTokens.with_a(TBTokens.CAST_DIM, 0.55 * mod.a)): return true
		"card_on": if nine(ci, "tray_on", r, 1.0, 12.0, 0.8, mod, true): return true
		"card":
			var cb := TBBz.scoop(r.position.x, r.position.y, r.end.x, r.end.y, 5.0, 1.0)
			TBBz.poly_g(ci, cb, TBBz.vgrad(cb, r.position.y, r.size.y, TBTokens.with_a(TBTokens.P_NIGHT.lerp(TBTokens.P_GROUND, 0.35), 0.80 * mod.a), TBTokens.with_a(TBTokens.P_NIGHT.lerp(TBTokens.P_RAISED, 0.55), 0.80 * mod.a)))
			if nine(ci, "tray", r, 1.0, 12.0, 0.8, mod, true): return true
	var k: float = minf(5.0, r.size.y * 0.2); var a := TBBz.scoop(r.position.x, r.position.y, r.end.x, r.end.y, k, 0.5); var top: Color; var low: Color; var edge: Color
	match kind:
		"btn_pri": top = TBTokens.P_BRASS.lerp(TBTokens.P_BRASS_HI, 0.35); low = TBTokens.P_BRASS.lerp(TBTokens.P_BRASS_LO, 0.12); edge = TBTokens.P_BRASS_HI
		"btn_dng": top = TBTokens.P_RED.lerp(TBTokens.P_RED_LO, 0.74); low = TBTokens.P_RED.lerp(TBTokens.P_RED_LO, 0.90); edge = TBTokens.P_RED.lerp(TBTokens.P_RED_LO, 0.35)
		"btn_sec": top = TBTokens.P_HOVER.lerp(TBTokens.P_LINE, 0.7); low = TBTokens.P_HOVER; edge = TBTokens.P_EDGE
		"btn_off": top = TBTokens.with_a(TBTokens.P_RAISED, 0.5); low = top; edge = TBTokens.P_LINE
		"card_on": top = TBTokens.with_a(TBTokens.P_BRASS, 0.07); low = top; edge = TBTokens.P_BRASS
		_: top = TBTokens.P_RAISED; low = TBTokens.P_RAISED.lerp(TBTokens.P_GROUND, 0.5); edge = TBTokens.P_LINE
	top *= mod; low *= mod; edge.a *= mod.a
	TBBz.poly_g(ci, a, TBBz.vgrad(a, r.position.y, r.size.y, top, low)); TBBz.outline(ci, a, edge, 1.2)
	return true

## the hollow of a bar and what fills it: a dark groove, a solid colour
static func channel(ci: RID, r: Rect2) -> void:
	TBBz.poly(ci, TBBzParts.rrect(r.position.x, r.position.y, r.end.x, r.end.y, minf(r.size.y * 0.5, 3.0)), TBTokens.P_NIGHT)
	if r.size.y >= 5.0 and nine(ci, "groove", r.grow(1.5), 1.0, 7.0, 0.55, Color.WHITE, true): return
	TBBz.outline(ci, TBBzParts.rrect(r.position.x - 0.5, r.position.y - 0.5, r.end.x + 0.5, r.end.y + 0.5, minf(r.size.y * 0.5, 3.0)), TBTokens.P_LINE, 1.0)
static func rod(ci: RID, r: Rect2, col: Color) -> void:
	if r.size.y >= 5.0 and nine(ci, "ingot", r, 2.0, 7.0, clampf(r.size.y / 34.0, 0.25, 1.0), col.lightened(0.10)): return
	var a := TBBzParts.rrect(r.position.x, r.position.y, r.end.x, r.end.y, minf(minf(r.size.y * 0.5, 3.0), r.size.x * 0.5)); TBBz.poly_g(ci, a, TBBz.vgrad(a, r.position.y, r.size.y, col.lightened(0.05), col.darkened(0.14)))

## the frame round a flag or a portrait of radius `r`
static func frame(ci: RID, c: Vector2, r: float, iron: bool = false, mod: Color = Color.WHITE) -> bool: return put(ci, "rim_iron" if iron else "rim", c, r * 2.0 / (0.955 * 0.806), mod)
