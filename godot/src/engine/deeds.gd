## Goals, measured: one reader for every condition the game sets a player (the deeds of history in data/deeds.json and the ambitions of TBGlory). A condition is a short list, [kind, ...]; what it
## asks for and how far along a nation is come out as numbers, so the rules, the tracker on the map and the checklist in a window all read the same thing. Pure engine: it changes nothing.
##   hold place share | own [provinces] | city place N | bld type N | kill tag | beat nation | form stage | gov regime | region i share | above nation
##   lands levels trade ally vassal gold(turns of output) peace rest(turns since) turn stab happy pop(times the start) techup(over the start) tech lead free cont steps(history tree) stars(of a general) host(men)
class_name TBDeeds
extends RefCounted

const D = preload("res://src/engine/data.gd")
static var PLACES: Dictionary = {}          # key -> {p: PackedInt32Array, n: [en, ru, uz]}
static var LIST: Array = []                 # {id, era, tags, g 1..3, y, i, c, n, h}
static var _by: Dictionary = {}
static var _kill: Dictionary = {}
static var _loaded := false

static var AFRICA: Array = ["DZA", "AGO", "BEN", "BWA", "BFA", "BDI", "CMR", "CPV", "CAF", "TCD", "COM", "COG", "COD", "CIV", "DJI", "EGY", "GNQ", "ERI", "SWZ", "ETH", "GAB", "GMB", "GHA", "GIN", "GNB", "KEN", "LSO", "LBR", "LBY", "MDG", "MWI", "MLI", "MRT", "MUS", "MAR", "MOZ", "NAM", "NER", "NGA", "RWA", "SAH", "STP", "SEN", "SYC", "SLE", "SOM", "SOL", "ZAF", "SDS", "SDN", "TZA", "TGO", "TUN", "UGA", "ZMB", "ZWE"]
static var AMERICAS: Array = ["ABW", "AIA", "ARG", "ATG", "BHS", "BLM", "BLZ", "BMU", "BOL", "BRA", "BRB", "CAN", "CHL", "COL", "CRI", "CUB", "CUW", "CYM", "DMA", "DOM", "ECU", "FLK", "GRD", "GRL", "GTM", "GUY", "HND", "HTI", "JAM", "KNA", "LCA", "MAF", "MEX", "MSR", "NIC", "PAN", "PER", "PRI", "PRY", "SLV", "SPM", "SUR", "SXM", "TCA", "TTO", "URY", "USA", "VCT", "VEN", "VGB", "VIR"]
static var OCEANIA: Array = ["AUS", "NZL", "PNG", "FJI", "SLB", "VUT", "NCL", "WSM", "TON", "KIR", "FSM", "MHL", "PLW", "NRU", "TUV", "COK", "PYF", "GUM", "MNP", "NIU", "WLF", "ASM"]
static var ASIA: Array = ["AFG", "ARE", "ARM", "AZE", "BGD", "BHR", "BRN", "BTN", "CHN", "CYP", "CYN", "GEO", "HKG", "IDN", "IND", "IRN", "IRQ", "ISR", "JOR", "JPN", "KAB", "KAS", "KAZ", "KGZ", "KHM", "KOR", "KWT", "LAO", "LBN", "LKA", "MAC", "MDV", "MMR", "MNG", "MYS", "NPL", "OMN", "PAK", "PHL", "PRK", "PSX", "QAT", "SAU", "SGP", "SYR", "THA", "TJK", "TKM", "TLS", "TUR", "TWN", "UZB", "VNM", "YEM"]
static var _cont := PackedByteArray()       # per province: 1 Europe 2 Asia 3 Africa 4 the Americas 5 Oceania
static var _cont_w: TBWorld

static func ensure() -> void:
	if _loaded: return
	_loaded = true
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/deeds.json"))
	if not (d is Dictionary): return
	for k in d["places"]:
		var ps := PackedInt32Array()
		for p in (d["places"][k]["p"] as Array): ps.append(int(p))
		PLACES[k] = {"p": ps, "n": d["places"][k]["n"]}
	LIST = d["deeds"]
	for i in LIST.size():
		_by[String(LIST[i]["id"])] = i
		LIST[i]["g"] = int(LIST[i]["g"]); LIST[i]["y"] = int(LIST[i]["y"])

static func index_of(id: String) -> int:
	ensure()
	return int(_by.get(id, -1))

static func deed(id: String) -> Dictionary:
	var i := index_of(id)
	return LIST[i] if i >= 0 else {}

## the deeds a nation can do: those of its age and its name when its player took it over, then those open to everyone
static func of(era: String, tag: String) -> Array:
	ensure()
	var own: Array = []; var all: Array = []
	for d in LIST:
		if String(d["era"]) != era: continue
		if (d["tags"] as Array).is_empty(): all.append(d)
		elif (d["tags"] as Array).has(tag): own.append(d)
	return own + all

# ---------------------------------------------------------------- measuring
static func continent(w: TBWorld, p: int) -> int:
	if _cont_w != w:
		_cont_w = w; _cont.resize(w.P)
		for q in w.P:
			var c: String = w.id[q].substr(0, 3).to_upper()
			_cont[q] = 3 if AFRICA.has(c) else (4 if AMERICAS.has(c) else (5 if OCEANIA.has(c) else (2 if ASIA.has(c) or (c == "RUS" and w.lon[q] > 60.0) else 1)))
	return _cont[p]

static func _owns(g: TBGame, n: int, ps: PackedInt32Array) -> int:
	var k := 0
	for p in ps: if g.owner[p] == n and g.occupier[p] == 0: k += 1
	return k

static func mean(g: TBGame, n: int, a: PackedByteArray) -> float:
	var own := g.owned(n); var s := 0
	for p in own: s += a[p]
	return float(s) / maxf(1.0, float(own.size()))

static func nation_of(g: TBGame, tag: String) -> int:
	for n in range(1, g.N1): if String(g.nat_code[n]) == tag: return n
	return 0

static func people(g: TBGame, n: int) -> float:
	var s := 0.0
	for p in g.owned(n): s += float(g.pop[p])
	return s

static func allies(g: TBGame, n: int) -> int:
	var k := 0
	for m in range(1, g.N1): if m != n and m != g.rebel and g.alive[m] != 0 and g.get_rel(n, m) == D.REL_ALLY: k += 1
	return k

static func vassals(g: TBGame, n: int) -> int:
	var k := 0
	for m in range(1, g.N1): if g.alive[m] != 0 and g.overlord[m] == n: k += 1
	return k

static func host(g: TBGame, n: int) -> int:
	var s := 0
	for p in g.owned(n): s += g.army[p]
	return s

## what a condition asks for: [have, need]; the same units in both. `e` is the player's record in TBGlory (where he started from)
static func cond(g: TBGame, n: int, c: Array, e: Dictionary) -> Array:
	var v: float = float(c[1]) if c.size() > 1 and (c[1] is int or c[1] is float) else 0.0
	match String(c[0]):
		"hold":
			var ps: PackedInt32Array = (PLACES.get(c[1], {}) as Dictionary).get("p", PackedInt32Array())
			return [float(_owns(g, n, ps)), ceilf(float(ps.size()) * float(c[2]) - 0.001)]
		"own": return [float(_owns(g, n, c[1])), float((c[1] as PackedInt32Array).size())]
		"city":
			var best := 0
			for p in (PLACES[c[1]]["p"] as PackedInt32Array): if g.owner[p] == n: best = maxi(best, g.b_levels(p))
			return [float(best), float(c[2])]
		"bld":
			var k := 0
			for p in g.owned(n): k += g.bl(p, int(c[1]))
			return [float(k), float(c[2])]
		"levels":
			var k2 := 0
			for p in g.owned(n): k2 += g.b_levels(p)
			return [float(k2), v]
		"kill":
			for m in range(1, g.N1):                                                # the country of that name when the game began: it may have taken another since
				if m != n and g.alive[m] != 0 and _was(g, m, String(c[1])): return [0.0, 1.0]
			return [1.0, 1.0]
		"beat":
			var t := int(v)
			return [1.0 if g.alive[t] == 0 or g.overlord[t] == n else 0.0, 1.0]
		"above": return [float(g.own_count(n)), float(g.own_count(int(v)) + 1)]
		"form":
			var at := TBLineage.current(g, n); var want := TBLineage.index_of(String(c[1]))
			var there: bool = at == want or (at >= 0 and want >= 0 and TBLineage.line_of(at) == TBLineage.line_of(want) and int(TBLineage.STAGES[at]["order"]) > int(TBLineage.STAGES[want]["order"]))
			if there: return [1.0, 1.0]
			return [clampf(0.9 * float(TBLineage.core_held(g, n, want)) / maxf(1.0, float(TBLineage.core_need(want))), 0.0, 0.9), 1.0]
		"gov": return [1.0 if g.regime[n] == int(v) else 0.0, 1.0]
		"region": return [roundf(TBRealms.share(g, n, int(v)) * 100.0), roundf(TBRealms.NEED * 100.0)]
		"lands": return [float(g.own_count(n)), v]
		"trade": return [float(g.trade_cnt[n]), v]
		"ally": return [float(allies(g, n)), v]
		"vassal": return [float(vassals(g, n)), v]
		"gold": return [floorf(g.gold[n]), ceilf(v * gold_unit(g, n))]
		"peace": return [float(e.get("peace", 0)), v]
		"rest": return [float(mini(int(e.get("peace", 0)), g.turn - int(c[2]))), v]
		"turn": return [float(g.year), float(g.start_year + int(ceilf(v / 2.0)))]
		"stab": return [floorf(mean(g, n, g.stab)), v]
		"happy": return [floorf(mean(g, n, g.happy)), v]
		"pop": return [people(g, n), ceilf(v * float(e.get("pop0", 1.0)))]
		"techup": return [snappedf(g.tech_level[n], 0.01), snappedf(minf(5.0, float(e.get("tech0", 0.0)) + step_up(e, v)), 0.01)]
		"tech": return [snappedf(g.tech_level[n], 0.01), v]
		"lead": return [snappedf(g.tech_level[n], 0.01), snappedf(g.tech_top, 0.01)]
		"free": return [0.0 if g.overlord[n] != 0 else 1.0, 1.0]
		"cont":
			var seen := 0
			for p in g.owned(n): seen |= 1 << continent(g.world, p)
			var k3 := 0
			for i in range(1, 6): k3 += (seen >> i) & 1
			return [float(k3), v]
		"steps": return [float(TBPath.count(g, n)), v]
		"stars":
			var s := 0
			for p in g.owned(n): if g.gen[p] != 0: s = maxi(s, TBGenerals.skill(g, p))
			return [float(s), v]
		"host": return [float(host(g, n)), v]
	return [0.0, 1.0]

## how much knowledge a goal asks of this country: the figure set, or what a country of its size can learn in LEARN turns of ordinary effort when that is less (never under one step)
const LEARN := 90.0
static func step_up(e: Dictionary, v: float) -> float: return clampf(floorf(LEARN / maxf(0.5, float(e.get("tps0", 1.0)))) * D.TECH_STEP, D.TECH_STEP, v)

static func _was(g: TBGame, m: int, tag: String) -> bool:
	if String(g.nat_code[m]) == tag: return true
	var si := TBLineage.current(g, m)
	return si >= 0 and (TBLineage.STAGES[si]["from"] as Array).has(tag)

## the gold a treasury goal is counted in: a turn of the country's own income, as its people made it when the game began or make it now, whichever is more
static func gold_unit(g: TBGame, n: int) -> float: return maxf(1.0, g.labour(n))

## everything about a list of conditions at once: {done, f (0..1, the mean of the parts), rows: [{c, have, need, ok, f}]}. `base` (optional): where each part stood when the goal was set, so that
## its bar starts empty
static func measure(g: TBGame, n: int, conds: Array, e: Dictionary, base: Array = []) -> Dictionary:
	ensure()
	var rows: Array = []; var all := true; var sum := 0.0
	for i in conds.size():
		var r := cond(g, n, conds[i], e)
		var have: float = r[0]; var need: float = r[1]
		var ok: bool = have >= need - 0.0001
		var b: float = minf(float(base[i]), need - 0.0001) if i < base.size() else (float(g.start_year) if String(conds[i][0]) == "turn" else 0.0)
		var f: float = 1.0 if ok else clampf((have - b) / maxf(0.0001, need - b), 0.0, 0.99)
		rows.append({"c": conds[i], "have": have, "need": need, "ok": ok, "f": f})
		all = all and ok; sum += f
	return {"done": all and not rows.is_empty(), "f": sum / maxf(1.0, float(rows.size())), "rows": rows}
