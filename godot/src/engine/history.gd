## The campaign's territorial history: who owned (and who held) every province at the end of every turn, kept as differences, so the whole story can be replayed on the map.
## Pure function of the state, like TBStats: a multiplayer client records it itself after each delta. A record is a few numbers per turn; a 300 turn game is some tens of KB.
class_name TBHistory
extends RefCounted

const MAX_TURNS := 2000
const OCC := 65536                       # a cell is owner + occupier * OCC

static func cell(g: TBGame, p: int) -> int: return g.owner[p] + g.occupier[p] * OCC

## the state every later difference counts from: called when a game is made, and for a save from before the history existed (its story starts at the load)
static func begin(g: TBGame) -> void:
	g.hist = []
	g.hist_base.resize(g.P); g.hist_last.resize(g.P)
	for p in g.P:
		var c := cell(g, p)
		g.hist_base[p] = c; g.hist_last[p] = c
	g.hist_t0 = g.turn; g.hist_y0 = g.year

static func record(g: TBGame) -> void:
	if g.hist_last.size() != g.P: begin(g); return
	if g.hist.size() >= MAX_TURNS or g.turn <= g.hist_t0: return
	if not g.hist.is_empty() and int(g.hist[g.hist.size() - 1]["t"]) >= g.turn: return
	var d := PackedInt32Array()
	for p in g.P:
		var c := cell(g, p)
		if c != g.hist_last[p]:
			d.append(p); d.append(c)
			g.hist_last[p] = c
	g.hist.append({"t": g.turn, "y": g.year, "d": d})

## a loaded history the replay can trust: every record well formed and in range; anything else and the story starts again at this turn
static func check(g: TBGame) -> void:
	var ok: bool = g.hist_base.size() == g.P and g.hist_last.size() == g.P and g.hist.size() <= MAX_TURNS
	if ok:
		for c in g.hist_base: if not _cell_ok(g, c): ok = false; break
	if ok:
		for r in g.hist:
			if not (r is Dictionary) or not (r.get("t") is int) or not (r.get("y") is int) or not (r.get("d") is PackedInt32Array) or (r["d"] as PackedInt32Array).size() % 2 != 0: ok = false; break
			var d: PackedInt32Array = r["d"]
			for i in range(0, d.size(), 2):
				if d[i] < 0 or d[i] >= g.P or not _cell_ok(g, d[i + 1]): ok = false; break
			if not ok: break
	if not ok: begin(g)

static func _cell_ok(g: TBGame, c: int) -> bool: return c >= 0 and c % OCC < g.N1 and c / OCC < g.N1

## every turn of the story, ready to show: {t: [turn], y: [year], s: [PackedInt32Array of cells], n: [PackedInt32Array: provinces held per nation]}
static func frames(g: TBGame) -> Dictionary:
	var ts := PackedInt32Array([g.hist_t0]); var ys := PackedInt32Array([g.hist_y0])
	var cur: PackedInt32Array = g.hist_base.duplicate()
	var cnt := PackedInt32Array(); cnt.resize(g.N1)
	for c in cur: cnt[c % OCC] += 1
	var states: Array = [cur.duplicate()]; var counts: Array = [cnt.duplicate()]
	for r in g.hist:
		var d: PackedInt32Array = r["d"]
		for i in range(0, d.size(), 2):
			cnt[cur[d[i]] % OCC] -= 1
			cur[d[i]] = d[i + 1]
			cnt[d[i + 1] % OCC] += 1
		ts.append(int(r["t"])); ys.append(int(r["y"]))
		states.append(cur.duplicate()); counts.append(cnt.duplicate())
	return {"t": ts, "y": ys, "s": states, "n": counts}

## what the nations were called at `turn`: today's names with every later proclamation taken back
static func names_at(g: TBGame, turn: int) -> PackedStringArray:
	var out: PackedStringArray = g.nat_name.duplicate()
	for i in range(g.log.size() - 1, -1, -1):
		var e: Dictionary = g.log[i]
		if int(e.get("turn", 0)) <= turn: break
		if String(e.get("kind", "")) == "formed" and int(e.get("a", 0)) > 0 and int(e["a"]) < g.N1 and String(e.get("name", "")) != "": out[int(e["a"])] = String(e["name"])
	return out
