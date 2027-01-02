## Honours: what a player has earned over all his games. A view-layer helper: reads game state and log, never mutates the game.
## Three things are kept in cfg (the caller saves it when something new is reported):
##   honours {id: "year"}                     the medals of LIST, each with a weight (bronze, silver, gold) and a cabinet it hangs in
##   deeds   {id: {y: year, n: nation tag}}   the deeds of real history done (TBDeeds)
##   tally   {...}                            counters that run over all games: provinces taken, goals reached, turns played in each age, nations and continents played ...
##   records {kind: {v, n, y}}                the best of any one game
## Medals and deeds are worth points; points make a rank (RANKS).
class_name TBHonours
extends RefCounted

const D = preload("res://src/engine/data.gd")

static var SETS: Array = ["war", "realm", "wealth", "court", "mind", "council", "history", "campaign"]
static var SET_SIGN: Dictionary = {"war": "wars", "realm": "crown", "wealth": "treasury", "court": "envoys", "mind": "research", "council": "council", "history": "annals", "campaign": "flag"}
static var POINTS: Array = [0, 10, 25, 50]
static var DEED_POINTS: Array = [0, 10, 20, 40]
## points from which a rank is held: names rank_0 ... rank_8
static var RANKS: Array = [0, 50, 150, 350, 700, 1200, 2000, 3200, 5000]

## id, sign, weight, cabinet, what has to be reached (0 = something that happens, read from the log)
static var LIST: Array = [
	["first_blood", "attack", 1, "war", 0], ["storm_capital", "fortress", 1, "war", 0], ["never_kneel", "fortify", 1, "war", 0], ["ultimatum_win", "scales", 1, "war", 0], ["infamous", "infamy", 1, "war", 0],
	["giant_slayer", "attack", 2, "war", 0], ["three_fronts", "wars", 2, "war", 3], ["five_star", "general_star", 2, "war", 5], ["taken_100", "flag", 2, "war", 100], ["taken_1000", "flag", 3, "war", 1000], ["phoenix", "lamp", 3, "war", 0],
	["decreed", "scroll", 1, "realm", 1], ["unifier", "terrain", 1, "realm", 0], ["new_name", "crown", 1, "realm", 0], ["empire_30", "flag", 1, "realm", 30], ["empire_60", "watchtower", 2, "realm", 60], ["acorn", "farm", 2, "realm", 0],
	["regions_3", "terrain", 2, "realm", 3], ["empire_100", "nations", 3, "realm", 100], ["names_5", "crown", 3, "realm", 5], ["one_city", "fortify", 3, "realm", 80], ["mosaic", "nations", 3, "realm", 28],
	["merchant", "trade", 1, "wealth", 3], ["treasure", "coins", 1, "wealth", 5], ["trade_6", "routes", 2, "wealth", 6], ["builder", "build", 2, "wealth", 100], ["treasure_30", "treasury", 3, "wealth", 30],
	["heir", "crown", 1, "court", 0], ["matchmaker", "heart", 1, "court", 0], ["suzerain", "council", 1, "court", 1], ["alliances", "link", 1, "court", 3], ["suzerain_5", "council", 2, "court", 5], ["long_peace", "dove", 2, "court", 50], ["concert", "envoys", 3, "court", 0],
	["tree_6", "path", 1, "mind", 6], ["golden_one", "star", 1, "mind", 0], ["modern_age", "flask", 2, "mind", 0], ["first_in_mind", "library", 2, "mind", 0], ["tree_12", "path", 3, "mind", 12], ["golden_3", "star", 3, "mind", 3],
	["amb_1", "goals", 1, "council", 1], ["amb_bold", "goals", 2, "council", 0], ["amb_10", "council", 2, "council", 10], ["amb_50", "council", 3, "council", 50],
	["deed_1", "annals", 1, "history", 1], ["deed_10", "annals", 1, "history", 10], ["deed_game", "lamp", 2, "history", 4], ["deed_30", "annals", 2, "history", 30], ["deed_page", "library", 3, "history", 0], ["deed_75", "annals", 3, "history", 75], ["deed_150", "annals", 3, "history", 150], ["deed_ages", "clock", 3, "history", 13],
	["veteran", "book", 1, "campaign", 100], ["victor", "trophy", 2, "campaign", 0], ["long_200", "clock", 2, "campaign", 200], ["ages_5", "clock", 2, "campaign", 5], ["nations_10", "flag", 2, "campaign", 10],
	["ages_13", "clock", 3, "campaign", 13], ["world_5", "nations", 3, "campaign", 5], ["victor_ways", "trophy", 3, "campaign", 3], ["victor_small", "trophy", 3, "campaign", 0], ["victor_hard", "trophy", 3, "campaign", 0],
]
## found by chance: nobody is told that they exist. They are not in any count, and their cabinet in the Hall opens with the first of them
static var HIDDEN: Array = [["wonders_1", "trophy", 1, "hidden", 0], ["wonders_2", "trophy", 2, "hidden", 0], ["wonders_3", "trophy", 3, "hidden", 0], ["wonders_book", "library", 3, "hidden", TBWonders.count()]]
const PLAYED := 20                                             # turns in an age, with a nation or on a continent before it counts as played
static var _ix: Dictionary = {}

static func spec(id: String) -> Array:
	if _ix.is_empty(): for it in LIST + HIDDEN: _ix[it[0]] = it
	return _ix.get(id, [])
static func tier(id: String) -> int: return int(spec(id)[2]) if not spec(id).is_empty() else 1
static func has(cfg: Dictionary, id: String) -> bool: return (cfg.get("honours", {}) as Dictionary).has(id)
static func count(cfg: Dictionary) -> int:
	var k := 0
	for id in cfg.get("honours", {}): if not spec(String(id)).is_empty(): k += 1
	return k
static func deed_count(cfg: Dictionary) -> int: return (cfg.get("deeds", {}) as Dictionary).size()
static func has_deed(cfg: Dictionary, id: String) -> bool: return (cfg.get("deeds", {}) as Dictionary).has(id)

static func points(cfg: Dictionary) -> int:
	var k := 0
	for id in cfg.get("honours", {}):
		if not spec(String(id)).is_empty(): k += int(POINTS[tier(String(id))])
	TBDeeds.ensure()
	for id in cfg.get("deeds", {}):
		var d := TBDeeds.deed(String(id))
		if not d.is_empty(): k += int(DEED_POINTS[int(d["g"])])
	return k

static func rank_of(pts: int) -> int:
	var r := 0
	for i in RANKS.size(): if pts >= int(RANKS[i]): r = i
	return r
## [rank, points within it, points it takes to the next (0 = the last rank)]
static func rank(cfg: Dictionary) -> Array:
	var p := points(cfg); var r := rank_of(p)
	return [r, p - int(RANKS[r]), (int(RANKS[r + 1]) - int(RANKS[r])) if r + 1 < RANKS.size() else 0]

# ---------------------------------------------------------------- what runs over all games
static func _t(cfg: Dictionary) -> Dictionary:
	if not (cfg.get("tally") is Dictionary): cfg["tally"] = {}
	return cfg["tally"]
static func tally(cfg: Dictionary, k: String) -> int: return int((cfg.get("tally", {}) as Dictionary).get(k, 0))
static func _add(cfg: Dictionary, k: String, by: int = 1) -> void: _t(cfg)[k] = tally(cfg, k) + by
static func _bag(cfg: Dictionary, k: String) -> Dictionary:
	var t := _t(cfg)
	if not (t.get(k) is Dictionary): t[k] = {}
	return t[k]
static func bag_size(cfg: Dictionary, k: String, least: int = 1) -> int:
	var out := 0
	var b: Variant = (cfg.get("tally", {}) as Dictionary).get(k)
	if b is Dictionary: for x in b: if int(b[x]) >= least: out += 1
	return out

## one finished turn of the running game: the age, the nation and the continent it was played in, and the records of a single game
static func turn_played(g: TBGame, cfg: Dictionary) -> void:
	var me := g.human_id
	if me <= 0 or g.alive[me] == 0: return
	var e := TBGlory.of(g, me)
	var tag: String = String(e.get("tag", g.nat_code[me]))
	_add(cfg, "turns")
	for b in [["ages", g.era_id], ["nations", tag], ["world", str(TBDeeds.continent(g.world, g.capital_of[me])) if g.capital_of[me] >= 0 else ""]]:
		if String(b[1]) == "": continue
		var bag := _bag(cfg, String(b[0]))
		bag[b[1]] = int(bag.get(b[1], 0)) + 1
	for i in TBWonders.held(g, me): _bag(cfg, "wonders")[TBWonders.id_of(i)] = 1
	_record(cfg, "lands", g.own_count(me), g, tag); _record(cfg, "renown", int(e.get("ren", 0)), g, tag)
	_record(cfg, "deeds", (e.get("deeds", {}) as Dictionary).size(), g, tag); _record(cfg, "turns", g.turn, g, tag)

static func _record(cfg: Dictionary, k: String, v: int, g: TBGame, tag: String) -> void:
	if not (cfg.get("records") is Dictionary): cfg["records"] = {}
	var r: Variant = cfg["records"].get(k)
	if v > 0 and (not (r is Dictionary) or v > int(r.get("v", 0))): cfg["records"][k] = {"v": v, "n": tag, "e": g.era_id, "y": g.year}

# ---------------------------------------------------------------- what earns them
## returns the medals newly earned by this log entry (the caller records them); counters that run over all games are kept in cfg
static func on_log(g: TBGame, e: Dictionary, cfg: Dictionary = {}) -> PackedStringArray:
	var me := g.human_id
	var out := PackedStringArray()
	var a: int = e.get("a", -1); var b: int = e.get("b", -1)
	match String(e["kind"]):
		"occupied":
			if a == me:
				out.append("first_blood"); _add(cfg, "taken")
				if int(e.get("p", -1)) >= 0 and g.capital[int(e["p"])] != 0: out.append("storm_capital")
		"ceded": if a == me and b > 0 and b < g.N1 and int(e.get("k", 0)) > 0 and g.own_count(b) + int(e["k"]) >= 2 * (g.own_count(me) - int(e["k"])): out.append("giant_slayer")
		"ruler": if a == me and String(e["k"]) != "elected": out.append("heir")
		"marriage": if a == me or b == me: out.append("matchmaker")
		"realm":
			if a == me: out.append("unifier"); _bag(cfg, "regions")[String(e.get("id", ""))] = 1
		"formed":
			if a == me: out.append("new_name"); _bag(cfg, "names")[String(TBLineage.STAGES[b]["id"]) if b >= 0 and b < TBLineage.STAGES.size() else ""] = 1
		"built": if a == me: _add(cfg, "built")
		"wonder": if a == me: out.append("wonders_%d" % clampi(int(e.get("k", 1)), 1, 3))
		"golden": if a == me: out.append("golden_one"); _add(cfg, "golden")
		"amb":
			if a == me and int(e.get("ok", 0)) == 1:
				_add(cfg, "amb")
				if int((e.get("amb", {}) as Dictionary).get("g", 1)) >= 3: out.append("amb_bold")
		"ultimatum":
			if a == me and e["k"] == "yield": out.append("ultimatum_win")
			if b == me and e["k"] == "refuse": out.append("never_kneel")
		"victory":
			if a == me:
				out.append("victor"); _bag(cfg, "wins")[String(e.get("id", ""))] = 1
				var gl := TBGlory.of(g, me)
				if int(gl.get("own0", 99)) <= 5 and not gl.is_empty(): out.append("victor_small")
				if g.difficulty == "hard": out.append("victor_hard")
	return out

## the medals that were found by chance, when there is one: [have, all]; an empty list tells the Hall to say nothing
static func found(cfg: Dictionary) -> Array: return HIDDEN if HIDDEN.any(func(it: Array) -> bool: return has(cfg, String(it[0]))) else []
## how many medals the book speaks of
static func total(cfg: Dictionary) -> int: return LIST.size() + found(cfg).size()

## how far a medal is: what has been reached, against spec()[4]. Medals that simply happen answer 0
static func have(g: TBGame, cfg: Dictionary, id: String) -> float:
	match id:                                                      # over all games: known without a game running
		"taken_100", "taken_1000": return tally(cfg, "taken")
		"builder": return tally(cfg, "built")
		"mosaic": return bag_size(cfg, "regions")
		"names_5": return bag_size(cfg, "names")
		"amb_1", "amb_50": return tally(cfg, "amb")
		"deed_1", "deed_10", "deed_30", "deed_75", "deed_150": return deed_count(cfg)
		"deed_ages":
			var ages := {}
			TBDeeds.ensure()
			for d in cfg.get("deeds", {}): ages[TBDeeds.deed(String(d)).get("era", "")] = 1
			ages.erase(""); return ages.size()
		"ages_5", "ages_13": return bag_size(cfg, "ages", PLAYED)
		"nations_10": return bag_size(cfg, "nations", PLAYED)
		"world_5": return bag_size(cfg, "world", PLAYED)
		"wonders_book": return bag_size(cfg, "wonders")
		"victor_ways": return bag_size(cfg, "wins")
	if g == null or g.human_id <= 0 or g.alive[g.human_id] == 0: return 0.0
	var me := g.human_id
	var e := TBGlory.of(g, me)
	var own := g.own_count(me)
	match id:
		"three_fronts": return float(g.war_cnt[me]) if _whole(g, me) else 0.0
		"five_star":
			var best := 0
			for p in g.owned(me): if g.gen[p] != 0: best = maxi(best, TBGenerals.skill(g, p))
			return best
		"decreed": return TBDecisions.active_count(g, me)
		"empire_30", "empire_60", "empire_100": return float(own) if int(e.get("own0", 0)) < int(spec(id)[4]) else 0.0        # what was held on the first day is not earned
		"regions_3":
			var k := 0
			if g.realm_done.size() == g.N1 * TBRealms.count(): for i in TBRealms.count(): k += 1 if g.realm_done[me * TBRealms.count() + i] != 0 else 0
			return float(k) if int(e.get("own0", 0)) < 60 else 0.0
		"one_city": return float(g.turn) if int(e.get("hi", 2)) == 1 and own == 1 else 0.0
		"merchant", "trade_6": return g.trade_cnt[me]
		"treasure", "treasure_30": return floorf(g.gold[me] / TBDeeds.gold_unit(g, me) * 10.0) / 10.0
		"suzerain", "suzerain_5": return TBDeeds.vassals(g, me)
		"alliances": return TBDeeds.allies(g, me)
		"long_peace": return float(e.get("peace", 0))
		"tree_6", "tree_12": return TBPath.count(g, me)
		"golden_3": return float(e.get("ages", 0))
		"amb_10": return float(e.get("won", 0))
		"deed_game": return (e.get("deeds", {}) as Dictionary).size()
		"veteran", "long_200": return g.turn
	return 0.0

static func _whole(g: TBGame, me: int) -> bool:
	for p in g.owned(me): if g.occupier[p] != 0: return false
	return true

## medals that follow from how things stand
static func on_state(g: TBGame, cfg: Dictionary = {}) -> PackedStringArray:
	var me := g.human_id
	var out := PackedStringArray()
	if me <= 0 or g.alive[me] == 0: return out
	var old: Dictionary = cfg.get("honours", {})
	for it in LIST + HIDDEN:
		if int(it[4]) > 0 and not old.has(it[0]) and have(g, cfg, String(it[0])) >= float(it[4]): out.append(it[0])
	if g.coalition[me] != 0: out.append("infamous")
	var e := TBGlory.of(g, me); var own := g.own_count(me)
	if not e.is_empty():
		if int(e.get("low", 9)) == 1 and int(e.get("hi", 0)) >= 5 and own >= 10 and int(e.get("own0", 0)) >= 2: out.append("phoenix")
		if int(e.get("own0", 9)) <= 2 and own >= 30: out.append("acorn")
		if float(e.get("tech0", 9.0)) < 4.0 and g.era[me] >= 4: out.append("modern_age")
		if g.turn >= 10 and g.tech_level[me] >= g.tech_top - 0.001 and float(e.get("tech0", 9.0)) < float(e.get("top0", 0.0)) - 0.05: out.append("first_in_mind")
		if not old.has("deed_page"):
			var all := 0; var done := 0
			for d in TBDeeds.of(g.era_id, String(e.get("tag", ""))):
				if (d["tags"] as Array).has("*"): continue
				all += 1; done += 1 if (cfg.get("deeds", {}) as Dictionary).has(d["id"]) else 0
			if all >= 3 and done == all: out.append("deed_page")
	var hs := TBTurn.hold_status(g, me, "diplomatic")
	if hs.y > 0 and hs.x >= hs.y: out.append("concert")           # the old "diplomatic hegemony", now an achievement
	if g.over and g.winner == me: out.append("victor")
	return out

## records new ids in cfg; returns only the ones that were not yet unlocked
static func record(g: TBGame, cfg: Dictionary, ids: PackedStringArray) -> PackedStringArray:
	var fresh := PackedStringArray()
	var d: Dictionary = cfg.get("honours", {})
	for id in ids:
		if d.has(id): continue
		d[id] = str(g.year)
		fresh.append(id)
	cfg["honours"] = d
	return fresh

## a deed of history done for the first time in any game; false = it was in the book already
static func record_deed(g: TBGame, cfg: Dictionary, id: String) -> bool:
	if not (cfg.get("deeds") is Dictionary): cfg["deeds"] = {}
	if cfg["deeds"].has(id): return false
	cfg["deeds"][id] = {"y": g.year, "n": String(TBGlory.of(g, g.human_id).get("tag", ""))}
	return true

## a deed's entry in the book: {y, n}, whatever the file said
static func deed_entry(cfg: Dictionary, id: String) -> Dictionary:
	var v: Variant = (cfg.get("deeds", {}) as Dictionary).get(id)
	return v if v is Dictionary else {}

## what was read from the settings file is made to fit: unknown ids go, counters are whole numbers above zero
static func mend(cfg: Dictionary) -> void:
	TBDeeds.ensure()
	for id in (cfg.get("honours", {}) as Dictionary).keys(): if not (id is String) or not (cfg["honours"][id] is String) or String(cfg["honours"][id]).length() > 12: cfg["honours"].erase(id)
	var ds: Dictionary = cfg.get("deeds", {})
	for id in ds.keys():
		var v: Variant = ds[id]
		if not (id is String) or TBDeeds.index_of(id) < 0 or not (v is Dictionary) or not (v.get("y") is int) or not (v.get("n") is String): ds.erase(id)
	var t: Dictionary = cfg.get("tally", {})
	for k in t.keys():
		if t[k] is Dictionary:
			for x in t[k].keys(): if not (x is String) or not (t[k][x] is int) or t[k][x] < 0: t[k].erase(x)
		elif not (t[k] is int) or t[k] < 0: t.erase(k)
	var r: Dictionary = cfg.get("records", {})
	for k in r.keys():
		var v: Variant = r[k]
		if not (v is Dictionary) or not (v.get("v") is int) or not (v.get("n") is String) or not (v.get("e") is String) or not (v.get("y") is int): r.erase(k)
