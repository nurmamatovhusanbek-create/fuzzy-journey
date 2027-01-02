## A loaded game the engine can run. TBSave refuses a file with the wrong fields; here every value inside the fields is looked at: an index past its table, an entry of a list that lacks its
## parts or names a country that does not exist, a count that disagrees with what it counts. What can be put right is put right (the entry dropped, the value set to none), so a damaged or
## hand-edited save opens and plays on instead of failing three turns later. Derived numbers are counted again rather than believed.
class_name TBSaveCheck
extends RefCounted

const D = preload("res://src/engine/data.gd")
const FAR := 1000000                     # no turn or year lies beyond it
static var NATIONS: Array = ["core", "aim_t", "claim", "reb_from"]                                        # fields that hold a nation (0 = none)
static var COUNTS: Array = ["army", "pop", "levy", "lost_turn", "war_turns", "siege", "unrest", "works", "gen", "stage"]       # never below nought
static var PERCENT: Array = ["budget", "stab", "happy", "defense", "tribute", "grudge"]
static var FLAGS: Array = ["alive", "human", "cap_lost", "capital", "discoverable", "trade", "inst_seen"]
## the parts an entry of a list must have: key -> i any whole number, n a living id of a nation, p a province, q a province or -1, s a word, l an array of numbers
static var SHAPE: Dictionary = {"pending": {"uid": "i", "n": "n", "kind": "s", "id": "s", "count": "i"}, "asks": {"n": "n", "t": "n", "kind": "s", "op": "s", "p": "q", "turn": "i"},
	"marches": {"n": "n", "at": "p", "to": "p", "k": "i"}, "stats": {"t": "i", "y": "i", "n": "l", "p": "l", "a": "l", "g": "l", "k": "l"}, "log": {"turn": "i", "kind": "s"}}

## top index of a byte field that points into a table
static func _tops() -> Dictionary:
	return {"era": D.ERAS.size() - 1, "regime": D.REGIMES.size() - 1, "personality": D.PERSONALITIES.size() - 1, "doctrine": TBDoctrine.IDS.size() - 1, "rel": D.REL_MARRIAGE, "dev": D.DEV_INCOME.size() - 1, "econ": 5,
		"terrain": D.TERRAIN_ID.size() - 1, "building": D.BUILDINGS.size(), "b_building": D.BUILDINGS.size(), "b_level": 5, "b_lv": 5, "proj_kind": TBInvest.PROJECTS.size(), "path_cur": TBPath.NODES.size(), "r_trait": TBRulers.TRAITS.size() - 1,
		"est_priv": TBEstates.PRIV_MAX, "aim_kind": TBAims.IDS.size() - 1}

static func _num(x: Variant) -> bool: return x is int or (x is float and is_finite(x))

static func _part_ok(g: TBGame, x: Variant, t: String) -> bool:
	match t:
		"s": return x is String
		"l": return typeof(x) == TYPE_PACKED_INT32_ARRAY or typeof(x) == TYPE_PACKED_FLOAT32_ARRAY
	if not _num(x): return false
	var v: int = int(x)
	match t:
		"n": return v > 0 and v < g.N1
		"p": return v >= 0 and v < g.P
		"q": return v >= -1 and v < g.P
	return absf(float(x)) <= 4.0e9

static func _entry_ok(g: TBGame, e: Variant, shape: Dictionary) -> bool:
	if not (e is Dictionary): return false
	for k in shape: if not e.has(k) or not _part_ok(g, e[k], shape[k]): return false
	for k in ["a", "b", "t", "from"]:                                            # parts an entry may have: a country must be one
		if shape.has(k) or not e.has(k): continue
		if not _num(e[k]) or int(e[k]) < 0 or int(e[k]) >= g.N1: return false
	return not e.has("p") or shape.has("p") or _part_ok(g, e["p"], "q")

static func _pending_ok(g: TBGame, e: Dictionary) -> bool:
	if int(e["count"]) < 1 or int(e["count"]) > 8: return false
	match String(e["kind"]):
		"prop":
			if int(e.get("from", 0)) <= 0: return false
			if e.has("until") and not _num(e["until"]): return false
			if e.has("e") and not _part_ok(g, e["e"], "n"): return false
			if String(e["id"]) == "call" and not e.has("e") or String(e["id"]) == "ultimatum" and not _part_ok(g, e.get("p"), "p"): return false
			return not e.has("deal") or (e["deal"] is Dictionary and not TBCommands.normalize(g, e["deal"], false).is_empty())
		"rand", "sched": return TBEvents.known(g, e)
	return false

static func _dict_num(d: Dictionary) -> void:
	for k in d.keys(): if not _num(d[k]) and not (d[k] is bool): d.erase(k)

static func repair(g: TBGame) -> void:
	# ---- tables and ranges
	TBLineage.ensure()
	var tops := _tops()
	for f in tops: _cap(g, f, int(tops[f]), 0)
	for f in PERCENT: _cap(g, f, 100, 100)
	for f in FLAGS: _cap(g, f, 1, 1)
	for f in NATIONS:
		var a = g.get(f)
		for i in a.size(): if a[i] < 0 or a[i] >= g.N1: a[i] = 0
		g.set(f, a)
	for f in COUNTS:
		var c = g.get(f)
		for i in c.size(): if c[i] < 0 or c[i] > 2000000000: c[i] = clampi(c[i], 0, 2000000000)
		g.set(f, c)
	for i in g.stage.size(): if g.stage[i] > TBLineage.STAGES.size() and not TBLineage.STAGES.is_empty(): g.stage[i] = 0
	for i in g.gen.size(): if g.gen[i] != 0 and ((g.gen[i] & 15) < 1 or (g.gen[i] & 15) > 5): g.gen[i] = 0
	for i in g.combat_bonus.size(): if not is_finite(g.combat_bonus[i]) or absf(g.combat_bonus[i]) > 5.0: g.combat_bonus[i] = 0.0
	for i in g.est_loy.size(): g.est_loy[i] = clampf(g.est_loy[i], 0.0, 100.0) if is_finite(g.est_loy[i]) else 50.0
	for r in [["tech_level", 30.0], ["infamy", 100.0], ["exh", 100.0], ["liberty", 100.0], ["intel", 100.0], ["morale", 200.0], ["inv_e", 1.0], ["inv_d", 1.0]]:
		var v = g.get(r[0])
		for i in v.size(): v[i] = clampf(v[i], 0.0, float(r[1]))
		g.set(r[0], v)
	g.winner = g.winner if g.winner >= 0 and g.winner < g.N1 else 0
	g.aggr_level = clampi(g.aggr_level, 0, D.AGGRESSION.size() - 1); g.scale = clampi(g.scale, 1, 1000); g.month_idx = clampi(g.month_idx, 0, 11); g.year = clampi(g.year, -FAR, FAR)
	for f in ["pk", "infl", "world_y", "econ_goal", "tech_top", "tech_second", "tech_avg", "tech_start_top"]: if not is_finite(g.get(f)) or absf(g.get(f)) > TBSave.MAX_COIN * 10.0: g.set(f, 1.0 if f == "pk" else 0.0)
	if g.pk <= 0.0: g.pk = 1.0
	# ---- lists: an entry without its parts is dropped
	for f in SHAPE: g.set(f, (g.get(f) as Array).filter(func(e): return _entry_ok(g, e, SHAPE[f])))
	g.pending = g.pending.filter(func(e): return _pending_ok(g, e))
	g.asks = g.asks.filter(func(e): return String(e["kind"]) in TBAsks.KINDS)
	for e in g.asks: e["paid"] = clampf(float(e["paid"]), 0.0, 20.0) if _num(e.get("paid")) else 0.0           # what comes back when a matter lapses: never more than any request costs
	for e in g.marches: if e.has("plan") and not _num(e["plan"]): e.erase("plan")
	g.stats = g.stats.filter(func(e): return ["p", "a", "g", "k"].all(func(k): return e[k].size() == e["n"].size()))
	for d in [g.nap_expiry, g.ev_fired, g.ev_last, g.vic_hold]: _dict_num(d)
	for k in g.nap_expiry.keys(): if not (k is int) or k < 0 or k >= g.N1 * g.N1: g.nap_expiry.erase(k)
	TBGlory.repair(g)
	# ---- what is counted is counted again
	for a in range(1, g.N1):
		g.war_cnt[a] = 0; g.trade_cnt[a] = 0
	for a in range(1, g.N1):
		if g.overlord[a] == a: g.overlord[a] = 0
		g.rel[a * g.N1 + a] = D.REL_PEACE; g.trade[a * g.N1 + a] = 0
		for b in range(a + 1, g.N1):
			var i: int = a * g.N1 + b; var j: int = b * g.N1 + a
			if g.rel[i] != g.rel[j]: g.rel[j] = g.rel[i]
			if g.trade[i] != g.trade[j]: g.trade[i] = 0; g.trade[j] = 0
			if g.trade[i] != 0: g.trade_cnt[a] += 1; g.trade_cnt[b] += 1
			if g.rel[i] == D.REL_WAR and g.alive[a] != 0 and g.alive[b] != 0: g.war_cnt[a] += 1; g.war_cnt[b] += 1

static func _cap(g: TBGame, f: String, top: int, other: int) -> void:
	var a = g.get(f)
	for i in a.size(): if a[i] > top or a[i] < 0: a[i] = other
	g.set(f, a)
