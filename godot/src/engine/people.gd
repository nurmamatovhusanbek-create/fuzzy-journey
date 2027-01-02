## Peoples and the names they give: every ruler and commander whom history does not supply is called as people were called in that country at that time.
## The names stand in data/people.json (tools/people/people.txt). A man is one number, man(folk, given, family); a crowned head is the pair folk and king's name. Both are kept in saves, so the lists only grow at their ends.
## The rules are read from the capital's land, the year and the nation's own name; no random number is drawn here.
class_name TBPeople
extends RefCounted

const MEN := 4096                # the numbers of invented men begin here: MEN + folk * 256 + given * 16 + family (TBGenerals keeps 17 bits)
static var _folk: Array = []
static var _by: Dictionary = {}
static var _lock := Mutex.new()
static func folk() -> Array:
	_lock.lock()
	if _folk.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/people.json"))
		if d is Dictionary:
			var l: Array = (d as Dictionary).get("folk", [])
			for i in l.size(): _by[String(l[i]["id"])] = i
			_folk = l
	_lock.unlock()
	return _folk
static func index(id: String) -> int: folk(); return int(_by.get(id, 0))

static func _say(n: Variant) -> String: return String((n as Array)[maxi(0, ["en", "ru", "uz"].find(TBI18n.lang))])

## how many different men a people can send; the k-th of them
static func men(f: int) -> int:
	var d: Dictionary = folk()[f]
	return (d["g"] as Array).size() * maxi(1, (d["f"] as Array).size())
static func man(f: int, k: int) -> int:
	var d: Dictionary = folk()[f]; var fam := maxi(1, (d["f"] as Array).size())
	return MEN + f * 256 + (k / fam % (d["g"] as Array).size()) * 16 + k % fam
static func man_name(idx: int) -> String:
	var i := idx - MEN; var l := folk()
	if i < 0 or i / 256 >= l.size(): return TBI18n.T("general")
	var d: Dictionary = l[i / 256]; var g: Array = d["g"]; var f: Array = d["f"]; var a := (i / 16) % 16; var b := i % 16
	if a >= g.size() or (not f.is_empty() and b >= f.size()): return TBI18n.T("general")
	if f.is_empty(): return _say(g[a])
	return "%s %s" % ([_say(f[b]), _say(g[a])] if int(d["last"]) != 0 else [_say(g[a]), _say(f[b])])

static func kings(f: int) -> int: return (folk()[f]["k"] as Array).size()
static func king_name(f: int, k: int) -> String:
	var l := folk()
	if f < 0 or f >= l.size() or k < 0 or k >= (l[f]["k"] as Array).size(): return ""
	return _say(l[f]["k"][k])
static func numbered(f: int) -> bool: return f < 0 or f >= folk().size() or int(folk()[f]["nonum"]) == 0

# ---------------------------------------------------------------------------------------------------------------- which people
## nations whose people are not the one of the land they sit in: a word of their code -> people
static var WORDS: Array = [["austrian_empire", "german"], ["habsburg_austria", "german"], ["austria_hungary", "german"], ["georgia_", "georgian"], ["armenia_", "armenian"], ["azerbaijan_", "persian"], ["syunik", "armenian"], ["tashir", "armenian"], ["artsakh", "armenian"], ["khundzi", "georgian"],
	["polish_", "polish"], ["poland", "polish"], ["prussia_", "german"], ["corsica", "italian"], ["west_african", "westafrican"], ["ghana_", "westafrican"], ["shoa_", "ethiopian"], ["saharan", "punic"], ["mon_khmer", "khmer"], ["thai_", "thai"], ["zulu", "southafrican"], ["xhosa", "southafrican"], ["sotho", "southafrican"],
	["nguni", "southafrican"], ["ndebele", "southafrican"], ["shona", "southafrican"], ["khoi", "southafrican"], ["malaysian", "malay"], ["islamic_states", "hindustani"], ["hindu", "indian"], ["arakan", "burmese"], ["apache", "southwest"], ["pomo_", "northwest"], ["shosho", "southwest"], ["paiute", "southwest"], ["comanche", "plains"], ["osage", "plains"], ["iowa", "plains"], ["quapaw", "plains"], ["bison", "plains"], ["shawnee", "algonquian"], ["plateau", "northwest"], ["paleo_inuit", "arctic"], ["shuar", "amazonian"], ["gros_ventre", "plains"], ["desert_hunter", "southwest"], ["caribbean_hunter", "taino"],
	["ptolemaic", "hellenistic"], ["seleucid", "hellenistic"], ["pergamon", "hellenistic"], ["macedon", "hellenistic"], ["byzantine", "greek"], ["trebizond", "greek"], ["ottoman", "turkish"], ["seljuk", "turkish"], ["beylik", "turkish"], ["emirate_of_the_white_sheep", "turkish"],
	["mughal", "hindustani"], ["sultanate_of_delhi", "hindustani"], ["ghaznavid", "turan"], ["timurid", "turan"], ["karkhanids", "turan"], ["central_asian_khanates", "turan"], ["chagatai", "turan"], ["bengal", "hindustani"], ["golkonda", "hindustani"], ["ahmadnagar", "hindustani"], ["nizam_s", "hindustani"], ["sindh", "hindustani"], ["soomra", "hindustani"],
	["ilkhanate", "mongol"], ["mongol", "mongol"], ["golden_horde", "mongol"], ["white_horde", "mongol"], ["xiongnu", "mongol"], ["oirat", "mongol"], ["liao", "mongol"], ["sibir", "kazakh"], ["nogai", "kazakh"], ["cuman", "kazakh"], ["oghuz", "kazakh"], ["bulgar_khanate", "kazakh"], ["volga_bulgars", "kazakh"], ["karakalpaks", "kazakh"],
	["tibet", "tibetan"], ["zhangzhung", "tibetan"], ["bhutan", "tibetan"], ["xinjiang", "turan"], ["teutonic", "german"], ["champa", "khmer"], ["english_territory", "english"], ["british", "english"], ["_uk_", "english"], ["rupert_s_land", "english"], ["cape_colony", "english"], ["natal", "english"],
	["orange_free", "dutch"], ["transvaal", "dutch"], ["dutch_", "dutch"], ["netherlands_", "dutch"], ["french_", "french"], ["portuguese_", "portuguese"], ["spanish_guinea", "spanish"], ["spanish_morocco", "spanish"], ["rio_de_oro", "spanish"], ["german_", "german"], ["kamerun", "german"], ["togoland", "german"],
	["denmark_norway", "nordic"], ["scythian", "parthian"], ["saka_", "parthian"], ["yuezhi", "parthian"], ["alans", "parthian"], ["arabs", "arab"], ["carthage", "punic"], ["syphax", "punic"], ["gala", "punic"], ["mauretania", "punic"], ["meroe", "kushite"], ["axum", "kushite"], ["makkura", "kushite"], ["alwa", "kushite"],
	["celts", "celtic"], ["dumonii", "celtic"], ["roman_empire", "roman"], ["rome", "roman"], ["boihaenum", "germanic"], ["heruli", "germanic"], ["curonians", "baltic"], ["prussians", "baltic"], ["lithuania", "baltic"], ["finno_ugric", "finnic"], ["sa_mi", "finnic"], ["saami", "finnic"], ["samis", "finnic"],
	["scot", "gaelic"], ["celtic_kingdoms", "gaelic"], ["britany", "french"], ["granada", "arab"], ["zanzibar", "arab"], ["utetera", "arab"], ["union_of_south", "english"], ["ainu", "arctic"], ["siberian", "arctic"], ["chukchi", "arctic"], ["koryaks", "arctic"], ["tungus", "arctic"],
	["madagascar", "malagasy"], ["merina", "malagasy"], ["imerina", "malagasy"], ["papou", "papuan"], ["papua", "papuan"]]
static var AGAINST: Dictionary = {"roman_empire": "holy_", "lithuania": "poland", "mongol": "mongolia", "hindu": "buddhist"}        # ...but not in these codes

static var LANDS: Dictionary = {"french": "fra bel lux mco", "english": "gbr imn jey ggy usa can bmu aus bhs brb jam tto atg dma grd kna lca vct blz guy vgb cym tca aia msr vir spm", "gaelic": "irl", "german": "deu aut che lie", "dutch": "nld sur cuw abw sxm", "nordic": "dnk nor swe isl fro ald", "finnic": "fin est",
	"baltic": "ltu lva", "polish": "pol", "czech": "cze svk", "hungarian": "hun", "romanian": "rou mda", "italian": "ita smr vat mlt", "spanish": "esp and mex gtm hnd slv nic cri pan cub dom pri per bol ecu chl col arg ury pry ven gib", "portuguese": "prt bra tls", "southslavic": "srb hrv bih svn mne mkd bgr", "albanian": "alb kos",
	"greek": "grc cyp cyn", "russian": "rus ukr blr", "georgian": "geo", "armenian": "arm", "turkish": "tur", "arab": "are bhr irq jor kwt lbn omn qat sau syr yem egy lby dza tun mar sah mrt sdn som sol dji com psx", "hebrew": "isr", "persian": "irn aze afg", "turan": "uzb tjk tkm", "kazakh": "kaz kgz kab", "mongol": "mng",
	"indian": "ind lka npl", "hindustani": "pak bgd mdv kas", "tibetan": "btn", "chinese": "chn hkg mac twn sgp", "korean": "prk kor", "japanese": "jpn", "viet": "vnm", "burmese": "mmr", "thai": "tha lao", "khmer": "khm", "malay": "mys idn brn phl", "westafrican": "sen gmb gnb gin sle lbr civ mli bfa gha tgo ben ner nga tcd cmr cpv shn",
	"ethiopian": "eth eri", "bantu": "ken tza uga rwa bdi cod cog gab gnq caf sds ago zmb mwi moz stp syc mus", "southafrican": "zaf zwe bwa nam lso swz", "malagasy": "mdg", "french2": "hti glp mtq guf reu", "papuan": "png slb vut",
	"polynesian": "nzl fji ton wsm asm cok pyf niu tuv kir mhl fsm plw nru gum mnp ncl wlf umi pcn nfk", "arctic": "grl"}
static var _land: Dictionary = {}

## the people of nation n: a governor is a man of the country that sent him
static func of(g: TBGame, n: int) -> int:
	var c: int = g.capital_of[n]
	if c < 0:
		for p in g.P: if g.owner[p] == n: c = p; break
	if TBRegimes.governor(g, n) and g.overlord[n] > 0 and g.capital_of[g.overlord[n]] >= 0: c = g.capital_of[g.overlord[n]]; n = g.overlord[n]
	return index(name_of(g.world, c, String(g.nat_code[n]).to_lower(), g.year, g.regime[n] == 0))

static func name_of(w: TBWorld, p: int, code: String, year: int, tribal: bool) -> String:
	for x: Array in WORDS:
		if (code + "_").contains(x[0]) and (String(AGAINST.get(x[0], "")) == "" or not code.contains(AGAINST[x[0]])):
			if x[0] == "ottoman" and year >= 1923: break
			return x[1]
	if p < 0 or p >= w.id.size(): return "english"
	if _land.is_empty():
		var t := {}
		for f: String in LANDS: for c in String(LANDS[f]).split(" "): t[c] = f.trim_suffix("2")
		_land = t
	var c := w.id[p].left(3); var lon: float = w.lon[p]; var lat: float = w.lat[p]; var f: String = _land.get(c, "english")
	# the new worlds: their own peoples, until others settle there and wherever they still live as they did
	if lon < -30.0 or f in ["polynesian", "papuan"] or c == "aus":
		var own := _north(lon, lat, c); var since := 1607
		if c == "grl" or (lat > 60.0 and lon < -30.0): own = "arctic"; since = 1721
		elif c == "aus": own = "australian"; since = 1788
		elif c == "nzl": own = "maori"; since = 1840
		elif f == "papuan" or f == "polynesian" or (c == "usa" and lon < -150.0): own = f if f != "english" else "hawaiian"; since = 1898 if c == "usa" else 9999
		elif c in ["mex", "gtm", "blz", "hnd", "slv", "nic", "cri", "pan"]:
			since = 1521
			own = "southwest" if lat > 24.5 else ("maya" if lon > -93.5 else ("oaxacan" if lat < 18.0 and lon > -98.5 else "mesoamerican"))
		elif (c == "chl" and lat < -31.0) or (c == "arg" and lat < -35.0): own = "mapuche"; since = 1541 if c == "chl" else 1580
		elif c in ["per", "bol", "ecu", "chl"] or (c == "arg" and lon < -66.0) or (c == "col" and lon < -72.0): own = "andean"; since = 1533
		elif _land.get(c, "") != "" and lat > 10.0 and lat < 27.0 and c != "usa" and not c in ["ven", "col", "guy"]: own = "taino"; since = 1493
		elif lat < 12.5 and lon > -76.0: own = "amazonian"; since = 1533
		elif lat < 27.0: own = "amazonian"; since = 1493
		if year < since or (tribal and year < 1950): return own
		if c == "grl": return "nordic"
		if c == "nzl": return "english"
		if c == "can" and lon > -80.0 and lon < -60.0 and lat > 45.5 and year < 1763: return "french"
		return f
	match c:                                                                     # lands that changed their people
		"fra", "bel", "lux", "nld", "che", "gbr", "irl", "imn", "jey", "ggy":
			if c == "gbr" and lat > 55.4 and year >= 800: return "gaelic"
			if year < (43 if c == "gbr" else -50) or (c == "irl" and year < 480): return "celtic"
			if year < 480: return "roman"
			if year < 800 and not c in ["gbr", "irl"]: return "germanic"
		"ita", "smr", "vat", "mlt", "esp", "prt", "and", "gib":
			if year < 480: return "roman"
			if year < 711: return "germanic"
			if c in ["esp", "prt"] and lat < 38.8 and year < 1236: return "arab"
		"deu", "aut", "lie", "dnk", "nor", "swe", "isl", "fro", "ald", "pol", "cze", "svk", "hun":
			if year < 800 if f != "nordic" else year < 480: return "germanic"
			if f == "nordic" and year < 1150: return "norse"
		"hrv", "bih", "svn", "srb", "mne", "rou", "mda":
			if year < 480: return "roman" if year >= 9 else "celtic"
		"grc", "cyp", "cyn", "mkd", "bgr", "alb", "kos", "tur":
			if year < 330: return "hellenistic"
			if c == "tur": return "greek" if year < 1075 else "turkish"
			if year < 650: return "greek"
		"rus", "ukr", "blr":
			if lon < 23.0 and year < 1945: return "german" if year >= 1255 else "baltic"
			if lon > 140.0 and tribal and year < 1900: return "arctic"
			if year < 480: return "parthian"
			if (c == "rus" and ((lon > 60.0 and year < 1600) or (lat < 52.0 and lon > 38.0 and year < 1556))) or (c == "ukr" and lat < 48.8 and lon > 29.5 and year < 1770): return "mongol" if year < 1380 else "kazakh"
		"egy", "syr", "lbn", "isr", "psx", "lby", "tun", "dza", "mar", "irq":
			if (c == "isr" and year < 70) or (code in ["israel", "isr"] and year >= 1947): return "hebrew"
			if c == "irq" and year < 640: return "parthian"
			if c in ["tun", "dza", "mar"] and year < -146: return "punic"
			if year < 640: return "roman" if c in ["tun", "dza", "mar", "lby"] else ("hellenistic" if year < 330 else "greek")
		"sdn", "eth", "eri":
			if year < (1300 if c == "sdn" else 600): return "kushite"
		"irn", "aze", "afg", "uzb", "tjk", "tkm", "kaz", "kgz":
			if year < 650: return "parthian"
			if c == "afg": return "turan" if year >= 900 and year < 1747 else ("persian" if year < 900 else "hindustani")
			if c in ["kaz", "kgz"] and year < 1380: return "mongol"
		"pak", "bgd", "kas", "mdv":
			if year < (1000 if c == "pak" else 1204): return "indian"
		"chn":
			if lon < 92.0 and lat > 36.5: return "parthian" if year < 850 else "turan"
			if lat > 41.5 and lon > 97.0 and lon < 118.0: return "mongol"
			if lon < 99.0 and lat < 36.0: return "tibetan"
		"vnm": return "khmer" if lat < 13.0 and year < 1470 else "viet"
		"phl": return "malay" if year < 1565 or tribal else "spanish"
		"twn": if year < 1660: return "malay"
		"tls": return "malay" if year < 1700 else "portuguese"
		"sgp": return "malay" if year < 1900 else "chinese"
		"zaf": if year >= 1652 and year < 1994 and not tribal: return "dutch"
		"som", "sol", "dji", "mrt", "com": if year < 900: return "bantu" if c == "com" else "ethiopian"
		"jpn": if tribal and lat > 41.0: return "arctic"
	return f

## whose land it was north of Mexico
static func _north(lon: float, lat: float, c: String) -> String:
	if lon < -117.0 or (lon < -110.0 and lat > 43.0): return "northwest"
	if c == "can": return "algonquian"
	if lon < -103.0 and lat < 41.5: return "southwest"
	if lon < -95.5: return "plains"
	if lat < 36.0: return "southeast"
	return "iroquoian" if lon > -79.5 and lon < -73.5 and lat > 41.0 else "algonquian"
