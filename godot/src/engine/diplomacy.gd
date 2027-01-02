## Casus belli, infamy and coalitions (rules >= 1).
## Taking land and attacking without a reason raises infamy; high infamy forms a coalition that gives everyone a free casus belli.
class_name TBDiplo
extends RefCounted

const D = preload("res://src/engine/data.gd")
const COALITION_ON := 22.0
const COALITION_OFF := 12.0
const NO_CB_INFAMY := 8.0
const LAND_INFAMY := 1.2
const LAND_GRUDGE := 3             # rules >= 3: the loser of a province resents the taker (and the loser's friends a share of it)
const VASSAL_INFAMY := 4.0
const DECAY := 0.45

## "" = no casus belli. Order matters: the cheapest justification wins.
static func cb(g: TBGame, n: int, t: int) -> String:
	if t == g.rebel or n == g.rebel: return "rebels"
	if g.coalition[t] != 0 and not g.friendly(n, t) and g.overlord[n] != t: return "coalition"
	for p in g.owned(t):
		if g.core[p] == n: return "reclaim"
		if not g.claim.is_empty() and g.claim[p] == n: return "claim"
	if g.grudge[n * g.N1 + t] >= 40: return "revenge"
	for o in range(1, g.N1):
		if g.alive[o] != 0 and g.get_rel(n, o) == D.REL_ALLY and g.get_rel(o, t) == D.REL_WAR: return "ally"
	return ""

## called by declareWar
static func on_declare(g: TBGame, n: int, t: int, ult: bool = false) -> String:
	if ult: return "ultimatum"                # the demand itself was the justification
	var k := cb(g, n, t)
	if k == "": g.infamy[n] = minf(100.0, g.infamy[n] + NO_CB_INFAMY)
	return k

static func on_land_taken(g: TBGame, p: int, from: int, to: int) -> void:
	if from == 0 or to == 0 or from == g.rebel or to == g.rebel: return
	if g.core[p] == to or (not g.claim.is_empty() and g.claim[p] == to): return              # taking back your own (or claimed) land is not aggression
	g.infamy[to] = minf(100.0, g.infamy[to] + LAND_INFAMY)
	hurt(g, from, to, LAND_GRUDGE)

## per turn: decay and coalition hysteresis
static func tick(g: TBGame) -> void:
	for n in range(1, g.N1):
		if g.alive[n] == 0 or n == g.rebel:
			g.infamy[n] = 0.0; g.coalition[n] = 0; continue
		if g.infamy[n] > 0.0: g.infamy[n] = maxf(0.0, g.infamy[n] - DECAY)
		if g.coalition[n] == 0 and g.infamy[n] >= COALITION_ON:
			g.coalition[n] = 1
			g.log.append({"turn": g.turn, "kind": "coalition", "a": n})
		elif g.coalition[n] != 0 and g.infamy[n] < COALITION_OFF:
			g.coalition[n] = 0
			g.log.append({"turn": g.turn, "kind": "coalition_end", "a": n})


# ---------------------------------------------------------------- how far a quarrel reaches (rules >= 3)
## Nations are bound to each other, and a slight to one is felt by those around it, but less than by the injured party itself:
##   an ally resents it at TIE_ALLY (half), kin by marriage at TIE_KIN, a vassal or its liege at TIE_LIEGE, a trade partner at TIE_TRADE; the offender's own friends are torn and feel less of it;
##   the injured party's enemies warm to the offender a little (the enemy of my enemy). The same ties carry goodwill: a pact with one nation softens its friends and, when it is
##   a military bond, angers its enemies, by smaller amounts.
const TIE_ALLY := 0.5
const TIE_KIN := 0.4
const TIE_LIEGE := 0.45
const TIE_TRADE := 0.12
const TORN := 0.6                  # how much a tie to the offender cuts the resentment of a friend of the victim
const FOE_WARMTH := 0.25
const GOODWILL := 0.8
const BOND_ENVY := 0.3
const BREAK_ALLY_INFAMY := 6.0     # an oath broken is remembered by everyone (rules >= 3)
const BREAK_NAP_INFAMY := 3.0

## how strongly o is bound to t, 0..0.5 (the strongest single tie)
static func tie(g: TBGame, o: int, t: int) -> float:
	if o == t: return 1.0
	var w := 0.0
	var r := g.get_rel(o, t)
	if r == D.REL_ALLY: w = TIE_ALLY
	elif r == D.REL_MARRIAGE: w = TIE_KIN
	if g.overlord[o] == t or g.overlord[t] == o: w = maxf(w, TIE_LIEGE)
	if w < TIE_TRADE and TBTrade.has(g, o, t): w = TIE_TRADE
	return w

static func _add_grudge(g: TBGame, a: int, b: int, delta: int) -> void:
	if delta == 0: return
	var i := a * g.N1 + b
	g.grudge[i] = clampi(int(g.grudge[i]) + delta, 0, 100)

## `offender` wronged `victim` by `amount` grudge points. The victim takes all of it; those bound to the victim take a share of it (less as they are bound to the offender too)
## and the victim's enemies take the other side by a quarter. Below rules 3 this is just the victim's grudge, as it always was.
static func hurt(g: TBGame, victim: int, offender: int, amount: int) -> void:
	_add_grudge(g, victim, offender, amount)
	if amount <= 0 or victim == offender: return
	var top := 0; var top_n := 0; var count := 0
	for o in range(1, g.N1):
		if o == victim or o == offender or g.alive[o] == 0 or o == g.rebel: continue
		var w := tie(g, o, victim)
		var wn := tie(g, o, offender)
		if w > 0.0:
			var share: int = int(roundf(float(amount) * w * (1.0 - TORN * wn / TIE_ALLY)))
			_add_grudge(g, o, offender, share)
			if share > 0 and g.get_rel(o, offender) != D.REL_WAR:                       # a friend of the victim who is not (yet) at war with the offender: the player is told who feels it
				count += 1
				if share > top: top = share; top_n = o
		elif g.get_rel(o, victim) == D.REL_WAR and g.get_rel(o, offender) != D.REL_WAR:
			_add_grudge(g, o, offender, -int(roundf(float(amount) * FOE_WARMTH * (1.0 - wn / TIE_ALLY))))
	if count > 0 and g.human[offender] != 0:
		g.log.append({"turn": g.turn, "kind": "resent", "a": offender, "b": victim, "c": top_n, "n": top, "k": count - 1})

## `actor` made friends with `partner` (amount = how much of a bond it is): the partner's friends warm to the actor; when the bond is military (an alliance or a marriage), the
## partner's enemies grow wary of the actor.
static func befriend(g: TBGame, actor: int, partner: int, amount: int, military: bool) -> void:
	if amount <= 0 or actor == partner: return
	for o in range(1, g.N1):
		if o == actor or o == partner or g.alive[o] == 0 or o == g.rebel: continue
		var w := tie(g, o, partner)
		if w > 0.0 and g.get_rel(o, actor) != D.REL_WAR:
			_add_grudge(g, o, actor, -int(roundf(float(amount) * w * GOODWILL)))
		elif military and g.get_rel(o, partner) == D.REL_WAR and tie(g, o, actor) == 0.0:
			_add_grudge(g, o, actor, int(roundf(float(amount) * BOND_ENVY)))

## rules >= 3: how many alliances a court can honour at once (every ally is a promise to answer for): 2 + the square root of its provinces + half its era. A realm of 11 provinces in the
## modern age holds 7, one of 62 holds 10. The Concert of Nations asks for 8: a great power's achievement.
static func max_allies(g: TBGame, n: int) -> int:
	return 2 + int(sqrt(float(g.own_count(n)))) + g.era[n] / 2

static func ally_count(g: TBGame, n: int) -> int:
	var c := 0
	for o in range(1, g.N1):
		if o != n and g.alive[o] != 0 and g.get_rel(n, o) == D.REL_ALLY: c += 1
	return c

## "" = both courts have room for one more alliance; "mine" / "theirs" = whose court is full (rules >= 3)
static func ally_room(g: TBGame, a: int, b: int) -> String:
	if ally_count(g, a) >= max_allies(g, a): return "mine"
	if ally_count(g, b) >= max_allies(g, b): return "theirs"
	return ""

## a broken oath costs standing with everyone (rules >= 3)
static func oath_broken(g: TBGame, n: int, was: int) -> void:
	g.infamy[n] = minf(100.0, g.infamy[n] + (BREAK_ALLY_INFAMY if was == D.REL_ALLY else BREAK_NAP_INFAMY))

# ---------------------------------------------------------------- contact (rules >= 4): who deals with whom
## A court deals with countries it knows of: a neighbour, one inside its sphere (the sphere widens with the era), or one it already has ties with. Distance is the angle between the
## capitals, 0 (the same place) to 1 (the far side of the world). A proposal needs contact; a pact asked of a far court is weighed down by the distance (dv_far).
const SPHERE_BASE := 0.12
const SPHERE_ERA := 0.06

static func capital_dist(g: TBGame, a: int, b: int) -> float:
	var ca: int = g.capital_of[a]; var cb: int = g.capital_of[b]
	if ca < 0 or cb < 0: return 1.0
	var a1 := deg_to_rad(g.world.lat[ca]); var a2 := deg_to_rad(g.world.lat[cb])
	var dl := deg_to_rad(g.world.lon[ca] - g.world.lon[cb])
	return acos(clampf(sin(a1) * sin(a2) + cos(a1) * cos(a2) * cos(dl), -1.0, 1.0)) / PI

static func sphere(g: TBGame, n: int) -> float: return SPHERE_BASE + SPHERE_ERA * float(g.era[n])

static func shares_border(g: TBGame, a: int, b: int) -> bool:
	for p in g.owned(a):
		for i in range(g.nb_off[p], g.nb_off[p + 1]):
			if g.owner[g.nb[i]] == b: return true
	return false

## "border" | "near" (inside half the sphere) | "far" (inside the sphere) | "none"
static func contact(g: TBGame, a: int, b: int) -> String:
	if a == b: return "border"
	if shares_border(g, a, b): return "border"
	var d: float = capital_dist(g, a, b)
	var sp: float = maxf(sphere(g, a), sphere(g, b))
	if d <= sp * 0.5: return "near"
	if d <= sp: return "far"
	if g.get_rel(a, b) != D.REL_PEACE or TBTrade.has(g, a, b): return "far"          # ties already made keep them in touch
	return "none"

## a war both of them fight, or a stronger third country on both their borders
static func shared_concern(g: TBGame, a: int, b: int) -> bool:
	for o in range(1, g.N1):
		if o == a or o == b or g.alive[o] == 0 or o == g.rebel: continue
		if g.get_rel(a, o) == D.REL_WAR and g.get_rel(b, o) == D.REL_WAR: return true
	var top: float = maxf(power(g, a), power(g, b))
	for o in range(1, g.N1):
		if o == a or o == b or g.alive[o] == 0 or o == g.rebel or power(g, o) <= top: continue
		if shares_border(g, o, a) and shares_border(g, o, b): return true
	return false

## rules >= 4: may a and b deal at all? "" | "nocontact" (they do not know of each other) | "toofar" (a royal marriage needs a near court). Used by the commands, the previews and the offers.
static func deal_why(g: TBGame, a: int, b: int, what: String) -> String:
	var c := contact(g, a, b)
	if c == "none": return "nocontact"
	if what == "marry" and c == "far": return "toofar"
	return ""

## how much a court of `from` wants to offer `what` ("nap" | "ally" | "trade" | "marry") to `to`: 0 = never. Rules >= 4 only.
static func offer_fit(g: TBGame, from: int, to: int, what: String) -> float:
	var c := contact(g, from, to)
	if c == "none": return 0.0
	match what:
		"nap": return {"border": 1.0, "near": 0.5, "far": 0.12}[c]
		"ally":
			if shared_concern(g, from, to): return {"border": 1.0, "near": 0.8, "far": 0.25}[c]
			return 0.2 if (c == "border" and g.get_rel(from, to) == D.REL_NAP) else 0.0
		"trade": return {"border": 0.8, "near": 0.8, "far": 0.5}[c]
		"marry": return {"border": 0.7, "near": 0.6, "far": 0.15}[c]
	return 0.0

## terms a court adds when weighing a request from p (rules >= 3): [[key, value], ...]
##   dv_loyalty: p is at war with t's friends (an ally, kin, a vassal or liege): -0.5 each, at most -1.0
##   dv_common (pacts only): friends of both: +0.15 each, at most +0.45
##   dv_untried (an alliance or marriage only): no track record between them (no pact, no trade, no marriage and no common war): -0.45
static func loyalty_terms(g: TBGame, t: int, p: int) -> Array:
	var out: Array = []
	var hit := 0.0
	if g.war_cnt[p] == 0: return out                                   # at war with no one: nobody's friend is hit (and the courts ask this many times a turn)
	for o in range(1, g.N1):
		if g.get_rel(p, o) != D.REL_WAR or o == t or o == p or g.alive[o] == 0 or o == g.rebel: continue
		if tie(g, t, o) >= TIE_KIN: hit += 0.5
	if hit > 0.0: out.append(["dv_loyalty", -minf(1.0, hit)])
	return out

static func pact_terms(g: TBGame, t: int, p: int, rel: int) -> Array:
	var out: Array = loyalty_terms(g, t, p)
	var cc := contact(g, t, p)
	var ally: bool = rel == D.REL_ALLY
	var pen: float = {"border": 0.0, "near": -0.15 if ally else 0.0, "far": -0.7 if ally else -0.3, "none": -1.5 if ally else -0.9}[cc]
	if pen != 0.0: out.append(["dv_far", pen])
	var sd: float = STANDING_PACT * float(TBStanding.stars(g, p) - 3)
	if sd != 0.0: out.append(["dv_standing", sd])
	var common := 0.0
	for o in range(1, g.N1):
		if o == t or o == p or g.alive[o] == 0 or o == g.rebel: continue
		if tie(g, t, o) >= TIE_KIN and tie(g, p, o) >= TIE_KIN: common += 0.15
	if common > 0.0: out.append(["dv_common", minf(0.45, common)])
	if rel == D.REL_ALLY:
		var r := g.get_rel(t, p)
		var record: bool = r == D.REL_NAP or r == D.REL_MARRIAGE or TBTrade.has(g, t, p)
		if not record:
			for o in range(1, g.N1):
				if o != t and o != p and g.alive[o] != 0 and g.get_rel(t, o) == D.REL_WAR and g.get_rel(p, o) == D.REL_WAR: record = true; break
		if not record: out.append(["dv_untried", -0.45])
	return out


# ---------------------------------------------------------------- passage (military access)
## A court may let the armies of another cross its land for a number of turns. They cross, they never stop there (an army belongs to whoever controls the province it stands
## in, so an army left in foreign land would change sides): it is how a force cut off by a coast without a port, or by a neighbour's land, gets home or gets across.
## Allies, kin and a liege or vassal cross anyway (g.friendly). A war between the two ends it at once (TBGame.set_rel); it also ends by itself, `turns` turns after the grant.
const DP_ACCESS := 1                  # envoys, spent at the request, answered or not
const ACCESS_MIN := 2
const ACCESS_MAX := 12
const ACCESS_LONG := 4                # the court's patience: every turn beyond this weighs on it
const ACCESS_LONG_TERM := 0.04
const ACCESS_NEED := 0.35             # less than a pact (0.45): a road, not a bond

static func access_turns(t: int) -> int: return clampi(t, ACCESS_MIN, ACCESS_MAX)

## why n cannot ask t for passage now ("" = it may). Same keys as the other requests (err_<key>)
static func access_why(g: TBGame, n: int, t: int, turns: int) -> String:
	if n == t or t <= 0 or t >= g.N1 or g.alive[t] == 0 or t == g.rebel: return "target"
	if g.get_rel(n, t) == D.REL_WAR: return "war"
	if g.friendly(n, t): return "allyland"
	var dw := deal_why(g, n, t, "access")
	if dw != "": return dw
	if g.access_left(n, t) >= access_turns(turns): return "access_have"
	if g.dp[n] < float(DP_ACCESS): return "dp"
	return ""

## t's court weighing a request for passage from p for `turns` turns: [[key, value], ...] (TBDipView.access adds them up; the AI decides with the very same terms)
static func access_terms(g: TBGame, t: int, p: int, turns: int) -> Array:
	var pers: Dictionary = D.PERSONALITIES[g.personality[t]]
	var out: Array = [["dv_temper", float(pers["dipl"]) * 0.6]]
	var r := g.get_rel(t, p)
	if r == D.REL_NAP: out.append(["dv_pact_ties", 0.3])
	if TBTrade.has(g, t, p): out.append(["dv_trade_ties", 0.15])
	var inf: float = -maxf(0.0, g.infamy[p] - 12.0) * 0.02
	if inf != 0.0: out.append(["dv_infamy", inf])
	var shared := 0
	for o in range(1, g.N + 1):
		if g.get_rel(t, o) == D.REL_WAR and g.get_rel(p, o) == D.REL_WAR: shared += 1
	if shared > 0: out.append(["dv_shared", 0.3 * shared])
	if g.own_count(p) > g.own_count(t) * 3: out.append(["dv_size", -0.2])
	var sd: float = STANDING_PACT * float(TBStanding.stars(g, p) - 3)
	if sd != 0.0: out.append(["dv_standing", sd])
	out.append_array(loyalty_terms(g, t, p))
	var lng: float = -ACCESS_LONG_TERM * float(maxi(0, access_turns(turns) - ACCESS_LONG))
	if lng != 0.0: out.append(["dv_long", lng])
	return out

## grant (or, when asked, give) n passage through t's land for `turns` turns. `force` = the court has already said yes (a court answering an ask, a test)
static func access(g: TBGame, n: int, t: int, turns: int, force: bool = false) -> Dictionary:
	var why := access_why(g, n, t, turns)
	if why != "": return {"ok": false, "err": why}
	if g.human[t] == 0 and not force and not TBAI.accepts_access(g, t, n, turns): return {"ok": false, "err": "refused"}
	var tt := access_turns(turns)
	g.dp[n] = maxf(0.0, g.dp[n] - float(DP_ACCESS))
	g.access[n * g.N1 + t] = g.turn + tt
	g.log.append({"turn": g.turn, "kind": "access", "a": n, "b": t, "k": tt})
	return {"ok": true, "turns": tt}

# ---------------------------------------------------------------- royal marriages (rules >= 1)
const DP_MARRY := 3

static func can_marry(g: TBGame, a: int, b: int) -> bool:
	if a == b or a == g.rebel or b == g.rebel or g.alive[a] == 0 or g.alive[b] == 0: return false
	var r := g.get_rel(a, b)
	if deal_why(g, a, b, "marry") != "": return false
	return (r == D.REL_PEACE or r == D.REL_NAP) and TBRulers.is_hereditary(g, a) and TBRulers.is_hereditary(g, b) and g.overlord[a] == 0 and g.overlord[b] == 0

## the dynastic part of can_marry without the distance (for tests and previews)
static func can_marry_ignoring_distance(g: TBGame, a: int, b: int) -> bool:
	if a == b or a == g.rebel or b == g.rebel or g.alive[a] == 0 or g.alive[b] == 0: return false
	var r := g.get_rel(a, b)
	return (r == D.REL_PEACE or r == D.REL_NAP) and TBRulers.is_hereditary(g, a) and TBRulers.is_hereditary(g, b) and g.overlord[a] == 0 and g.overlord[b] == 0

static func marry(g: TBGame, n: int, t: int, force: bool = false) -> Dictionary:
	var dw := deal_why(g, n, t, "marry")
	if dw != "": return {"ok": false, "err": dw}
	if not can_marry(g, n, t): return {"ok": false, "err": "state"}
	if g.dp[n] < DP_MARRY: return {"ok": false, "err": "dp"}
	if g.has_truce(n, t) and g.human[t] == 0: return {"ok": false, "err": "truce"}
	if g.human[t] == 0 and not force and not TBAI.accepts_pact(g, t, n, D.REL_ALLY): return {"ok": false, "err": "refused"}
	g.dp[n] -= DP_MARRY
	g.set_rel(n, t, D.REL_MARRIAGE)
	g.grudge[n * g.N1 + t] = maxi(0, g.grudge[n * g.N1 + t] - 40); g.grudge[t * g.N1 + n] = maxi(0, g.grudge[t * g.N1 + n] - 40)
	g.log.append({"turn": g.turn, "kind": "marriage", "a": n, "b": t})
	befriend(g, n, t, 20, true)
	return {"ok": true}

## called when n's ruler changes: the marriage may lapse, or the match may bring a personal union under the stronger partner
static func on_succession(g: TBGame, n: int, rng: TBRng) -> void:
	for x in range(1, g.N1):
		if x == n or g.alive[x] == 0 or g.get_rel(n, x) != D.REL_MARRIAGE: continue
		var roll := rng.next()
		if roll < 0.22 and g.overlord[n] == 0 and g.overlord[x] == 0 and g.own_count(x) * 10 >= g.own_count(n) * 8 and g.human[n] == 0:
			g.overlord[n] = x; g.tribute[n] = 0; g.liberty[n] = 0.0
			g.log.append({"turn": g.turn, "kind": "union", "a": x, "b": n})
		elif roll < 0.5:
			g.set_rel(n, x, D.REL_PEACE)
			g.log.append({"turn": g.turn, "kind": "marriage_end", "a": n, "b": x})
		return

static func ai_marry(g: TBGame, n: int) -> void:
	if g.dp[n] < DP_MARRY + 1.0 or g.rng.next() > 0.04 or not TBRulers.is_hereditary(g, n): return
	for o in range(1, g.N1):
		if o != n and can_marry(g, n, o) and g.human[o] == 0 and g.own_count(o) >= 6 and (offer_fit(g, n, o, "marry") >= 0.5):
			marry(g, n, o); return


# ---------------------------------------------------------------- offers from AI nations to human players (rules >= 1)
static func _offer_valid(g: TBGame, from: int, to: int, what: String) -> bool:
	if g.alive[from] == 0 or g.alive[to] == 0: return false
	var r := g.get_rel(from, to)
	match what:
		"nap": return r == D.REL_PEACE
		"ally": return (r == D.REL_NAP or (r == D.REL_PEACE and g.dp[from] >= D.DP_ALLY)) and ally_room(g, from, to) == ""
		"trade":
			if not (r != D.REL_WAR and not TBTrade.has(g, from, to) and g.trade_cnt[from] < TBTrade.max_deals(g, from) and g.trade_cnt[to] < TBTrade.max_deals(g, to)): return false
			if g.human[from] == 0:                                    # the court that offers a route is the one that pays for it, so it must be able to
				var v := TBTrade.yield_of(g, from, to)
				return g.gold[from] >= float(TBTrade.fee_gold(v, g, from)) and g.manpower[from] >= float(TBTrade.fee_men(v, g)) and float(TBTrade.means(g, from, v)["m"]) >= 0.4
			return true
		"marry": return can_marry(g, from, to)
		"peace": return r == D.REL_WAR
	return false

## rules >= 3: the AI court that proposed a route pays for it
static func _pay_route(g: TBGame, from: int, to: int) -> void:
	if g.human[from] != 0: return
	var v := TBTrade.yield_of(g, from, to)
	g.gold[from] = maxf(0.0, g.gold[from] - float(TBTrade.fee_gold(v, g, from))); g.manpower[from] = maxf(0.0, g.manpower[from] - float(TBTrade.fee_men(v, g)))

static func accept_offer(g: TBGame, from: int, to: int, what: String) -> void:
	if not _offer_valid(g, from, to, what): return
	match what:
		"nap":
			g.set_rel(from, to, D.REL_NAP); g.nap_expiry[mini(from, to) * g.N1 + maxi(from, to)] = g.turn + 20
			befriend(g, from, to, 8, false)
		"ally": g.set_rel(from, to, D.REL_ALLY); g.log.append({"turn": g.turn, "kind": "ally", "a": from, "b": to}); befriend(g, from, to, 16, true)
		"peace": g.apply({"cmd": "peace", "n": to, "t": from, "kind": "white", "_force": true})
		"trade":
			_pay_route(g, from, to)
			TBTrade.set_deal(g, from, to, true); g.log.append({"turn": g.turn, "kind": "trade", "a": from, "b": to}); befriend(g, from, to, 5, false)
		"marry":
			g.set_rel(from, to, D.REL_MARRIAGE); g.log.append({"turn": g.turn, "kind": "marriage", "a": from, "b": to}); befriend(g, from, to, 20, true)

## How often AI courts write to a human (per AI nation per turn: about one proposal every other turn in a world of ninety), and how: by how friendly they are to you (TBVision.friendliness)
##   trade deal, above AUTO_FRIEND: the route simply opens (a notice says so); AUTO_FRIEND down to ASK_FRIEND: a proposal to accept or decline; below: a quiet notice with their
##   flag, which you may tap to accept (and leave to lapse at the turn's end, which declines it). Pacts, alliances and marriages: a proposal from ASK_FRIEND up, a quiet notice below.
##   A proposal that asks for an answer (not a quiet notice) is held back until PROMPT_GAP turns have passed since the last one.
const OFFER_P := 0.0075
const AUTO_FRIEND := 70
const ASK_FRIEND := 50
const PROMPT_GAP := 3
## The player's peace (docs/PACE.md): a court does not put the same question again for ASK_AGAIN turns after an answer, no two courts write within OFFER_GAP turns of each other,
## and an enemy whose peace was refused waits PEACE_AGAIN turns. Read from the log, where every answer (and every question left unanswered) is written.
const ASK_AGAIN := 24
const OFFER_GAP := 4
const PEACE_AGAIN := 8

## turns since h last answered: the court n (0 = any court) about `what` ("" = any pact); 999 = not within `back` turns
static func answered_ago(g: TBGame, h: int, n: int, what: String, back: int) -> int:
	var i: int = g.log.size() - 1
	while i >= 0 and int(g.log[i].get("turn", 0)) >= g.turn - back:
		var l: Dictionary = g.log[i]; i -= 1
		if not String(l.get("kind", "")) in ["offer_yes", "offer_no"] or int(l.get("b", 0)) != h or (n != 0 and int(l.get("a", 0)) != n): continue
		if (what == "" and String(l.get("id", "")) != "peace") or String(l.get("id", "")) == what: return g.turn - int(l["turn"])
	return 999
## something already waits for h's answer in a window of its own this turn
static func has_window(g: TBGame, h: int) -> bool:
	for e in g.pending: if int(e["n"]) == h and not TBEvents.is_news(e) and (String(e["kind"]) != "prop" or not bool(e.get("soft", false))): return true
	return false

static func ai_offer(g: TBGame, n: int) -> void:
	if g.human[n] != 0 or n == g.rebel or g.rng.next() > OFFER_P: return
	var pers: Dictionary = D.PERSONALITIES[g.personality[n]]
	if float(pers["dipl"]) < 0.4: return
	for h in g.humans():
		if g.alive[h] == 0 or g.grudge[n * g.N1 + h] >= 20 or g.get_rel(n, h) == D.REL_WAR: continue
		var busy := false
		for e in g.pending: if int(e["n"]) == h and e["kind"] == "prop": busy = true
		if busy: return
		if answered_ago(g, h, 0, "", OFFER_GAP) < OFFER_GAP: return
		var distant: bool = contact(g, n, h) == "far" and TBStanding.stars(g, n) < 4          # a small court at the other end of the world has goods to sell, not pacts to sign
		var kinds: Array = []
		var wts: Array = []
		for w in ["nap", "ally", "trade", "marry"]:
			if distant and w != "trade": continue
			if _offer_valid(g, n, h, w) and answered_ago(g, h, n, w, ASK_AGAIN) == 999:
				var wt: float = offer_fit(g, n, h, w)           # rules 4: only what a court that knows of you would offer
				if wt > 0.0: kinds.append(w); wts.append(wt)
		if kinds.is_empty(): continue
		var what: String = kinds[g.rng.randi_n(kinds.size())]
		var tot := 0.0
		for x in wts: tot += float(x)
		var roll: float = g.rng.next() * tot
		what = kinds[kinds.size() - 1]
		for i in kinds.size():
			roll -= float(wts[i])
			if roll <= 0.0: what = kinds[i]; break
		var f: int = TBVision.friendliness(g, h, n)                       # how warmly n regards h
		if what == "trade" and f > AUTO_FRIEND:
			_pay_route(g, n, h)
			TBTrade.set_deal(g, n, h, true); g.log.append({"turn": g.turn, "kind": "trade", "a": n, "b": h})
			return
		var asks: bool = f >= ASK_FRIEND and what in ["ally", "marry"] and not has_window(g, h)          # a pact of peace or a trade route is a notice at the edge; only what binds for good opens a window
		if asks and g.turn - g.offer_cd[h] < PROMPT_GAP: asks = false      # not another prompt so soon: it comes as a quiet notice instead
		if asks: g.offer_cd[h] = g.turn
		g.ev_uid += 1
		g.pending.append({"uid": g.ev_uid, "n": h, "kind": "prop", "id": what, "from": n, "icon": "🤝", "cat": "", "count": 2, "soft": not asks})
		return

## An enemy who is winning against a player puts his terms before him (land he holds, tribute, submission), by what he went to war for. Saying no is allowed, and the war goes on;
## but not for ever: with most of his country in the enemy's hands (DICTATE points) one refusal is the last, and so is the second one of a war that has gone on for LAST_WORD turns
## without his winning back what was asked. Then the winner takes what his score pays for.
const TERMS_SCORE := 12                 # the war score from which an enemy asks for something
const TERMS_TURNS := 8                  # ...once the war has lasted this long
const TERMS_GAP := 8                    # turns between the terms of one enemy and those of another: a war with five is not five windows in a row
const LAST_WORD := 24
const DICTATE := 75                     # the score at which he no longer needs a signature
const DICTATE_EASY := 90

static func dictate_at(g: TBGame) -> int: return DICTATE_EASY if float(g.diff["aiAggr"]) < 1.0 else DICTATE

## what n would ask of h now: a deal for TBPeace, {} = nothing worth asking for. It asks for less than it could take by force, so that signing is worth something
static func terms(g: TBGame, n: int, h: int, full: bool = false) -> Dictionary:
	var ws: int = g.war_score[n * g.N1 + h]
	if ws < TERMS_SCORE: return {}
	var can_vassal: bool = g.overlord[h] == 0 and g.overlord[n] == 0 and float(ws) >= TBPeace.VASSAL_PTS
	if TBAims.kind_of(g, n, h) == TBAims.VASSAL and can_vassal: return {"provs": [], "gold": 0, "vassal": true, "disarm": false}
	var bud: float = TBPeace.budget(g, n, h)
	var deal := TBPeace.auto_deal(g, n, h, bud if full else bud * 0.7)
	if (deal["provs"] as Array).is_empty(): deal["gold"] = mini(TBPeace.gold_room(g, h), int(bud * 0.4))
	return {} if (deal["provs"] as Array).is_empty() and int(deal["gold"]) < 3 else deal

## how often h has refused the terms of n in this war
static func refused_terms(g: TBGame, n: int, h: int) -> int:
	var since: int = g.turn - g.war_turns[n * g.N1 + h] - 1
	var k := 0
	var i: int = g.log.size() - 1
	while i >= 0 and int(g.log[i].get("turn", 0)) >= since:
		var l: Dictionary = g.log[i]; i -= 1
		if String(l.get("kind", "")) == "offer_no" and String(l.get("id", "")) == "deal" and int(l.get("a", 0)) == n and int(l.get("b", 0)) == h: k += 1
	return k

## will the next refusal be the last: the window that asks says so
static func final_offer(g: TBGame, n: int, h: int) -> bool:
	var said: int = refused_terms(g, n, h)
	return g.war_score[n * g.N1 + h] >= dictate_at(g) or (said >= 1 and g.war_turns[n * g.N1 + h] + PEACE_AGAIN >= LAST_WORD)

static func ai_terms(g: TBGame, n: int) -> void:
	if g.human[n] != 0 or n == g.rebel or g.war_cnt[n] == 0: return
	for h in g.humans():
		if g.alive[h] == 0 or g.get_rel(n, h) != D.REL_WAR: continue
		var ws: int = g.war_score[n * g.N1 + h]
		if ws < TERMS_SCORE or ws - g.war_score[h * g.N1 + n] < 10 or g.war_turns[n * g.N1 + h] < TERMS_TURNS: continue
		var said: int = refused_terms(g, n, h)
		var most: bool = ws >= dictate_at(g)
		if (said >= 1 and most) or (said >= 2 and g.war_turns[n * g.N1 + h] >= LAST_WORD and answered_ago(g, h, n, "deal", PEACE_AGAIN) >= PEACE_AGAIN):
			var d := terms(g, n, h, most)
			if d.is_empty(): continue
			if bool(g.apply({"cmd": "peaceDeal", "n": n, "t": h, "provs": d["provs"], "gold": d["gold"], "vassal": 1 if d["vassal"] else 0, "disarm": 0, "_force": true}).get("ok", false)):
				g.log.append({"turn": g.turn, "kind": "dictated", "a": n, "b": h, "k": (d["provs"] as Array).size()}); TBAims.clear(g, n)
			return
		if answered_ago(g, h, n, "deal", PEACE_AGAIN) < PEACE_AGAIN or answered_ago(g, h, 0, "deal", TERMS_GAP) < TERMS_GAP or has_window(g, h): continue
		if not TBAims.met(g, n, h) and TBAims.kind_of(g, n, h) != TBAims.NONE and said == 0 and TBRulers._h(g, n, 73).next() > 0.35: continue        # not done yet: he would rather take more first
		var deal := terms(g, n, h)
		if deal.is_empty(): continue
		TBAccords.propose(g, {"cmd": "peaceDeal", "n": n, "t": h, "provs": deal["provs"], "gold": deal["gold"], "vassal": 1 if deal["vassal"] else 0, "disarm": 0})
		return

## a nation that is losing a war against a human sues for white peace (hash roll: the main RNG stream is untouched)
static func ai_peace_offer(g: TBGame, n: int) -> void:
	if g.human[n] != 0 or n == g.rebel: return
	for h in g.humans():
		if g.alive[h] == 0 or g.get_rel(n, h) != D.REL_WAR: continue
		var losing: bool = g.war_score[h * g.N1 + n] >= 20 or g.war_turns[n * g.N1 + h] >= 14
		if not losing or not TBAI.accepts_peace(g, n, h, "white"): continue
		if TBRulers._h(g, n, 71).next() > 0.3 or answered_ago(g, h, n, "peace", PEACE_AGAIN) < PEACE_AGAIN or has_window(g, h): continue
		var busy := false
		for e in g.pending: if int(e["n"]) == h and e["kind"] == "prop": busy = true
		if busy: return
		g.ev_uid += 1
		g.pending.append({"uid": g.ev_uid, "n": h, "kind": "prop", "id": "peace", "from": n, "icon": "🕊", "cat": "", "count": 2})
		return

## once per turn, after unanswered prompts were cleared: AI nations may make offers to humans
static func offers_turn(g: TBGame) -> void:
	if g.humans().is_empty(): return
	for n in range(1, g.N1):
		if g.alive[n] != 0 and g.human[n] == 0:
			ai_terms(g, n)
			ai_offer(g, n)
			ai_peace_offer(g, n)


# ---------------------------------------------------------------- ultimatums (rules >= 1)
## demand a border province without declaring war: yield and it changes hands quietly; refuse and the demander gets a free casus belli
const DP_ULT := 2
const STANDING_PACT := 0.10      # rules 4: each star above (below) three adds (takes) this from a court weighing a pact with you
const STANDING_ULT := 0.35       # rules 4: a one-star country must be this much weaker to be pressed less hard; a five-star one this much stronger before it yields
const ULT_RATIO := 2.4          # an AI target yields when the demander is this much stronger (allies of the target count)

static func power(g: TBGame, n: int) -> float:
	var s := 0.0
	for p in g.owned(n): s += g.army[p]
	return s * g.combat_mul(n)

## the strength ratio at which t yields to a demand of n: a high-standing country holds out longer, a low-standing one folds sooner (rules 4)
static func ult_need(g: TBGame, n: int, t: int, base: float) -> float:
	return base + STANDING_ULT * float(TBStanding.stars(g, t) - 3) * 0.5 - STANDING_ULT * float(TBStanding.stars(g, n) - 3) * 0.25

static func ult_ratio(g: TBGame, n: int, t: int) -> float:
	var theirs := power(g, t)
	for o in range(1, g.N1):
		if o != n and g.alive[o] != 0 and g.get_rel(t, o) == D.REL_ALLY: theirs += 0.6 * power(g, o)
	var liege := TBWar.liege_of(g, t, n)
	if liege != 0 and g.get_rel(t, liege) != D.REL_ALLY: theirs += power(g, liege)                # he comes for certain
	return power(g, n) / maxf(1.0, theirs)

static func borders(g: TBGame, n: int, p: int) -> bool:
	for i in range(g.nb_off[p], g.nb_off[p + 1]):
		if g.nb_sea[i] == 0 and g.controller(g.nb[i]) == n: return true
	return false

static func can_ultimatum(g: TBGame, n: int, t: int, p: int) -> String:
	if n == t or t <= 0 or t >= g.N1 or t == g.rebel or n == g.rebel: return "target"
	if p < 0 or p >= g.P or g.alive[t] == 0 or g.owner[p] != t or g.controller(p) != t: return "target"
	if g.get_rel(n, t) != D.REL_PEACE: return "notpeace"
	if g.has_truce(n, t): return "truce"
	if g.overlord[n] == t or g.overlord[t] == n: return "vassal"
	if g.capital[p] != 0: return "capital"
	if not borders(g, n, p): return "notadjacent"
	return ""

## the province of t that n would most like: highest value among those touching n's land
static func ult_target(g: TBGame, n: int, t: int) -> int:
	var best := -1; var bv := -1.0
	for p in g.owned(t):
		if can_ultimatum(g, n, t, p) != "": continue
		var v := g.province_value(p)
		if v > bv: bv = v; best = p
	return best

static func ultimatum(g: TBGame, n: int, t: int, p: int) -> Dictionary:
	var why := can_ultimatum(g, n, t, p)
	if why != "": return {"ok": false, "err": why}
	if g.human[n] != 0 and g.dp[n] < DP_ULT: return {"ok": false, "err": "dp"}
	if g.human[t] != 0:
		for e in g.pending:
			if int(e["n"]) == t and e["kind"] == "prop" and e["id"] == "ultimatum" and int(e["from"]) == n: return {"ok": false, "err": "asked"}      # one demand at a time, and it is paid for once
	g.dp[n] = maxf(0.0, g.dp[n] - DP_ULT)
	if g.human[t] != 0:
		g.ev_uid += 1
		g.pending.append({"uid": g.ev_uid, "n": t, "kind": "prop", "id": "ultimatum", "from": n, "p": p, "icon": "📜", "cat": "", "count": 2})
		return {"ok": true, "result": "pending"}
	if ult_ratio(g, n, t) >= ult_need(g, n, t, ULT_RATIO): return resolve_ultimatum(g, n, t, p, true)
	return resolve_ultimatum(g, n, t, p, false)

static func resolve_ultimatum(g: TBGame, n: int, t: int, p: int, yielded: bool) -> Dictionary:
	if g.alive[n] == 0 or g.alive[t] == 0 or g.get_rel(n, t) != D.REL_PEACE: return {"ok": false, "err": "gone"}
	if yielded:
		if g.owner[p] == t and g.capital[p] == 0: g.cede(p, n)
		hurt(g, t, n, 25)
		g.truce[n * g.N1 + t] = g.turn + 8; g.truce[t * g.N1 + n] = g.turn + 8
		g.log.append({"turn": g.turn, "kind": "ultimatum", "a": n, "b": t, "p": p, "k": "yield"})
		return {"ok": true, "result": "yield"}
	g.log.append({"turn": g.turn, "kind": "ultimatum", "a": n, "b": t, "p": p, "k": "refuse"})
	var r := g.apply({"cmd": "declareWar", "n": n, "t": t, "_ult": true})
	return {"ok": r["ok"], "result": "war"}

## an aggressive AI that is clearly stronger sometimes presents a demand before reaching for the sword
static func ai_ultimatum(g: TBGame, n: int, aggr: float) -> void:
	if g.human[n] != 0 or n == g.rebel or aggr < 0.5 or g.mp[n] < 1: return
	if TBRulers._h(g, n, 61).next() > 0.04: return
	var best := -1; var bt := 0; var br := 0.0
	var seen := {}
	var mine := power(g, n)
	for p in g.owned(n):
		for i in range(g.nb_off[p], g.nb_off[p + 1]):
			var q: int = g.nb[i]; var t := g.owner[q]
			if t == 0 or t == n or seen.has(t): continue
			seen[t] = true
			var most: float = mine / maxf(1.0, power(g, t))                    # without his allies: if that is not enough, counting them cannot help
			if most < br: continue
			var need := ult_need(g, n, t, ULT_RATIO - 0.4 if g.human[t] != 0 else ULT_RATIO)
			if most < need: continue
			var rr := ult_ratio(g, n, t)
			if rr < need or rr < br: continue
			var tp := ult_target(g, n, t)
			if tp < 0: continue
			best = tp; bt = t; br = rr
	if best >= 0:
		g.dp[n] += DP_ULT                  # AI nations do not pay diplomacy points for this
		ultimatum(g, n, bt, best)
