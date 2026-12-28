## The history tree: how a state chooses to grow. Four branches every nation has (state, war, wealth, learning), each opening into a fork where one way closes the other, a path of the nation's own
## in the middle, and one last chapter for whoever finished three branches. A step costs gold and takes turns, one step at a time; its gains last for good. Every step is named after a precedent
## from the nation's own age (data/history_tree.json, built by tools/history_tree/build.py from spec.txt); the rules below are the same for everybody and the AI plays by them. Pure engine.
class_name TBPath
extends RefCounted

const LEGACY := 20
const OWN0 := 21                                       # the four steps of the nation's own path: 21..24
const LEGACY_ENDS := 3                                 # finished branches the last chapter asks for
static var TURNS: Array = [5, 8, 12, 16]               # per tier
static var COST: Array = [1.0, 2.0, 3.0, 4.0]          # gold: turns of the nation's own output, per tier
## id, branch, tier, side (-1 none, 0 / 1 the two ways of a fork), pre (all of them; "any": one is enough), need [[key, value]], fx.
## fx that last: income, levy, combat, research, admin (all shares), stab (points). fx at once: gold (turns of output), dp, men (share of the pool's growth), walls, claims, calm (infamy)
static var NODES: Array = [
	{"id": "crown1", "b": "crown", "t": 0, "s": -1, "pre": [], "need": [], "fx": {"admin": 0.05}},
	{"id": "crown2a", "b": "crown", "t": 1, "s": 0, "pre": [0], "need": [], "fx": {"admin": 0.08, "income": 0.02}},
	{"id": "crown2b", "b": "crown", "t": 1, "s": 1, "pre": [0], "need": [["stab", 50]], "fx": {"stab": 3.0, "calm": 3.0}},
	{"id": "crown3a", "b": "crown", "t": 2, "s": 0, "pre": [1], "need": [], "fx": {"admin": 0.08, "levy": 0.06}},
	{"id": "crown3b", "b": "crown", "t": 2, "s": 1, "pre": [2], "need": [["peace", 1]], "fx": {"stab": 3.0, "research": 0.05}},
	{"id": "war1", "b": "war", "t": 0, "s": -1, "pre": [], "need": [], "fx": {"levy": 0.05}},
	{"id": "war2a", "b": "war", "t": 1, "s": 0, "pre": [5], "need": [], "fx": {"combat": 0.03}},
	{"id": "war2b", "b": "war", "t": 1, "s": 1, "pre": [5], "need": [], "fx": {"walls": 10, "stab": 1.0}},
	{"id": "war3a", "b": "war", "t": 2, "s": 0, "pre": [6], "need": [], "fx": {"combat": 0.04, "claims": 3}},
	{"id": "war3b", "b": "war", "t": 2, "s": 1, "pre": [7], "need": [], "fx": {"levy": 0.12, "combat": 0.01}},
	{"id": "gold1", "b": "gold", "t": 0, "s": -1, "pre": [], "need": [], "fx": {"income": 0.02}},
	{"id": "gold2a", "b": "gold", "t": 1, "s": 0, "pre": [10], "need": [["trade", 1]], "fx": {"income": 0.03, "dp": 2.0}},
	{"id": "gold2b", "b": "gold", "t": 1, "s": 1, "pre": [10], "need": [], "fx": {"income": 0.02, "research": 0.03}},
	{"id": "gold3a", "b": "gold", "t": 2, "s": 0, "pre": [11], "need": [["trade", 2]], "fx": {"income": 0.05}},
	{"id": "gold3b", "b": "gold", "t": 2, "s": 1, "pre": [12], "need": [], "fx": {"income": 0.03, "levy": 0.04}},
	{"id": "mind1", "b": "mind", "t": 0, "s": -1, "pre": [], "need": [], "fx": {"research": 0.05}},
	{"id": "mind2a", "b": "mind", "t": 1, "s": 0, "pre": [15], "need": [], "fx": {"stab": 3.0}},
	{"id": "mind2b", "b": "mind", "t": 1, "s": 1, "pre": [15], "need": [], "fx": {"research": 0.08}},
	{"id": "mind3a", "b": "mind", "t": 2, "s": 0, "pre": [16], "need": [], "fx": {"stab": 2.0, "dp": 4.0, "income": 0.01}},
	{"id": "mind3b", "b": "mind", "t": 2, "s": 1, "pre": [17], "need": [["peace", 1]], "fx": {"research": 0.12}},
	{"id": "legacy", "b": "own", "t": 3, "s": -1, "pre": [], "need": [["ends", 3]], "fx": {"income": 0.04, "stab": 3.0, "combat": 0.03}},
	{"id": "own1", "b": "own", "t": 0, "s": -1, "pre": [], "need": [], "fx": {"stab": 2.0, "gold": 1.0}},
	{"id": "own2a", "b": "own", "t": 1, "s": 0, "pre": [21], "need": [], "fx": {"combat": 0.03, "claims": 4}},
	{"id": "own2b", "b": "own", "t": 1, "s": 1, "pre": [21], "need": [["ally", 1]], "fx": {"income": 0.04, "dp": 3.0}},
	{"id": "own3", "b": "own", "t": 2, "s": -1, "pre": [22, 23], "any": true, "need": [], "fx": {"levy": 0.05, "income": 0.03, "stab": 2.0}},
]
static var LASTING: Array = ["income", "levy", "combat", "research", "admin", "stab"]
static var _text: Dictionary = {}
static var _sum: Dictionary = {}                       # finished steps (bit mask) -> the lasting gains added up; the rules are the same for all, so nations share it

static func data() -> Dictionary:
	if _text.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/history_tree.json"))
		_text = d if d is Dictionary else {"ages": {}, "own": []}
	return _text

static func index_of(id: String) -> int:
	for i in NODES.size():
		if String(NODES[i]["id"]) == id: return i
	return -1

# ---------------------------------------------------------------- which words a nation's tree uses
static func age_of(year: int) -> String: return "A" if year < 1500 else ("B" if year < 1850 else "C")

## the nation's own path, fixed when the game starts (a later change of name does not rewrite what it was working on)
static func own_for(code: String, year: int) -> int:
	var own: Array = data()["own"]
	var spare := 0
	for i in own.size():
		var o: Dictionary = own[i]
		if year < int(o["from"]) or year > int(o["to"]): continue
		if (o["tags"] as Array).is_empty(): spare = i
		elif (o["tags"] as Array).has(code.to_lower()): return i
	return spare

static func init(g: TBGame) -> void:
	for n in range(1, g.N1): g.path_own[n] = own_for(String(g.nat_code[n]), g.start_year)

## [the step's name, the precedent it is named after] in a language
static func words(g: TBGame, n: int, i: int, lang: String) -> Array:
	var d := data()
	var set_d: Dictionary = {}
	if i >= OWN0:
		var own: Array = d["own"]
		if own.is_empty(): return ["", ""]
		set_d = own[clampi(g.path_own[n], 0, own.size() - 1)]["text"]
	else: set_d = (d["ages"] as Dictionary).get(age_of(g.start_year), {})
	var rec: Dictionary = set_d.get(String(NODES[i]["id"]), {})
	return rec.get(lang, rec.get("en", ["", ""]))

# ---------------------------------------------------------------- state
static func done(g: TBGame, n: int, i: int) -> bool: return (g.path_done[n] >> i) & 1 == 1
static func current(g: TBGame, n: int) -> int: return int(g.path_cur[n]) - 1 if int(g.path_cur[n]) <= NODES.size() else -1
static func count(g: TBGame, n: int) -> int:
	var k := 0
	for i in NODES.size(): if done(g, n, i): k += 1
	return k

## the other way of a fork, or -1
static func rival(i: int) -> int:
	if int(NODES[i]["s"]) < 0: return -1
	for j in NODES.size():
		if j != i and NODES[j]["b"] == NODES[i]["b"] and int(NODES[j]["t"]) == int(NODES[i]["t"]) and int(NODES[j]["s"]) >= 0: return j
	return -1

## closed for good: the nation took (or is taking) the other way, here or earlier
static func shut(g: TBGame, n: int, i: int) -> bool:
	if done(g, n, i): return false
	var r := rival(i)
	if r >= 0 and (done(g, n, r) or current(g, n) == r): return true
	var pre: Array = NODES[i]["pre"]
	if pre.is_empty(): return false
	if bool(NODES[i].get("any", false)): return false
	for p in pre: if shut(g, n, int(p)): return true
	return false

static func reached(g: TBGame, n: int, i: int) -> bool:
	var pre: Array = NODES[i]["pre"]
	if pre.is_empty(): return true
	var hit := 0
	for p in pre: if done(g, n, int(p)): hit += 1
	return hit > 0 if bool(NODES[i].get("any", false)) else hit == pre.size()

static func ends(g: TBGame, n: int) -> int:
	var k := 0
	for i in NODES.size(): if int(NODES[i]["t"]) == 2 and done(g, n, i): k += 1
	return k

static func turns(i: int) -> int: return int(TURNS[int(NODES[i]["t"])])
static func cost(g: TBGame, n: int, i: int) -> int: return int(ceil(g.labour(n) * float(COST[int(NODES[i]["t"])])))

static func _stab(g: TBGame, n: int) -> int:
	var own := g.owned(n)
	if own.is_empty(): return 0
	var s := 0
	for p in own: s += g.stab[p]
	return s / own.size()

## what a step asks for beyond gold, as data for the screen and the command alike: [{key, ok, have, need}]
static func needs(g: TBGame, n: int, i: int) -> Array:
	var out: Array = []
	for q in (NODES[i]["need"] as Array):
		var k := String(q[0]); var v := int(q[1]); var have := 0
		match k:
			"peace": have = 1 if g.war_cnt[n] == 0 else 0
			"trade": have = int(g.trade_cnt[n])
			"stab": have = _stab(g, n)
			"ends": have = ends(g, n)
			"ally":
				for m in range(1, g.N1): if m != n and g.alive[m] != 0 and g.get_rel(n, m) == TBData.REL_ALLY: have += 1
		out.append({"key": k, "ok": have >= v, "have": have, "need": v})
	return out

static func can_start(g: TBGame, n: int, i: int) -> Dictionary:
	var out := {"ok": true, "reason": "", "gold": 0, "moves": 0, "men": 0, "dp": 0, "short": {}, "gain": 0, "kind": "", "infamy": 0.0}
	if i < 0 or i >= NODES.size() or n <= 0 or n >= g.N1 or g.alive[n] == 0 or n == g.rebel: out["ok"] = false; out["reason"] = "unknown"; return out
	out["gold"] = cost(g, n, i)
	if done(g, n, i): out["reason"] = "path_done"
	elif current(g, n) == i: out["reason"] = "path_now"
	elif shut(g, n, i): out["reason"] = "path_shut"
	elif not reached(g, n, i): out["reason"] = "path_far"
	elif current(g, n) >= 0: out["reason"] = "path_busy"
	else:
		for q in needs(g, n, i):
			if not bool(q["ok"]): out["reason"] = "path_" + String(q["key"]); break
		if out["reason"] == "" and g.gold[n] < float(out["gold"]): out["reason"] = "gold"; out["short"]["gold"] = int(out["gold"]) - int(g.gold[n])
	out["ok"] = out["reason"] == ""
	return out

static func start(g: TBGame, n: int, i: int) -> Dictionary:
	var c := can_start(g, n, i)
	if not bool(c["ok"]): return {"ok": false, "err": String(c["reason"])}
	g.gold[n] -= float(c["gold"])
	g.path_cur[n] = i + 1; g.path_left[n] = turns(i)
	return {"ok": true}

## give up the step being worked on: the gold is lost, the other way of a fork is open again
static func drop(g: TBGame, n: int) -> Dictionary:
	if current(g, n) < 0: return {"ok": false, "err": "path_none"}
	g.path_cur[n] = 0; g.path_left[n] = 0
	return {"ok": true}

## one turn passes (engine/turn.gd)
static func tick(g: TBGame, n: int) -> void:
	var i := current(g, n)
	if i < 0: return
	g.path_left[n] = maxi(0, int(g.path_left[n]) - 1)
	if g.path_left[n] == 0: _finish(g, n, i)

static func _finish(g: TBGame, n: int, i: int) -> void:
	g.path_cur[n] = 0
	g.path_done[n] |= (1 << i)
	var fx: Dictionary = NODES[i]["fx"]
	if fx.has("gold"): g.gold[n] += g.labour(n) * float(fx["gold"])
	if fx.has("dp"): g.dp[n] += float(fx["dp"])
	if fx.has("calm"): g.infamy[n] = maxf(0.0, g.infamy[n] - float(fx["calm"]))
	if fx.has("walls"):
		for p in g.owned(n):
			if g.defense[p] < 50: g.defense[p] = mini(50, g.defense[p] + int(fx["walls"])); g.touch(p)
	var k := 0
	if fx.has("claims"): k = _claim(g, n, int(fx["claims"]))
	g.log.append({"turn": g.turn, "kind": "path", "a": n, "i": i, "k": k})

## claims on the most populous provinces just over the border: never an ally's, a pact partner's, the overlord's or a vassal's
static func _claim(g: TBGame, n: int, k: int) -> int:
	var seen: Dictionary = {}
	for p in g.owned(n):
		for j in range(g.nb_off[p], g.nb_off[p + 1]):
			var q: int = g.nb[j]; var o: int = g.owner[q]
			if g.nb_sea[j] != 0 or o == 0 or o == n or o == g.rebel or g.claim[q] == n or g.overlord[o] == n or g.overlord[n] == o: continue
			var r: int = g.get_rel(n, o)
			if r == TBData.REL_ALLY or r == TBData.REL_NAP: continue
			seen[q] = true
	var ps: Array = seen.keys()
	ps.sort_custom(func(a: int, b: int) -> bool: return g.pop[a] > g.pop[b] if g.pop[a] != g.pop[b] else a < b)
	for p in ps.slice(0, k): g.claim[p] = n
	return mini(k, ps.size())

# ---------------------------------------------------------------- the lasting gains, read where the income, levy, battle, research, administration and stability are worked out
static func _fx(g: TBGame, n: int, key: String) -> float:
	var m: int = g.path_done[n]
	if m == 0: return 0.0
	if not _sum.has(m):
		var s := {}
		for k in LASTING: s[k] = 0.0
		for i in NODES.size():
			if (m >> i) & 1 == 0: continue
			for k in (NODES[i]["fx"] as Dictionary): if s.has(k): s[k] += float(NODES[i]["fx"][k])
		_sum[m] = s
	return float(_sum[m][key])

static func income_mul(g: TBGame, n: int) -> float: return 1.0 + _fx(g, n, "income")
static func levy_mul(g: TBGame, n: int) -> float: return 1.0 + _fx(g, n, "levy")
static func combat_mul(g: TBGame, n: int) -> float: return 1.0 + _fx(g, n, "combat")
static func research_mul(g: TBGame, n: int) -> float: return 1.0 + _fx(g, n, "research")
static func admin_mul(g: TBGame, n: int) -> float: return 1.0 - _fx(g, n, "admin")
static func stab_add(g: TBGame, n: int) -> float: return _fx(g, n, "stab")

## the branch a temperament walks first, and the side it takes at a fork (0 the bold way, 1 the patient one)
static func _taste(g: TBGame, n: int) -> Array:
	match String(TBData.PERSONALITIES[g.personality[n]]["id"]):
		"merchant": return ["gold", "own", "mind", "crown", "war", 0, 1]
		"diplomat": return ["own", "gold", "crown", "mind", "war", 1, 1]
		"guardian": return ["crown", "own", "war", "gold", "mind", 1, 1]
	return ["war", "own", "gold", "crown", "mind", 0, 0]

## AI: starts the next step it can pay for without emptying the purse (no RNG)
static func ai_step(g: TBGame, n: int) -> void:
	if g.human[n] != 0 or g.path_cur[n] != 0 or (g.turn + n) % 3 != 2: return              # state works are bought on the turns where this is 0: a purse is not emptied for one by the other
	if g.gold[n] < g.labour(n) * 1.5: return
	var taste := _taste(g, n)
	var best := -1; var bs := -1.0e9
	for i in NODES.size():
		if done(g, n, i) or shut(g, n, i) or not reached(g, n, i): continue
		if g.gold[n] < float(cost(g, n, i)) * 1.5: continue
		var nd: Dictionary = NODES[i]
		var s: float = 10.0 - 2.0 * float(taste.find(String(nd["b"]))) - 1.5 * float(nd["t"])
		if int(nd["s"]) >= 0:
			var like: int = int(taste[6]) if String(nd["b"]) != "gold" else int(taste[5])
			if String(nd["b"]) == "mind": like = 1 if (n * 7 + int(g.personality[n])) % 3 != 0 else 0                 # learning divides every temperament
			s += 1.0 if int(nd["s"]) == like else 0.0
		if s <= bs or not bool(can_start(g, n, i)["ok"]): continue
		bs = s; best = i
	if best >= 0: start(g, n, best)
