## The world as it stood: the alliances, rivalries, dependencies and treaties an era opens with, and the wars history had in store for it.
## Names are the nation codes of data/eras/<era>.json. Pacts bind both ways; a rivalry is a grudge both courts carry; a dependency makes the second state the vassal of the first.
## A dated war [year, half, attacker, defender] is declared by the computer on that turn if both states still stand, are at peace and the attacker is not a player: history sets the
## stage, the player and the wars already fought change it. The declaration calls allies like any other, so 1914 spreads through the pacts by itself.
class_name TBBlocs
extends RefCounted

const D = preload("res://src/engine/data.gd")
const RIVAL_GRUDGE := 45
const COLONY_TRIBUTE := 20

static var PACTS: Dictionary = {
	"mongol": [["france", "scotland"]],
	"timurid": [["france", "scotland"]],
	"discovery": [["castille", "arago_n"], ["france", "scottland"], ["england", "portugal"]],
	"gunpowder": [["tsardom_of_muscovy", "denmark_norway"], ["england_and_ireland", "netherlands"], ["austrian_empire", "england_and_ireland"], ["france", "spanish_habsburg"]],
	"napoleonic": [["france", "spain"], ["france", "batavian_republic"], ["france", "helvetic_republic"], ["uk", "portugal"], ["uk", "kingdom_of_the_two_sicilies"], ["uk", "sweden"],
		["uk", "russian_empire"], ["russian_empire", "austrian_empire"], ["ottoman_empire", "france"]],
	"victorian": [["british_empire", "portugal"], ["russian_empire", "austria_hungary"], ["british_empire", "ottoman_empire"], ["france", "ottoman_empire"]],
	"ww1": [["france", "russia"], ["france", "british_empire"], ["british_empire", "russia"], ["russia", "serbia"], ["serbia", "montenegro"], ["british_empire", "portugal"], ["british_empire", "empire_of_japan"],
		["british_empire", "belgium"], ["german_empire", "austria_hungary"], ["german_empire", "ottoman_empire"], ["austria_hungary", "bulgaria"], ["german_empire", "bulgaria"]],
	"ww2": [["france", "british_empire"], ["france", "poland"], ["british_empire", "poland"], ["british_empire", "canada"], ["british_empire", "australia"], ["british_empire", "new_zealand"],
		["british_empire", "union_of_south_africa"], ["germany", "italy"], ["germany", "empire_of_japan"], ["germany", "hungary"], ["ussr", "mongolia"]],
	"coldwar": [["usa", "british_empire"], ["usa", "france"], ["usa", "canada"], ["usa", "italy"], ["usa", "turkey"], ["british_empire", "france"], ["british_empire", "norway"], ["british_empire", "netherlands"],
		["british_empire", "belgium"], ["british_empire", "denmark"], ["ussr", "poland"], ["ussr", "czechoslovakia"], ["ussr", "hungary"], ["ussr", "romania"], ["ussr", "bulgaria"], ["ussr", "mongolia"],
		["syria", "jordan"]],
}

static var RIVALS: Dictionary = {
	"ancient": [["rome", "carthage"], ["rome", "macedon_and_hellenic_league"], ["seleucid_kingdom", "ptolemaic_kingdom"], ["han_empire", "xiongnu"], ["seleucid_kingdom", "parthia"]],
	"roman": [["roman_empire", "parthian_empire"], ["han", "koguryo"]],
	"medieval": [["seljuk_empire", "byzantine_empire"], ["seljuk_empire", "fatimid_caliphate"], ["almoravid_dynasty", "leo_n"], ["song_empire", "liao"], ["kievan_rus", "cuman_kipchak_confederation"], ["england", "scotland"]],
	"mongol": [["ilkhanate", "mamluke_sultanate"], ["english_territory", "france"], ["english_territory", "scotland"], ["ilkhanate", "khanate_of_the_golden_horde"], ["castile", "morocco"], ["teutonic_knights", "lithuania"]],
	"timurid": [["timurid_empire", "ottoman_empire"], ["timurid_empire", "sultanate_of_delhi"], ["timurid_empire", "mamluke_sultanate"], ["english_territory", "france"], ["poland_lithuania", "teutonic_knights"], ["ottoman_empire", "byzantine_empire"], ["ottoman_empire", "hungary"]],
	"discovery": [["ottoman_empire", "imperial_hungary"], ["ottoman_empire", "mamluke_sultanate"], ["ottoman_empire", "venice"], ["france", "england"], ["france", "arago_n"], ["grand_duchy_of_moscow", "poland_lithuania"], ["grand_duchy_of_moscow", "golden_horde"], ["aztec_empire", "castille"]],
	"gunpowder": [["sweden", "tsardom_of_muscovy"], ["sweden", "denmark_norway"], ["sweden", "polish_lithuanian_commonwealth"], ["france", "austrian_empire"], ["france", "england_and_ireland"], ["ottoman_empire", "tsardom_of_muscovy"], ["ottoman_empire", "safavid_empire"], ["ottoman_empire", "austrian_empire"]],
	"napoleonic": [["france", "uk"], ["france", "austrian_empire"], ["france", "prussia"], ["france", "russian_empire"], ["russian_empire", "ottoman_empire"], ["russian_empire", "persia"], ["uk", "spain"], ["uk", "maratha_confederacy"]],
	"victorian": [["russian_empire", "ottoman_empire"], ["russian_empire", "british_empire"], ["france", "germany"], ["germany", "austria_hungary"], ["austria_hungary", "italy"], ["british_empire", "manchu_empire"], ["peru", "chile"]],
	"ww1": [["german_empire", "france"], ["german_empire", "british_empire"], ["german_empire", "russia"], ["austria_hungary", "serbia"], ["austria_hungary", "russia"], ["austria_hungary", "italy"], ["ottoman_empire", "russia"], ["ottoman_empire", "greece"], ["bulgaria", "serbia"], ["empire_of_japan", "manchu_empire"]],
	"ww2": [["germany", "poland"], ["germany", "france"], ["germany", "british_empire"], ["germany", "ussr"], ["empire_of_japan", "chinese_warlords"], ["empire_of_japan", "united_states"], ["italy", "greece"], ["ussr", "finland"], ["ussr", "empire_of_japan"]],
	"coldwar": [["usa", "ussr"], ["british_empire", "ussr"], ["france", "ussr"], ["india", "pakistan"], ["israel", "syria"], ["israel", "jordan"], ["ussr", "turkey"], ["ussr", "yugoslavia"], ["china", "taiwan"]],
}

static var DEPENDENTS: Dictionary = {
	"napoleonic": [["spain", "philippines"], ["spain", "viceroyalty_of_the_ri_o_de_la_plata"], ["batavian_republic", "dutch_east_indies"], ["uk", "rupert_s_land"], ["uk", "acadian_peninsula_uk"]],
	"victorian": [["spain", "philippines"], ["british_empire", "canada"], ["british_empire", "cape_colony"], ["british_empire", "ceylon"], ["british_empire", "british_guiana"], ["netherlands", "dutch_guiana"], ["ottoman_empire", "romania"], ["ottoman_empire", "serbia"], ["ottoman_empire", "bulgaria"], ["ottoman_empire", "bosnia_herzegovina"]],
	"ww1": [["german_empire", "kamerun"], ["german_empire", "togoland"], ["german_empire", "german_south_west_africa"], ["russia", "finland"], ["russia", "georgia"], ["russia", "azerbaijan"], ["russia", "armenia"],
		["netherlands", "netherlands_indies"], ["netherlands", "suriname"], ["united_states", "philippines"], ["united_states", "puerto_rico"], ["british_empire", "canada"], ["british_empire", "australia"], ["british_empire", "new_zealand"],
		["british_empire", "malaya"], ["british_empire", "uganda"], ["british_empire", "ceylon"], ["british_empire", "guyana"], ["british_empire", "sierra_leone"], ["british_empire", "gambia_the"], ["france", "morocco"], ["france", "tunisia"],
		["france", "french_guiana"], ["spain", "spanish_morocco"], ["spain", "rio_de_oro"], ["portugal", "portuguese_guinea"], ["denmark", "iceland"]],
	"ww2": [["italy", "libya"], ["italy", "albania"], ["british_empire", "sudan"], ["british_empire", "egypt"], ["british_empire", "ceylon"], ["british_empire", "guyana"], ["british_empire", "malawi"], ["british_empire", "jamaica"],
		["british_empire", "dominion_of_newfoundland"], ["france", "tunisia"], ["france", "laos"], ["france", "togo"], ["france", "french_guiana"], ["france", "french_somaliland"], ["united_states", "puerto_rico"],
		["netherlands", "suriname"], ["portugal", "guinea_bissau"]],
}

## agreements not to attack: [a, b, turns]
static var TREATIES: Dictionary = {
	"ww2": [["germany", "ussr", 4], ["empire_of_japan", "ussr", 12]],
	"napoleonic": [["france", "prussia", 4]],
	"ww1": [["italy", "austria_hungary", 2], ["italy", "german_empire", 2]],
}

static var WARS: Dictionary = {
	"ancient": [[-217, 0, "rome", "carthage"], [-214, 0, "rome", "macedon_and_hellenic_league"], [-202, 0, "seleucid_kingdom", "ptolemaic_kingdom"]],
	"roman": [[118, 0, "parthian_empire", "armenia"], [161, 0, "parthian_empire", "roman_empire"]],
	"medieval": [[1097, 0, "byzantine_empire", "seljuk_empire"], [1099, 0, "fatimid_caliphate", "seljuk_empire"], [1115, 0, "liao", "song_empire"]],
	"mongol": [[1300, 1, "ilkhanate", "mamluke_sultanate"], [1303, 0, "english_territory", "scotland"], [1337, 0, "english_territory", "france"]],
	"timurid": [[1402, 0, "timurid_empire", "ottoman_empire"], [1410, 0, "poland_lithuania", "teutonic_knights"], [1415, 0, "english_territory", "france"]],
	"discovery": [[1494, 1, "france", "papal_states"], [1500, 0, "grand_duchy_of_moscow", "poland_lithuania"], [1516, 0, "ottoman_empire", "mamluke_sultanate"], [1519, 0, "castille", "aztec_empire"], [1521, 0, "ottoman_empire", "imperial_hungary"], [1532, 0, "castille", "inca_empire"]],
	"gunpowder": [[1700, 1, "tsardom_of_muscovy", "sweden"], [1701, 1, "austrian_empire", "france"], [1710, 1, "ottoman_empire", "tsardom_of_muscovy"]],
	"napoleonic": [[1804, 1, "france", "uk"], [1805, 1, "austrian_empire", "france"], [1806, 1, "prussia", "france"], [1806, 1, "ottoman_empire", "russian_empire"], [1812, 0, "france", "russian_empire"]],
	"victorian": [[1853, 1, "russian_empire", "ottoman_empire"], [1856, 1, "british_empire", "manchu_empire"], [1859, 0, "france", "austria_hungary"], [1866, 0, "germany", "austria_hungary"], [1870, 1, "france", "germany"], [1877, 0, "russian_empire", "ottoman_empire"]],
	"ww1": [[1914, 1, "austria_hungary", "serbia"], [1914, 1, "german_empire", "france"], [1914, 1, "german_empire", "russia"], [1914, 1, "german_empire", "belgium"], [1914, 1, "british_empire", "german_empire"], [1914, 1, "ottoman_empire", "russia"],
		[1915, 0, "italy", "austria_hungary"], [1915, 1, "bulgaria", "serbia"], [1916, 1, "romania", "austria_hungary"], [1917, 0, "united_states", "german_empire"]],
	"ww2": [[1939, 1, "germany", "poland"], [1939, 1, "france", "germany"], [1939, 1, "british_empire", "germany"], [1939, 1, "empire_of_japan", "chinese_warlords"], [1939, 1, "ussr", "finland"], [1940, 0, "germany", "norway"], [1940, 0, "germany", "denmark"],
		[1940, 0, "germany", "belgium"], [1940, 0, "italy", "france"], [1940, 1, "italy", "greece"], [1941, 0, "germany", "yugoslavia"], [1941, 0, "germany", "ussr"], [1941, 1, "empire_of_japan", "united_states"], [1941, 1, "united_states", "germany"], [1945, 1, "ussr", "empire_of_japan"]],
	"coldwar": [[1947, 1, "india", "pakistan"], [1948, 0, "syria", "israel"], [1950, 1, "china", "tibet"]],
}

## states that were already under arms: how many times the usual standing army they open with
static var MOBILISED: Dictionary = {
	"ancient": {"carthage": 2.5, "rome": 1.5, "macedon_and_hellenic_league": 1.5},
	"medieval": {"seljuk_empire": 1.5, "england": 1.3},
	"mongol": {"mongol_empire": 1.5, "ilkhanate": 1.4},
	"timurid": {"timurid_empire": 2.0, "ottoman_empire": 1.5},
	"discovery": {"ottoman_empire": 1.6, "castille": 1.4},
	"gunpowder": {"sweden": 2.2, "france": 1.6, "prussia": 1.8},
	"napoleonic": {"france": 2.2, "russian_empire": 1.3, "prussia": 1.5},
	"victorian": {"germany": 1.8},
	"ww1": {"german_empire": 2.0, "france": 1.3, "serbia": 1.6},
	"ww2": {"germany": 2.6, "empire_of_japan": 1.7, "ussr": 1.3},
	"coldwar": {"usa": 1.5, "ussr": 1.6, "israel": 2.0},
}

static func _id(g: TBGame, code: String) -> int:
	var n: int = g.nat_code.find(code)
	return n if n > 0 and g.alive[n] != 0 and n != g.rebel else 0

## the state of the world on the first day
static func init(g: TBGame) -> void:
	for x in PACTS.get(g.era_id, []):
		var a := _id(g, x[0]); var b := _id(g, x[1])
		if a != 0 and b != 0: g.set_rel(a, b, D.REL_ALLY)
	for x in RIVALS.get(g.era_id, []):
		var a := _id(g, x[0]); var b := _id(g, x[1])
		if a == 0 or b == 0: continue
		g.grudge[a * g.N1 + b] = maxi(g.grudge[a * g.N1 + b], RIVAL_GRUDGE); g.grudge[b * g.N1 + a] = maxi(g.grudge[b * g.N1 + a], RIVAL_GRUDGE)
	for x in DEPENDENTS.get(g.era_id, []):
		var a := _id(g, x[0]); var b := _id(g, x[1])
		if a != 0 and b != 0 and g.overlord[a] == 0: g.overlord[b] = a; g.tribute[b] = COLONY_TRIBUTE; g.liberty[b] = 0.0
	var arms: Dictionary = MOBILISED.get(g.era_id, {})
	for code in arms:
		var a := _id(g, code)
		if a == 0 or g.capital_of[a] < 0: continue
		var c: int = g.capital_of[a]
		g.army[c] = int(float(g.army[c]) * float(arms[code]))
	for x in TREATIES.get(g.era_id, []):
		var a := _id(g, x[0]); var b := _id(g, x[1])
		if a == 0 or b == 0 or g.get_rel(a, b) != D.REL_PEACE: continue
		g.set_rel(a, b, D.REL_NAP); g.nap_expiry[mini(a, b) * g.N1 + maxi(a, b)] = g.turn + int(x[2])

## the wars history holds in store for n from here on: [[year, the other state, true when n would be the one attacked]], in order of time. A war n itself would start is its own to decide
static func ahead(g: TBGame, n: int, years: int = 12) -> Array:
	var out: Array = []
	for x in WARS.get(g.era_id, []):
		var y: int = int(x[0])
		if y < g.year or y > g.year + years or (y == g.year and int(x[1]) < (1 if g.month_idx >= 6 else 0)): continue
		var a := _id(g, x[2]); var b := _id(g, x[3])
		if a == 0 or b == 0 or (a != n and b != n): continue
		out.append([y, b if a == n else a, b == n])
	return out

## the states n carries an old quarrel with, the largest first
static func rivals(g: TBGame, n: int) -> Array:
	var out: Array = []
	for o in range(1, g.N1):
		if o != n and g.alive[o] != 0 and g.grudge[n * g.N1 + o] >= RIVAL_GRUDGE: out.append(o)
	out.sort_custom(func(a, b): return g.own_count(a) > g.own_count(b) if g.own_count(a) != g.own_count(b) else a < b)
	return out

## a state a player takes over answers to nobody
static func free_player(g: TBGame, n: int) -> void:
	if g.turn <= 1 and g.overlord[n] != 0: g.overlord[n] = 0; g.tribute[n] = 0; g.liberty[n] = 0.0

## the wars dated to this turn. A calm world (the setting) keeps them away from the player
static func tick(g: TBGame) -> void:
	for x in WARS.get(g.era_id, []):
		if int(x[0]) != g.year or int(x[1]) != (1 if g.month_idx >= 6 else 0): continue
		var a := _id(g, x[2]); var b := _id(g, x[3])
		if a == 0 or b == 0 or g.human[a] != 0 or g.friendly(a, b) or g.get_rel(a, b) == D.REL_WAR or g.has_truce(a, b): continue
		if g.human[b] != 0 and g.aggr_level == 0: continue
		if bool(g.apply({"cmd": "declareWar", "n": a, "t": b, "_ult": true}).get("ok", false)): TBAims.set_aim(g, a, b, TBAims.pick(g, a, b))
