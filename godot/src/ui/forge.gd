## Weight without ornament (docs/DESIGN_SYSTEM.md). A window has at most ONE crafted piece, a picture from assets/forge (tools/forge/forge.py): the laurel, its frame, the dial of the map.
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
	var p := DIR % id; var img: Image = null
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
	var r: float = d * 0.5; fill = TBTokens.with_a(fill, mod.a); edge = TBTokens.with_a(edge, mod.a)
	TBBz.disc(ci, c, r, c, fill, fill, r); TBBz.ring_stroke(ci, c, r - 0.5, 1.2, edge)
	return true

## a slab with hollow corners. kind: btn_pri brass, btn_sec, btn_dng, btn_off, card, card_on (only the brass edge, laid over a card or a button under the pointer)
static func plate(ci: RID, r: Rect2, kind: String, mod: Color = Color.WHITE) -> bool:
	if r.size.x < 2.0 or r.size.y < 2.0: return true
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
	TBBz.outline(ci, TBBzParts.rrect(r.position.x - 0.5, r.position.y - 0.5, r.end.x + 0.5, r.end.y + 0.5, minf(r.size.y * 0.5, 3.0)), TBTokens.P_LINE, 1.0)
static func rod(ci: RID, r: Rect2, col: Color) -> void:
	var a := TBBzParts.rrect(r.position.x, r.position.y, r.end.x, r.end.y, minf(minf(r.size.y * 0.5, 3.0), r.size.x * 0.5)); TBBz.poly_g(ci, a, TBBz.vgrad(a, r.position.y, r.size.y, col.lightened(0.05), col.darkened(0.14)))

## the frame round a flag or a portrait of radius `r`
static func frame(ci: RID, c: Vector2, r: float, iron: bool = false, mod: Color = Color.WHITE) -> bool: return put(ci, "rim_iron" if iron else "rim", c, r * 2.0 / (0.955 * 0.806), mod)
