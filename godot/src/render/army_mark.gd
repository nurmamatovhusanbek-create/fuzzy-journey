## The mark of an army on the map: a small plaque (the flag as a strip of cloth, the strength, and what there is to know about it) with the men of the age standing on it.
## One drawing for all: the armies that stand, the one on the march and the losses over a battlefield. Everything is given in px at scale `k`; the caller sets any transform.
class_name TBArmyMark

const H := 26.0                     # the plaque
const FLAG_W := 29.0
const FIG := 76.0                   # how high a figure's cell is; the man fills RISE of it
const RISE := 0.88
const CUT := 4.5                    # the hollow corners, as the windows have them
const SIDE := 19.0                  # how far the two at the sides stand from the one in the middle
const MEN := [1500, 12000]          # from this many on: a second man, a third

static var _shape := {}             # "w|h|cut" -> [outline, closed outline]

static func men_of(n: int) -> int: return 1 if n < MEN[0] else (2 if n < MEN[1] else 3)

static func _cut(w: float, h: float, cut: float) -> Array:
	var key := "%d|%d|%d" % [int(w * 4.0), int(h * 4.0), int(cut * 4.0)]
	var got: Variant = _shape.get(key)
	if got != null: return got
	if _shape.size() > 600: _shape.clear()
	var p := PackedVector2Array(); var c := [Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5), Vector2(w * 0.5, h * 0.5), Vector2(-w * 0.5, h * 0.5)]
	for q in 4:
		for i in 5: p.append((c[q] as Vector2) + Vector2.from_angle(PI * 0.5 * float(q + 1) - PI * 0.5 * float(i) / 4.0) * cut)
	var closed := p.duplicate(); closed.append(p[0])
	_shape[key] = [p, closed]
	return _shape[key]

## the number as wide as it can get while it rolls: every figure takes the room of a 0, so the plaque does not tremble
static func num_w(f: Font, txt: String, fs: int) -> float:
	var z := ""
	for i in txt.length(): z += "0" if txt[i] >= "0" and txt[i] <= "9" else txt[i]
	return f.get_string_size(z, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

static func width(f: Font, txt: String, fs: int, flag: bool, signs: int, k: float) -> float:
	return ((FLAG_W + 3.0 if flag else 3.0) + 7.0 + 9.0 + (12.0 * float(signs) + 2.0 if signs > 0 else 0.0)) * k + num_w(f, txt, fs)

## the plaque alone, centred on the origin: its shade, the metal rim, the dark face
static func plate(ci: CanvasItem, w: float, h: float, rim: Color, al: float, k: float, lit: float = 0.0) -> void:
	var rid := ci.get_canvas_item()
	var out: Array = _cut(w, h, CUT * k); var inn: Array = _cut(w - 4.6 * k, h - 4.6 * k, CUT * k)
	var night: Color = TBTokens.P_NIGHT
	ci.draw_set_transform(_at + Vector2(0.0, 2.5 * k * _z), 0.0, Vector2(_z, _z))
	TBBz.poly(rid, _cut(w + 3.0 * k, h + 2.0 * k, CUT * k)[0], Color(night, 0.42 * al))
	ci.draw_set_transform(_at, 0.0, Vector2(_z, _z))
	var hi: Color = rim.lerp(TBTokens.P_BONE, 0.38 + 0.3 * lit); var lo: Color = rim.darkened(0.42)
	TBBz.poly_g(rid, out[0], TBBz.vgrad(out[0], -h * 0.5, h, Color(hi, al), Color(lo, al)))
	ci.draw_polyline(_cut(w + 1.4 * k, h + 1.4 * k, CUT * k)[1], Color(night, 0.85 * al), 1.3 * k, true)
	ci.draw_polyline(inn[1], Color(night, 0.55 * al), 1.0, true)
	TBBz.poly_g(rid, inn[0], TBBz.vgrad(inn[0], -h * 0.5, h, Color(TBTokens.P_HOVER.lerp(TBTokens.P_RAISED, 0.5 - 0.5 * lit), al), Color(night, al)))

static var _at := Vector2.ZERO                # where the mark being drawn stands, and its scale
static var _z := 1.0
static func stand(ci: CanvasItem, at: Vector2 = Vector2.ZERO, z: float = 1.0) -> void:
	_at = at; _z = z; ci.draw_set_transform(at, 0.0, Vector2(z, z))

## the whole mark, its plaque centred on `at`. d: {txt, fs, w (the plaque), flag, rim, al, k, signs: [[glyph, colour]], cap, lit, men, column, coat, up (0..1: how far the men have risen), pop}
static func draw(ci: CanvasItem, f: Font, at: Vector2, d: Dictionary) -> void:
	var k: float = d["k"]; var al: float = d["al"]; var w: float = d["w"]; var h: float = H * k
	var pop: float = float(d.get("pop", 1.0))
	stand(ci, at, pop)
	if int(d.get("men", 0)) > 0: _men(ci, int(d["men"]), int(d["column"]), d["coat"], float(d.get("up", 1.0)), al, k, h, int(d.get("tank", -1)))
	plate(ci, w, h, d["rim"], al, k, float(d.get("lit", 0.0)))
	var x: float = -w * 0.5
	if d.get("flag") != null:
		var fr := Rect2(x + 3.8 * k, -h * 0.5 + 3.8 * k, FLAG_W * k, h - 7.6 * k)
		ci.draw_texture_rect(d["flag"], fr, false, Color(1, 1, 1, al))
		var shade := Color(TBTokens.P_NIGHT, 0.0); var deep := Color(TBTokens.P_NIGHT, 0.55 * al)                        # the cloth turns away at its ends
		ci.draw_polygon(PackedVector2Array([fr.position, fr.position + Vector2(fr.size.x, 0), fr.end, fr.position + Vector2(0, fr.size.y)]), PackedColorArray([Color(1, 1, 1, 0.16 * al), shade, Color(deep, 0.34 * al), shade]))
		ci.draw_rect(fr, deep, false, 1.0)
		x += (FLAG_W + 3.4) * k
	else: x += 3.0 * k
	var fs: int = d["fs"]; var txt: String = d["txt"]; var signs: Array = d.get("signs", [])
	var right: float = w * 0.5 - (12.0 * float(signs.size()) + 4.0 if signs.size() > 0 else 0.0) * k
	var ink: Rect2 = TBKit.ink_box(f, fs, txt)
	var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pen := Vector2((x + right - tw) * 0.5 - (0.0 if signs.is_empty() else -1.5 * k), -(ink.position.y + ink.size.y * 0.5))           # the figures stand in the middle of what the flag and the signs leave
	ci.draw_string_outline(f, pen + Vector2(0, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(TBTokens.P_NIGHT, 0.7 * al))
	ci.draw_string(f, pen, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(d.get("ink", TBTokens.P_BONE), al))
	for i in signs.size():
		var c := Vector2(right + (6.0 + 12.0 * float(i) - 1.0) * k, 0.0); var sg: Array = signs[i]
		if String(sg[0]) == "star": star(ci, c + Vector2(0, 0.4 * k), 5.0 * k, Color(sg[1], al))
		else: TBGlyph.draw(ci, String(sg[0]), c, 11.0 * k, Color(sg[1], al), 1.5)
	var st: int = int(d.get("stars", 0))                                                                                    # a general: his stars under the plaque
	for i in st: star(ci, Vector2((float(i) - float(st - 1) * 0.5) * 9.5 * k, h * 0.5 + 5.5 * k), 4.6 * k, Color(TBTokens.P_BRASS_HI, al), true)
	stand(ci)

static var _star := PackedVector2Array()
static func star(ci: CanvasItem, c: Vector2, r: float, col: Color, cased: bool = false) -> void:
	if _star.is_empty():
		for i in 10: _star.append(Vector2(sin(i * PI / 5.0), -cos(i * PI / 5.0)) * (1.0 if i % 2 == 0 else 0.44))
	var p := PackedVector2Array(); p.resize(10)
	if cased:
		for i in 10: p[i] = c + _star[i] * (r + 1.9)
		ci.draw_colored_polygon(p, Color(TBTokens.P_NIGHT, 0.85 * col.a))
	for i in 10: p[i] = c + _star[i] * r
	ci.draw_colored_polygon(p, col)

## the shade under their feet: darkest in the middle, gone at the edge
static func _shadow(rid: RID, c: Vector2, r: Vector2, al: float) -> void:
	var v := PackedVector2Array([c]); var cs := PackedColorArray([Color(TBTokens.P_NIGHT, al)]); var ix := PackedInt32Array()
	for i in 20:
		v.append(c + Vector2.from_angle(TAU * float(i) / 20.0) * r); cs.append(Color(TBTokens.P_NIGHT, 0.0)); ix.append_array(PackedInt32Array([0, 1 + i, 1 + (i + 1) % 20]))
	RenderingServer.canvas_item_add_triangle_array(rid, ix, v, cs)

## the men: one in front, a second and a third at his sides a step behind. They come up from behind the plaque one after another
static func _men(ci: CanvasItem, n: int, column: int, coat: Color, up: float, al: float, k: float, h: float, tank: int = -1) -> void:
	if TBScenes.men() == null: return
	var slots: Array = [[0.0, 1.0]] if n == 1 else ([[13.0, 0.90], [-8.0, 1.0]] if n == 2 else [[-SIDE - 2.0, 0.88], [SIDE + 2.0, 0.88], [0.0, 1.0]])
	if n == 2 and tank >= 0: slots = [[-8.0, 0.90], [13.0, 1.0]]
	var foot: float = -h * 0.5 + 2.5 * k
	_shadow(ci.get_canvas_item(), Vector2(0.0, foot - 1.0 * k), Vector2((13.0 + 10.0 * float(n)) * k, 5.5 * k), 0.5 * al * up)
	for i in slots.size():
		var s: Array = slots[i]; var back: bool = float(s[1]) < 1.0
		var u: float = clampf(up * 1.5 - (0.5 * float(slots.size() - 1 - i) / maxf(1.0, float(slots.size() - 1)) if slots.size() > 1 else 0.0), 0.0, 1.0); u = 1.0 - pow(1.0 - u, 3.0)
		if u <= 0.01: continue
		var fh: float = FIG * k * float(s[1]); var rise: float = (1.0 - u) * 16.0 * k
		var r := Rect2(float(s[0]) * k - fh * 0.375, foot - fh - (1.5 * k if back else 0.0) + rise, fh * 0.75, fh)
		var tone: Color = Color(0.88, 0.88, 0.92) if back else Color.WHITE
		if back and i == 0 and tank >= 0:                                                                                    # an armoured age: a tank for the man on the left, as wide as two
			var tw: float = fh * 1.02; var tr := Rect2(float(s[0]) * k - tw * 0.62, foot - tw * 4.0 / 3.0 + rise, tw, tw * 4.0 / 3.0); TBScenes.draw_man(ci, tr, tank, coat, Color(tone, al * u)); continue
		TBScenes.draw_man(ci, r, column, coat, Color(tone, al * u))
