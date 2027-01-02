## The wonders of the world: what each is, where and when it stood, and who holds it. They change nothing in the rules: they stand on the map (src/render/map_wonders.gd), and whoever gathers them finds out
## that somebody has been counting (the hidden task, TBGlory). Years: from = finished, to = lost (9999 = it still stands). Names and stories: wd_<id>, wd_<id>_d.
class_name TBWonders
extends RefCounted

const STANDS := 9999
## id, longitude, latitude, from, to. The order is the order of the pictures in data/wonders.pic (tools/forge3d/wonders.py)
static var LIST: Array = [
	["giza", 31.13, 29.98, -2560, STANDS], ["stonehenge", -1.83, 51.18, -2500, STANDS], ["gardens", 44.42, 32.54, -600, 100], ["zeus", 21.63, 37.64, -435, 425], ["parthenon", 23.73, 37.97, -432, STANDS], ["mausoleum", 27.42, 37.04, -350, 1400],
	["artemis", 27.36, 37.95, -323, 401], ["colossus", 28.23, 36.45, -280, 653], ["pharos", 29.89, 31.21, -280, 1323], ["sanchi", 77.74, 23.48, -250, STANDS], ["greatwall", 116.57, 40.43, -220, STANDS], ["petra", 35.45, 30.32, 10, STANDS],
	["colosseum", 12.49, 41.89, 80, STANDS], ["teotihuacan", -98.84, 19.69, 200, STANDS], ["sophia", 28.98, 41.01, 537, STANDS], ["borobudur", 110.20, -7.61, 825, STANDS], ["chichen", -88.57, 20.68, 1000, STANDS], ["angkor", 103.87, 13.41, 1150, STANDS],
	["lalibela", 39.04, 12.03, 1220, STANDS], ["notredame", 2.35, 48.85, 1250, STANDS], ["djenne", -4.56, 13.91, 1300, STANDS], ["zimbabwe", 30.93, -20.27, 1300, STANDS], ["pisa", 10.40, 43.72, 1372, STANDS], ["forbidden", 116.39, 39.92, 1420, STANDS],
	["registan", 66.98, 39.65, 1420, STANDS], ["machu", -72.55, -13.16, 1450, STANDS], ["basil", 37.62, 55.75, 1561, STANDS], ["himeji", 134.69, 34.84, 1609, STANDS], ["taj", 78.04, 27.17, 1653, STANDS], ["potala", 91.12, 29.66, 1694, STANDS],
	["liberty", -74.04, 40.69, 1886, STANDS], ["eiffel", 2.29, 48.86, 1889, STANDS], ["redeemer", -43.21, -22.95, 1931, STANDS], ["goldengate", -122.48, 37.82, 1937, STANDS], ["opera", 151.21, -33.86, 1973, STANDS], ["burj", 55.27, 25.20, 2010, STANDS],
]
## what the hidden task asks for, step by step: so many wonders; the last step is every one that stands (0)
static var STEPS: Array = [3, 7, 0]
static var RENOWN: Array = [20, 40, 120]

static var _at: PackedInt32Array = PackedInt32Array()          # wonder -> its province
static var _for := 0                                            # the map they were found on

static func count() -> int: return LIST.size()
static func index_of(id: String) -> int:
	for i in LIST.size(): if LIST[i][0] == id: return i
	return -1
static func id_of(i: int) -> String: return String(LIST[i][0])
static func stands(i: int, year: int) -> bool: return year >= int(LIST[i][3]) and year < int(LIST[i][4])

static func _raster(w: TBWorld, x: int, y: int) -> int:
	var i := (clampi(y, 0, w.H - 1) * w.W + posmod(x, w.W)) * 2
	return (w.ids[i] | (w.ids[i + 1] << 8)) - 1

## the province each stands in: the one under its place, or the nearest one when that is water at the map's scale
static func places(w: TBWorld) -> PackedInt32Array:
	if _for == w.get_instance_id() and _at.size() == LIST.size(): return _at
	var out := PackedInt32Array(); out.resize(LIST.size())
	for i in LIST.size():
		var x := int((float(LIST[i][1]) / 360.0 + 0.5) * w.W); var y := int((0.5 - float(LIST[i][2]) / 180.0) * w.H)
		var best := _raster(w, x, y); var bd := 1 << 30
		if best < 0:
			for dy in range(-14, 15):
				for dx in range(-14, 15):
					var q := _raster(w, x + dx, y + dy); var d := dx * dx + dy * dy
					if q >= 0 and d < bd: bd = d; best = q
		out[i] = best
	_at = out; _for = w.get_instance_id()
	return _at

static func standing(year: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in LIST.size(): if stands(i, year): out.append(i)
	return out

## the wonders that stand in a province
static func of(g: TBGame, p: int) -> PackedInt32Array:
	var at := places(g.world); var out := PackedInt32Array()
	for i in LIST.size(): if at[i] == p and stands(i, g.year): out.append(i)
	return out

## whose it is: the owner of its land, unless an enemy's army stands there (0 = nobody's)
static func holder(g: TBGame, i: int) -> int:
	var p: int = places(g.world)[i]
	if p < 0: return 0
	return g.owner[p] if g.occupier[p] == 0 else 0

## does nation n hold it: its own land, or the land of a vassal
static func is_held(g: TBGame, n: int, i: int) -> bool:
	var o := holder(g, i)
	return o > 0 and (o == n or g.overlord[o] == n)

static func held(g: TBGame, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in standing(g.year): if is_held(g, n, i): out.append(i)
	return out

## a wonder that is finished, or lost, in the year that has just begun is told to everybody
static func years(g: TBGame) -> void:
	if g.month_idx >= 6: return
	for i in LIST.size():
		var up: bool = int(LIST[i][3]) == g.year
		if up or int(LIST[i][4]) == g.year: g.log.append({"turn": g.turn, "kind": "raised" if up else "fallen", "a": holder(g, i), "id": id_of(i)})

# ---------------------------------------------------------------- the hidden task
## nobody is told of it until the first step is done: three wonders, more than the nation began with
static func known(e: Dictionary) -> bool: return int(e.get("wk", 0)) > 0

## what a step asks for this year
static func need(step: int, year: int) -> int:
	var all := standing(year).size()
	return all if int(STEPS[step]) == 0 else mini(int(STEPS[step]), all)

## at the end of a turn: the next step is done. One step a turn, each told by its own entry {k: step, have, r}
static func tick(g: TBGame, n: int, e: Dictionary) -> void:
	var k := int(e.get("wk", 0))
	if k >= STEPS.size(): return
	var have := held(g, n).size()
	if have <= int(e.get("w0", 0)) or have < need(k, g.year): return
	e["wk"] = k + 1
	TBGlory.add_renown(e, int(RENOWN[k]))
	g.log.append({"turn": g.turn, "kind": "wonder", "a": n, "k": k + 1, "have": have, "r": int(RENOWN[k])})
