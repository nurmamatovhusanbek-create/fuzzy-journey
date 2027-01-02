## Rulers: every nation has a named leader with three skills (1..5) and a trait; they age, die and are succeeded.
## Deterministic without touching the main RNG: all rolls derive from a hash of (seed, nation, turn, salt).
class_name TBRulers
extends RefCounted

const D = preload("res://src/engine/data.gd")
const NAME_POOL := 156                      # the names of old saves: i18n keys rn_0 .. rn_155 (new rulers are named by TBPeople)
static var TRAITS: Array = ["none", "conqueror", "builder", "scholar", "merchant", "pious", "diplomat", "tyrant", "beloved"]
static var HEREDITARY: Array = [0, 1, 2, 4, 8]         # regime ids that pass power by blood: tribal feudal monarchy empire horde
const TERM_TURNS := 16                      # elected leaders face replacement every 8 years

## a throne in its own right: a colony's governor is a man sent there, not a king
static func _crown(g: TBGame, n: int) -> bool: return is_hereditary(g, n) and not TBRegimes.governor(g, n)

## a name for a new ruler, drawn once: "pk:<people>:<name>" for a crowned head (he is counted: Louis II), "pm:<number>" for a president (given name and family name, TBPeople)
static func _new_name(g: TBGame, n: int, r: TBRng) -> String:
	var f := TBPeople.of(g, n)
	return "pk:%d:%d" % [f, r.randi_n(TBPeople.kings(f))] if _crown(g, n) else "pm:%d" % TBPeople.man(f, r.randi_n(TBPeople.men(f)))

static var _hist: Dictionary = {}           # era id -> Array of {nation, name{en,ru}, age, adm, dip, mil, trait}
static var _hist_loaded := false

static func _h(g: TBGame, n: int, salt: int) -> TBRng:
	var h: int = g.seed_value ^ TBRng.imul(n + 1, 0x9E3779B1) ^ TBRng.imul(g.turn + 7, 0x85EBCA6B) ^ TBRng.imul(salt + 3, 0xC2B2AE35)
	var r := TBRng.new(h)
	r.next()
	return r

static func _load_hist() -> void:
	if _hist_loaded: return
	_hist_loaded = true
	var path := "res://data/rulers.json"
	if FileAccess.file_exists(path):
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary: _hist = d

static func is_hereditary(g: TBGame, n: int) -> bool:
	return HEREDITARY.has(int(g.regime[n])) or TBRegimes.crowned(g, n)

## allocate and roll a ruler for every living nation (rules >= 1)
static func init(g: TBGame) -> void:
	_load_hist()
	var hist: Array = _hist.get(g.era_id, [])
	for n in range(1, g.N1):
		if n == g.rebel or g.alive[n] == 0: continue
		var done := false
		for h in hist:
			var want := String(h["nation"]).to_lower()
			if want == g.nat_code[n].to_lower() or want == g.nat_name[n].to_lower():
				var nm: Dictionary = h["name"]
				g.r_name[n] = "%s|%s|%s" % [nm["en"], nm["ru"], nm["uz"]]
				g.r_num[n] = int(h.get("num", 0))
				g.r_born[n] = g.turn - int(h.get("age", 40)) * 2
				g.r_adm[n] = int(h["adm"]); g.r_dip[n] = int(h["dip"]); g.r_mil[n] = int(h["mil"])
				g.r_trait[n] = maxi(0, TRAITS.find(String(h.get("trait", "none"))))
				g.r_since[n] = g.turn - int(h.get("reign", 5)) * 2
				done = true; break
		if not done: roll(g, n, false)

## create a fresh ruler for n (heir = young; elected = mature)
static func roll(g: TBGame, n: int, heir: bool) -> void:
	var r := _h(g, n, 11)
	var age := (18 + r.randi_n(18)) if (heir and is_hereditary(g, n)) else (38 + r.randi_n(25))
	var prev: String = g.r_name[n]
	g.r_name[n] = _new_name(g, n, r)
	var ro := r.next()
	g.r_num[n] = 1 if ro < 0.55 else (2 if ro < 0.85 else 3)
	if not _crown(g, n) or g.regime[n] == 0 or not TBPeople.numbered(TBPeople.of(g, n)): g.r_num[n] = 1          # presidents, governors and chiefs are not counted, nor are the emperors of China
	elif prev == g.r_name[n]: g.r_num[n] = mini(9, g.r_num[n] + 1)
	g.r_born[n] = g.turn - age * 2
	g.r_since[n] = g.turn
	# skills: sum is 8..13, never below 1
	g.r_adm[n] = 1 + r.randi_n(5); g.r_dip[n] = 1 + r.randi_n(5); g.r_mil[n] = 1 + r.randi_n(5)
	g.r_trait[n] = r.randi_n(TRAITS.size())

static func age(g: TBGame, n: int) -> int:
	return maxi(0, (g.turn - g.r_born[n]) / 2)

## "Henry II" / "Trajan" in the current language
## i18n key for the ruler's title: republics call theirs "Consul" until the modern age, then "President"
## (a crown of its own kind has its own title: sultan, tsar, shah, shogun, pope; the first ruler of a campaign can carry one in data/rulers.json)
static var STYLES: Array = [["papal_states", "pope"], ["timurid", "emir"], ["venice", "doge"], ["ptolemaic", "pharaoh"], ["ottoman", "sultan"], ["sultan", "sultan"], ["seljuk", "sultan"], ["mamluke", "sultan"],
	["morocco", "sultan"], ["oman", "sultan"], ["muscat", "sultan"], ["zanzibar", "sultan"], ["malacca", "sultan"], ["aceh", "sultan"], ["adal", "sultan"], ["bornu", "sultan"], ["brunei", "sultan"], ["malaya", "sultan"],
	["bengal", "sultan"], ["golkonda", "sultan"], ["songhai", "sultan"], ["darfur", "sultan"], ["funj", "sultan"], ["wadai", "sultan"], ["tuareg", "sultan"], ["caliphate", "caliph"], ["emirate", "emir"], ["nejd", "emir"],
	["afghanistan", "emir"], ["qatar", "emir"], ["trucial", "emir"], ["shogun", "shogun"], ["persia", "shah"], ["safavid", "shah"], ["iran", "shah"], ["tsardom", "tsar"], ["bulgaria", "tsar"], ["holy_roman", "empire"], ["grand_duchy_of_moscow", "grand_prince"], ["kievan", "grand_prince"], ["principality", "prince"], ["moldova", "prince"],
	["burgandy", "duke"], ["britany", "duke"], ["dutchy", "duke"], ["luxembourg", "duke"], ["ryazan", "grand_prince"]]

static func style_key(g: TBGame, n: int) -> String:
	var id := String(g.nat_code[n]).to_lower()
	if g.start_year < 1000 and not id.begins_with("ptolemaic"): return ""
	if g.start_year >= 1700 and id.begins_with("russia"): return "rt_tsar"
	if id in ["japan", "imperial_japan"] and g.start_year >= 1492 and g.start_year < 1868: return "rt_shogun"
	if g.start_year >= 1930 and id == "afghanistan": return ""
	for s in STYLES: if ("_" + id).contains("_" + String(s[0])): return "rt_" + String(s[1])
	if int(g.regime[n]) == 1 and id == "france": return "rt_monarchy"
	return ""

static func title_key(g: TBGame, n: int) -> String:
	_load_hist()
	for h in _hist.get(g.era_id, []):                                        # the ruler the campaign began with
		if h.has("title") and String(h["nation"]) == String(g.nat_code[n]) and TBRulers.is_he(g.r_name[n], String(h["name"]["en"])): return "rt_" + String(h["title"])
	if g.era_id == "gunpowder" and int(g.regime[n]) == 3 and String(g.nat_code[n]) in ["netherlands", "dutch_republic"]: return "rt_stadtholder"
	if TBRegimes.governor(g, n): return "rt_governor"
	if TBRegimes.premier(g, n): return "rt_pm"
	if TBRegimes.crowned(g, n): return "rt_empire" if String(g.nat_code[n]).to_lower() in ["jpn", "japan"] else "rt_monarchy"
	if is_hereditary(g, n) or String(g.nat_code[n]) == "venice":
		var st := style_key(g, n)
		if st != "": return st
	var id: String = D.REGIME_ID[g.regime[n]]
	if id == "republic" and g.start_year >= 1750: return "rt_democracy"
	return "rt_" + id

## is this the ruler history calls `en`? (saves of old hold some by the family name alone: "Franco")
static func is_he(r: String, en: String) -> bool:
	var nm := r.get_slice("|", 0)
	return r.contains("|") and (nm == en or en.ends_with(" " + nm))

static func display_name(g: TBGame, n: int) -> String:
	return name_of(g.r_name[n], g.r_num[n])

static func name_of(s: String, num: int) -> String:
	if s == "": return ""
	if s.begins_with("rn:"):
		var base: String = TBI18n.T("rn_" + s.substr(3))
		return base if num <= 1 else "%s %s" % [base, _roman(num)]
	if s.begins_with("pm:"): return TBPeople.man_name(int(s.substr(3)))
	if s.begins_with("pk:"):
		var k := TBPeople.king_name(int(s.get_slice(":", 1)), int(s.get_slice(":", 2)))
		return k if num <= 1 else "%s %s" % [k, _roman(num)]
	var parts := s.split("|")
	var li := ["en", "ru", "uz"].find(TBI18n.lang); var nm: String = parts[li] if li > 0 and li < parts.size() else parts[0]          # saves before Uzbek names: two parts
	return nm if num <= 1 else "%s %s" % [nm, _roman(num)]

static func _roman(v: int) -> String:
	var out := ""
	var vals := [10, 9, 5, 4, 1]
	var syms := ["X", "IX", "V", "IV", "I"]
	v = clampi(v, 0, 39)
	for i in vals.size():
		while v >= vals[i]:
			out += syms[i]; v -= vals[i]
	return out

# ---------------------------------------------------------------- effects (all neutral when skill == 3 and no trait)
static func _has(g: TBGame, n: int, trait_id: String) -> bool:
	return g.r_name[n] != "" and TRAITS[g.r_trait[n]] == trait_id

static func gold_mul(g: TBGame, n: int) -> float:
	if g.r_name[n] == "": return TBDecisions.gold_mul(g, n) * TBDoctrine.gold_mul(g, n)
	return TBDecisions.gold_mul(g, n) * TBDoctrine.gold_mul(g, n) * (1.0 + 0.04 * (g.r_adm[n] - 3) + (0.06 if _has(g, n, "merchant") else 0.0))

static func combat_mul(g: TBGame, n: int) -> float:
	if g.r_name[n] == "": return TBDecisions.combat_mul(g, n) * TBDoctrine.combat_mul(g, n) * TBPath.combat_mul(g, n) * TBGlory.combat_mul(g, n)
	return TBDecisions.combat_mul(g, n) * TBDoctrine.combat_mul(g, n) * TBPath.combat_mul(g, n) * TBGlory.combat_mul(g, n) * (1.0 + 0.03 * (g.r_mil[n] - 3) + (0.06 if _has(g, n, "conqueror") else 0.0))

static func research_mul(g: TBGame, n: int) -> float:
	return (1.0 + (0.15 if _has(g, n, "scholar") else 0.0)) * TBDecisions.research_mul(g, n) * TBDoctrine.research_mul(g, n)

static func manpower_mul(g: TBGame, n: int) -> float:
	return (1.0 + (0.12 if _has(g, n, "tyrant") else 0.0) + (0.02 * (g.r_mil[n] - 3) if g.r_name[n] != "" else 0.0)) * TBDecisions.manpower_mul(g, n) * TBDoctrine.manpower_mul(g, n)

static func stab_add(g: TBGame, n: int) -> float:
	return (0.3 if _has(g, n, "pious") else 0.0) + TBDecisions.stab_add(g, n)

static func dp_add(g: TBGame, n: int) -> float:
	if g.r_name[n] == "": return 0.0
	return 0.12 * (g.r_dip[n] - 3) + (0.4 if _has(g, n, "diplomat") else 0.0)

static func happy_add(g: TBGame, n: int) -> float:
	return (4.0 if _has(g, n, "beloved") else 0.0) - (3.0 if _has(g, n, "tyrant") else 0.0) + TBDecisions.happy_add(g, n)

static func rebel_mul(g: TBGame, n: int) -> float:
	return 1.4 if _has(g, n, "tyrant") else 1.0

static func invest_mul(g: TBGame, n: int) -> float:
	return 1.6 if _has(g, n, "builder") else 1.0

# ---------------------------------------------------------------- succession
static func death_chance(years: int) -> float:
	if years < 40: return 0.002
	if years < 55: return 0.006
	if years < 65: return 0.02
	if years < 75: return 0.06
	return 0.15

## per-turn: death of old rulers, elections; new nations (independence, splinters) get a ruler lazily
static func tick(g: TBGame) -> void:
	for n in range(1, g.N1):
		if n == g.rebel: continue
		if g.alive[n] == 0:
			g.r_name[n] = ""; continue          # a fallen nation loses its ruler; a revived one gets a new one
		if g.r_name[n] == "":
			roll(g, n, false); continue
		var died := _h(g, n, 21).next() < death_chance(age(g, n))
		var term_end := not is_hereditary(g, n) and (g.turn - g.r_since[n]) >= TERM_TURNS and _h(g, n, 22).next() < 0.5
		if not died and not term_end: continue
		var crisis := false
		if died and is_hereditary(g, n) and _h(g, n, 23).next() < 0.12:
			crisis = true
			for p in g.owned(n):
				if g.capital[p] == 0: g.stab[p] = maxi(5, g.stab[p] - 8)
		var old_raw: String = g.r_name[n]; var old_num: int = g.r_num[n]
		var major: bool = g.human[n] != 0 or g.own_count(n) >= 20
		roll(g, n, died)
		if died: TBDiplo.on_succession(g, n, _h(g, n, 41))
		if major:
			g.log.append({"turn": g.turn, "kind": "ruler", "a": n, "k": ("crisis" if crisis else ("died" if died else "elected")), "old": old_raw, "oldn": old_num, "new": g.r_name[n], "num": g.r_num[n]})
