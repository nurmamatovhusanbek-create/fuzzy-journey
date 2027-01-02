## What a player plays for between one turn and the last: ambitions, renown and golden ages (docs/OBJECTIVES.md).
##   An AMBITION is a goal the ruler's council puts forward and the player chooses: three at a time, one steady, one bold, one glorious, drawn from how things stand. It has a date; missing it costs
##     nothing but the chance. The reward is known before the choice.
##   RENOWN is earned by ambitions and by what the chronicle would write down anyway (a region united, a new name taken, a capital stormed, a deed of history done).
##   A GOLDEN AGE comes when renown is high enough: ten turns of one blessing out of four, the player's choice. Each asks for more renown than the one before.
##   A DEED is something that really happened, set as a goal for the nation that did it (TBDeeds). Done, it is written into the player's record for good.
## Only players have a record: the AI pursues its aims by its own rules. Everything is decided at the end of a turn, so an Undo can never earn twice. Pure engine, no dice of the game are thrown.
class_name TBGlory
extends RefCounted

const D = preload("res://src/engine/data.gd")
const DEED_FROM := 4                                    # no deed is counted in the first turns: what a nation holds on the first day is not a deed
const AGE_NEED := 40                                    # renown of the first golden age ...
const AGE_MORE := 15                                    # ... and how much more each later one asks for
const AGE_TURNS := 10
const WAIT_LAPSE := 2                                   # turns until the council speaks again after a date was missed ...
const WAIT_DROP := 5                                    # ... and after an ambition was given up
static var AMB_RENOWN: Array = [0, 10, 18, 30]
static var AMB_TURNS: Array = [0, 20, 32, 44]
static var DEED_RENOWN: Array = [0, 15, 25, 40]
static var BOON: Dictionary = {"gold": [0, 60, 120, 220], "dp": [0, 4, 7, 12], "stab": [0, 4, 6, 9], "research": [0, 25, 50, 90]}       # in the units of TBEvents
static var BLESS: Array = ["arms", "trade", "learning", "order"]
static var KINDS: Array = ["take", "subdue", "regain", "grow", "region", "rival", "treasury", "trade", "ally", "vassal", "build", "learn", "stab", "happy", "steps", "form", "stars", "rest"]
static var ROAD: Dictionary = {"take": "war", "subdue": "war", "regain": "war", "grow": "war", "region": "war", "rival": "war", "stars": "war", "treasury": "wealth", "trade": "wealth", "build": "wealth", "ally": "court", "vassal": "court", "form": "court", "steps": "mind", "learn": "mind", "stab": "people", "happy": "people", "rest": "people"}
static var BOON_OF: Dictionary = {"war": "gold", "wealth": "gold", "court": "dp", "mind": "research", "people": "stab"}
## what the chronicle pays in renown
static var NEWS: Dictionary = {"realm": 10, "formed": 20, "inst_embraced": 5, "era": 8, "victory": 50}

static func of(g: TBGame, n: int) -> Dictionary: return g.glory.get(n, {})

## a player's record, opened when a human takes a nation
static func ensure(g: TBGame, n: int) -> Dictionary:
	if n <= 0 or n >= g.N1: return {}
	if not g.glory.has(n):
		g.glory[n] = {"tag": String(g.nat_code[n]), "t0": g.turn, "tech0": g.tech_level[n], "tps0": turns_per_step(g, n), "pop0": TBDeeds.people(g, n), "own0": g.own_count(n), "low": g.own_count(n), "hi": g.own_count(n), "top0": g.tech_top, "peace": 0, "cur": {}, "offers": [], "next": g.turn, "last": [],
			"won": 0, "missed": 0, "ren": 0, "spent": 0, "ages": 0, "gk": "", "gt": 0, "deeds": {}, "w0": TBWonders.held(g, n).size(), "wk": 0, "ln": g.log.size()}
		_offer(g, n, g.glory[n])
	return g.glory[n]

static func renown(g: TBGame, n: int) -> int: return int(of(g, n).get("ren", 0))
static func age_need(e: Dictionary) -> int: return AGE_NEED + AGE_MORE * int(e.get("ages", 0))
static func age_have(e: Dictionary) -> int: return int(e.get("ren", 0)) - int(e.get("spent", 0))
static func in_age(g: TBGame, n: int) -> bool: return g.human[n] != 0 and int(of(g, n).get("gt", 0)) > g.turn
static func age_ready(g: TBGame, n: int) -> bool:
	var e := of(g, n)
	return not e.is_empty() and not in_age(g, n) and age_have(e) >= age_need(e)

static func cur_measure(g: TBGame, n: int) -> Dictionary:
	var e := of(g, n)
	var a: Dictionary = e.get("cur", {})
	return {} if a.is_empty() else TBDeeds.measure(g, n, a["c"], e, a["b"])

# ---------------------------------------------------------------- commands
static func can_pick(g: TBGame, n: int, i: int) -> String:
	var e := of(g, n)
	if e.is_empty() or g.human[n] == 0: return "unknown"
	if not (e["cur"] as Dictionary).is_empty(): return "amb_busy"
	if i < 0 or i >= (e["offers"] as Array).size(): return "unknown"
	return ""

static func pick(g: TBGame, n: int, i: int) -> Dictionary:
	var why := can_pick(g, n, i)
	if why != "": return {"ok": false, "err": why}
	var e: Dictionary = g.glory[n]
	var a: Dictionary = (e["offers"][i] as Dictionary).duplicate(true)
	a["since"] = g.turn; a["until"] = g.turn + int(a["turns"]); a["b"] = []
	for c in a["c"]:
		if String(c[0]) == "rest": c[2] = g.turn
		a["b"].append(float(TBDeeds.cond(g, n, c, e)[0]))
	e["cur"] = a; e["offers"] = []
	_remember(e, String(a["k"]))
	return {"ok": true}

static func drop(g: TBGame, n: int) -> Dictionary:
	var e := of(g, n)
	if e.is_empty() or (e["cur"] as Dictionary).is_empty(): return {"ok": false, "err": "amb_none"}
	e["cur"] = {}; e["offers"] = []; e["next"] = g.turn + WAIT_DROP
	return {"ok": true}

static func can_bless(g: TBGame, n: int, id: String) -> String:
	if not BLESS.has(id): return "unknown"
	if of(g, n).is_empty() or g.human[n] == 0: return "unknown"
	if in_age(g, n): return "age_now"
	return "" if age_ready(g, n) else "age_renown"

static func bless(g: TBGame, n: int, id: String) -> Dictionary:
	var why := can_bless(g, n, id)
	if why != "": return {"ok": false, "err": why}
	var e: Dictionary = g.glory[n]
	e["spent"] = int(e["spent"]) + age_need(e); e["ages"] = int(e["ages"]) + 1
	e["gk"] = id; e["gt"] = g.turn + AGE_TURNS
	g.log.append({"turn": g.turn, "kind": "golden", "a": n, "id": id, "k": int(e["ages"])})
	return {"ok": true}

# ---------------------------------------------------------------- the blessing, read where income, levy, battle, research and order are worked out
static func _blessed(g: TBGame, n: int, id: String) -> bool:
	if g.human[n] == 0: return false
	var e: Dictionary = g.glory.get(n, {})
	return not e.is_empty() and int(e["gt"]) > g.turn and String(e["gk"]) == id

static func income_mul(g: TBGame, n: int) -> float: return 1.10 if _blessed(g, n, "trade") else 1.0
static func levy_mul(g: TBGame, n: int) -> float: return 1.15 if _blessed(g, n, "arms") else 1.0
static func combat_mul(g: TBGame, n: int) -> float: return 1.05 if _blessed(g, n, "arms") else 1.0
static func research_mul(g: TBGame, n: int) -> float: return 1.20 if _blessed(g, n, "learning") else 1.0
static func stab_add(g: TBGame, n: int) -> float: return 6.0 if _blessed(g, n, "order") else 0.0

# ---------------------------------------------------------------- one turn
static func tick(g: TBGame) -> void:
	if g.glory.is_empty() and g.humans().is_empty(): return
	for n in g.humans():
		if g.alive[n] == 0: continue
		var e := ensure(g, n)
		e["low"] = mini(int(e["low"]), g.own_count(n)); e["hi"] = maxi(int(e["hi"]), g.own_count(n))
		e["peace"] = int(e["peace"]) + 1 if g.war_cnt[n] == 0 else 0
		_news(g, n, e)
		_ambition(g, n, e)
		_deeds(g, n, e)
		TBWonders.tick(g, n, e)
		if int(e["gt"]) == g.turn and String(e["gk"]) != "": g.log.append({"turn": g.turn, "kind": "golden_end", "a": n, "id": String(e["gk"])})
	for n in g.humans(): if g.glory.has(n): g.glory[n]["ln"] = _count_now(g)

static func add_renown(e: Dictionary, k: int) -> void: e["ren"] = int(e["ren"]) + k

## entries of the log that carry this turn's date: the next reading starts after them (the log itself may be cut at its old end)
static func _count_now(g: TBGame) -> int:
	var k := 0; var i := g.log.size() - 1
	while i >= 0 and int(g.log[i].get("turn", 0)) >= g.turn: k += 1; i -= 1
	return k

static func _news(g: TBGame, n: int, e: Dictionary) -> void:
	var i := g.log.size() - 1
	while i >= 0 and int(g.log[i].get("turn", 0)) >= g.turn - 1: i -= 1
	i += 1 + int(e["ln"])
	while i < g.log.size():
		var l: Dictionary = g.log[i]; i += 1
		if int(l.get("a", 0)) != n: continue
		var k := String(l.get("kind", ""))
		if NEWS.has(k): add_renown(e, int(NEWS[k]))
		elif k == "path": add_renown(e, 3 + 3 * int(TBPath.NODES[int(l["i"])]["t"]))
		elif k == "peace" or k == "ceded": add_renown(e, mini(12, 3 * int(l.get("k", 0)))) if k == "ceded" else add_renown(e, 1)
		elif k == "general_up" and int(l.get("sk", 0)) >= 5: add_renown(e, 5)

static func _ambition(g: TBGame, n: int, e: Dictionary) -> void:
	var a: Dictionary = e["cur"]
	if not a.is_empty():
		var m := TBDeeds.measure(g, n, a["c"], e, a["b"])
		if bool(m["done"]):
			add_renown(e, int(a["r"])); e["won"] = int(e["won"]) + 1
			TBEvents.apply_effects(g, n, [_boon(a)])
			g.log.append({"turn": g.turn, "kind": "amb", "a": n, "ok": 1, "amb": _short(a), "r": int(a["r"])})
			e["cur"] = {}; e["offers"] = []; e["next"] = g.turn
		elif g.turn >= int(a["until"]) or _hopeless(g, n, a):
			g.log.append({"turn": g.turn, "kind": "amb", "a": n, "ok": 0, "amb": _short(a), "r": 0})
			e["missed"] = int(e["missed"]) + 1
			e["cur"] = {}; e["offers"] = []; e["next"] = g.turn + WAIT_LAPSE
	if (e["cur"] as Dictionary).is_empty() and g.turn >= int(e["next"]): _offer(g, n, e)

static func _boon(a: Dictionary) -> Dictionary: return {"op": String(a["boon"]), "d": float(a["bv"]), "scope": "all"}
static func _short(a: Dictionary) -> Dictionary: return {"k": a["k"], "g": a["g"], "x": a["x"], "c": a["c"]}

## a goal nothing can fulfil any more: the nation it was about is gone by another's hand, or has become a friend
static func _hopeless(g: TBGame, n: int, a: Dictionary) -> bool:
	if String(a["k"]) != "take": return false
	var t := int(a["x"])
	return t > 0 and (g.overlord[n] == t or g.get_rel(n, t) == D.REL_ALLY)

static func _deeds(g: TBGame, n: int, e: Dictionary) -> void:
	if g.turn - int(e["t0"]) < DEED_FROM: return
	for d in TBDeeds.of(g.era_id, String(e["tag"])):
		if (e["deeds"] as Dictionary).has(d["id"]): continue
		if not bool(TBDeeds.measure(g, n, d["c"], e)["done"]): continue
		e["deeds"][d["id"]] = g.turn
		add_renown(e, int(DEED_RENOWN[int(d["g"])]))
		g.log.append({"turn": g.turn, "kind": "deed", "a": n, "id": String(d["id"]), "r": int(DEED_RENOWN[int(d["g"])])})

# ---------------------------------------------------------------- what the council puts forward
static func _remember(e: Dictionary, k: String) -> void:
	e["last"].append(k)
	while (e["last"] as Array).size() > 4: (e["last"] as Array).remove_at(0)

static func _amb(k: String, gr: int, conds: Array, x: int = 0) -> Dictionary:
	var road := String(ROAD[k]); var b := String(BOON_OF[road])
	return {"k": k, "g": gr, "c": conds, "x": x, "turns": int(AMB_TURNS[gr]), "r": int(AMB_RENOWN[gr]), "boon": b, "bv": int(BOON[b][gr]), "b": []}

## three goals, one of each weight, on three different roads where that is possible; what was done lately waits its turn
static func _offer(g: TBGame, n: int, e: Dictionary) -> void:
	var rng := TBRng.new(hash([g.seed_value, g.turn, n, 41]) & 0x7fffffff)
	var out: Array = []; var roads: Array = []
	for gr in [1, 2, 3]:
		var pool := _pool(g, n, e, gr)
		var best := {}; var bs := -1.0e9
		for a in pool:
			if bool(TBDeeds.measure(g, n, a["c"], e)["done"]): continue
			var s: float = float(a.get("w", 1.0)) + rng.next() * 1.5
			if roads.has(ROAD[a["k"]]): s -= 3.0
			if (e["last"] as Array).has(a["k"]): s -= 1.5
			if not (e["last"] as Array).is_empty() and String(e["last"].back()) == String(a["k"]): s -= 2.0
			if out.any(func(o: Dictionary) -> bool: return o["k"] == a["k"]): s -= 6.0
			if s > bs: bs = s; best = a
		if best.is_empty(): continue
		best.erase("w"); out.append(best); roads.append(ROAD[best["k"]])
	e["offers"] = out

static func _ok_target(g: TBGame, n: int, t: int) -> bool:
	return t > 0 and t != n and t != g.rebel and g.alive[t] != 0 and g.human[t] == 0 and g.overlord[t] == 0 and g.overlord[n] != t and not String(g.nat_name[t]).ends_with("(UK)") and g.get_rel(n, t) in [D.REL_PEACE, D.REL_WAR]      # not somebody's dependency: that would be a war with its lord

## neighbours over land (or narrow sea) a player may look at: {nation: [their provinces on the border]}
static func _borders(g: TBGame, n: int) -> Dictionary:
	var out: Dictionary = {}
	for p in g.owned(n):
		for j in range(g.nb_off[p], g.nb_off[p + 1]):
			var q: int = g.nb[j]; var t: int = g.owner[q]
			if t == n or t == 0 or (g.nb_sea[j] != 0 and g.bl(p, D.B_PORT) == 0) or not _ok_target(g, n, t): continue
			if not out.has(t): out[t] = []
			if not (out[t] as Array).has(q): out[t].append(q)
	return out

static func _pool(g: TBGame, n: int, e: Dictionary, gr: int) -> Array:
	var out: Array = []
	var own := g.owned(n); var lands: int = own.size()
	if lands == 0: return out
	var war: bool = g.war_cnt[n] > 0
	var mine: float = maxf(1.0, float(TBDeeds.host(g, n)))
	var add := func(k: String, conds: Array, w: float, x: int = 0) -> void:
		var a := _amb(k, gr, conds, x); a["w"] = w; out.append(a)
	# ---- land
	var near := _borders(g, n)
	for t in near:
		var theirs: float = float(TBDeeds.host(g, t)); var tl: int = g.own_count(t)
		var hard: float = theirs / mine
		var ps: Array = near[t]
		ps.sort_custom(func(a: int, b: int) -> bool: return g.pop[a] > g.pop[b] if g.pop[a] != g.pop[b] else a < b)
		var want: int = [0, 1, 3, 6][gr]
		if ps.size() >= want and tl > want and hard < [0.0, 1.0, 1.6, 3.0][gr]:
			ps.resize(want)
			ps.sort()
			add.call("take", [["own", PackedInt32Array(ps)]], [0.0, 1.0, 2.0, 2.0][gr] + (1.0 if g.get_rel(n, t) == D.REL_WAR else 0.0) - absf(hard - [0.0, 0.4, 0.8, 1.2][gr]), t)
		if tl <= [0, 2, 8, 40][gr] and tl > [0, 0, 2, 8][gr] and hard < [0.0, 0.8, 1.2, 2.5][gr]: add.call("subdue", [["beat", t]], 1.8 + (0.8 if g.get_rel(n, t) == D.REL_WAR else 0.0) - 0.5 * hard, t)
	var lost := PackedInt32Array()
	for p in g.P: if g.core[p] == n and g.owner[p] != n and g.owner[p] != 0: lost.append(p)
	if lost.size() >= [0, 1, 3, 6][gr] and lost.size() <= [0, 2, 5, 400][gr]: add.call("regain", [["own", lost.slice(0, 24)]], 3.0)
	add.call("grow", [["lands", lands + maxi([0, 2, 5, 10][gr], int(ceilf(float(lands) * [0.0, 0.05, 0.12, 0.25][gr])))]], 0.4 if not near.is_empty() else 0.9)
	if gr >= 2:
		var bi := -1; var bsh := 0.0
		for i in TBRealms.count():
			if g.realm_done.size() == g.N1 * TBRealms.count() and g.realm_done[n * TBRealms.count() + i] != 0: continue
			var sh := TBRealms.share(g, n, i)
			if sh > bsh and sh < TBRealms.NEED and (sh >= 0.5) == (gr == 2) and sh >= 0.2: bsh = sh; bi = i
		if bi >= 0: add.call("region", [["region", bi]], 1.9, bi)
		var above := 0
		for t in range(1, g.N1):
			if not _ok_target(g, n, t) or g.own_count(t) <= lands: continue
			if above == 0 or g.own_count(t) < g.own_count(above): above = t
		if above > 0 and float(g.own_count(above)) <= float(lands) * [0.0, 0.0, 1.35, 2.5][gr] + 3.0: add.call("rival", [["above", above]], 0.9, above)
	# ---- wealth
	var gold_k: float = [0.0, 3.0, 6.0, 10.0][gr]
	if g.gold[n] < gold_k * 0.7 * TBDeeds.gold_unit(g, n): add.call("treasury", [["gold", gold_k]], 1.0)
	var tr: int = int(g.trade_cnt[n])
	if tr + gr <= 6: add.call("trade", [["trade", tr + gr]], 1.1 if tr == 0 else 0.7)
	var bt: int = [D.B_MARKET, D.B_LIBRARY, D.B_FARM, D.B_WORKSHOP, D.B_FORTRESS, D.B_PORT][hash([g.turn, n, gr]) % 6]
	var coast := false
	for p in own: if g.site_error(p, D.B_PORT) == "": coast = true; break
	if bt == D.B_PORT and not coast: bt = D.B_LIBRARY
	var have: int = int(TBDeeds.cond(g, n, ["bld", bt, 0], e)[0])
	var room: int = maxi(1, lands * 2 - 1)
	var more: int = mini(room, [0, 2, 4, 7][gr] + int(float(lands) * [0.0, 0.03, 0.07, 0.12][gr]))
	if more >= gr and (bt != D.B_PORT or more <= 6): add.call("build", [["bld", bt, have + more]], 1.1, bt)
	# ---- court
	var al := TBDeeds.allies(g, n)
	if gr <= 2 and al + gr <= 4: add.call("ally", [["ally", al + gr]], 1.0 if al == 0 else 0.4)
	var va := TBDeeds.vassals(g, n)
	if gr >= 2 and g.overlord[n] == 0: add.call("vassal", [["vassal", va + gr - 1]], 0.6)
	for si in TBLineage.options(g, n):
		var hd := TBLineage.core_held(g, n, si); var nd := maxi(1, TBLineage.core_need(si))
		var yrs: int = int(TBLineage.STAGES[si]["year"]) - g.year
		if yrs > int(AMB_TURNS[gr]) / 2 - 2: continue
		if (gr == 2 and float(hd) / float(nd) >= 0.8) or (gr == 3 and float(hd) / float(nd) >= 0.35): add.call("form", [["form", String(TBLineage.STAGES[si]["id"])]], 2.2, si)
	# ---- learning and people
	var lv: float = g.tech_level[n]
	var up: float = minf([0.0, 0.3, 0.6, 1.2][gr], floorf(float(AMB_TURNS[gr]) * 1.6 / turns_per_step(g, n)) * D.TECH_STEP)              # what the country could learn in that time if it put its mind to it
	if up >= 0.1 * gr - 0.001 and lv + up <= 5.0: add.call("learn", [["tech", snappedf(lv + up, 0.01)]], 1.2)
	var st := TBPath.count(g, n)
	if st + gr <= 12: add.call("steps", [["steps", st + gr]], [0.0, 0.9, 0.7, 0.0][gr])
	var sb: float = floorf(TBDeeds.mean(g, n, g.stab)); var hp: float = floorf(TBDeeds.mean(g, n, g.happy))
	var s_up: float = [0.0, 5.0, 9.0, 14.0][gr]
	if sb + s_up <= 88.0: add.call("stab", [["stab", int(sb + s_up)]], 1.0 + maxf(0.0, 60.0 - sb) * 0.05)
	if hp + s_up <= 80.0: add.call("happy", [["happy", int(hp + s_up)]], [0.0, 0.7, 0.6, 0.0][gr] + maxf(0.0, 55.0 - hp) * 0.05)
	if not war: add.call("rest", [["rest", [0, 12, 20, 32][gr], 0]], 0.6 if near.is_empty() else 0.3)
	var star: int = int(TBDeeds.cond(g, n, ["stars", 0], e)[0])
	if star < gr + 2: add.call("stars", [["stars", gr + 2]], 0.7 if war else 0.2)
	return out

## turns one step of knowledge takes at a tenth-of-income effort (TBEvents.research_unit): a country that pays more goes faster
static func turns_per_step(g: TBGame, n: int) -> float: return maxf(0.5, float(TBTurn.tech_need(g, g.tech_level[n])) / TBEvents.research_unit(g, n))

# ---------------------------------------------------------------- what other players may know; what a file or a server may say
static func public(e: Dictionary) -> Dictionary:
	var out := {}
	for k in e: out[k] = {} if k == "cur" else ([] if k in ["offers", "last"] else e[k])
	return out

static func view(g: TBGame, n: int) -> Dictionary:
	var out := {}
	for m in g.glory: out[m] = g.glory[m].duplicate(true) if int(m) == n else public(g.glory[m])
	return out

static func _num(x: Variant) -> bool: return x is int or (x is float and is_finite(x))

static func _cond_ok(g: TBGame, c: Variant) -> bool:
	if not (c is Array) or c.is_empty() or not (c[0] is String) or c.size() > 3: return false
	for i in range(1, c.size()):
		var v: Variant = c[i]
		if not (_num(v) and absf(float(v)) < 1.0e9) and not (v is String) and not (v is PackedInt32Array): return false
	match String(c[0]):
		"own":
			if c.size() != 2 or not (c[1] is PackedInt32Array) or c[1].is_empty(): return false
			for p in c[1]: if p < 0 or p >= g.P: return false
			return true
		"beat", "above": return c.size() == 2 and _num(c[1]) and int(c[1]) > 0 and int(c[1]) < g.N1
		"region": return c.size() == 2 and _num(c[1]) and int(c[1]) >= 0 and int(c[1]) < TBRealms.count()
		"bld": return c.size() == 3 and _num(c[1]) and int(c[1]) >= 1 and int(c[1]) <= D.BUILDINGS.size() and _num(c[2])
		"rest": return c.size() == 3 and _num(c[1]) and _num(c[2])
		"form": return c.size() == 2 and TBLineage.index_of(String(c[1])) >= 0
	return c.size() == 2 and _num(c[1]) and String(c[0]) in ["lands", "gold", "trade", "ally", "vassal", "tech", "steps", "stab", "happy", "stars"]

static func _amb_ok(g: TBGame, a: Variant, live: bool) -> bool:
	if not (a is Dictionary): return false
	for k in ["k", "boon"]: if not (a.get(k) is String): return false
	for k in ["g", "x", "turns", "r", "bv"] + (["since", "until"] if live else []): if not _num(a.get(k)): return false
	if not KINDS.has(a["k"]) or not BOON.has(a["boon"]) or int(a["g"]) < 1 or int(a["g"]) > 3 or not (a.get("c") is Array) or a["c"].is_empty() or not (a.get("b") is Array): return false
	if int(a["r"]) < 0 or int(a["r"]) > 100 or int(a["bv"]) < 0 or int(a["bv"]) > 1000 or int(a["turns"]) < 1 or int(a["turns"]) > 400: return false
	if a["k"] in ["take", "subdue", "rival"] and (int(a["x"]) < 1 or int(a["x"]) >= g.N1): return false
	if live and a["b"].size() != a["c"].size(): return false
	for v in a["b"]: if not _num(v): return false
	return a["c"].all(func(c: Variant) -> bool: return _cond_ok(g, c))

## a record is kept only when every part of it is what the rules would write; a part that is not is put back to its empty value, a record that makes no sense is opened anew
static func repair(g: TBGame) -> void:
	TBDeeds.ensure()
	for n in g.glory.keys():
		var e: Variant = g.glory[n]
		if not (n is int) or n < 1 or n >= g.N1 or not (e is Dictionary) or not (e.get("tag") is String): g.glory.erase(n); continue
		if not _num(e.get("w0")): e["w0"] = TBWonders.held(g, n).size()                     # a record from before the wonders were counted: what it holds today is its beginning
		for k in ["t0", "tech0", "tps0", "pop0", "own0", "low", "hi", "top0", "peace", "next", "won", "missed", "ren", "spent", "ages", "gt", "ln", "w0", "wk"]:
			if not _num(e.get(k)) or absf(float(e[k])) > 4.0e9: e[k] = 0
		for k in ["peace", "won", "missed", "ren", "spent", "ages", "ln", "w0", "wk"]: e[k] = clampi(int(e[k]), 0, 1000000)
		if int(e["low"]) <= 0: e["low"] = g.own_count(n)
		if int(e["hi"]) <= 0: e["hi"] = g.own_count(n)
		e["gt"] = mini(int(e["gt"]), g.turn + AGE_TURNS); e["next"] = mini(int(e["next"]), g.turn + WAIT_DROP)
		if not (e.get("gk") is String) or not (BLESS.has(e["gk"])): e["gk"] = ""; e["gt"] = 0
		if not (e.get("last") is Array): e["last"] = []
		e["last"] = (e["last"] as Array).filter(func(k: Variant) -> bool: return k is String and KINDS.has(k)).slice(0, 4)
		if not (e.get("deeds") is Dictionary): e["deeds"] = {}
		for k in (e["deeds"] as Dictionary).keys(): if not (k is String) or TBDeeds.index_of(k) < 0 or not _num(e["deeds"][k]): e["deeds"].erase(k)
		if not (e.get("offers") is Array): e["offers"] = []
		e["offers"] = (e["offers"] as Array).filter(func(a: Variant) -> bool: return _amb_ok(g, a, false)).slice(0, 3)
		if not (e.get("cur") is Dictionary) or (not e["cur"].is_empty() and not _amb_ok(g, e["cur"], true)): e["cur"] = {}; e["offers"] = []
	for n in g.humans(): if g.alive[n] != 0: ensure(g, n)
