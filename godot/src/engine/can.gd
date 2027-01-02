## Read-only eligibility query for every verb the command card shows: TBGame.can({cmd, ...}) -> {ok, reason, cost...}.
## It mirrors the validation of commands.gd (same order, same error codes) WITHOUT changing any state, drawing from the RNG
## or touching the dirty lists, so it is safe to call from the UI every refresh. It does not predict the AI's answer to a
## proposal (nap / ally / trade / marry / peace): "refused" can only be learnt by asking.
##
## Result keys
##   ok       bool          the command would pass validation right now
##   reason   String        engine error code ("gold", "mp", "notyours", ...) when not ok; "" otherwise (maps to i18n err_<code>)
##   gold, moves, men, dp   what the command costs (men = manpower); filled whether or not it is affordable
##   short    Dictionary    {gold|moves|men|dp: missing amount} for every resource the player lacks (may hold several)
##   gain     int           troops added (recruit / hire) or sent (move)
##   kind     String        move: "move" | "attack"; declareWar: casus belli id or ""
##   infamy   float         declareWar: infamy the act adds
##   levels   int           build: level the building reaches
class_name TBCan
extends RefCounted

const D = preload("res://src/engine/data.gd")

static func check(g: TBGame, c: Dictionary) -> Dictionary:
	var out := _check(g, c)
	if bool(out["ok"]) and TBAccords.needs(g, c):                       # an agreement with another player: the proposal must be one that can still be made
		var why := TBAccords.why(g, c)
		if why != "": out["ok"] = false; out["reason"] = why
	return out

static func _check(g: TBGame, c: Dictionary) -> Dictionary:
	var n: int = int(c.get("n", g.human_id))
	var out := {"ok": true, "reason": "", "gold": 0, "moves": 0, "men": 0, "dp": 0, "short": {}, "gain": 0, "kind": "", "infamy": 0.0}
	var cmd: String = c.get("cmd", "")
	if n <= 0 or n >= g.N1 or g.alive[n] == 0: return _fail(out, "dead")
	var tt: int = int(c.get("t", -1))
	if tt >= 1 and tt < g.N1 and TBCommands.SCHEMA.has(cmd) and (TBCommands.SCHEMA[cmd] as Dictionary).has("t") and TBCommands.bad_target(g, cmd, n, tt): return _fail(out, "target")      # the same rule as apply()
	match cmd:
		"move": return _move(g, n, c, out)
		"recruit": return _recruit(g, n, c, out)
		"hire": return _hire(g, n, c, out)
		"raise": return _raise(g, n, c, out)
		"disband": return _disband(g, n, c, out)
		"path": return TBPath.can_start(g, n, int(c.get("i", -1)))
		"ambition": return _why(out, TBGlory.can_pick(g, n, int(c.get("i", -1))))
		"bless": return _why(out, TBGlory.can_bless(g, n, String(c.get("id", ""))))
		"form": return TBLineage.can_form(g, n, int(c.get("i", -1)))
		"embrace": return TBInstitutions.can_embrace(g, n, int(c.get("i", -1)))
		"court": return TBEstates.can_court(g, n, int(c.get("e", -1)))
		"regime": return TBRegimes.can_reform(g, n, int(c.get("r", -1)))
		"appoint": return _appoint(g, n, c, out)
		"build": return _build(g, n, c, out)
		"colonize": return _colonize(g, n, c, out)
		"develop": return _develop(g, n, c, out)
		"demolish": return _demolish(g, n, c, out)
		"declareWar": return _declare_war(g, n, c, out)
		"peace": return _peace(g, n, c, out)
		"peaceDeal": return _peace_deal(g, n, c, out)
		"callAlly": return _call_ally(g, n, c, out)
		"ally": return _ally(g, n, c, out)
		"nap": return _nap(g, n, c, out)
		"breakPact": return _break_pact(g, n, c, out)
		"ultimatum": return _ultimatum(g, n, c, out)
		"marry": return _marry(g, n, c, out)
		"trade": return _trade(g, n, c, out)
		"settle": return _settle(g, n, c, out)
		"embassy": return _embassy(g, n, c, out)
		"access": return _access(g, n, c, out)
		"spread": return _spread(g, n, c, out)
		"muster": return _muster(g, n, c, out)
		"works": return _works(g, n, c, out)
		"relocate": return _relocate(g, n, c, out)
		"release": return (_fail(out, "notvassal") if g.overlord[int(c.get("t", 0))] != n else out)
	return _fail(out, "unknown")

static func _why(out: Dictionary, why: String) -> Dictionary: return out if why == "" else _fail(out, why)

static func _fail(out: Dictionary, why: String) -> Dictionary:
	out["ok"] = false
	if out["reason"] == "": out["reason"] = why
	return out

## record a shortfall of one resource; the first one recorded becomes the reason when no earlier rule failed
static func _need(out: Dictionary, key: String, have: float, need: float, code: String) -> void:
	if have + 0.0001 < need:
		out["short"][key] = int(ceil(need - have))
		out["ok"] = false
		if out["reason"] == "": out["reason"] = code

# ---------------------------------------------------------------- units and fights
static func _move(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var from: int = int(c.get("from", -1)); var to: int = int(c.get("to", -1))
	if from < 0 or to < 0 or from >= g.P or to >= g.P: return _fail(out, "notadjacent")
	var att := g.controller(to) != n
	var plan: int = int(c.get("plan", 0))
	if plan < 0 or plan >= TBTactics.PLANS.size(): return _fail(out, "type")
	var raid: bool = plan == TBTactics.RAID
	var need: float = TBTactics.mp_cost(plan) if att else float(D.MP_MOVE)
	out["moves"] = int(need)
	out["kind"] = "attack" if att else "move"
	var troops: int = int(c.get("troops", 0))
	out["gain"] = mini(troops if troops != 0 else g.army[from] - g.keep(), g.army[from] - g.keep())
	if g.sea_edge(from, to) < 0:                       # a march (TBMarch): the route decides the geometry and the move points
		var pl := TBMarch.plan(g, n, from, to)
		if not bool(pl["ok"]):
			out["geometry"] = String(pl["err"]); out["ok"] = false; out["reason"] = String(pl["err"]); return out
		if raid: return _fail(out, "notadjacent")
		out["kind"] = String(pl["kind"]); out["moves"] = int(ceil(float(pl["mp"])))
		_need(out, "moves", g.mp[n], float(pl["mp"]), "mp")
		return out
	if raid and (not att or g.controller(to) == 0 or g.army[to] <= 0): return _fail(out, "target")
	_need(out, "moves", g.mp[n], need, "mp")                           # the engine tests move points before the geometry
	var chk := g.move_check(n, from, to)
	if chk.begins_with("!"):
		out["geometry"] = chk.substr(1)
		out["ok"] = false
		if out["reason"] == "": out["reason"] = chk.substr(1)
	else:
		out["kind"] = chk
	return out

## gold for raising `amount` men in p (rules 4): a fixed fee plus a price per man, cheaper with an armoury, by the regime's recruiting cost
static func recruit_gold(g: TBGame, p: int, amount: int, reg: Dictionary) -> int:
	var n: int = g.owner[p]
	return int(ceil((float(D.COST_RECRUIT_GOLD) * g.cm(n) + float(amount) * g.wage(n) * 7.0) * float(reg["recruitCost"]) * (0.5 if g.bl(p, D.B_ARMORY) > 0 else 1.0)))

static func _recruit(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	if p < 0 or p >= g.P: return _fail(out, "notyours")
	var reg: Dictionary = D.REGIMES[g.regime[n]]
	var r := g.recruit_range(p)
	var amount := clampi(int(c.get("amount", 15)), 1, maxi(1, r.y))
	var gold_cost := recruit_gold(g, p, amount, reg); var man_cost := amount
	out["gold"] = gold_cost; out["men"] = man_cost; out["moves"] = D.MP_RECRUIT; out["gain"] = amount; out["pool"] = g.levy[p]
	if g.controller(p) != n or g.owner[p] != n: return _fail(out, "notyours")
	if r.y < 1: return _fail(out, "manpower")
	_need(out, "gold", g.gold[n], gold_cost, "gold")
	_need(out, "moves", g.mp[n], D.MP_RECRUIT, "mp")
	return out

## rules >= 5: Disband. gain = the men leaving the colours, "levy" = how many go back to the province's pool
static func _disband(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	if p < 0 or p >= g.P or g.controller(p) != n: return _fail(out, "notyours")
	var hi: int = TBRaise.disband_max(g, p)
	out["moves"] = D.MP_RECRUIT; out["max"] = hi
	if hi < 1: return _fail(out, "noarmy")
	var amount: int = clampi(int(c.get("amount", hi / 2)), 1, hi)
	out["gain"] = amount; out["levy"] = TBRaise.disband_back(g, p, amount) if g.owner[p] == n else 0
	_need(out, "moves", g.mp[n], float(D.MP_RECRUIT), "mp")
	return out

## rules >= 5: Raise troops. gain = the men added, "levy" / "hired" the two parts, "levy_gold" / "hire_gold" their prices, "saved" what hiring them all would have cost more
static func _raise(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	if p < 0 or p >= g.P: return _fail(out, "notyours")
	out["moves"] = D.MP_RECRUIT; out["pool"] = TBRaise.pool(g, p)
	if g.controller(p) != n or g.owner[p] != n: return _fail(out, "notyours")
	var hi: int = TBRaise.max_amount(g, p)
	out["max"] = hi
	if hi < 1: return _fail(out, "full")
	var pl := TBRaise.plan(g, n, p, int(c.get("amount", TBRaise.default_amount(g, p))))
	out["gold"] = int(pl["gold"]); out["gain"] = int(pl["amount"]); out["men"] = int(pl["levy"])
	out["levy"] = int(pl["levy"]); out["hired"] = int(pl["hired"]); out["levy_gold"] = int(pl["levy_gold"]); out["hire_gold"] = int(pl["hire_gold"])
	out["saved"] = maxi(0, TBRaise.all_hired_gold(g, n, int(pl["amount"])) - int(pl["gold"]))
	_need(out, "gold", g.gold[n], float(out["gold"]), "gold")
	_need(out, "moves", g.mp[n], float(D.MP_RECRUIT), "mp")
	return out

static func _hire(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	if p < 0 or p >= g.P: return _fail(out, "notyours")
	var amount := clampi(mini(g.army_cap(p) - g.army[p], clampi(int(c.get("amount", g.au(30.0))), g.au(10.0), g.au(60.0))), 0, g.au(60.0))
	var cost := int(ceil(float(amount) * g.wage(n) * 45.0 * float(D.REGIMES[g.regime[n]]["recruitCost"])))      # mercenaries: forty-five worker-turns a man (as in _c_hire)
	out["gold"] = cost; out["moves"] = 1; out["gain"] = amount
	if g.controller(p) != n or g.owner[p] != n: return _fail(out, "notyours")
	if amount < 1: return _fail(out, "full")
	_need(out, "gold", g.gold[n], cost, "gold")
	_need(out, "moves", g.mp[n], 1, "mp")
	return out

## the seat of government moves: to land of the nation's own that nobody else holds
static func _relocate(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	out["gold"] = int(ceil(g.gu(n, 80.0))); out["moves"] = 2
	if p < 0 or p >= g.P or g.owner[p] != n or g.controller(p) != n: return _fail(out, "notyours")
	if g.capital_of[n] == p: return _fail(out, "capital_already")
	_need(out, "gold", g.gold[n], float(out["gold"]), "gold")
	_need(out, "moves", g.mp[n], float(out["moves"]), "mp")
	return out

static func _appoint(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	if p < 0 or p >= g.P: return _fail(out, "notyours")
	out["gold"] = TBGenerals.cost(g, n)
	if g.owner[p] != n or g.controller(p) != n: return _fail(out, "notyours")
	if g.gen[p] != 0: return _fail(out, "has")
	if int(c.get("k", 0)) < 0 or int(c.get("k", 0)) >= TBGenerals.candidates(g, n).size(): return _fail(out, "type")
	if g.army[p] < TBGenerals.min_army(g): return _fail(out, "army")
	if TBGenerals.count(g, n) >= TBGenerals.cap(g, n): return _fail(out, "cap")
	_need(out, "gold", g.gold[n], out["gold"], "gold")
	return out

static func _build(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1)); var b: int = int(c.get("b", 0))
	if b < 1 or b > D.BUILDINGS.size(): return _fail(out, "type")
	if p < 0 or p >= g.P: return _fail(out, "notyours")
	var bt: Dictionary = D.BUILDINGS[b - 1]
	var cur: int = g.bl(p, b)
	var lvl := cur + 1
	if lvl <= int(bt["maxLevel"]):
		var reg: Dictionary = D.REGIMES[g.regime[n]]
		out["gold"] = g.b_price(p, b, lvl); out["moves"] = maxi(1, int(round(float(bt["mp"][lvl - 1]) * float(reg["moveCost"]))))
		out["levels"] = lvl
	if not g.build_land_ok(n, p, b): return _fail(out, "notyours")
	if g.b_building[p] != 0: return _fail(out, "busy")
	var site := g.site_error(p, b)
	if site != "" and cur == 0: return _fail(out, site)
	if cur == 0 and g.b_used(p) >= g.b_slots(p): return _fail(out, "slots")
	if lvl > int(bt["maxLevel"]): return _fail(out, "max")
	if g.tech_level[n] < float(bt["tech"][lvl - 1]): return _fail(out, "tech")
	_need(out, "gold", g.gold[n], out["gold"], "gold")
	_need(out, "moves", g.mp[n], out["moves"], "mp")
	return out

static func _demolish(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1)); var b: int = int(c.get("b", 0))
	if p < 0 or p >= g.P or b < 1 or b > g.NB: return _fail(out, "unknown")
	if g.owner[p] != n or g.occupier[p] != 0: return _fail(out, "notyours")
	if g.bl(p, b) == 0: return _fail(out, "none")
	if g.b_building[p] == b: return _fail(out, "busy")
	return out

static func _develop(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	if p < 0 or p >= g.P: return _fail(out, "notyours")
	var k: int = int(c.get("k", 1))
	out["gold"] = TBInvest.project_cost(g, maxi(p, 0), k); out["moves"] = TBInvest.PROJECT_MOVES; out["turns"] = TBInvest.project_turns(g, p, k)
	out["needs"] = TBInvest.project_needs(g, n, p, k) if (g.owner[p] == n and g.occupier[p] == 0) else []
	var why := TBInvest.project_why(g, n, p, k)
	if why in ["type", "notyours", "project_busy", "max", "workers", "calm"]: return _fail(out, why)
	_need(out, "gold", g.gold[n], out["gold"], "gold")
	_need(out, "moves", g.mp[n], float(out["moves"]), "mp")
	return out

static func _colonize(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	if p < 0 or p >= g.P: return _fail(out, "taken")
	var cost := TBMissions.colony_cost(g, n, p)
	out["gold"] = int(cost["gold"]); out["moves"] = int(cost["moves"]); out["men"] = int(cost["men"])
	out["needs"] = TBMissions.colony_needs(g, n, p)
	if g.owner[p] != 0: return _fail(out, "taken")
	if g.discoverable[p] != 0 and g.tech_level[n] < 2: return _fail(out, "tech")
	if not TBMissions.colony_border(g, n, p): return _fail(out, "notadjacent")
	_need(out, "gold", g.gold[n], out["gold"], "gold")
	if int(cost["men"]) > 0: _need(out, "men", g.manpower[n], float(cost["men"]), "manpower")
	_need(out, "moves", g.mp[n], float(cost["moves"]), "mp")
	return out

# ---------------------------------------------------------------- diplomacy
static func _target_ok(g: TBGame, n: int, t: int) -> bool:
	return not (n == t or t <= 0 or t >= g.N1 or g.alive[t] == 0)

static func _declare_war(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	out["dp"] = D.DP_WAR
	if not _target_ok(g, n, t): return _fail(out, "target")
	var ult: bool = bool(c.get("_ult", false))
	var cb := TBDiplo.cb(g, n, t)
	out["kind"] = "ultimatum" if ult else cb
	out["infamy"] = TBDiplo.NO_CB_INFAMY if (cb == "" and not ult) else 0.0
	var was := g.get_rel(n, t)
	if was != D.REL_PEACE and was != D.REL_WAR: out["infamy"] += TBDiplo.BREAK_ALLY_INFAMY if was == D.REL_ALLY else TBDiplo.BREAK_NAP_INFAMY          # a broken oath, as in breakPact
	if ult: out["dp"] = 0
	if g.get_rel(n, t) == D.REL_WAR: return _fail(out, "already")
	if g.has_truce(n, t): return _fail(out, "truce")
	_need(out, "dp", g.dp[n], 0.0 if ult else float(D.DP_WAR), "dp")
	if g.overlord[n] == t or g.overlord[t] == n:
		out["ok"] = false
		if out["reason"] == "": out["reason"] = "vassal"       # engine order: dp first, then the vassal link
	return out

static func _peace(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	if t <= 0 or t >= g.N1: return _fail(out, "notwar")
	if g.get_rel(n, t) != D.REL_WAR: return _fail(out, "notwar")
	var ws := g.war_score[n * g.N1 + t]
	var kind: String = c.get("kind", "white")
	out["kind"] = kind
	out["dp"] = D.DP_PEACE                                     # charged (never refused for lack of it: the engine floors dp at 0)
	if (kind == "cede" or kind == "vassal"):                  # the same table the command uses
		var cap: float = TBPeace.limit(g, n, t) if g.human[t] == 0 else TBPeace.budget(g, n, t)
		var deal: Dictionary = TBPeace.auto_deal(g, n, t, cap) if kind == "cede" else {"provs": [], "gold": 0, "vassal": true, "disarm": false}
		if kind == "cede" and (deal["provs"] as Array).is_empty(): return _fail(out, "warscore")
		var pr := TBPeace.price(g, n, t, deal)
		if not bool(pr["ok"]): return _fail(out, "refused" if String(pr["why"]) == "limit" else String(pr["why"]))
		return out
	if kind == "vassal":
		if ws < 50: return _fail(out, "warscore")
		if g.overlord[t] != 0 or g.overlord[n] != 0: return _fail(out, "vassal")
	if kind == "cede" and ws < 25: return _fail(out, "warscore")
	return out

## rules 4: calling an ally: costs DP_CALL; `chance` is what the answer will be weighed by (0..1)
static func _call_ally(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var o: int = int(c.get("t", 0)); var e: int = int(c.get("e", 0))
	out["dp"] = D.DP_CALL
	var why := TBWar.call_why(g, n, o, e)
	if why != "": return _fail(out, why)
	out["chance"] = 1.0 if g.human[o] != 0 else TBWar.call_chance(g, o, n, e)
	_need(out, "dp", g.dp[n], float(D.DP_CALL), "dp")
	return out

## rules 4: the peace table's deal, priced; `pts` / `budget` / `limit` tell the screen where it stands
static func _peace_deal(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	if t <= 0 or t >= g.N1 or g.get_rel(n, t) != D.REL_WAR: return _fail(out, "notwar")
	out["kind"] = "deal"; out["dp"] = D.DP_PEACE
	var deal := {"provs": c.get("provs", []), "gold": int(c.get("gold", 0)), "vassal": int(c.get("vassal", 0)) != 0, "disarm": int(c.get("disarm", 0)) != 0}
	var pr := TBPeace.price(g, n, t, deal)
	out["pts"] = pr["pts"]; out["budget"] = pr["budget"]; out["limit"] = pr["limit"]
	if not bool(pr["ok"]):
		var why := String(pr["why"])
		return _fail(out, "refused" if why == "limit" else why)
	return out

static func _ally(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	out["dp"] = D.DP_ALLY
	if t <= 0 or t >= g.N1: return _fail(out, "target")
	if g.get_rel(n, t) == D.REL_WAR: return _fail(out, "war")
	var dw := TBDiplo.deal_why(g, n, t, "ally")
	if dw != "": return _fail(out, dw)
	_need(out, "dp", g.dp[n], D.DP_ALLY, "dp")
	var room := TBDiplo.ally_room(g, n, t)
	if room != "" and out["ok"]: return _fail(out, "allies" if room == "mine" else "allies_theirs")
	return out

static func _nap(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	out["dp"] = D.DP_NAP
	if t <= 0 or t >= g.N1: return _fail(out, "state")
	if g.get_rel(n, t) != D.REL_PEACE: return _fail(out, "state")
	var dw := TBDiplo.deal_why(g, n, t, "nap")
	if dw != "": return _fail(out, dw)
	_need(out, "dp", g.dp[n], D.DP_NAP, "dp")
	return out

static func _break_pact(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	if t <= 0 or t >= g.N1: return _fail(out, "state")
	var r := g.get_rel(n, t)
	if r != D.REL_ALLY and r != D.REL_NAP: return _fail(out, "state")
	return out

static func _ultimatum(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0)); var p: int = int(c.get("p", -1))
	out["dp"] = TBDiplo.DP_ULT
	if p < 0 or p >= g.P: return _fail(out, "target")
	var why := TBDiplo.can_ultimatum(g, n, t, p)
	if why != "": return _fail(out, why)
	if g.human[n] != 0: _need(out, "dp", g.dp[n], TBDiplo.DP_ULT, "dp")
	return out

static func _marry(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	out["dp"] = TBDiplo.DP_MARRY
	if t <= 0 or t >= g.N1: return _fail(out, "state")
	var dw := TBDiplo.deal_why(g, n, t, "marry")
	if dw != "": return _fail(out, dw)
	if not TBDiplo.can_marry(g, n, t): return _fail(out, "state")
	_need(out, "dp", g.dp[n], TBDiplo.DP_MARRY, "dp")
	if out["ok"] and g.has_truce(n, t) and g.human[t] == 0: return _fail(out, "truce")
	return out

static func _settle(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var p: int = int(c.get("p", -1))
	out["men"] = TBMissions.settle_men(g); out["gain"] = TBMissions.settle_gain(g, maxi(0, mini(p, g.P - 1))); out["moves"] = int(TBMissions.SETTLE_MP)
	var why := TBMissions.settle_why(g, n, p)
	if why == "rules" or why == "notyours" or why == "nothing": return _fail(out, why)
	_need(out, "men", g.manpower[n], float(TBMissions.settle_men(g)), "manpower")
	_need(out, "moves", g.mp[n], TBMissions.SETTLE_MP, "mp")
	return out

static func _embassy(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	out["dp"] = int(TBMissions.EMBASSY_DP); out["gold"] = TBMissions.embassy_gold(g, n)
	var why := TBMissions.embassy_why(g, n, t)
	if why == "rules" or why == "target" or why == "war" or why == "nothing": return _fail(out, why)
	_need(out, "dp", g.dp[n], TBMissions.EMBASSY_DP, "dp")
	_need(out, "gold", g.gold[n], float(TBMissions.embassy_gold(g, n)), "gold")
	return out

static func _access(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	out["dp"] = int(TBDiplo.DP_ACCESS)
	var why := TBDiplo.access_why(g, n, t, int(c.get("turns", 6)))
	if why != "" and why != "dp": return _fail(out, why)
	_need(out, "dp", g.dp[n], float(TBDiplo.DP_ACCESS), "dp")
	return out

static func _trade(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var t: int = int(c.get("t", 0))
	out["dp"] = TBTrade.DP_COST
	if t <= 0 or t >= g.N1 or t == n or g.alive[t] == 0 or t == g.rebel: return _fail(out, "target")
	if g.get_rel(n, t) == D.REL_WAR: return _fail(out, "war")
	if TBDiplo.deal_why(g, n, t, "trade") != "": return _fail(out, "nocontact")
	if TBTrade.has(g, n, t): return _fail(out, "active")
	if g.trade_cnt[n] >= TBTrade.max_deals(g, n): return _fail(out, "tradefull")
	_need(out, "dp", g.dp[n], TBTrade.DP_COST, "dp")
	var v := TBTrade.yield_of(g, n, t)
	out["gold"] = TBTrade.fee_gold(v, g, n); out["men"] = TBTrade.fee_men(v, g)
	_need(out, "gold", g.gold[n], float(out["gold"]), "gold")
	_need(out, "men", g.manpower[n], float(out["men"]), "manpower")
	if g.trade_cnt[t] >= TBTrade.max_deals(g, t) and g.human[t] != 0 and out["ok"]: return _fail(out, "tradefull")
	return out

## rules 5: one province's army marches out to where it is needed
static func _spread(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var pl := TBMass.spread_plan(g, n, int(c.get("p", -1)))
	if not bool(pl["ok"]): return _fail(out, String(pl["err"]))
	out["moves"] = int(ceil(float(pl["mp"]))); out["gain"] = int(pl["sent"]); out["kind"] = "spread"; out["n_targets"] = (pl["targets"] as Array).size()
	_need(out, "moves", g.mp[n], float(pl["mp"]), "mp")
	return out

## rules 5: every front province raises a share of its levy pool
static func _muster(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var pl := TBMass.muster_plan(g, n, int(c.get("pct", TBMass.DEFAULT_PCT)))
	if not bool(pl["ok"]): return _fail(out, String(pl["err"]))
	out["gold"] = int(pl["gold"]); out["moves"] = int(ceil(float(pl["mp"]))); out["gain"] = int(pl["men"]); out["kind"] = "muster"; out["n_targets"] = (pl["items"] as Array).size()
	_need(out, "gold", g.gold[n], float(pl["gold"]), "gold")
	_need(out, "moves", g.mp[n], float(pl["mp"]), "mp")
	return out

## rules 5: a level of a state work
static func _works(g: TBGame, n: int, c: Dictionary, out: Dictionary) -> Dictionary:
	var i := TBWorks.index_of(String(c.get("id", "")))
	if i < 0: return _fail(out, "unknown")
	if TBWorks.level(g, n, i) >= int(TBWorks.LIST[i]["max"]): return _fail(out, "max")
	out["gold"] = TBWorks.cost(g, n, i); out["moves"] = int(TBWorks.MP_COST)
	_need(out, "gold", g.gold[n], float(out["gold"]), "gold")
	_need(out, "moves", g.mp[n], TBWorks.MP_COST, "mp")
	return out
