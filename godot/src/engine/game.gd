## Core simulation state + rules. Pure data (typed arrays), no Nodes, deterministic (seeded RNG).
## Province index p in [0,P). Nation index n in [1,N]; 0 = neutral. ALL mutation goes through apply().
class_name TBGame
extends RefCounted

const D = preload("res://src/engine/data.gd")

var world: TBWorld
var P: int
var N: int
var N1: int
var rng: TBRng
var seed_value: int
var pk: float = 1.0              # rules 5: how many times bigger a province's people are than in the old tables (about 140 a province); amounts written for the old scale are multiplied by it
var scale: int = 30             # rules 5: real people per game person (10 in the old eras, 20 gunpowder to Victorian, 30 from WW1; TBPopData)
var difficulty: String
var diff: Dictionary
var turn: int = 1
var year: int
var month_idx: int = 0
var era_id: String
var over: bool = false
var winner: int = 0
var victory_kind: String = ""
var human_id: int = 0
var rebel: int

# nations
var nat_name: PackedStringArray
var nat_code: PackedStringArray
var gold := PackedFloat32Array()
var manpower := PackedFloat32Array()
var mp := PackedFloat32Array()
var dp := PackedFloat32Array()
var tech_level := PackedFloat32Array()
var research := PackedFloat32Array()
var intel := PackedFloat32Array()      # covert-ops resource (rules >= 1)
var liberty := PackedFloat32Array()
var era := PackedByteArray()
var regime := PackedByteArray()
var personality := PackedByteArray()
var alive := PackedByteArray()
var human := PackedByteArray()
var cap_lost := PackedByteArray()
var tribute := PackedByteArray()
var infamy := PackedFloat32Array()    # rules >= 1: raised by unjustified wars and conquest; >= 25 forms a coalition (engine/diplomacy.gd)
var coalition := PackedByteArray()
var realm_done := PackedByteArray()   # N1 * TBRealms.count(): 1 = unified (engine/realms.gd)
var trade := PackedByteArray()        # N1*N1 symmetric: 1 = trade deal (engine/trade.gd)
var trade_cnt := PackedByteArray()
var doctrine := PackedByteArray()             # TBDoctrine: 0 none, 1 martial, 2 mercantile, 3 administrative
var path_own := PackedByteArray()             # TBPath, per nation: which own path its tree carries (fixed at the start), the step at work + 1, the turns it still takes, the finished steps as bits
var path_cur := PackedByteArray()
var path_left := PackedByteArray()
var path_done := PackedInt32Array()
var dec_until := PackedInt32Array()   # N1 * TBDecisions.LIST.size(): turn when a decision's effect ends
var core := PackedInt32Array()        # province -> original owner (rules >= 1: casus belli 'reclaim')
var capital_of := PackedInt32Array()
var overlord := PackedInt32Array()
var last_war_turn := PackedInt32Array()
var color := PackedInt32Array()
var budget := PackedByteArray()     # N1*4 : tax, goods, research, invest (%)
var rel := PackedByteArray()        # N1*N1
var truce := PackedInt32Array()     # N1*N1 expiry turn
var access := PackedInt32Array()    # N1*N1: the last turn on which nation a's armies may cross b's land (b granted it); 0 = never. Read through has_access()
var see_until := PackedInt32Array() # N1*N1: the turn until which nation a sees the armies of nation b (a spy report; rules >= 1, see TBVision)
var war_score := PackedInt32Array() # N1*N1
var war_turns := PackedInt32Array() # N1*N1
var grudge := PackedByteArray()     # N1*N1: grudge[a*N1+b] is how much a resents b (0..100, cools one point a turn)
var _dist_cap := PackedInt32Array()     # per province: the capital its cached distance (below) was measured to; derived, never saved, always exact (same float64 the formula gives)
var _dist_val := PackedFloat64Array()
var net_ema := PackedFloat32Array() # rules >= 3: each nation's net income, smoothed over about 7 turns (0 = no history yet): the 'persistent income' that trade routes need
var vic_hold := {}                  # rules >= 3: consecutive turns a player has held each victory condition ("<nation>:<id>" -> turns)
var war_cnt := PackedInt32Array()   # per nation: number of ALIVE enemies it is at war with (incremental)

# provinces
var owner := PackedInt32Array()
var occupier := PackedInt32Array()
var occ_turns := PackedByteArray()     # consecutive turns a province has been occupied (rules>=1: long occupation annexes)
var army := PackedInt32Array()
var pop := PackedInt32Array()
var dev := PackedByteArray()
var econ := PackedByteArray()
var stab := PackedByteArray()
var happy := PackedByteArray()
var defense := PackedByteArray()
var move_fx: Array = []                       # [from, to, nation] marches the AI made this turn (view only, not saved): the interface shows those in sight
var battle_fx: Array = []                     # [from, to, attacker_won, attacker, defender] this turn, humans involved (view only, not saved)
var worth_prev := PackedFloat32Array()            # rules >= 4: the worth of each province at the start of the last turn (the trend)
var proj_kind := PackedByteArray()               # rules >= 4: the investment project running in each province (TBInvest.PROJECTS, 0 = none)
var proj_left := PackedByteArray()               # ... and the turns it still has to run
var inv_e := PackedFloat32Array()                 # rules >= 4: progress (0..1) of each province towards its next economy / development level (TBInvest)
var inv_d := PackedFloat32Array()
var war_pts := PackedFloat32Array()             # rules >= 4: score earned in the field against each enemy (battles, sieges, capitals), N1*N1; the war score adds the land held and the enemy's exhaustion
var unrest := PackedInt32Array()                # rules >= 4: resistance of an occupied province, 0-100; at 100 it rises and throws the occupier out
var siege := PackedInt32Array()                 # rules >= 4: turns left before a fortress taken in the field falls (0 = not besieged); the owner keeps the province until then
var morale := PackedFloat32Array()              # rules >= 4: how well each nation's armies hold (TBWar)
var exh := PackedFloat32Array()                 # rules >= 4: war exhaustion of each nation, 0-100 (TBWar)
var lost_turn := PackedInt32Array()             # rules >= 4: men each nation lost in battle this turn (feeds exhaustion)
var aim_kind := PackedInt32Array()             # rules >= 5: what each AI state fights for (TBAims) and against whom, since when
var aim_t := PackedInt32Array()
var aim_since := PackedInt32Array()
var stage := PackedInt32Array()                 # rules >= 5: the lineage stage a nation stands in + 1 (0 = none; TBLineage)
var claim := PackedInt32Array()                 # province -> the nation holding a historical claim on it from forming a lineage stage (0 = none)
var ident_rev: int = 0                          # bumped when a nation takes a new identity (names, flags and colours are re-read)
var inst := PackedInt32Array()                  # rules >= 5: province -> bits of the institutions that have reached it (TBInstitutions)
var inst_ok := PackedInt32Array()               # nation -> bits of the institutions it has embraced
var inst_seen := PackedByteArray()              # institution -> 1 once it has been born
var inst_share := PackedFloat32Array()          # institution -> the world's share of provinces that carry it (derived)
var inst_rev: int = 0
var est_loy := PackedFloat32Array()            # rules >= 5: nation * 4 + estate -> loyalty 0..100 (TBEstates)
var reg_last := PackedInt32Array()              # nation -> turn of its last change of government (rules >= 5)
var est_priv := PackedByteArray()              # nation * 4 + estate -> privileges granted
var works := PackedInt32Array()                 # rules >= 5: levels of every state work, N1 * TBWorks.COUNT (TBWorks)
var levy := PackedInt32Array()                  # rules >= 4: the men each province can still raise (see levy_cap); the nation's manpower is their sum
var gen := PackedInt32Array()                 # generals (rules >= 1): see TBGenerals
var tired := PackedByteArray()                # attacks the men standing in a province have made this turn (TBTactics); back to 0 at the end of the turn
var terrain := PackedByteArray()
var building := PackedByteArray()
var b_level := PackedByteArray()
var b_building := PackedByteArray()
var b_turns := PackedByteArray()
var b_lv := PackedByteArray()          # rules >= 2: building levels, NB per province (index p * NB + type - 1). building / b_level then mirror the province's main building for the old single view
var capital := PackedByteArray()
var discoverable := PackedByteArray()

# adjacency incl. sea links (CSR)
var nb_off := PackedInt32Array()
var nb := PackedInt32Array()
var nb_sea := PackedByteArray()

# ownership index (CSR) – rebuilt lazily
var own_start := PackedInt32Array()
var own_list := PackedInt32Array()
var own_dirty: bool = true

# events (rules >= 1)
var offer_cd := PackedInt32Array()      # per nation: the turn a human last had a proposal that asked for an answer (TBDiplo.ai_offer paces them)
var marches: Array = []                 # standing march orders {n, at, to, k}: the army in `at` walks on toward `to`, one stride per end of turn (TBMarch)
var march_fx: Array = []                # [from, to, result, nation] strides made at the last end of turn (view only, not saved)
var asks: Array = []                    # requests to AI courts waiting for next turn's answer (TBAsks)
var pending: Array = []                 # prompts awaiting a human choice: {uid, n, kind, id, ...}
var ev_fired: Dictionary = {}           # scheduled event id -> true
var ev_last: Dictionary = {}            # "nation:event" -> turn last fired
var ev_last_any := PackedInt32Array()
var ev_uid: int = 0
var start_year: int = 2024
var start_month: int = 0
var trade_bonus := PackedInt32Array()   # extra gold granted next turn
var combat_bonus := PackedFloat32Array()
var combat_turns := PackedByteArray()

var dirty_flag := PackedByteArray()
var dirty_list := PackedInt32Array()
var rel_dirty := PackedInt32Array()   # canonical (min*N1+max) pairs whose relation changed since last take (net deltas)
var log: Array = []
var stats: Array = []                # TBStats samples (statistics screen)
var hist: Array = []                 # TBHistory: who gained and lost land, turn by turn (the replay in the Annals)
var hist_base := PackedInt32Array()  # ... the map the story starts from, the map of its last record, and the turn and year it starts
var hist_last := PackedInt32Array()
var hist_t0: int = 0
var hist_y0: int = 0
var glory: Dictionary = {}           # TBGlory: what each player is working on, his renown, his deeds (players only)
# rulers (rules >= 1): see engine/rulers.gd
var r_name := PackedStringArray()    # "rn:<idx>" (procedural, i18n) or "English|Russian" (historical)
var r_num := PackedByteArray()
var r_born := PackedInt32Array()     # turn of birth (negative = before start)
var r_since := PackedInt32Array()    # turn of accession
var r_adm := PackedByteArray()
var r_dip := PackedByteArray()
var r_mil := PackedByteArray()
var r_trait := PackedByteArray()
var nap_expiry: Dictionary = {}
var occ_rev: int = 0
# rules >= 1 economy / world state (all derived each tick, kept so a save round-trips)
var infl: float = 0.0                # share of every treasury lost to inflation this turn
var world_y: float = 0.0             # gross income of all living nations, last tick
var econ_goal: float = 0.0           # income share Economic Supremacy needs (set from the era's start)
var tech_top: float = 0.0            # best tech level, second best, mean (last tick)
var tech_second: float = 0.0
var tech_avg: float = 0.0
var tech_start_top: float = 0.0      # best tech level when the game began
var aggr_level: int = 1              # TBData.AGGRESSION index: how warlike the AI world is
var reb_age := PackedByteArray()     # turns a province has been held by rebels
var reb_from := PackedInt32Array()   # who it rebelled from
var own_since := PackedInt32Array()  # turn the current owner took the province (conquered land is unruly until it is assimilated)

func _init(w: TBWorld, era_pack: Dictionary, opts: Dictionary = {}) -> void:
	world = w
	P = w.P
	seed_value = int(opts.get("seed", 1))
	aggr_level = clampi(int(opts.get("aggression", 1)), 0, D.AGGRESSION.size() - 1)
	rng = TBRng.new(seed_value)
	difficulty = String(opts.get("difficulty", "normal"))
	diff = D.DIFFICULTY.get(difficulty, D.DIFFICULTY["normal"])
	var has_era := not era_pack.is_empty()
	year = int(era_pack["year"]) if has_era else 2024
	era_id = String(era_pack["id"]) if has_era else "modern"

	# ---- nations ----
	nat_name = PackedStringArray(["—"])
	nat_code = PackedStringArray([""])
	owner.resize(P)
	if has_era:
		for n in era_pack["nations"]:
			nat_name.append(String(n["name"]))
			nat_code.append(String(n["id"]))
		var eo: Array = era_pack["owner"]
		for i in P:
			owner[i] = int(eo[i])
	else:
		var map := PackedInt32Array()
		map.resize(w.nat_code.size())
		for k in w.nat_code.size():
			if w.nat_code[k] != "":
				nat_name.append(w.nat_name[k]); nat_code.append(w.nat_code[k])
				map[k] = nat_name.size() - 1
		for i in P:
			owner[i] = map[w.prov_nat[i]]
	rebel = nat_name.size()
	nat_name.append("Rebels"); nat_code.append("XRB")
	N = nat_name.size() - 1
	N1 = N + 1

	# ---- provinces ----
	levy.resize(P); occupier.resize(P); army.resize(P); pop.resize(P); occ_turns.resize(P); gen.resize(P); reb_age.resize(P); reb_from.resize(P); own_since.resize(P)
	for a in [tired, dev, econ, stab, happy, defense, terrain, building, b_level, b_building, b_turns, capital, discoverable, dirty_flag]:
		a.resize(P)
	b_lv.resize(P * NB)
	if has_era:
		for p in era_pack.get("discoverable", []):
			discoverable[int(p)] = 1
	for p in P:
		army[p] = 15 + rng.randi_n(25)
		army[p] = 0                                               # rules 5: armies are filled in below, in the capital only
		pop[p] = 80 + rng.randi_n(120)
		dev[p] = 1 + rng.randi_n(3)
		econ[p] = 1 + rng.randi_n(3)
		happy[p] = 55 + rng.randi_n(20)
		stab[p] = 70 + rng.randi_n(22)
		var h: int = TBRng.hash_str(w.id[p]) % D.TERRAIN_TOTAL
		var t := 0
		while t < D.TERRAIN_WEIGHT.size() - 1:
			h -= D.TERRAIN_WEIGHT[t]
			if h < 0:
				break
			t += 1
		terrain[p] = int(w.terr[p]) if (w.terr.size() == P) else t           # rules 3: the lie of the land; older rules keep the hash the reference engine uses

	# ---- nation arrays ----
	for a in [gold, manpower, mp, dp, tech_level, research, liberty]:
		a.resize(N1)
	for a in [era, regime, personality, alive, human, cap_lost, tribute]:
		a.resize(N1)
	for a in [capital_of, overlord, last_war_turn, color]:
		a.resize(N1)
	capital_of.fill(-1); last_war_turn.fill(-99)
	budget.resize(N1 * 4); rel.resize(N1 * N1); grudge.resize(N1 * N1)
	truce.resize(N1 * N1); access.resize(N1 * N1); war_score.resize(N1 * N1); war_turns.resize(N1 * N1); see_until.resize(N1 * N1); offer_cd.resize(N1); offer_cd.fill(-99)
	own_start.resize(N1 + 1); own_list.resize(P); war_cnt.resize(N1)
	intel.resize(N1); intel.fill(5.0)
	trade.resize(N1 * N1); trade_cnt.resize(N1); doctrine.resize(N1); path_own.resize(N1); path_cur.resize(N1); path_left.resize(N1); path_done.resize(N1); net_ema.resize(N1)
	siege.resize(P); unrest.resize(P); war_pts.resize(N1 * N1); inv_e.resize(P); inv_d.resize(P); worth_prev.resize(P); proj_kind.resize(P); proj_left.resize(P)
	morale.resize(N1); morale.fill(TBWar.MORALE_START); exh.resize(N1); lost_turn.resize(N1)
	_dist_cap.resize(P); _dist_cap.fill(-1); _dist_val.resize(P)
	stage.resize(N1); claim.resize(P); inst.resize(P); inst_ok.resize(N1); inst_seen.resize(16); est_loy.resize(N1 * 4); est_priv.resize(N1 * 4); reg_last.resize(N1); reg_last.fill(-999)
	works.resize(N1 * TBWorks.COUNT); aim_kind.resize(N1); aim_t.resize(N1); aim_since.resize(N1); infamy.resize(N1); coalition.resize(N1); dec_until.resize(N1 * TBDecisions.LIST.size())
	r_name.resize(N1); r_born.resize(N1); r_since.resize(N1)
	for a in [r_num, r_adm, r_dip, r_mil, r_trait]:
		a.resize(N1)
	ev_last_any.resize(N1); ev_last_any.fill(-99); trade_bonus.resize(N1); combat_bonus.resize(N1); combat_turns.resize(N1)
	start_year = year
	for n in range(1, N1):
		gold[n] = 45 + rng.randi_n(35)
		manpower[n] = 55 + rng.randi_n(40)
		mp[n] = 6; dp[n] = 4
		tech_level[n] = 0.1 + rng.next() * 0.3
		regime[n] = D.REGIME_REBELS if n == rebel else D.REGIME_POOL[(n - 1) % D.REGIME_POOL.size()]
		personality[n] = TBRng.hash_str(nat_code[n]) % D.PERSONALITIES.size()
		budget[n * 4] = 50; budget[n * 4 + 1] = 20; budget[n * 4 + 2] = 15; budget[n * 4 + 3] = 15
		color[n] = gen_wash(n)
	nb_off = w.nb_off.duplicate(); nb = w.nb.duplicate(); nb_sea.resize(w.nb.size())
	var have_sea: bool = not w.nbx.is_empty()
	rebuild_owned()
	for n in range(1, N1):
		alive[n] = 1 if (n != rebel and own_count(n) > 0) else 0  # init only (no relations yet)
		if alive[n]:
			reassign_capital(n)
	for n in range(1, N1):
		era[n] = mini(4, int(floor(tech_level[n])))
	if has_era:
		var base: float = D.ERA_TECH_BASE.get(era_id, 0.0)
		for n in range(1, N1):
			tech_level[n] = minf(5.0, base + rng.next() * 0.3)
			era[n] = mini(4, int(floor(tech_level[n])))
	else:
		# the modern world starts technologically modern (rules 0 kept the legacy ancient-tech baseline)
		for n in range(1, N1):
			tech_level[n] = 3.6 + rng.next() * 0.9
			era[n] = mini(4, int(floor(tech_level[n])))
	# sea links are installed AFTER capitals/eras were set (legacy order: capitals were chosen from land adjacency only)
	if have_sea:
		nb_off = w.nbx_off.duplicate(); nb = w.nbx.duplicate(); nb_sea = w.nbx_sea.duplicate()
	else:
		add_sea_links()
	core = owner.duplicate()
	TBRegimes.assign(self)
	TBRulers.init(self)
	TBRealms.init(self)
	TBLineage.init_stages(self)
	TBPath.init(self)
	TBInstitutions.init(self)
	TBEstates.init(self)
	TBTurn.refresh_world(self)          # world income, tech stats and the era's economic goal
	scale = TBPopData.scale_for(era_id)
	var drift := PackedFloat32Array(); drift.resize(N1)
	for n in range(1, N1): drift[n] = 0.94 + 0.12 * rng.next()             # a nation's provinces drift together a little
	for p in P:
		var o: int = owner[p]
		var d: float = drift[o] if o > 0 else 1.0
		pop[p] = maxi(5, int(round(TBPopData.real(era_id, p) / float(scale) * (0.8 + 0.4 * rng.next()) * d)))
	var tp := 0.0; var np := 0
	for p in P:
		if owner[p] != 0: tp += float(pop[p]); np += 1
	pk = maxf(1.0, tp / (maxf(1.0, float(np)) * 140.0))
	for n in range(1, N1): gold[n] *= gu(n, 1.0)                  # the old start purse, in the nation's own terms
	for n in range(1, N1):                                        # the standing army of every state stands in its capital and nowhere else (the Age of Civilizations way: the rest is recruited and marched)
		var cp: int = capital_of[n]
		if n == rebel or cp < 0 or alive[n] == 0: continue
		var nat_pop := 0
		for q in owned(n): nat_pop += pop[q]
		var bent: float = 0.7 + 0.6 * float(D.PERSONALITIES[personality[n]]["aggr"])
		army[cp] = maxi(au(8.0), int(float(nat_pop) * float(STANDING_SHARE[era[n]]) * bent))
	_first_ports()
	econ_goal = 0.0; TBTurn.refresh_world(self)                  # the world's income and the era's economic goal, from the real people (they were first computed from the old table)
	for p in P:
		if owner[p] != 0: levy[p] = int(float(levy_cap(p)) * LEVY_START)
	for n in range(1, N1): manpower[n] = float(levy_total(n))
	for n in range(1, N1):                                        # and no larger than it can pay: half the income at most
		if n == rebel or alive[n] == 0 or capital_of[n] < 0: continue
		var i0: Dictionary = income(n); var most: float = float(i0["gold"]) * START_ARMY_MAX
		if float(i0["upkeep"]) > most: army[capital_of[n]] = maxi(au(8.0), int(float(army[capital_of[n]]) * most / float(i0["upkeep"])))
	for n in range(1, N1): gold[n] *= purse(n) / maxf(0.001, gu(n, 80.0))    # the purse of a state is most of a turn's income, as the seed dealt it
	TBBlocs.init(self)
	TBHistory.begin(self)

const START_ARMY_MAX := 0.5
const FIRST_PORTS := 12
## a realm whose land lies in several pieces starts with the harbours that hold it together: one in the most peopled coastal province of the home country and one in each larger
## piece overseas. Without them an empire could not send a man from one part of itself to another.
func _first_ports() -> void:
	if world.geo.size() != P: return
	var seen := PackedByteArray(); seen.resize(P)
	for n in range(1, N1):
		if n == rebel or alive[n] == 0: continue
		var parts: Array = []                                        # [people, best coastal province or -1, holds the capital]
		for s in owned(n):
			if seen[s] != 0: continue
			var queue := PackedInt32Array([s]); seen[s] = 1
			var men := 0; var best := -1; var home := 0; var qi := 0
			while qi < queue.size():
				var u: int = queue[qi]; qi += 1
				men += pop[u]
				if u == capital_of[n]: home = 1
				if site_error(u, D.B_PORT) == "" and (best < 0 or pop[u] > pop[best]): best = u
				for i in range(nb_off[u], nb_off[u + 1]):
					var q: int = nb[i]
					if nb_sea[i] == 0 and owner[q] == n and seen[q] == 0: seen[q] = 1; queue.append(q)
			parts.append([home, men, best])
		if parts.size() < 2: continue
		parts.sort_custom(func(a, b):
			if a[0] != b[0]: return a[0] > b[0]
			return a[1] > b[1] if a[1] != b[1] else a[2] < b[2])
		var with_sea: Array = parts.filter(func(x): return int(x[2]) >= 0)
		if with_sea.size() < 2: continue
		for x in with_sea.slice(0, FIRST_PORTS):
			var at: int = int(x[2])
			if bl(at, D.B_PORT) == 0 and b_used(at) < b_slots(at): set_bl(at, D.B_PORT, 1)

## nation name for display (localised)
func dname(n: int) -> String: return TBI18n.nation(nat_name[n], era_id)

## one turn of a nation's income after its costs (at least a quarter of the gross, so that a state that opens at war is not left with nothing)
func purse(n: int) -> float:
	var i: Dictionary = income(n)
	return maxf(gu(n, 100.0), maxf(float(i["net"]), float(i["gold"]) * 0.25))

func set_human(n: int) -> void:
	human.fill(0); human[n] = 1; human_id = n
	TBBlocs.free_player(self, n)
	gold[n] = purse(n) * float(diff["startGold"]) / 100.0; manpower[n] = float(levy_total(n)); mp[n] = 10; dp[n] = 6
	TBGlory.ensure(self, n)

## multiplayer: several human nations (human_id stays the first one, used by SP-centric helpers)
func add_human(n: int) -> void:
	human[n] = 1
	if human_id == 0: human_id = n
	TBBlocs.free_player(self, n)
	gold[n] = purse(n) * float(diff["startGold"]) / 100.0; manpower[n] = float(levy_total(n)); mp[n] = 10; dp[n] = 6
	TBGlory.ensure(self, n)

func humans() -> PackedInt32Array:
	var out := PackedInt32Array()
	for n in range(1, N1):
		if human[n] != 0: out.append(n)
	return out

# ---------------------------------------------------------------- geometry helpers
static func gc_dist(lon1: float, lat1: float, lon2: float, lat2: float) -> float:
	var dl := deg_to_rad(lon2 - lon1)
	var a := deg_to_rad(lat1)
	var b := deg_to_rad(lat2)
	var x := pow(sin((b - a) / 2.0), 2.0) + cos(a) * cos(b) * pow(sin(dl / 2.0), 2.0)
	return 2.0 * asin(minf(1.0, sqrt(x)))

func add_sea_links() -> void:
	var w := world
	var extra: Array = []
	extra.resize(P)
	for i in P:
		extra[i] = []
	var cells := {}
	for p in P:
		var k: int = int((w.lon[p] + 180.0) / 10.0) * 100 + int((w.lat[p] + 90.0) / 10.0)
		if not cells.has(k):
			cells[k] = []
		cells[k].append(p)
	const MAXD := 0.42
	for p in P:
		if w.nb_off[p + 1] - w.nb_off[p] > 2:
			continue
		var cx: int = int((w.lon[p] + 180.0) / 10.0)
		var cy: int = int((w.lat[p] + 90.0) / 10.0)
		var near: Array = []
		for dx in range(-3, 4):
			for dy in range(-3, 4):
				var k: int = posmod(cx + dx, 36) * 100 + (cy + dy)
				if not cells.has(k):
					continue
				for q in cells[k]:
					if q == p:
						continue
					var is_nb := false
					for i in range(w.nb_off[p], w.nb_off[p + 1]):
						if w.nb[i] == q:
							is_nb = true
							break
					if is_nb:
						continue
					near.append([gc_dist(w.lon[p], w.lat[p], w.lon[q], w.lat[q]), q])
		near.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		var added := 0
		for e in near:
			if added < 2 or (e[0] < MAXD and added < 3):
				extra[p].append(e[1]); extra[e[1]].append(p)
				added += 1
			else:
				break
	var off := PackedInt32Array(); off.resize(P + 1)
	var lst := PackedInt32Array(); var sea := PackedByteArray()
	for p in P:
		var land := {}
		for i in range(w.nb_off[p], w.nb_off[p + 1]):
			lst.append(w.nb[i]); sea.append(0); land[w.nb[i]] = true
		var ex: Array = []
		var seen := {}
		for q in extra[p]:
			if not land.has(q) and not seen.has(q):
				seen[q] = true; ex.append(q)
		ex.sort()
		for q in ex:
			lst.append(q); sea.append(1)
		off[p + 1] = lst.size()
	nb_off = off; nb = lst; nb_sea = sea

# ---------------------------------------------------------------- ownership
func rebuild_owned() -> void:
	own_start.fill(0)
	for p in P:
		own_start[owner[p] + 1] += 1
	for n in N1:
		own_start[n + 1] += own_start[n]
	var fill := PackedInt32Array(); fill.resize(N1)
	for p in P:
		var o := owner[p]
		own_list[own_start[o] + fill[o]] = p
		fill[o] += 1
	own_dirty = false

## the name of province p in the era the game started in (Khujand, Constantinople, Petrograd ...): see TBHistNames
var _pn := PackedStringArray()
var _pn_year := -999999
func pname(p: int) -> String:
	var yr: int = start_year if start_year != 0 else year
	if _pn_year != yr or _pn.size() != P:
		_pn = TBHistNames.names_for(world, yr); _pn_year = yr
	return _pn[p] if p >= 0 and p < P else ""

func own_count(n: int) -> int:
	if own_dirty: rebuild_owned()
	return own_start[n + 1] - own_start[n]

func owned(n: int) -> PackedInt32Array:
	if own_dirty: rebuild_owned()
	return own_list.slice(own_start[n], own_start[n + 1])

func touch(p: int) -> void:
	if dirty_flag[p] == 0:
		dirty_flag[p] = 1
		dirty_list.append(p)

func take_dirty() -> PackedInt32Array:
	var l := dirty_list
	for p in l:
		dirty_flag[p] = 0
	dirty_list = PackedInt32Array()
	return l

func set_owner(p: int, n: int) -> void:
	if owner[p] == n: return
	if n == rebel and rebel > 0: reb_from[p] = owner[p]; reb_age[p] = 0       # a rebel province remembers who it rose against
	elif owner[p] == rebel: reb_from[p] = 0; reb_age[p] = 0
	owner[p] = n; own_since[p] = turn; own_dirty = true; touch(p)
	levy[p] = 0                                         # a conquered or settled land has to be won over before it gives men
	if gen[p] != 0: gen[p] = 0
	if n != 0 and not core.is_empty() and core[p] == 0: core[p] = n      # first settlers make it home land

func controller(p: int) -> int:
	return occupier[p] if occupier[p] != 0 else owner[p]

## rules >= 5: land held by n's army but not annexed (its owner is someone else) may carry n's own military works: a port to land from, a fortress, a watchtower, a supply camp
static var HELD_BUILD: Array = [3, 1, 5, 6]            # D.B_PORT, B_FORTRESS, B_WATCHTOWER, B_SUPPLYCAMP
func held_by(n: int, p: int) -> bool:
	return occupier[p] == n and owner[p] != n and n != 0
## may n put building b up in p: its own land, or (rules 5) held land and a work from HELD_BUILD
func build_land_ok(n: int, p: int, b: int) -> bool:
	if owner[p] == n and occupier[p] == 0: return true
	return held_by(n, p) and HELD_BUILD.has(b)

# ---------------------------------------------------------------- levy pools (rules >= 4; docs/WAR_DESIGN.md section 3)
static var LEVY_RATE: Array = [0.22, 0.28, 0.34, 0.42, 0.50]       # rules 5 uses LEVY_SHARE below   # share of a province's people that can be under arms, by era: real states carried 1-3 % of their people for years, industrial ones 5-10 %
const LEVY_REFILL := 0.06                            # of the cap, each turn
## rules 5: the share of a province's people a state can call to arms in a war, by era: free men of the old world, the long peasant levy, conscription, total war, reserves
static var LEVY_SHARE: Array = [0.06, 0.05, 0.05, 0.13, 0.10]
## rules 5: the standing army a state keeps in peace, as a share of its people, by era
static var STANDING_SHARE: Array = [0.004, 0.004, 0.009, 0.015, 0.008]
const LEVY_START := 0.35                             # a new game starts with this share of the cap ready
const LEVY_LOW := 0.25                               # below this share of the cap a province is drained
const ARMY_CAP := 65000
## the most men one province can hold (rules 5: a part of its people; before, a flat 65,000)
func room_for(p: int) -> int: return maxi(0, army_cap(p) - army[p])
func army_cap(p: int) -> int: return maxi(ARMY_CAP, int(float(pop[p]) * 0.6))
const WORK_LOSS_K := 0.30                           # share of tax and production lost per share of the people under arms
const WORK_LOSS_CAP := 0.35

## what the state's works, lineage, institutions and estates make of every levy pool. The turn asks for the cap of each province several times over, so it holds the factor of the nation
## it is working on (hold_levy_mul) and lets it go afterwards (nation 0)
func levy_mul(n: int) -> float: return TBWorks.levy_mul(self, n) * TBLineage.levy_mul(self, n) * TBPath.levy_mul(self, n) * TBGlory.levy_mul(self, n) * TBInstitutions.levy_mul(self, n) * TBEstates.levy_mul(self, n)
var _lm_n := 0
var _lm := 1.0
func hold_levy_mul(n: int) -> void:
	_lm_n = 0
	if n > 0: _lm = levy_mul(n)
	_lm_n = n

func levy_cap(p: int) -> int:
	var n := owner[p]
	return levy_cap_with(p, (_lm if _lm_n == n else levy_mul(n)) if n > 0 else 1.0)

## the same with the nation's multiplier (levy_mul) already in hand: a sum over a whole nation works it out once, not once per province
func levy_cap_with(p: int, mul: float) -> int:
	var n := owner[p]
	var c: float = float(pop[p]) * float(LEVY_SHARE[era[n] if n > 0 else 0]) * (0.5 + float(stab[p]) / 200.0)
	if n > 0: c *= mul
	if bl(p, D.B_ARMORY) > 0: c *= 1.25
	return maxi(4, int(floor(c)))

## an amount written for the old scale (people, a province held about 140), as it is now
func pu(x: float) -> int: return int(round(x * pk))
## soldiers: an old army was 18 % of a province's people, a real one is about 1 %, so old army amounts shrink by that against the people
func au(x: float) -> int: return maxi(1, int(round(x * pk * 0.06)))
## gold written for the old scale, in a nation's own terms: its income against the 400 of an average old nation
func gu(n: int, x: float) -> float: return x * maxf(0.02, labour(n) / 400.0)
## the most people a province can ever hold
func pop_hard() -> int: return 2000000000

## rules 5, gold. One gold is what 200 workers make in a turn at the lowest technology; a worker's turn grows with the nation's technology (0.35 a level: x2.4 at level 2.5, x5.8 at level 5).
const GOLD_PER_WORKER := 0.005
const WORKER_SHARE := 0.45                     # of a province's people who work for a living
## output of a worker by development level: each level adds in proportion to the old table's step (1, 2, 3, 4, 5 income), so a level still pays back in about thirty turns
func dev_f(dv: int) -> float: return 0.8 + 0.08 * float(D.DEV_INCOME[clampi(dv, 1, 5)])
## what a soldier costs a turn, in workers' turns, by era. The table follows STANDING_SHARE: the peace army of any age takes about a fifth of its state's income (tests/rules5.gd: under a quarter for a great power) and a full war army about half,
## so guns are bought with growth. A legionary or a knight is the work of a village; muskets made armies cheap and large; machines made them dear again.
static var SOLDIER_COST: Array = [15.0, 18.0, 10.0, 10.5, 16.0]
## what `men` soldiers standing in p cost nation n each turn (the same terms as the upkeep line of income())
func keep_cost(n: int, p: int, men: int) -> int:
	return int(floor(float(men) * (0.8 if bl(p, D.B_SUPPLYCAMP) > 0 else 1.0) * wage(n) * float(SOLDIER_COST[era[n]]) * float(D.REGIMES[regime[n]]["upkeep"])))

func wage(n: int) -> float: return GOLD_PER_WORKER * exp(0.35 * tech_level[n]) if n > 0 else GOLD_PER_WORKER
## what the nation's workers make in a turn before any development, building or order (cached for the turn): the yardstick every price is measured in
var _lab := PackedFloat32Array()
var _lab_turn := -1
func labour(n: int) -> float:
	if _lab_turn != turn or _lab.size() != N1:
		_lab.resize(N1); _lab.fill(-1.0); _lab_turn = turn
	if _lab[n] < 0.0:
		var t := 0.0
		for p in owned(n): t += float(pop[p])
		_lab[n] = t * WORKER_SHARE * wage(n)
	return _lab[n]
## price level of a province's works: what an average province of n makes in a turn against 12 for one in the old tables; an old price is multiplied by it
func cm(n: int) -> float:
	return maxf(0.02, labour(n) / maxf(1.0, float(own_count(n))) / 12.0)

## rules 5: the people the land of p can feed. Today's people are the ceiling for modern technology; older technology feeds less, development and farms feed more.
func pop_cap(p: int) -> int:
	var n: int = owner[p]
	var tl: float = tech_level[n] if n > 0 else 0.5
	var f: float = (0.25 + 0.17 * tl) * (0.85 + 0.06 * dev[p]) * (1.0 + 0.05 * bl(p, D.B_FARM))
	if n > 0: f *= TBWorks.pop_cap_mul(self, n) * TBInstitutions.pop_mul(self, n)
	return maxi(10, int(TBPopData.modern(p) / float(scale) * f))

func levy_gain(p: int) -> int:
	return maxi(1, int(floor(float(levy_cap(p)) * LEVY_REFILL)))

func levy_drained(p: int) -> bool:
	return levy[p] * 4 < levy_cap(p) * int(LEVY_LOW * 4.0)

## the men an army must leave behind when it marches: one in the old rules, none in rules 4 (a province may be emptied)
func keep() -> int: return 0

func levy_total(n: int) -> int:
	var t := 0
	var m := levy_mul(n) if n > 0 else 1.0
	for p in owned(n): t += mini(levy[p], levy_cap_with(p, m))                   # a pool never counts for more than its cap (the cap falls with stability)
	return t

## n spends k men that no single province raises (settlers, a caravan's guards, a levy lost to an event): they come out of every pool in proportion, or the nation's count of men
## would be made good again by the next turn's count of the pools
func spend_men(n: int, k: int) -> void:
	manpower[n] = maxf(0.0, manpower[n] - float(k))
	var total := levy_total(n)
	var left := mini(k, total)
	if left <= 0: return
	var own := owned(n)
	var want := left
	for p in own:
		var t := mini(left, int(float(levy[p]) * float(want) / float(maxi(1, total))))
		levy[p] -= t; left -= t
	for p in own:
		if left <= 0: return
		var t2 := mini(left, levy[p])
		levy[p] -= t2; left -= t2

## ...and gains k: the pools fill first, whoever finds no room in them joins the garrison of the capital
func gain_men(n: int, k: int) -> void:
	var left := k
	var own := owned(n)
	for i in own.size():
		var p: int = own[i]
		if occupier[p] != 0: continue
		var t := clampi(levy_cap(p) - levy[p], 0, ceili(float(left) / float(own.size() - i)))
		levy[p] += t; left -= t
	manpower[n] += float(k - left)
	var c: int = capital_of[n]
	if left > 0 and c >= 0 and controller(c) == n: army[c] = mini(army_cap(c), army[c] + left); touch(c)

## bring every pool of n back under its cap (the cap moves with stability, pop and armories, after a pool has filled)
func normalize_levy(n: int) -> void:
	var m := levy_mul(n) if n > 0 else 1.0
	for p in owned(n):
		var c: int = levy_cap_with(p, m)
		if levy[p] > c: levy[p] = c

func levy_cap_total(n: int) -> int:
	var t := 0
	var m := levy_mul(n) if n > 0 else 1.0
	for p in owned(n): t += levy_cap_with(p, m)
	return t

## (lowest, highest, first) number of men one Recruit may raise in p: rules < 4 the old 5..30; rules 4 whatever the province's pool holds
func recruit_range(p: int) -> Vector3i:
	var hi := mini(mini(levy[p], levy_cap(p)), army_cap(p) - army[p])
	return Vector3i(mini(1, hi), maxi(0, hi), mini(maxi(1, hi / 10), maxi(0, hi)))

func reassign_capital(n: int) -> void:
	var own := owned(n)
	for p in own:
		if capital[p] != 0: capital[p] = 0
	if own.is_empty():
		capital_of[n] = -1
		return
	var best: int = TBCapitals.pick(self, n)                       # where the capital historically stood (rules >= 1), else the province with most neighbours
	if best < 0:
		best = own[0]
		var bd := -1
		for p in own:
			var d := nb_off[p + 1] - nb_off[p]
			if d > bd:
				bd = d; best = p
	capital[best] = 1; capital_of[n] = best; touch(best)

# ---------------------------------------------------------------- relations
func get_rel(a: int, b: int) -> int: return rel[a * N1 + b]

func set_rel(a: int, b: int, v: int) -> void:
	var old: int = rel[a * N1 + b]
	rel[a * N1 + b] = v; rel[b * N1 + a] = v
	if old != v: rel_dirty.append(mini(a, b) * N1 + maxi(a, b))
	if old == D.REL_WAR and v != D.REL_WAR:
		TBWar.lapse(self, a, b)                                                     # however a war ends, nobody goes on holding the other's land
		if alive[b] != 0: war_cnt[a] -= 1
		if alive[a] != 0: war_cnt[b] -= 1
	elif old != D.REL_WAR and v == D.REL_WAR:
		if alive[b] != 0: war_cnt[a] += 1
		if alive[a] != 0: war_cnt[b] += 1
	if v == D.REL_WAR:
		access[a * N1 + b] = 0; access[b * N1 + a] = 0                      # a war ends every passage, both ways
		if trade[a * N1 + b] != 0: TBTrade.set_deal(self, a, b, false)
		war_score[a * N1 + b] = 0; war_score[b * N1 + a] = 0
		war_pts[a * N1 + b] = 0.0; war_pts[b * N1 + a] = 0.0
		war_turns[a * N1 + b] = 0; war_turns[b * N1 + a] = 0

## single choke point for alive flips (keeps war_cnt consistent)
func set_alive(n: int, v: int) -> void:
	if alive[n] == v: return
	alive[n] = v
	var d := 1 if v != 0 else -1
	var base := n * N1
	for o in range(1, N1):
		if rel[base + o] == D.REL_WAR: war_cnt[o] += d

func at_war(n: int) -> bool:
	return war_cnt[n] > 0

func has_truce(a: int, b: int) -> bool: return truce[a * N1 + b] > turn
## passage (military access, TBDiplo.access): a's armies may cross b's land, but not stop in it, while the grant runs and the two are not at war
func has_access(a: int, b: int) -> bool: return a != b and access[a * N1 + b] > turn and rel[a * N1 + b] != D.REL_WAR
func access_left(a: int, b: int) -> int: return maxi(0, access[a * N1 + b] - turn) if has_access(a, b) else 0

func friendly(a: int, b: int) -> bool:
	if a == b: return true
	var r := get_rel(a, b)
	return r == D.REL_ALLY or r == D.REL_MARRIAGE or overlord[a] == b or overlord[b] == a

# ---------------------------------------------------------------- economy
func province_value(p: int) -> float:
	var e := clampi(econ[p], 1, 5)
	var d := clampi(dev[p], 1, 5)
	var v4: float = 1.0 + 1.2 * float(d) + 0.8 * float(e) + float(pop[p]) * (float(scale) / 2500.0) / 80.0 + 0.4 * float(b_levels(p))
	v4 *= 0.8 + 0.2 * clampf(float(stab[p]) / 100.0, 0.0, 1.0)
	if capital[p] != 0: v4 *= 4.0
	return v4

## the sum of the building levels standing in province p (rules 2 and up)
func b_levels(p: int) -> int:
	var t := 0
	for b in NB: t += b_lv[p * NB + b]
	return t

## how much the worth moved in the last turn (rules 4): what the ring's arrow shows
func worth_trend(p: int) -> float:
	return province_value(p) - worth_prev[p] if worth_prev.size() == P and worth_prev[p] > 0.0 else 0.0

func income(n: int) -> Dictionary:
	var own := owned(n)
	var out := {"gold": 0, "manpower": 0, "upkeep": 0, "tax": 0, "production": 0, "admin": 0, "net": 0, "manCap": 120, "lands": own.size(), "capLost": false, "pop": 0, "happyAvg": 60, "researchBonus": 0.0}
	if own.is_empty(): return out
	var eraD: Dictionary = D.ERAS[era[n]]
	var reg: Dictionary = D.REGIMES[regime[n]]
	var tax_pct: float = budget[n * 4]
	var tl: float = tech_level[n]
	var tech_inc := 1.0 + tl * 0.03
	var tech_admin := 1.0 / (1.0 + tl * 0.05)
	var wage_n: float = wage(n)
	var cap := capital_of[n]
	var cap_lost_now: bool = cap >= 0 and controller(cap) != n
	out["capLost"] = cap_lost_now
	var prod := 0; var tax := 0; var admin := 0; var man := 0
	var up_base := 0.0; var hs := 0; var tp := 0; var rb := 0.0
	var cap_lon := world.lon[cap] if cap >= 0 else 0.0
	var cap_lat := world.lat[cap] if cap >= 0 else 0.0
	var inc_prod: float = reg["incProd"]; var inc_tax: float = reg["incTax"]; var adm_cost: float = reg["adminCost"]
	var era_inc: int = eraD["incomeBonus"]; var era_mp: int = eraD["mpBonus"]
	var lv2: bool = true                                   # the hot loop reads the building levels directly (bl() / job_income() / job_fill() called for every province cost more than the sums)
	for p in own:
		if occupier[p] != 0 and occupier[p] != n and siege[p] == 0:
			tp += pop[p]; hs += happy[p]
			continue
		var stab_p: int = stab[p]
		var pop_p: int = pop[p]
		var happy_p: int = happy[p]
		var stab_mod := 0.5 + stab_p / 200.0
		var dv := clampi(dev[p], 1, 5)
		var ec := clampi(econ[p], 1, 5)
		hs += happy_p; tp += pop_p
		var pop_b := pop_p / 80
		var base_b: int = p * NB
		var b_market: int = (b_lv[base_b + D.B_MARKET - 1] if lv2 else bl(p, D.B_MARKET))
		var mkt := 2 if b_market > 0 else 0
		var dinc: float = job_income(p, dv) if lv2 else float(D.DEV_INCOME[dv])
		var pp := int(floor((3 + dinc + pop_b + era_inc + mkt) * stab_mod * inc_prod))
		pp += int(floor(ec * dv * 0.4 * stab_mod))
		var is_cap: bool = capital[p] != 0
		if is_cap: pp += 3
		var b_work: int = (b_lv[base_b + D.B_WORKSHOP - 1] if lv2 else bl(p, D.B_WORKSHOP))
		if b_work > 0: pp = int(floor(pp * (1.0 + 0.05 * b_work)))
		pp = int(float(pop_p) * WORKER_SHARE * wage_n * dev_f(dv) * (0.7 + 0.15 * ec) * stab_mod * inc_prod * (1.12 if b_market > 0 else 1.0) * (1.25 if is_cap else 1.0) * (1.0 + 0.05 * b_work))
		prod += pp
		tax += int(float(pop_p) * WORKER_SHARE * wage_n * 0.2 * (tax_pct / 50.0) * (happy_p / 70.0) * inc_tax)
		if not is_cap and cap >= 0:
			var dd: float
			if _dist_cap[p] == cap: dd = _dist_val[p]
			else:
				dd = gc_dist(cap_lon, cap_lat, world.lon[p], world.lat[p]); _dist_val[p] = dd; _dist_cap[p] = cap
			admin += int(floor(dd * D.ADMIN_DIST_FACTOR * adm_cost / 12.0 * float(pp)))
		man += int(floor((2 + pop_p / 100 + era_mp) * stab_mod))
		var b_camp: int = (b_lv[base_b + D.B_SUPPLYCAMP - 1] if lv2 else bl(p, D.B_SUPPLYCAMP))
		up_base += army[p] * (0.8 if b_camp > 0 else 1.0)
		var b_lib: int = (b_lv[base_b + D.B_LIBRARY - 1] if lv2 else bl(p, D.B_LIBRARY))
		if b_lib > 0: rb += ((pop_p * (float(scale) / 2500.0)) / 750.0) * b_lib
	var under_arms := 0
	for p in own:
		if occupier[p] == 0 or occupier[p] == n: under_arms += army[p]          # an enemy host standing in the province is not the owner's men
	var loss := minf(WORK_LOSS_CAP, WORK_LOSS_K * float(under_arms) / maxf(1.0, float(tp)))
	tax = int(floor(tax * (1.0 - loss))); prod = int(floor(prod * (1.0 - loss)))
	out["workLoss"] = loss
	var occ_inc := 0                                                  # land held as occupier pays the occupier half of what it would pay its owner
	for p in occupied_by(n): occ_inc += int(float(pop[p]) * WORKER_SHARE * wage_n * 0.2 * (tax_pct / 50.0) * (float(happy[p]) / 70.0) * inc_tax * TBWar.OCC_SHARE)
	tax += occ_inc; out["occTax"] = occ_inc
	var gld: int = prod + tax
	gld += TBTrade.income(self, n)
	if cap_lost_now: gld = int(floor(gld * 0.5))
	gld = int(floor(gld * float(reg["incMul"]) * tech_inc))
	gld = int(floor(gld * TBRulers.gold_mul(self, n) * ((TBWorks.income_mul(self, n) * TBLineage.income_mul(self, n) * TBPath.income_mul(self, n) * TBGlory.income_mul(self, n) * TBInstitutions.income_mul(self, n) * TBEstates.income_mul(self, n)))))
	admin = int(floor(admin * tech_admin))
	admin = int(floor(admin * (1.0 + OVEREXTEND_STEP * maxf(0.0, float(own.size() - OVEREXTEND_FROM)))))       # the bigger the realm, the dearer every governor
	admin = int(floor(admin * TBDecisions.admin_mul(self, n) * TBDoctrine.admin_mul(self, n) * TBPath.admin_mul(self, n) * (TBWorks.admin_mul(self, n))))
	var upkeep := int(floor(up_base * wage_n * float(SOLDIER_COST[era[n]]) * float(reg["upkeep"])))
	man = int(floor(man * TBRulers.manpower_mul(self, n)))
	out["gold"] = gld; out["manpower"] = man; out["upkeep"] = upkeep; out["tax"] = tax; out["production"] = prod; out["admin"] = admin
	out["net"] = gld - admin - upkeep
	out["manCap"] = maxi(120 + era[n] * 50, own.size() * 30 + era[n] * 35)
	var gain := 0; var cap_sum := 0; var lm := levy_mul(n) if n > 0 else 1.0
	for p in own:
		var lc := levy_cap_with(p, lm); cap_sum += lc
		if occupier[p] == 0: gain += maxi(1, int(floor(float(lc) * LEVY_REFILL)))              # = levy_gain(p)
	out["manpower"] = gain; out["manCap"] = cap_sum
	out["pop"] = tp; out["happyAvg"] = int(round(hs / float(own.size()))); out["researchBonus"] = rb
	return out

# ---------------------------------------------------------------- districts: buildings per province (rules >= 2; rules < 2 keeps the single building)
const NB := 9                                  # building types (data.gd BUILDINGS)
static var POP_NEED: Array = [0, 40, 80, 130, 200, 300]   # people a province needs to staff each development level; below it the level's extra income is only partly earned
const OVEREXTEND_FROM := 60                    # provinces a court rules without strain; beyond them administration costs 0.4% more for each one
const OVEREXTEND_STEP := 0.004
const SLOT_COST_STEP := 0.20                   # every building already in the province makes the next new one this much dearer

## rules >= 3: where a building may stand: "" = anywhere; "coast" (a port needs the sea), "arid" / "polar" (a farm needs soil and rain: no farms in the great deserts or beyond 66 degrees)
func site_error(p: int, b: int) -> String:
	if world.geo.size() != P: return ""
	var f: int = world.geo[p]
	if b == D.B_PORT: return "" if (f & 1) != 0 else "coast"
	if b == D.B_FARM:
		if (f & 2) != 0: return "arid"
		if (f & 4) != 0: return "polar"
	return ""

## level of building type b (1..NB, data.gd B_*) in province p; 0 = none
func bl(p: int, b: int) -> int:
	return b_lv[p * NB + b - 1]

## how many different buildings stand in p
func b_used(p: int) -> int:
	var k := 0
	for i in NB:
		if b_lv[p * NB + i] != 0: k += 1
	return k

## building slots of a province: one, one more per two development levels, one more in the capital (rules < 2: a single slot; rules 4: two to start with)
func b_slots(p: int) -> int:
	return 2 + int(dev[p] / 2) + (1 if capital[p] != 0 else 0)          # rules 4: one more than before, so an ordinary province rarely meets the wall

## set the level of one building (rules >= 2) and keep the old single view (the highest level, the lowest type on a tie) in step
func set_bl(p: int, b: int, lv: int) -> void:
	b_lv[p * NB + b - 1] = lv
	var best := 0; var bv := 0
	for i in NB:
		var v: int = b_lv[p * NB + i]
		if v > bv: bv = v; best = i + 1
	building[p] = best; b_level[p] = bv
	touch(p)

## the buildings of p as [type, level] pairs
func b_list(p: int) -> Array:
	var out: Array = []
	for i in NB:
		var v: int = b_lv[p * NB + i]
		if v != 0: out.append([i + 1, v])
	return out

## gold price of building type b to level lvl in p: a NEW type costs 20% more for each building already there (rules >= 2)
func b_price(p: int, b: int, lvl: int) -> int:
	var base: float = float(D.BUILDINGS[b - 1]["cost"][lvl - 1])
	if bl(p, b) == 0: base *= 1.0 + SLOT_COST_STEP * b_used(p)
	if controller(p) > 0: base *= cm(controller(p))        # priced in the wages of whoever builds (the owner, or the army that holds the land)
	return int(ceil(base))

## rules >= 2: income of development level dv in p when the people to staff it are short: the levels below are earned in full, the top level by the share staffed
func job_income(p: int, dv: int) -> float:
	var lo: float = float(D.DEV_INCOME[dv - 1]) if dv > 1 else 0.0
	var step: float = float(D.DEV_INCOME[dv]) - lo
	return lo + step * job_fill(p, dv)

## rules 5: a development level needs a share of what the land can feed to be filled with people before it is staffed (6, 12, 20, 32, 50 %)
static var NEED_FRAC: Array = [0.0, 0.06, 0.12, 0.20, 0.32, 0.50]
func job_fill(p: int, dv: int) -> float:
	return minf(1.0, float(pop[p]) / maxf(1.0, float(pop_cap(p)) * float(NEED_FRAC[clampi(dv, 1, 5)])))

## rules >= 2: roughly what the next development level earns each turn after the multipliers (shown on the Develop verb); 0 at the top
func develop_gain(p: int, n: int) -> int:
	var d := clampi(dev[p], 1, 5)
	if d >= 5: return 0
	var reg: Dictionary = D.REGIMES[regime[n]]
	var stab_mod := 0.5 + stab[p] / 200.0
	var o: float = float(pop[p]) * WORKER_SHARE * wage(n) * (dev_f(d + 1) - dev_f(d)) * (0.7 + 0.15 * clampi(econ[p], 1, 5)) * stab_mod * float(reg["incProd"]) * (1.12 if bl(p, D.B_MARKET) > 0 else 1.0) * (1.25 if capital[p] != 0 else 1.0) * (1.0 + 0.05 * bl(p, D.B_WORKSHOP))
	return int(roundf(o * float(reg["incMul"]) * (1.0 + tech_level[n] * 0.03)))

## price of the next development step (rules >= 2): about 30 turns to pay itself back
func develop_cost(p: int) -> int:
	var d := clampi(dev[p], 1, 4)
	var c: float = 28.0 * float(D.DEV_INCOME[d + 1] - D.DEV_INCOME[d])
	if owner[p] > 0: c *= cm(owner[p])
	return int(ceil(c)) if dev[p] < 5 else 0

# ---------------------------------------------------------------- combat / movement
func def_mul(p: int) -> float:
	var m: float = 1.0 + D.TERRAIN_DEF[terrain[p]]
	var fl := bl(p, D.B_FORTRESS)
	if fl > 0: m += 0.8 if fl >= 2 else 0.5
	if bl(p, D.B_WATCHTOWER) > 0: m += 0.03
	var c := controller(p)
	if c != 0: m += float(D.REGIMES[regime[c]]["defenseBonus"])
	return m + defense[p] / 100.0

func combat_mul(n: int) -> float:
	if n == 0: return 1.0
	var m: float = D.ERAS[era[n]]["combatMul"]
	if combat_turns[n] > 0: m += combat_bonus[n]
	m *= TBRulers.combat_mul(self, n)
	m *= TBWar.morale_mul(self, n)
	return m

## rules >= 1: how many soldiers a province can feed. Armies above this in foreign land waste away.
func supply_limit(p: int) -> int:
	var k: float = 0.04 + 0.01 * float(dev[p]) + 0.05 * float(bl(p, D.B_SUPPLYCAMP) > 0) + 0.01 * float(bl(p, D.B_FARM))
	var lim5 := int(float(pop[p]) * k)
	if terrain[p] == 2 or terrain[p] == 4: lim5 = int(lim5 * 0.7)
	return maxi(au(6.0), lim5)

func attrition(p: int) -> int:
	var c := controller(p)
	if c == 0 or owner[p] == c or c == rebel or TBGenerals.trait_of(self, p) == TBGenerals.PROVIDER: return 0
	var over := army[p] - supply_limit(p)
	var lost := maxi(0, int(ceil(over * 0.07))) if over > 0 else 0
	if supply_depth(p, c) >= SUPPLY_REACH: lost += int(ceil(float(army[p]) * SUPPLY_FAR))      # beyond the reach of the carts: the culminating point
	return lost

const SUPPLY_REACH := 4                 # an army this many provinces from friendly land (or further) is out of reach of its depots
const SUPPLY_FAR := 0.02                # share of such an army lost to hunger and sickness each turn, on top of the local limit

## rules >= 4: how many provinces away the nearest land of c (or of an ally) is: 0 = on it, 1 = next to it ... capped at SUPPLY_REACH. Land that is only occupied does not feed an army.
func supply_depth(p: int, c: int) -> int:
	if _supplies(p, c): return 0
	var seen := {p: true}
	var frontier := [p]
	for d in range(1, SUPPLY_REACH):
		var nxt := []
		for q in frontier:
			for i in range(nb_off[q], nb_off[q + 1]):
				var r: int = nb[i]
				if seen.has(r): continue
				seen[r] = true
				if _supplies(r, c): return d
				nxt.append(r)
		if nxt.is_empty(): break
		frontier = nxt
	return SUPPLY_REACH

func _supplies(p: int, c: int) -> bool:
	var o := owner[p]
	return o != 0 and occupier[p] == 0 and (o == c or friendly(c, o))

## read-only twin of move_or_attack's checks: "move", "attack", or an error code starting with "!"
func move_check(n: int, from: int, to: int) -> String:
	if controller(from) != n: return "!notyours"
	var se := sea_edge(from, to)
	if se < 0: return "!notadjacent"
	if se == 1 and bl(from, D.B_PORT) == 0: return "!needport"
	if army[from] <= keep(): return "!noarmy"
	var ct := controller(to)
	if ct == n: return "move" if room_for(to) > 0 else "!full"
	if ct != 0 and friendly(n, ct): return "!friendly"
	if ct != 0 and get_rel(n, ct) != D.REL_WAR: return "!nowar"
	if discoverable[to] != 0 and tech_level[n] < 2 and owner[to] == 0: return "!undiscovered"
	if tired[from] >= TBTactics.TIRED_MAX: return "!spent"
	return "attack"

## what resolve_combat would do (combat is deterministic): strengths, winner and losses, without changing anything. `plan` is the way of attacking (TBTactics);
## with `tell` the answer also carries `why`, the list of what makes your side stronger or weaker than its numbers
func combat_preview(n: int, from: int, to: int, troops: int, plan: int = 0, tell: bool = false) -> Dictionary:
	var st := TBTactics.assess(self, n, from, to, troops, plan, tell)
	var send: int = st["send"]
	var atk: float = st["atk"]; var dfn: float = st["dfn"]
	var out := {"send": send, "defenders": army[to], "atk": atk, "dfn": dfn, "win": atk > dfn, "rides": st["rides"], "mp": int(TBTactics.mp_cost(plan)), "plan": plan, "sides": st["sides"], "trapped": st["trapped"], "why": st["why"]}
	var sh := TBTactics.shape(plan, int(st["tr"]))
	out["atk"] = atk * float(sh["mul"])
	var rg := TBBattle.ranged(send, atk / float(send), army[to], dfn / float(maxi(1, army[to])), sh)
	var ex: Dictionary = rg["expected"]
	if plan == TBTactics.RAID:
		for k in rg: rg[k]["win"] = false                                                # a raid never takes the land
	out["win"] = bool(ex["win"]); out["range"] = rg
	out["hold"] = int(ex["a_left"]); out["lost"] = int(ex["a_lost"]); out["enemy_lost"] = int(ex["d_lost"])
	out["caught"] = 0 if not bool(ex["win"]) else int(ex["d_left"]) - (0 if bool(st["trapped"]) else int(floor(float(ex["d_left"]) * _escape(plan, int(st["tr"])))))
	out["chance"] = 0.5 if (rg["best"]["win"] != rg["worst"]["win"]) else (1.0 if bool(ex["win"]) else 0.0)
	return out

## the share of a beaten army that gets away
func _escape(plan: int, tr: int) -> float:
	return (TBTactics.STORM_ESCAPE if plan == TBTactics.STORM else TBBattle.RETREAT) * (0.5 if tr == TBGenerals.PURSUER else 1.0)

func sea_edge(from: int, to: int) -> int:
	for i in range(nb_off[from], nb_off[from + 1]):
		if nb[i] == to: return 1 if nb_sea[i] == 1 else 0
	return -1

func move_or_attack(n: int, from: int, to: int, troops: int, plan: int = 0) -> String:
	if controller(from) != n: return "!notyours"
	var se := sea_edge(from, to)
	if se < 0: return "!notadjacent"
	if se == 1 and bl(from, D.B_PORT) == 0: return "!needport"
	if army[from] <= keep(): return "!noarmy"
	var ctrl_to := controller(to)
	if ctrl_to == n:
		var k := mini(troops if troops != 0 else army[from] - keep(), army[from] - keep())
		if k <= 0: return "!noarmy"
		k = mini(k, room_for(to))                                                       # those who find no place stay where they are
		if k <= 0: return "!full"
		var left := army[from] - k
		TBTactics.mix(self, to, army[to], k, tired[from])
		army[from] = left; army[to] = mini(army_cap(to), army[to] + k); touch(from); touch(to)
		if TBGenerals.follows(self, from, left): TBGenerals.transfer(self, from, to)
		if human[n] == 0 and move_fx.size() < 160: move_fx.append([from, to, n])
		return "move"
	if ctrl_to != 0 and friendly(n, ctrl_to): return "!friendly"
	if ctrl_to != 0 and get_rel(n, ctrl_to) != D.REL_WAR: return "!nowar"
	if discoverable[to] != 0 and tech_level[n] < 2 and owner[to] == 0: return "!undiscovered"
	if tired[from] >= TBTactics.TIRED_MAX: return "!spent"                             # three attacks a turn are what men can bear
	if human[n] == 0 and move_fx.size() < 160: move_fx.append([from, to, n])
	return resolve_combat(n, from, to, troops, plan)

func resolve_combat(n: int, from: int, to: int, troops: int, plan: int = 0) -> String:
	var def_n := controller(to)
	if def_n == 0 or army[to] <= 0: plan = TBTactics.STEADY                            # nobody to storm or to raid
	var st := TBTactics.assess(self, n, from, to, troops, plan)
	if plan == TBTactics.RAID: return _raid(n, def_n, from, to, st)
	return _battle4(n, def_n, from, to, int(st["send"]), army[from], float(st["atk"]), float(st["dfn"]), bool(st["rides"]), plan, int(st["tr"]))

## a raid: one round, both sides lose men, the works of the defender suffer, and everybody goes home
func _raid(atk_n: int, def_n: int, from: int, to: int, st: Dictionary) -> String:
	var send: int = st["send"]; var def_men: int = army[to]; var stay: int = army[from] - send
	var seen: bool = human[atk_n] != 0 or human[def_n] != 0 or _seen_fight(to)
	var r := TBBattle.fight(send, float(st["atk"]) / float(send), def_men, float(st["dfn"]) / float(maxi(1, def_men)), TBTactics.shape(TBTactics.RAID, int(st["tr"])))
	TBWar.on_raid(self, 0 if atk_n == rebel else atk_n, 0 if def_n == rebel else def_n, int(r["a_lost"]), int(r["d_lost"]))
	var t: int = tired[from]
	TBTactics.mix(self, from, stay, int(r["a_left"]), t + 1)
	army[from] = stay + int(r["a_left"]); army[to] = maxi(1, int(r["d_left"])); defense[to] = maxi(0, defense[to] - TBTactics.RAID_WORKS)
	touch(from); touch(to)
	if seen and battle_fx.size() < 60 and human[atk_n] == 0: battle_fx.append([from, to, 0, atk_n, def_n])
	if human[def_n] != 0: log.append({"turn": turn, "kind": "raided", "a": atk_n, "b": def_n, "p": to, "k": int(r["d_lost"])})
	return "raid"

## rules 4: the battle of three rounds. The winner keeps the field (the attacker occupies with the men that are left), the beaten army retreats with most of its survivors,
## an attacker who fails comes home with what is left of the men he sent
func _battle4(atk_n: int, def_n: int, from: int, to: int, send: int, avail: int, atk: float, dfn: float, rides: bool, plan: int = 0, tr: int = 0) -> String:
	var def_men: int = army[to]
	var seen: bool = human[atk_n] != 0 or human[def_n] != 0 or _seen_fight(to)          # asked before the fight: a province that changes hands may leave the player's sight
	var r := TBBattle.fight(send, atk / float(send), def_men, dfn / float(maxi(1, def_men)), TBTactics.shape(plan, tr))
	var a_left: int = int(r["a_left"]); var d_left: int = int(r["d_left"])
	var fights: int = mini(TBTactics.TIRED_MAX, tired[from] + (2 if plan == TBTactics.STORM else 1))
	var away: int = int(floor(float(d_left) * _escape(plan, tr))) if bool(r["win"]) and TBTactics.way_out(self, to, from) >= 0 else 0
	var caught: int = d_left - away if bool(r["win"]) else 0                            # scattered, captured or, with no way out, all of them
	var a_nat: int = 0 if atk_n == rebel else atk_n; var d_nat: int = 0 if def_n == rebel else def_n
	if bool(r["win"]): TBWar.on_battle(self, a_nat, d_nat, int(r["a_lost"]), send, int(r["d_lost"]) + (caught if away == 0 else 0), def_men)
	else: TBWar.on_battle(self, d_nat, a_nat, int(r["d_lost"]), def_men, int(r["a_lost"]), send)
	if bool(r["win"]):
		var occ: int = maxi(1, a_left)
		if owner[to] == 0: set_owner(to, atk_n)
		elif owner[to] == atk_n:
			occupier[to] = 0; siege[to] = 0; occ_rev += 1
		elif atk_n == rebel or def_n == rebel: cede(to, atk_n)
		elif get_rel(atk_n, owner[to]) != D.REL_WAR:                                  # land of a friend, or of a country he has no quarrel with, taken from their common enemy: it is theirs again, and his men go home
			occupier[to] = 0; siege[to] = 0; unrest[to] = 0; occ_rev += 1
			occ = maxi(1, a_left / 10)
			log.append({"turn": turn, "kind": "freed", "a": atk_n, "b": owner[to], "p": to})
		else:
			occupier[to] = atk_n; occ_turns[to] = 0; occ_rev += 1
			siege[to] = maxi(0, siege_len(to) - (1 if plan == TBTactics.STORM else 0) - (1 if tr == TBGenerals.ENGINEER else 0)); unrest[to] = TBWar.RES_START
			if siege[to] == 0 and capital[to] != 0: TBWar.earn(self, atk_n, def_n, TBWar.CAPITAL_PTS)
			if siege[to] == 0 and (human[atk_n] != 0 or human[def_n] != 0 or capital[to] != 0):
				log.append({"turn": turn, "kind": "occupied", "a": atk_n, "b": def_n, "p": to})
		army[to] = occ; defense[to] = 0
		army[from] = maxi(0, avail - send)
		if occupier[to] == 0 and owner[to] != atk_n: army[from] = mini(maxi(army[from], army_cap(from)), army[from] + maxi(0, a_left - occ)); rides = false
		tired[to] = fights
		if away > 0: _retreat(def_n, to, from, away)
		elif def_n != 0 and def_n != rebel and caught >= au(8.0) and (human[atk_n] != 0 or human[def_n] != 0): log.append({"turn": turn, "kind": "surrender", "a": atk_n, "b": def_n, "p": to, "k": caught})
		touch(from); touch(to)
		if seen and battle_fx.size() < 60: battle_fx.append([from, to, 1, atk_n, def_n])
		if gen[to] != 0 and def_n != 0 and human[def_n] != 0: log.append({"turn": turn, "kind": "general_fell", "a": def_n, "p": to, "gn": TBGenerals.name_idx(self, to), "sk": TBGenerals.skill(self, to)})
		gen[to] = 0
		if rides:
			TBGenerals.transfer(self, from, to); TBGenerals.win(self, to, atk_n)
		return "win"
	TBTactics.mix(self, from, maxi(0, avail - send), a_left, fights)
	army[from] = mini(army_cap(from), maxi(0, avail - send) + a_left)                # the survivors come home
	army[to] = maxi(1, d_left)
	touch(from); touch(to)
	if seen and battle_fx.size() < 60: battle_fx.append([from, to, 0, atk_n, def_n])
	if rides: TBGenerals.lose(self, from, atk_n, int(r["a_lost"]) * 2 > send)
	TBGenerals.win(self, to, def_n)
	return "loss"

## a beaten army falls back to the strongest neighbour its nation still holds (not the one the attack came from); with nowhere to go the men are scattered
## rules >= 4: a fight the human player can see (in sight of his army or realm) is worth showing, whoever fights it
func _seen_fight(p: int) -> bool:
	return human_id > 0 and TBVision.sees(self, p)

func _retreat(n: int, lost_p: int, attack_from: int, men: int) -> void:
	if men <= 0 or n == 0: return
	var best := -1
	for i in range(nb_off[lost_p], nb_off[lost_p + 1]):
		var q: int = nb[i]
		if q == attack_from or controller(q) != n: continue
		if best < 0 or army[q] > army[best]: best = q
	if best >= 0:
		army[best] = mini(army_cap(best), army[best] + men); touch(best)

var _occ_rev_seen := -1
var _occ_by := {}
## rules >= 4: the provinces nation n holds as occupier (a fortress still under siege does not count yet); cached until an occupation changes
func occupied_by(n: int) -> Array:
	if _occ_rev_seen != occ_rev:
		_occ_by = {}
		for p in P:
			var oc := occupier[p]
			if oc != 0 and siege[p] == 0 and owner[p] != oc:
				if not _occ_by.has(oc): _occ_by[oc] = []
				(_occ_by[oc] as Array).append(p)
		_occ_rev_seen = occ_rev
	return _occ_by.get(n, [])

## rules >= 4: how many turns a field victory over a fortified province must be followed up before it falls (a bigger fort and the capital hold longer)
func siege_len(p: int) -> int:
	var fl := bl(p, D.B_FORTRESS)
	if fl <= 0: return 0
	return 1 + fl + (1 if capital[p] != 0 else 0)

func cede(p: int, to: int) -> void:
	var from := owner[p]
	siege[p] = 0; unrest[p] = 0
	set_owner(p, to); occupier[p] = 0; occ_rev += 1
	TBDiplo.on_land_taken(self, p, from, to)
	if from != 0 and capital[p] != 0:
		capital[p] = 0; capital_of[from] = -1; reassign_capital(from)
		if own_count(from) == 0 and from != rebel: eliminate(from)

## The log of a long game is mostly other courts' housekeeping (a modern game writes three hundred lines a turn, nine in ten of them projects). Whoever keeps a game running calls this
## between turns: of what is older than the last turns only those lines are dropped. Everything that concerns a player, and every war, peace, name and fall, stays: the chronicle, the replay
## and the courts' own memory (TBDiplo.answered_ago) read it. true = something was dropped, so whoever counts lines has to count again
const LOG_FROM := 900
const LOG_FRESH := 2                 # turns that stay whole
static var LOG_CHATTER: Array = ["project", "project_done", "decision", "doctrine", "path", "trade", "estate_courted", "works", "spy", "march_stop", "withdrew", "settle", "embassy", "inst_embraced", "event", "event_choice", "access", "general_up", "ally", "marriage", "marriage_end", "occupied", "freed", "call_refused", "ultimatum"]
var _log_after := 0                    # its length after the last sweep: it is not swept again for a handful of lines
func trim_log() -> bool:
	if log.size() < LOG_FROM or log.size() < _log_after + 300: return false
	var had: int = log.size()
	log = log.filter(func(e: Dictionary) -> bool:
		if int(e.get("turn", 0)) >= turn - LOG_FRESH or not (String(e.get("kind", "")) in LOG_CHATTER): return true
		for k in ["a", "b"]:
			var who: int = int(e.get(k, 0))
			if who > 0 and who < N1 and (human[who] != 0 or glory.has(who)): return true
		return false)
	_log_after = log.size()
	return log.size() != had

func eliminate(n: int) -> void:
	for p in P:                                                                       # an army without a country lays down its arms: what it held goes back to its owner
		if occupier[p] != n: continue
		occupier[p] = 0; siege[p] = 0; unrest[p] = 0; occ_rev += 1
		army[p] = maxi(1, mini(army[p], au(8.0))); gen[p] = 0; touch(p)
	for o in range(1, N1):                                                            # every tie ends with it
		if o == n: continue
		if rel[n * N1 + o] != D.REL_PEACE: set_rel(n, o, D.REL_PEACE)
		nap_expiry.erase(mini(n, o) * N1 + maxi(n, o))
		access[n * N1 + o] = 0; access[o * N1 + n] = 0
		if overlord[o] == n: overlord[o] = 0; tribute[o] = 0; liberty[o] = 0.0
	overlord[n] = 0; tribute[n] = 0; liberty[n] = 0.0
	marches = marches.filter(func(m): return int(m["n"]) != n)
	asks = asks.filter(func(a): return int(a["n"]) != n)                              # ...and envoys on their way to it turn back with what they cost (TBAsks.resolve)
	pending = pending.filter(func(e): return int(e["n"]) != n and int(e.get("from", 0)) != n)
	TBTrade.cancel_all(self, n)
	set_alive(n, 0)
	log.append({"turn": turn, "kind": "eliminated", "a": n})

# ---------------------------------------------------------------- commands: see commands.gd (the ONLY mutation API)
func apply(c: Dictionary) -> Dictionary: return TBCommands.apply(self, c)

## read-only: would this command pass validation, and what does it cost? {ok, reason, gold, moves, men, dp, short, ...} (engine/can.gd). "n" defaults to the human.
func can(c: Dictionary) -> Dictionary: return TBCan.check(self, c)

# ---------------------------------------------------------------- misc

## rules >= 1: muted inks, like hand-tinted washes on an old chart (still distinct neighbours via the golden angle)
static func gen_wash(n: int) -> int:
	var h := fposmod(n * 137.508, 360.0)
	var s := 0.34 + (n % 3) * 0.07
	var v := 0.58 + (n % 4) * 0.055
	return Color.from_hsv(h / 360.0, s, v).to_rgba32() >> 8

func end_turn() -> PackedInt32Array:
	_lab_turn = -1                                  # the labour cache is derived state: a game loaded from a save has none, so every turn starts without one in both
	return TBTurn.end_turn(self)

func state_checksum() -> int:
	# order-sensitive integer checksum over key arrays (used for oracle comparison with the JS reference)
	var h: int = 2166136261
	for arr in [owner, occupier, army, pop]:
		for i in arr.size():
			h = TBRng.imul(h ^ (arr[i] & 0xFFFF), 16777619)
	for i in gold.size():
		h = TBRng.imul(h ^ (int(gold[i]) & 0xFFFF), 16777619)
	for i in rel.size():
		h = TBRng.imul(h ^ rel[i], 16777619)
	h = TBRng.imul(h ^ turn, 16777619)
	return h
