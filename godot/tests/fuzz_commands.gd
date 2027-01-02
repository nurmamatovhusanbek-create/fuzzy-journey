extends SceneTree
## Command fuzzer: random, malformed and hostile commands against the engine (the one mutation API every client path uses). No command may crash the engine (a runtime error prints
## "SCRIPT ERROR" and fails the run) or break the state: sizes, ranges, finiteness, no resource from nothing. Usage: -s tests/fuzz_commands.gd -- [iterations=4000] [seed=1] [era=napoleonic]   (run headless)
const JUNK_CMDS := ["nope", "", "__proto__"]                     # every command of the schema is tried (a new one joins by itself), and these on top
## commands whose preview (TBCan) must agree with what the order then does: what depends on another court's answer is not here
const TOLD := ["move", "recruit", "hire", "raise", "disband", "declareWar", "build", "demolish", "colonize", "relocate", "develop", "regime", "doctrine", "settle", "embassy", "spread", "muster", "works", "release", "path", "embrace", "court", "form", "appoint", "ambition", "bless", "callAlly", "breakPact"]
const HEAVY := ["move", "recruit", "build", "budget", "develop", "hire", "declareWar", "peace"]
var rng := RandomNumberGenerator.new()
var fails := 0
var g: TBGame
var sizes := {}
var second := 0                    # the other player's nation

func _check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		if fails <= 25: print("FAIL: ", what)

func _junk() -> Variant:
	match rng.randi() % 14:
		0: return -1
		1: return 1 << 40
		2: return -(1 << 31)
		3: return NAN
		4: return INF
		5: return "x".repeat(rng.randi() % 40)
		6: return null
		7: return [1, 2, 3]
		8: return {"a": 1}
		9: return 0.5
		10: return true
		11: return g.P
		12: return g.N1
		_: return rng.randi_range(-5, 5)

func _val(kind: String) -> Variant:
	if rng.randf() < 0.12: return _junk()
	match kind:
		"p", "from", "to": return rng.randi() % g.P
		"t": return 1 + rng.randi() % (g.N1 - 1)
		"amount", "troops": return rng.randi_range(-50, 200)
		"b": return rng.randi() % 14
		"r": return rng.randi() % 8
		"uid": return rng.randi() % 30
		"e": return rng.randi() % 4 if rng.randf() < 0.5 else 1 + rng.randi() % (g.N1 - 1)
		"pct": return rng.randi_range(-10, 120)
		"plan": return rng.randi() % 4
		"turns": return rng.randi_range(-2, 30)
		"provs":
			var l: Array = []
			for i in rng.randi() % 12: l.append(rng.randi() % g.P)
			if l.size() > 2: l.append(l[0])                        # the same province twice
			return l
		"i": return rng.randi() % 4
		"val": return rng.randi_range(-100, 100)
		"key": return ["tax", "admin", "research", "provinces", "army", "x"][rng.randi() % 6]
		"kind": return ["white", "land", "tribute", "gold", "x"][rng.randi() % 5]
		"op": return ["steal", "sabotage", "incite", "intel", "x"][rng.randi() % 5]
		"id": return ["tax_reform", "conscription", "x", ""][rng.randi() % 4]
	return rng.randi() % 10

func _cmd() -> Dictionary:
	var names: Array = TBCommands.SCHEMA.keys() + JUNK_CMDS
	var name: String = names[rng.randi() % names.size()]
	var c := {"cmd": name}
	var n_roll := rng.randf()
	c["n"] = g.human_id if n_roll < 0.55 else second if n_roll < 0.8 and second != 0 else (1 + rng.randi() % (g.N1 - 1) if n_roll < 0.95 else _junk())
	if TBCommands.SCHEMA.has(name):                                           # mostly well-formed: fill the listed fields so the handlers themselves get exercised
		for key in TBCommands.SCHEMA[name]:
			var k: String = String(key).trim_prefix("?")
			if String(key).begins_with("?") and rng.randf() < 0.4: continue
			c[k] = _val(k)
		if rng.randf() < 0.75: _aim(name, c)
		if rng.randf() < 0.15: c.erase(c.keys()[rng.randi() % c.size()])
	var extra := ["_force", "_ult", "deal", "x"]
	for k in extra:
		if rng.randf() < 0.15: c[k] = _junk()
	return c

## most commands should get past the first check, or only the first check is tried: provinces of the nation itself, its neighbours, the real names of things
func _aim(name: String, c: Dictionary) -> void:
	var n: int = int(c["n"]) if c["n"] is int and int(c["n"]) > 0 and int(c["n"]) < g.N1 else g.human_id
	c["n"] = n
	var own := g.owned(n)
	if own.is_empty(): return
	var p: int = own[rng.randi() % own.size()]
	var edge: int = g.nb[g.nb_off[p] + rng.randi() % maxi(1, g.nb_off[p + 1] - g.nb_off[p])] if g.nb_off[p + 1] > g.nb_off[p] else p
	if c.has("from"): c["from"] = p; c["to"] = edge
	elif c.has("p") and name != "ultimatum": c["p"] = edge if name == "colonize" else p
	if c.has("amount"): c["amount"] = rng.randi() % 20000
	if c.has("troops"): c["troops"] = rng.randi() % 20000
	if c.has("t"):
		var who: int = g.owner[edge]
		for o in range(1, g.N1):                                            # someone the command can mean: an enemy for a peace, a vassal to free, a partner to leave
			var hit: bool = (name in ["peace", "peaceDeal", "callAlly"] and g.get_rel(n, o) == TBData.REL_WAR) or (name == "release" and g.overlord[o] == n) or (name == "breakPact" and g.get_rel(n, o) in [TBData.REL_ALLY, TBData.REL_NAP])
			if o != n and g.alive[o] != 0 and hit and rng.randf() < 0.6: who = o
		if who > 0 and who != n: c["t"] = who
	if c.has("provs") and c["provs"] is Array and c["t"] is int and int(c["t"]) > 0 and int(c["t"]) < g.N1:
		var theirs := g.owned(int(c["t"]))
		if not theirs.is_empty(): c["provs"] = [theirs[rng.randi() % theirs.size()], theirs[0], theirs[0]]
	match name:
		"works": c["id"] = TBWorks.LIST[rng.randi() % TBWorks.LIST.size()]["id"]
		"decide": c["id"] = TBDecisions.LIST[rng.randi() % TBDecisions.LIST.size()]["id"]
		"ask":
			c["kind"] = TBAsks.KINDS[rng.randi() % TBAsks.KINDS.size()]
			if c["kind"] == "spy": c["op"] = TBCommands.SPY_COST.keys()[rng.randi() % 4]
		"spy": c["op"] = TBCommands.SPY_COST.keys()[rng.randi() % 4]
		"eventChoice":
			for e in g.pending: if int(e["n"]) == n: c["uid"] = int(e["uid"]); c["i"] = rng.randi() % 3

func _snap() -> void:
	sizes = {"owner": g.owner.size(), "army": g.army.size(), "gold": g.gold.size(), "rel": g.rel.size(), "manpower": g.manpower.size(), "stab": g.stab.size()}

func _invariants(tag: String) -> void:
	for k in sizes: _check(g.get(k).size() == sizes[k], "%s: %s changed size" % [tag, k])
	for p in g.P:
		var o: int = g.owner[p]
		if o < 0 or o >= g.N1: _check(false, "%s: owner[%d] = %d" % [tag, p, o]); return
		var oc: int = g.occupier[p]
		if oc < 0 or oc >= g.N1: _check(false, "%s: occupier[%d] = %d" % [tag, p, oc]); return
		var a: int = g.army[p]
		if a < 0 or a > 100000000: _check(false, "%s: army[%d] = %d" % [tag, p, a]); return
	for n in range(1, g.N1):
		var gd: float = g.gold[n]; var mn: float = g.manpower[n]
		if not is_finite(gd) or absf(gd) > 1.0e9: _check(false, "%s: gold[%d] = %s" % [tag, n, str(gd)]); return
		if not is_finite(mn) or mn < -0.5 or mn > 1.0e9: _check(false, "%s: manpower[%d] = %s" % [tag, n, str(mn)]); return
		if not is_finite(g.mp[n]) or g.mp[n] < -0.001: _check(false, "%s: mp[%d] = %s" % [tag, n, str(g.mp[n])]); return
		if not is_finite(g.infamy[n]) or g.infamy[n] < -0.001: _check(false, "%s: infamy[%d] = %s" % [tag, n, str(g.infamy[n])]); return
		if g.alive[n] == 1 and g.capital_of[n] >= g.P: _check(false, "%s: capital_of[%d] = %d" % [tag, n, g.capital_of[n]]); return
	_derived(tag)

## what the engine counts as it goes along must be what a fresh count finds: wars, deals, whose province, the capital, the chain of lords
func _derived(tag: String) -> void:
	var own := PackedInt32Array(); own.resize(g.N1)
	for p in g.P:
		own[g.owner[p]] += 1
		if g.occupier[p] != 0 and g.occupier[p] == g.owner[p]: _check(false, "%s: %d occupies its own province %d" % [tag, g.owner[p], p])
		if g.occupier[p] != 0 and g.occupier[p] != g.rebel and g.owner[p] != g.rebel and g.get_rel(g.occupier[p], g.owner[p]) != TBData.REL_WAR: _check(false, "%s: %d holds land of %d at peace (province %d)" % [tag, g.occupier[p], g.owner[p], p])
		if g.levy[p] < 0: _check(false, "%s: levy[%d] = %d" % [tag, p, g.levy[p]])
		if g.tired[p] > TBTactics.TIRED_MAX: _check(false, "%s: tired[%d] = %d" % [tag, p, g.tired[p]])
		if g.b_used(p) > g.b_slots(p) + 3: _check(false, "%s: province %d has %d buildings in %d slots" % [tag, p, g.b_used(p), g.b_slots(p)])
	for a in range(1, g.N1):
		if g.alive[a] == 0: continue
		if g.own_count(a) != own[a]: _check(false, "%s: nation %d counts %d provinces, holds %d" % [tag, a, g.own_count(a), own[a]])
		if own[a] > 0 and a != g.rebel and (g.capital_of[a] < 0 or g.owner[g.capital_of[a]] != a): _check(false, "%s: nation %d has its capital in a foreign land (%d)" % [tag, a, g.capital_of[a]])
		var wars := 0; var deals := 0
		for b in range(1, g.N1):
			if g.rel[a * g.N1 + b] != g.rel[b * g.N1 + a]: _check(false, "%s: %d and %d disagree on their relation" % [tag, a, b])
			if a != b and g.alive[b] != 0 and g.get_rel(a, b) == TBData.REL_WAR: wars += 1
			if g.trade[a * g.N1 + b] != 0: deals += 1
			if g.overlord[a] == b and g.get_rel(a, b) == TBData.REL_WAR: _check(false, "%s: %d is at war with its lord %d" % [tag, a, b])
		if g.war_cnt[a] != wars: _check(false, "%s: nation %d counts %d wars, fights %d" % [tag, a, g.war_cnt[a], wars])
		if g.trade_cnt[a] != deals: _check(false, "%s: nation %d counts %d deals, has %d" % [tag, a, g.trade_cnt[a], deals])
		if g.overlord[a] != 0 and (g.alive[g.overlord[a]] == 0 or g.overlord[g.overlord[a]] != 0): _check(false, "%s: nation %d has lord %d who is gone or has a lord himself" % [tag, a, g.overlord[a]])

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var iters: int = int(a[0]) if a.size() > 0 else 1200
	rng.seed = int(a[1]) if a.size() > 1 else 1
	var era: String = a[2] if a.size() > 2 else "napoleonic"
	TBI18n.load_lang("en")
	var w := TBWorld.load_from("res://data")
	var pack := TBWorld.load_era("res://data", era) if era != "modern" else {}
	g = TBGame.new(w, pack, {"seed": 5})
	var fr := 1
	for n in range(1, g.N1):
		if g.alive[n] == 1: fr = n; break
	g.add_human(fr); g.human_id = fr
	second = 0                                                       # a second player next door: what one asks of the other waits for an answer (TBAccords)
	for q in g.owned(fr):
		for i in range(g.nb_off[q], g.nb_off[q + 1]):
			var o: int = g.owner[g.nb[i]]
			if second == 0 and o != 0 and o != fr and o != g.rebel: second = o
	if second != 0: g.add_human(second); g.gold[second] = 1.0e6; g.dp[second] = 40.0; g.mp[second] = 40.0
	g.gold[fr] = 1.0e6; g.manpower[fr] = 3.0e5; g.mp[fr] = 40.0; g.dp[fr] = 40.0
	_snap()
	var ok_cnt := 0; var bad_cnt := 0; var took := {}
	for i in iters:
		var c := _cmd()
		var before_gold: float = g.gold[fr]; var before_mp: float = g.mp[fr]; var before_man: float = g.manpower[fr]
		var nmc: String = String(c.get("cmd", ""))
		var neat := TBCommands.normalize(g, c)
		var said = g.can(neat) if nmc in TOLD and not neat.is_empty() and neat["n"] == g.human_id else {}
		var r = g.apply(c)
		if not said.is_empty() and r is Dictionary: _check(bool(said["ok"]) == bool(r.get("ok", false)), "the preview says %s, the order %s: %s" % [str([said["ok"], said["reason"]]), str(r), str(c)])
		_check(r is Dictionary and r.has("ok"), "apply returned %s for %s" % [str(r), str(c)])
		if r is Dictionary:
			if bool(r.get("ok", false)):
				ok_cnt += 1; took[String(c["cmd"])] = int(took.get(String(c["cmd"]), 0)) + 1
				var nm: String = String(c.get("cmd", ""))
				if int(c.get("n", 0)) == fr:
					if not nm in ["spy", "eventChoice", "decide", "trade", "peace", "cancelTrade", "doctrine", "ask", "ultimatum", "marry", "peaceDeal", "bless", "release", "pathDrop"]:
						_check(g.gold[fr] <= before_gold + 0.01, "%s raised gold %.1f -> %.1f: %s" % [nm, before_gold, g.gold[fr], str(c)])
					_check(nm == "eventChoice" or g.mp[fr] <= before_mp + 0.01, "%s raised move points: %s" % [nm, str(c)])
					if not nm in ["eventChoice", "decide", "disband", "form", "bless"]: _check(g.manpower[fr] <= before_man + 0.01, "%s raised manpower: %s" % [nm, str(c)])
			else: bad_cnt += 1
		if i % 40 == 39:
			_invariants("after %d commands" % (i + 1))
		if i % 150 == 149:
			g.end_turn()
			if g.alive[fr] != 0: g.gold[fr] = maxf(g.gold[fr], 1.0e6); g.manpower[fr] = maxf(g.manpower[fr], 1.0e5); g.mp[fr] = 40.0; g.dp[fr] = 40.0; g.intel[fr] = 20.0
			_invariants("after turn %d" % g.turn)
	print("fuzz: %d commands, %d accepted, %d refused, turn %d" % [iters, ok_cnt, bad_cnt, g.turn])
	print("accepted: ", took)
	print("FUZZ_COMMANDS OK" if fails == 0 else "FUZZ_COMMANDS FAIL %d" % fails)
	quit(fails)
