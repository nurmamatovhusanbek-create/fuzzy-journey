## How a battle is fought, beyond the count of men (docs/WAR_DESIGN.md section 15): where the armies stand, how fresh they are, and the way the commander chooses to attack.
##   Flanks       every other army of yours (or of a friend at war with him) that borders the defender and is strong enough to matter makes your attack stronger.
##   Surrounded   a beaten army with no land of its own next to it cannot retreat: all its men surrender.
##   Tired        an army that has attacked this turn attacks again with less strength. It defends as well as ever, and it is fresh again next turn.
##   Plan         steady (the usual battle), storm (stronger and quicker against walls, dearer in men, few of the beaten get away), raid (one move, no land, his men and his works suffer).
## Everything is worked out by assess(), which the preview and the real battle share, so what the player is shown is what happens.
class_name TBTactics
extends RefCounted

const D = preload("res://src/engine/data.gd")

const STEADY := 0
const STORM := 1
const RAID := 2
static var PLANS: Array = ["steady", "storm", "raid"]

const FLANK := 0.08                 # added strength per other side the defender is pressed from...
const FLANK_MAX := 3                # ...for at most this many
const FLANK_MEN := 0.25             # an army counts as a side when it has a quarter of the defenders' number
const TIRED := 0.20                 # strength lost per attack already made this turn
const TIRED_MAX := 3
const STORM_MUL := 1.15
const STORM_OWN := 1.5              # his own losses in a storm, against the steady attack
const STORM_FOE := 1.15
const STORM_ESCAPE := 0.5           # share of the beaten that gets away after a storm (TBBattle.RETREAT otherwise)
const RAID_OWN := 0.5
const RAID_FOE := 0.75
const RAID_WORKS := 10              # points of the defender's field works (TBGame.defense) a raid pulls down
const RAID_MP := 1

static func mp_cost(plan: int) -> float: return float(RAID_MP) if plan == RAID else float(D.MP_ATTACK)

## how the losses of a plan differ: {rounds, mul, own, foe}
static func shape(plan: int, trait_id: int) -> Dictionary:
	match plan:
		STORM: return {"rounds": TBBattle.ROUNDS, "mul": STORM_MUL, "own": STORM_OWN * (0.6 if trait_id == TBGenerals.STORMER else 1.0), "foe": STORM_FOE}
		RAID: return {"rounds": 1, "mul": 1.0, "own": RAID_OWN, "foe": RAID_FOE * (1.6 if trait_id == TBGenerals.RAIDER else 1.0)}
	return {"rounds": TBBattle.ROUNDS, "mul": 1.0, "own": 1.0, "foe": 1.0}

## the provinces besides `from` whose armies press the defender of `to` for n
static func flanks(g: TBGame, n: int, from: int, to: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var foe: int = g.controller(to)
	if foe == 0 or g.army[to] <= 0: return out
	var need: int = maxi(g.au(5.0), int(float(g.army[to]) * FLANK_MEN))
	for i in range(g.nb_off[to], g.nb_off[to + 1]):
		var q: int = g.nb[i]
		if q == from or g.nb_sea[i] != 0 or g.army[q] < need or out.has(q): continue
		var c: int = g.controller(q)
		if c == n or (c != 0 and c != foe and g.friendly(n, c) and g.get_rel(c, foe) == D.REL_WAR): out.append(q)
	return out

## where the beaten army of `to` would fall back to: the strongest neighbour its nation still holds, not the one the attack came from; -1 = nowhere, it is surrounded
static func way_out(g: TBGame, to: int, from: int) -> int:
	var n: int = g.controller(to)
	if n == 0: return -1
	var best := -1
	for i in range(g.nb_off[to], g.nb_off[to + 1]):
		var q: int = g.nb[i]
		if q == from or g.controller(q) != n: continue
		if best < 0 or g.army[q] > g.army[best]: best = q
	return best

static func tired_mul(g: TBGame, p: int, trait_id: int) -> float:
	return 1.0 - TIRED * (0.5 if trait_id == TBGenerals.TIRELESS else 1.0) * float(mini(TIRED_MAX, g.tired[p]))

## `k` men who have attacked `t` times join the `stay` men already in p. The tired are felt as soon as they are more than a handful: marching worn out men into a fresh garrison and out again does not rest them
const MIX_SLACK := 0.15
static func mix(g: TBGame, p: int, stay: int, k: int, t: int) -> void:
	if stay + k <= 0: g.tired[p] = 0; return
	g.tired[p] = clampi(int(ceil((float(stay) * g.tired[p] + float(k) * t) / float(stay + k) - MIX_SLACK)), 0, TIRED_MAX)

## both armies as they would meet: {send, atk, dfn, rides, tr (the attacking commander's trait), why: [[key, percent]], sides, trapped}
## `why` lists what makes your side stronger (+) or weaker (-) than the bare count of men; it is only filled when `tell`
static func assess(g: TBGame, n: int, from: int, to: int, troops: int, plan: int, tell: bool = false) -> Dictionary:
	var avail: int = g.army[from]
	var send: int = maxi(1, mini(troops if troops != 0 else avail - g.keep(), avail - g.keep()))
	var foe: int = g.controller(to)
	var rides: bool = TBGenerals.follows(g, from, avail - send)
	var tr: int = TBGenerals.trait_of(g, from) if rides else 0
	var tr_d: int = TBGenerals.trait_of(g, to)
	var ground: float = float(D.TERRAIN_ATK[g.terrain[to]])
	if tr == TBGenerals.HILLMAN: ground = maxf(1.0, ground)
	var fl := flanks(g, n, from, to)
	var side: float = (0.12 if tr == TBGenerals.TACTICIAN else FLANK) * float(mini(FLANK_MAX, fl.size()))
	var worn: float = tired_mul(g, from, tr)
	var boss: float = TBGenerals.mul(g, from) if rides else 1.0
	var boss_d: float = TBGenerals.mul(g, to) * (TBGenerals.ROCK_MUL if tr_d == TBGenerals.ROCK else 1.0)
	var mine: float = g.combat_mul(n); var his: float = g.combat_mul(foe)
	var out := {"send": send, "rides": rides, "tr": tr, "sides": fl, "trapped": foe != 0 and g.army[to] > 0 and way_out(g, to, from) < 0, "why": [],
		"atk": float(send) * mine * ground * (1.0 + side) * worn * boss, "dfn": float(g.army[to]) * his * g.def_mul(to) * boss_d}
	if tell:
		var w: Array = []
		_tell(w, "flank", 1.0 + side); _tell(w, "tired", worn); _tell(w, "lead", boss / boss_d)
		_tell(w, "ground", ground / (1.0 + float(D.TERRAIN_DEF[g.terrain[to]])))
		_tell(w, "walls", 1.0 / maxf(0.1, g.def_mul(to) - float(D.TERRAIN_DEF[g.terrain[to]])))
		_tell(w, "arms", mine / maxf(0.01, his))
		out["why"] = w
	return out

static func _tell(w: Array, key: String, m: float) -> void:
	var pct: int = int(round((m - 1.0) * 100.0))
	if absi(pct) >= 3: w.append([key, pct])
