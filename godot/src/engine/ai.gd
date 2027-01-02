## Budgeted AI for province mode. Each nation scans only its own provinces + frontier.
## All randomness via g.rng; decision order mirrors reference/engine-js/src/ai.js exactly.
class_name TBAI
extends RefCounted

const D = preload("res://src/engine/data.gd")

static func run(g: TBGame) -> void:
	var n_count := g.N
	var start := g.turn % n_count
	for k in n_count:
		var n := ((start + k) % n_count) + 1
		if n == g.rebel or g.alive[n] == 0 or g.human[n] != 0: continue
		_nation(g, n)

## flat [mine0, theirs0, mine1, theirs1, ...] for edges leaving my controlled provinces
static func _frontier(g: TBGame, n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var owner := g.owner; var occ := g.occupier; var nbo := g.nb_off; var nbl := g.nb; var sea := g.nb_sea
	for p in g.owned(n):
		if (occ[p] if occ[p] != 0 else owner[p]) != n: continue
		var port: bool = g.bl(p, D.B_PORT) > 0
		for e in range(nbo[p], nbo[p + 1]):
			var q := nbl[e]
			if (occ[q] if occ[q] != 0 else owner[q]) == n: continue
			if sea[e] != 0 and not port: continue
			out.append(p); out.append(q)
	return out

static func au40(g: TBGame) -> float: return float(g.au(40.0))

static func _nation(g: TBGame, n: int) -> void:
	var pers: Dictionary = D.PERSONALITIES[g.personality[n]]
	var own := g.owned(n)
	if own.is_empty(): return
	var lvl: Dictionary = D.AGGRESSION[g.aggr_level]
	var aggr: float = float(pers["aggr"]) * float(g.diff["aiAggr"]) * (float(lvl["mul"]))
	var fr := _frontier(g, n)
	var at_war := g.at_war(n)
	if g.aim_kind[n] != TBAims.NONE and g.get_rel(n, g.aim_t[n]) != D.REL_WAR: TBAims.clear(g, n)
	var gu: float = g.gu(n, 1.0)
	var army_full := false                                                # rules 5: a state keeps an army its people can bear: more than a peace-time share in a war, a little above it in peace
	var np := 0; var na := 0
	for q in own: np += g.pop[q]; na += g.army[q]
	var bent: float = 0.7 + 0.6 * float(pers["aggr"])
	var peace_army: float = float(np) * float(TBGame.STANDING_SHARE[g.era[n]]) * bent
	army_full = float(na) >= peace_army * (3.0 if at_war else 1.3)
	# and one its treasury can bear: nobody recruits on an empty purse, and after a war the men go home
	var drain: float = -g.net_ema[n]
	if drain > 0.0 and g.gold[n] < drain * (4.0 if at_war else 12.0): army_full = true
	if not at_war and g.turn > 3 and float(na) > peace_army * 1.5: _demobilise(g, n, own, fr, int((float(na) - peace_army * 1.4) * 0.25))
	# rules 5: a hundred gold is a hundred only in the old scale; thresholds are in the nation's own terms

	TBDecisions.ai_steady(g, n)
	TBDoctrine.ai_step(g, n)
	# a state at war fights first: the moves of the turn go to the front, and building waits for what is left
	if at_war:
		_fight(g, n, fr)
		var stage := _concentrate(g, n)
		_war_levy(g, n, stage, gu, army_full, na)
		fr = _frontier(g, n)
	# 0. rules>=1: AI manages its budget (rich nations convert tax into research/investment)
	if (g.turn + n) % 4 == 0:
		_budget(g, n, pers, at_war)
	# 1. economy
	_districts(g, n, own, pers, at_war)
	# 1b. rules 1: rich nations invest in development (gold sink, grows the economy)
	# 1c. rules 4: a nation with gold to spare starts projects (development, economy, settlement, public order), the kind by what the province lacks and the ruler's bent
	if g.gold[n] > 220.0 * gu and g.mp[n] >= 2.0 and g.rng.chance(0.35 + float(pers["econ"]) * 0.4):
		var started := 0
		var stepp := maxi(1, own.size() / 10)
		var ii := int(g.rng.next() * float(stepp))
		while ii < own.size() and started < (2 if g.gold[n] > 600.0 * gu else 1):
			var q := own[ii]
			ii += stepp
			if g.occupier[q] != 0 or g.proj_kind[q] != 0: continue
			var kinds: Array = []
			if g.stab[q] < 62: kinds.append(4)
			if g.econ[q] < 5 and TBInvest.econ_eff(g, q) >= 1.0: kinds.append(2)
			if g.dev[q] < 5: kinds.append(1)
			if g.pop[q] < 500: kinds.append(3)
			for k in kinds:
				if bool(g.can({"cmd": "develop", "p": q, "k": k, "n": n})["ok"]) and g.gold[n] - float(TBInvest.project_cost(g, q, k)) > 120.0 * gu:
					g.apply({"cmd": "develop", "n": n, "p": q, "k": k}); started += 1; break
	# 2. colonize adjacent neutral land
	if g.gold[n] > 90.0 * gu and g.mp[n] >= 2:
		var i := 0
		while i < fr.size():
			var q := fr[i + 1]
			i += 2
			if g.owner[q] != 0: continue
			if g.apply({"cmd": "colonize", "n": n, "p": q})["ok"]: break
	# 3. recruit (rich nations raise several levies)
	var levies := 3 if g.gold[n] > 500.0 * gu else (2 if g.gold[n] > 250.0 * gu else 1)
	if g.gold[n] > 900.0 * gu: levies = 5
	var lv := 0
	while lv < levies and not army_full and g.gold[n] > 30.0 * gu and g.manpower[n] > au40(g) and g.mp[n] >= 1 and (lv > 0 or g.rng.chance(0.3 + aggr * 0.4 + (0.3 if at_war else 0.0))):
		var best2 := -1; var bs2 := -1e9
		var i := 0
		g.hold_levy_mul(n)                                           # nothing is ordered while the front is looked over: the nation's levy multiplier stands
		while i < fr.size():
			var p := fr[i]; var q := fr[i + 1]
			i += 2
			if _levy_spare(g, p, at_war) < 1: continue               # a province keeps a reserve at home (more in peace); an empty pool raises nobody
			var hostile: bool = g.owner[q] != 0 and g.get_rel(n, g.controller(q)) == D.REL_WAR
			var s: float = (3.0 if hostile else 0.5) - float(g.army[p]) / float(g.au(60.0)) + g.rng.next() * 0.3
			if s > bs2:
				bs2 = s; best2 = p
		g.hold_levy_mul(0)
		if best2 >= 0: g.apply({"cmd": "recruit", "n": n, "p": best2, "amount": clampi(_levy_spare(g, best2, at_war), 1, g.au(20.0 + (10.0 if at_war else 0.0)))})
		lv += 1
	# 3b. rules>=1: hoarded gold buys mercenaries (turns wealth into power; the game's main gold sink)
	if g.gold[n] > 500.0 * gu and not army_full:
		var hires := mini(3, int(g.gold[n] / (400.0 * gu)))
		for h in hires:
			if g.mp[n] < 1: break
			var hb := -1; var hs := -1e9
			var j := 0
			while j < fr.size():
				var pp := fr[j]; var qq := fr[j + 1]
				j += 2
				var sc3: float = (2.0 if g.owner[qq] != 0 and g.get_rel(n, g.controller(qq)) == D.REL_WAR else 0.6) - float(g.army[pp]) / float(g.au(80.0)) + g.rng.next() * 0.2
				if sc3 > hs:
					hs = sc3; hb = pp
			if hb < 0:
				hb = own[g.rng.randi_n(own.size())]
			g.apply({"cmd": "hire", "n": n, "p": hb, "amount": g.au(40.0)})
	TBLineage.ai_step(g, n)
	TBPath.ai_step(g, n)
	TBInstitutions.ai_step(g, n)
	TBEstates.ai_step(g, n)
	TBRegimes.ai_step(g, n)
	if g.mp[n] >= TBWorks.MP_COST + 1.0:                                                     # (the income is dear to work out: only when the state could buy at all, and once)
		var inc_now: float = float(g.income(n)["gold"])
		if (g.turn + n) % 3 == 0 or g.gold[n] > 8.0 * inc_now: TBWorks.ai_buy(g, n, pers, at_war, inc_now)
	if not at_war and g.mp[n] >= 2.0 and (g.turn + n) % 2 == 0:                  # a state does not leave its whole army in the capital
		var cap_p: int = g.capital_of[n]
		if cap_p >= 0 and g.army[cap_p] >= g.au(40.0): g.apply({"cmd": "spread", "n": n, "p": cap_p})
	TBGenerals.ai_step(g, n, own)
	TBDecisions.ai_pick(g, n)
	TBTrade.ai_step(g, n)
	TBDiplo.ai_marry(g, n)
	TBDiplo.ai_ultimatum(g, n, aggr)
	# 4. war
	if g.mp[n] >= D.MP_ATTACK: _maybe_declare(g, n, aggr, fr)
	if not at_war and g.at_war(n): _fight(g, n, fr)
	# 5. peace when losing
	if g.war_cnt[n] > 0: _seek_peace(g, n)
	# 5b. rules>=1: spies strike current enemies
	if at_war and g.intel[n] >= 10.0 and g.rng.chance(0.12 + float(pers["aggr"]) * 0.1):
		for o in range(1, g.N1):
			if o != n and g.alive[o] != 0 and o != g.rebel and g.get_rel(n, o) == D.REL_WAR:
				g.apply({"cmd": "spy", "n": n, "t": o, "op": ["steal", "sabotage", "incite"][g.rng.randi_n(3)]}); break
	# 6. diplomacy
	if g.dp[n] >= D.DP_NAP and g.rng.chance(float(pers["dipl"]) * 0.15): _diplomacy(g, n, fr)

## peace: a quarter of the men above the peace army leave the colours each turn, the largest garrisons first
static func _demobilise(g: TBGame, n: int, own: PackedInt32Array, _fr: PackedInt32Array, men: int) -> void:
	if men < g.au(10.0): return
	var left := men
	for k in 4:
		var best := -1
		for q in own:
			if g.occupier[q] == 0 and g.army[q] > g.au(8.0) and (best < 0 or g.army[q] > g.army[best]): best = q
		if best < 0 or left <= 0: return
		var a: int = mini(left, g.army[best] / 2)
		if a < 1 or not bool(g.apply({"cmd": "disband", "n": n, "p": best, "amount": a})["ok"]): return
		left -= a

static func _budget(g: TBGame, n: int, pers: Dictionary, at_war: bool) -> void:
	var o := n * 4
	var gu: float = g.gu(n, 1.0)
	var tax: int; var goods: int; var res: int; var inv: int
	if g.gold[n] > 800.0 * gu:       tax = 20; goods = 20; res = 40; inv = 20
	elif g.gold[n] > 300.0 * gu:     tax = 35; goods = 20; res = 30; inv = 15
	elif at_war or g.gold[n] < 80.0 * gu: tax = 60; goods = 15; res = 10; inv = 15
	else:                     tax = 45; goods = 20; res = 20; inv = 15
	if float(pers["econ"]) > 0.8: res += 5; tax -= 5
	g.budget[o] = tax; g.budget[o + 1] = goods; g.budget[o + 2] = res; g.budget[o + 3] = inv

## the strength of n, with whoever is already fighting t, against t and half of the allies who may come to him. A weaker state may join a war that is being won, but does not start a hopeless one
const WAR_ODDS := 0.75
const OPEN_BORDER := 0.55               # an army that stands far from the frontier frightens the neighbour by this much only...
const BORDER_SHARE := 0.25              # ...in full when a quarter of it guards the border with him
static func _war_odds(g: TBGame, n: int, t: int, mine: float, guard: float) -> float:
	var us: float = mine; var them: float = TBDiplo.power(g, t)
	them *= lerpf(OPEN_BORDER, 1.0, minf(1.0, guard * g.combat_mul(t) / maxf(1.0, them * BORDER_SHARE)))
	if them > mine * 12.0: return 0.0
	for o in range(1, g.N1):
		if o == n or o == t or g.alive[o] == 0 or o == g.rebel: continue
		var r: int = g.get_rel(t, o)
		if r == D.REL_WAR: us += 0.35 * TBDiplo.power(g, o) / float(maxi(1, g.war_cnt[o]))
		elif r == D.REL_ALLY and not g.friendly(n, o): them += 0.5 * TBDiplo.power(g, o)
		elif r == D.REL_PEACE and g.get_rel(n, o) == D.REL_ALLY and not g.has_truce(o, t): us += 0.5 * TBDiplo.power(g, o)          # he calls them when he marches
	return us / maxf(1.0, them)

static func _maybe_declare(g: TBGame, n: int, aggr: float, fr: PackedInt32Array) -> void:
	var lvl: Dictionary = D.AGGRESSION[g.aggr_level]
	if g.turn < 6 or g.turn - g.last_war_turn[n] < (int(lvl["cd"])) or g.dp[n] < D.DP_WAR: return
	if g.war_cnt[n] >= 2 + int(lvl["wars"]): return          # no endless multi-front wars
	if not g.rng.chance(minf(1.0, aggr * 0.5)): return
	var tgt := 0; var ts := -1.0
	var seen := {}
	var mine: float = TBDiplo.power(g, n)
	var guards := {}                                                        # the men each neighbour keeps on the border with n
	var met := {}
	for j in range(1, fr.size(), 2):
		var b: int = fr[j]
		if g.owner[b] != 0 and not met.has(b): met[b] = true; guards[g.owner[b]] = float(guards.get(g.owner[b], 0.0)) + float(g.army[b])
	# rules>=1 anti-runaway: nations unite against any power holding a large share of the world
	var total_owned := g.P - g.own_count(0)
	var i := 0
	while i < fr.size():
		var p := fr[i]; var q := fr[i + 1]
		i += 2
		var t := g.owner[q]
		if t == 0 or t == n or seen.has(t) or g.alive[t] == 0 or g.friendly(n, t) or g.has_truce(n, t) or g.get_rel(n, t) == D.REL_NAP or g.get_rel(n, t) == D.REL_WAR: continue
		seen[t] = true
		if float(g.army[p]) / maxf(g.au(8.0), g.army[q] + g.au(10.0)) < (float(lvl["ratio"])): continue
		var odds: float = _war_odds(g, n, t, mine, float(guards.get(t, 0.0)))                       # the country behind the border counts, not the one thin garrison on it
		if odds < WAR_ODDS: continue
		var liege := TBWar.liege_of(g, t, n)
		if liege != 0 and TBDiplo.power(g, liege) > TBDiplo.power(g, n): continue              # his overlord is the stronger: that war is his
		var s: float = float(g.army[p]) / (g.army[q] + g.au(10.0)) + g.grudge[n * g.N1 + t] / 50.0 + g.rng.next() * 0.5 + 1.5 * minf(2.0, odds - WAR_ODDS)
		var share := float(g.own_count(t)) / maxf(1.0, total_owned)
		if share > 0.04: s += (share - 0.04) * 25.0       # hegemon: everyone's favourite target
		s += g.infamy[t] / 15.0 + (2.0 if g.coalition[t] != 0 else 0.0)      # coalition against the notorious
		var cbk := TBDiplo.cb(g, n, t)
		if cbk != "": s += 0.8
		elif aggr < 0.5: s -= 1.5                             # peaceful rulers avoid unjustified wars
		if cbk == "" and g.infamy[n] >= 18.0: s -= 2.0
		if s > ts:
			ts = s; tgt = t
	if tgt != 0:
		var cap := g.capital_of[n]
		if g.stab[cap if cap >= 0 else 0] < 25: return
		if aggr < 0.5 and TBDiplo.cb(g, n, tgt) == "" and g.rng.chance(0.6): return
		var dw := g.apply({"cmd": "declareWar", "n": n, "t": tgt})
		if bool(dw.get("ok", false)): TBAims.set_aim(g, n, tgt, TBAims.pick(g, n, tgt))

## the enemy n puts its weight against: the one its aim is about, else the one it is doing best against
static func _main_enemy(g: TBGame, n: int) -> int:
	if g.aim_kind[n] != TBAims.NONE and g.get_rel(n, g.aim_t[n]) == D.REL_WAR and g.alive[g.aim_t[n]] != 0: return g.aim_t[n]
	var best := 0; var bs := -1e9
	for o in range(1, g.N1):
		if g.alive[o] == 0 or o == g.rebel or g.get_rel(n, o) != D.REL_WAR: continue
		var s: float = float(g.war_score[n * g.N1 + o]) - float(g.war_score[o * g.N1 + n]) * 0.5
		if s > bs: bs = s; best = o
	return best

## A war is won by a mass at one point, not by a thin line along the whole border: the biggest armies that stand away from the enemy march to one province of the front, chosen by what
## it can strike (land the state wants, a capital, weak defenders) and by the army already there. Three orders a turn at most; the marches are ordinary standing orders. Returns the province of the gathering, or -1.
static func _concentrate(g: TBGame, n: int) -> int:
	if g.mp[n] < 1.0: return -1
	var e := _main_enemy(g, n)
	if e == 0 or (g.human[e] != 0 and float(g.diff["aiAggr"]) < 1.0 and (g.turn + n) % 3 != 0): return -1     # on Easy an AI is slow to gather against a player
	var stage := -1; var bs := -1e9
	var held := PackedInt32Array()
	for p in g.P:
		if g.controller(p) != n: continue
		held.append(p)
		var s := -1e9
		for i in range(g.nb_off[p], g.nb_off[p + 1]):
			var q := g.nb[i]
			if g.nb_sea[i] != 0 and g.bl(p, D.B_PORT) == 0: continue
			if g.controller(q) != e: continue
			var v: float = g.province_value(q) * 0.03 + (1.0 if g.capital[q] != 0 else 0.0) + (1.2 if TBAims.is_wanted(g, n, e, q) else 0.0)
			v -= 0.5 * float(g.army[q]) * g.def_mul(q) / float(g.au(60.0)) + (0.8 if g.nb_sea[i] != 0 else 0.0)
			s = maxf(s, v)
		if s <= -1e8: continue
		s += 1.5 * float(g.army[p]) / float(g.au(60.0))
		if s > bs: bs = s; stage = p
	if stage < 0: return -1
	var moving := {}
	for m in g.marches: if int(m["n"]) == n: moving[int(m["at"])] = true
	var stacks: Array = []
	for p in held:
		if p == stage or moving.has(p) or g.army[p] < g.au(12.0): continue
		var facing := 0.0                                            # an army that faces the enemy stays; any other leaves a guard and goes
		for i in range(g.nb_off[p], g.nb_off[p + 1]):
			if g.nb_sea[i] == 0 and g.get_rel(n, g.controller(g.nb[i])) == D.REL_WAR and g.controller(g.nb[i]) != 0: facing = maxf(facing, float(g.army[g.nb[i]]))
		if facing > 0.0 and float(g.army[p]) < 2.0 * facing: continue
		var guard: float = maxf(facing, 0.35 * float(g.army[p]) if p == g.capital_of[n] else 0.15 * float(g.army[p]))
		stacks.append([int(float(g.army[p]) - guard), p])
	stacks.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var sent := 0
	for k in mini(5, stacks.size()):                                 # an army with no way there is passed over
		if sent >= 3 or g.mp[n] < 1.0 or int(stacks[k][0]) < g.au(8.0): break
		if bool(g.apply({"cmd": "move", "n": n, "from": int(stacks[k][1]), "to": stage, "troops": int(stacks[k][0])})["ok"]): sent += 1
	if sent == 0 and not stacks.is_empty() and int(stacks[0][0]) >= g.au(40.0):      # the army is cut off by the sea: it needs a harbour, at its own end or at the front's
		for start in [int(stacks[0][1]), stage]:
			var here: Array = [start]
			for i in range(g.nb_off[start], g.nb_off[start + 1]): if g.nb_sea[i] == 0 and g.owner[g.nb[i]] == n: here.append(g.nb[i])
			if here.any(func(x): return g.bl(x, D.B_PORT) > 0 or g.b_building[x] == D.B_PORT): continue
			for x in here:
				if g.owner[x] == n and g.site_error(x, D.B_PORT) == "" and bool(g.apply({"cmd": "build", "n": n, "p": x, "b": D.B_PORT})["ok"]): return stage
	return stage

## a state at war turns its treasury into soldiers: a levy along the whole front in one order when it can pay for one, and hired companies where the army gathers
static func _war_levy(g: TBGame, n: int, stage: int, gu: float, army_full: bool, men: int) -> void:
	if army_full: return
	if g.gold[n] > 150.0 * gu and (g.turn + n) % 3 == 0:
		var pl := TBMass.muster_plan(g, n, 50)
		if bool(pl["ok"]) and float(pl["gold"]) < 0.6 * g.gold[n] and float(pl["mp"]) <= g.mp[n]: g.apply({"cmd": "muster", "n": n, "pct": 50})
	if stage < 0: return
	for h in 3:
		if g.gold[n] < 300.0 * gu or g.mp[n] < 3.0: return
		if not bool(g.apply({"cmd": "hire", "n": n, "p": stage, "amount": maxi(g.au(60.0), men / 25)})["ok"]): return

static func _fight(g: TBGame, n: int, fr: PackedInt32Array) -> void:
	var attacks := mini(3 + (2 if (g.aim_kind[n] != TBAims.NONE) else 0), int(floor(g.mp[n] / D.MP_ATTACK)))      # rules 5: a state with an aim presses it
	if attacks <= 0: return
	var cands: Array = []
	var raids: Array = []
	var i := 0
	while i < fr.size():
		var p := fr[i]; var q := fr[i + 1]
		i += 2
		var c := g.controller(q)
		if c == 0 or g.get_rel(n, c) != D.REL_WAR: continue
		if g.army[p] < g.au(12.0) or g.tired[p] >= TBTactics.TIRED_MAX: continue
		var atk := g.army[p] * 0.9
		var dfn := g.army[q] * g.def_mul(q) + 1.0
		var score := atk / dfn + g.province_value(q) * (0.03) + (1.0 if g.capital[q] != 0 else 0.0) + (1.5 if TBAims.is_wanted(g, n, c, q) else 0.0)
		var pv := g.combat_preview(n, p, q, 0)
		var worst_ok: bool = bool((pv["range"] as Dictionary)["worst"]["win"])
		var how := 0
		if not bool(pv["win"]) and float(pv["atk"]) * 1.35 > float(pv["dfn"]):          # not by the ordinary way: a storm for a place worth the men, a raid that hurts him more than us
			if g.capital[q] != 0 or TBAims.is_wanted(g, n, c, q):
				var ps := g.combat_preview(n, p, q, 0, TBTactics.STORM)
				if bool((ps["range"] as Dictionary)["worst"]["win"]): pv = ps; worst_ok = true; how = TBTactics.STORM
			if how == 0 and g.army[q] >= g.au(20.0):
				var pr := g.combat_preview(n, p, q, 0, TBTactics.RAID)
				if float(pr["enemy_lost"]) * g.def_mul(q) > 1.1 * float(pr["lost"]): raids.append([float(pr["enemy_lost"]) - float(pr["lost"]), p, q])
		if not bool(pv["win"]) or int(pv["hold"]) < g.au(6.0) or (not worst_ok and g.rng.chance(0.5)): continue
		cands.append([score - float(pv["lost"]) / maxf(1.0, float(pv["send"])), p, q, how])
	cands.sort_custom(func(a, b):
		if a[0] != b[0]: return a[0] > b[0]
		if a[1] != b[1]: return a[1] < b[1]
		return a[2] < b[2])
	var used := {}
	for c in cands:
		if attacks <= 0: break
		var p: int = c[1]; var q: int = c[2]
		if used.has(p): continue
		var r := g.apply({"cmd": "move", "n": n, "from": p, "to": q, "troops": g.army[p] - 1, "plan": int(c[3])})
		if r["ok"]:
			attacks -= 1; used[p] = true
	if attacks > 0 and not raids.is_empty():                                         # moves to spare: the best raid of the turn
		raids.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else (a[1] < b[1] if a[1] != b[1] else a[2] < b[2]))
		for rd in raids:
			if used.has(rd[1]) or g.controller(rd[1]) != n or g.controller(rd[2]) == n: continue
			g.apply({"cmd": "move", "n": n, "from": rd[1], "to": rd[2], "troops": g.army[rd[1]] - 1, "plan": TBTactics.RAID}); break
	# reinforcements toward the front
	if g.mp[n] >= 1:
		var own := g.owned(n)
		var oi := 0
		while oi < own.size() and g.mp[n] >= 1:
			var p := own[oi]
			oi += 1
			if g.army[p] < g.au(25.0) or g.controller(p) != n: continue
			var has_front := false; var best := -1; var bs := -1.0
			for e in range(g.nb_off[p], g.nb_off[p + 1]):
				var q := g.nb[e]
				if g.controller(q) != n:
					has_front = true; break
				var touches := false
				for e2 in range(g.nb_off[q], g.nb_off[q + 1]):
					var r2 := g.nb[e2]
					var c2 := g.controller(r2)
					if c2 != 0 and c2 != n and g.get_rel(n, c2) == D.REL_WAR:
						touches = true; break
				if touches and g.nb_sea[e] == 0 and 1.0 / (1.0 + g.army[q]) > bs:
					bs = 1.0 / (1.0 + g.army[q]); best = q
			if not has_front and best >= 0 and g.rng.chance(0.5):
				g.apply({"cmd": "move", "n": n, "from": p, "to": best, "troops": g.army[p] - g.au(10.0)})

static func _seek_peace(g: TBGame, n: int) -> void:
	var N1 := g.N1
	for o in range(1, N1):
		if g.rel[n * N1 + o] != D.REL_WAR or g.alive[o] == 0: continue
		var mine := g.war_score[n * N1 + o]
		var theirs := g.war_score[o * N1 + n]
		var dur := g.war_turns[n * N1 + o]
		if g.human[o] != 0:
			if dur > 24 and mine < 5 and theirs < 5 and g.rng.chance(0.2):
				g.apply({"cmd": "peace", "n": n, "t": o, "kind": "white"})          # a player is asked (TBAccords)
			continue
		if dur > 8 and mine < 8 and theirs < 8 and TBAims.kind_of(g, n, o) != TBAims.NATION and g.rng.chance(0.25) and TBPeace.offers(g, n, o).is_empty() and TBPeace.offers(g, o, n).is_empty():
			g.apply({"cmd": "peace", "n": n, "t": o, "kind": "white", "_force": true})          # a war in name only: nobody has set foot in the other's land for years
			continue
		var losing := theirs - mine
		losing += (g.exh[n] - g.exh[o]) * 0.3                   # a worn-out government looks for peace sooner
		var ak: int = TBAims.kind_of(g, n, o)
		if ak == TBAims.NONE and g.aim_kind[n] == TBAims.NONE: TBAims.set_aim(g, n, o, TBAims.HUMBLE); ak = TBAims.HUMBLE          # attacked: it wants to humble the aggressor
		if ak != TBAims.NONE and dur > TBAims.PATIENCE: TBAims.clear(g, n); ak = TBAims.NONE
		if ak != TBAims.NONE and losing <= 15:
			if TBAims.met(g, n, o):
				var kind5: String = "vassal" if ak == TBAims.VASSAL else ("white" if (ak == TBAims.HUMBLE and mine < 25) else "cede")
				g.apply({"cmd": "peace", "n": n, "t": o, "kind": kind5, "_force": ak != TBAims.HUMBLE})
				TBAims.clear(g, n)
			continue                                                          # aim not met yet: it fights on, it does not take a cheap peace
		if losing > 15 or (dur > (14) and absi(losing) < 12 and g.rng.chance(0.3)):
			# the beaten side asks for terms, and they are the winner's: land for a score that pays for it. A peace that costs nothing is only signed by a winner who holds nothing
			if losing > 15:
				if theirs >= 25 and not TBPeace.offers(g, o, n).is_empty():
					var ko: String = "vassal" if (TBAims.kind_of(g, o, n) == TBAims.VASSAL and theirs >= 50) else "cede"
					if bool(g.apply({"cmd": "peace", "n": o, "t": n, "kind": ko, "_force": true}).get("ok", false)): TBAims.clear(g, o); continue
				if TBAims.kind_of(g, o, n) != TBAims.NONE and not TBAims.met(g, o, n) and dur < TBAims.PATIENCE / 2: continue          # the winner is not done
			var force: bool = (not accepts_peace(g, o, n, "white")) and losing > 35 and TBPeace.offers(g, o, n).is_empty()
			g.apply({"cmd": "peace", "n": n, "t": o, "kind": "cede" if mine >= 25 else "white", "_force": force})
		elif mine >= 60 and g.overlord[o] == 0 and g.overlord[n] == 0 and g.rng.chance(0.4):
			g.apply({"cmd": "peace", "n": n, "t": o, "kind": "vassal", "_force": true})
		elif mine >= (25) and g.rng.chance(0.6):
			g.apply({"cmd": "peace", "n": n, "t": o, "kind": "cede"})

static func _diplomacy(g: TBGame, n: int, fr: PackedInt32Array) -> void:
	var i := 0
	while i < fr.size():
		var q := fr[i + 1]
		i += 2
		var t := g.controller(q)
		if t == 0 or t == n or g.alive[t] == 0 or g.human[t] != 0: continue
		var r := g.get_rel(n, t)
		if r == D.REL_PEACE and g.grudge[t * g.N1 + n] < 20:
			var k: String = "nap" if g.rng.chance(0.5) else "ally"
			if k == "ally" and not accepts_pact(g, t, n, D.REL_ALLY): k = "nap"          # no alliance without a record of trust: a pact first
			if k == "ally" and g.dp[n] >= D.DP_ALLY: g.apply({"cmd": "ally", "n": n, "t": t})
			else: g.apply({"cmd": "nap", "n": n, "t": t})
			return

## target t evaluating proposer p
static func accepts_peace(g: TBGame, t: int, p: int, kind: String) -> bool:
	var N1 := g.N1
	var my_ws := g.war_score[t * N1 + p]
	var their_ws := g.war_score[p * N1 + t]
	var dur := g.war_turns[t * N1 + p]
	var want := 0.0
	want += (their_ws - my_ws) * 0.04
	want += minf(1.5, dur / 20.0)
	want -= g.grudge[t * N1 + p] / 80.0
	want += (g.exh[t] - g.exh[p]) * 0.03                      # worn out, he wants it over (the peace table's disposition shows the same term)
	if kind == "cede": want -= 0.5 + their_ws * 0.02
	if kind == "vassal": want -= 1.5 + their_ws * 0.03
	return want > peace_bar(g)

## how convincing a peace offer must be: 0.2, higher in a warlike world (rules >= 1)
static func peace_bar(g: TBGame) -> float:
	return 0.2 + (float(D.AGGRESSION[g.aggr_level]["peace"]))

static func accepts_pact(g: TBGame, t: int, p: int, rel: int) -> bool:
	var pers: Dictionary = D.PERSONALITIES[g.personality[t]]
	if g.grudge[t * g.N1 + p] > 20 or (g.has_truce(t, p) and rel == D.REL_ALLY): return false
	if rel == D.REL_ALLY and TBDiplo.ally_count(g, t) >= TBDiplo.max_allies(g, t): return false
	var s: float = float(pers["dipl"]) * 0.6 + (0.3 if rel == D.REL_NAP else 0.0)
	s -= maxf(0.0, g.infamy[p] - 12.0) * 0.02
	for o in range(1, g.N + 1):
		if g.get_rel(t, o) == D.REL_WAR and g.get_rel(p, o) == D.REL_WAR: s += 0.3
	var mine := g.own_count(t)
	var theirs := g.own_count(p)
	if theirs > mine * 3: s -= 0.2
	for tm in TBDiplo.pact_terms(g, t, p, rel): s += float(tm[1])
	return s > 0.45


## t's court answering a request for passage from p: the sum TBDipView.access shows, against its bar
static func accepts_access(g: TBGame, t: int, p: int, turns: int) -> bool:
	return bool(TBDipView.access(g, t, p, turns)["ok"])


## rules >= 2: the AI fills its districts. Each turn it may raise one building (a new type if a slot is free, else a level) in its best province and, when rich,
## pay for a development step where the people are there to staff it. Rich courts do both twice, which keeps their gold in use.
static func _districts(g: TBGame, n: int, own: PackedInt32Array, pers: Dictionary, at_war: bool) -> void:
	var gu: float = g.gu(n, 1.0)
	var rounds := 1 + (1 if g.gold[n] > 700.0 * gu else 0)
	for _r in rounds:
		if g.gold[n] > 130.0 * gu and g.mp[n] >= 1 and g.rng.chance(0.35 + float(pers["econ"]) * 0.25):
			var best := -1; var bs := -1.0
			var step := 1 + (2 if own.size() > 30 else 0)
			var i := g.rng.randi_n(step)
			while i < own.size():
				var p := own[i]
				i += step
				if g.b_building[p] != 0 or g.occupier[p] != 0: continue
				var sc: float = g.pop[p] + g.dev[p] * 20 + (100 if g.capital[p] != 0 else 0) - 25.0 * g.b_used(p)
				if sc > bs: bs = sc; best = p
			if best >= 0:
				var want_mil: bool = at_war or float(pers["def"]) > 0.7
				var order: Array = []
				for b in range(1, g.NB + 1):
					var w := 0.0
					match b:
						D.B_MARKET: w = 1.0
						D.B_FARM: w = 1.1 if g.job_fill(best, mini(5, g.dev[best] + 1)) < 1.0 else 0.5
						D.B_WORKSHOP: w = 0.9
						D.B_LIBRARY: w = 0.9 if g.tech_level[n] > 0.6 else 0.0
						D.B_FORTRESS: w = 1.4 if want_mil else 0.25
						D.B_ARMORY: w = 0.8 if want_mil else 0.1
						D.B_SUPPLYCAMP: w = 0.4 if at_war else 0.0
						D.B_PORT: w = 0.6
						D.B_WATCHTOWER: w = 0.2
					if w <= 0.0 or g.bl(best, b) >= int(D.BUILDINGS[b - 1]["maxLevel"]): continue
					if g.bl(best, b) == 0 and (g.b_used(best) >= g.b_slots(best) or g.site_error(best, b) != ""): continue
					order.append([w + g.rng.next() * 0.6, b])
				order.sort_custom(func(a, c): return a[0] > c[0])
				for o in order.slice(0, 3):
					if bool(g.apply({"cmd": "build", "n": n, "p": best, "b": int(o[1])}).get("ok", false)): break
		if g.gold[n] > 220.0 * gu and g.mp[n] >= 1 and g.rng.chance(0.25 + float(pers["econ"]) * 0.3):
			var bp := -1; var bsc := 0.0
			for p in own:
				if g.occupier[p] != 0 or g.dev[p] >= 5: continue
				var fill := g.job_fill(p, g.dev[p] + 1)
				if fill < 0.6: continue
				var sc2: float = fill * 3.0 + g.stab[p] / 50.0 - g.dev[p] * 0.5
				if sc2 > bsc: bsc = sc2; bp = p
			if bp >= 0: g.apply({"cmd": "develop", "n": n, "p": bp})

## rules 4: men the AI may raise from p without draining it (it keeps 40 % of the cap at home in peace, 15 % at war: a drained province sulks and grows slowly)
static func _levy_spare(g: TBGame, p: int, at_war: bool) -> int:
	var lc := g.levy_cap(p)                                          # (= mini(recruit_range(p).y, levy - keep), with the cap worked out once)
	return mini(maxi(0, mini(mini(g.levy[p], lc), g.army_cap(p) - g.army[p])), g.levy[p] - int(float(lc) * (0.27 if at_war else 0.40)))
