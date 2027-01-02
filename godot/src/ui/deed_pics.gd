## The painting that stands for a deed of history: the event itself where the gallery holds it, else its place or people, else one that fits the deed's kind, age and land.
class_name TBDeedPics
extends RefCounted

static var KIND: Dictionary = {"fortress": "war", "host": "war", "attack": "war", "torch": "war", "recruit": "war", "port": "voyage", "routes": "trade", "colonize": "voyage", "settle": "frontier", "trade": "trade", "coin": "trade", "market": "trade", "tax": "trade", "treasury": "trade",
	"library": "learn", "lamp": "learn", "research": "learn", "annals": "learn", "workshop": "industry", "build": "industry", "farm": "harvest", "peace": "pact", "pact": "pact", "crown": "court", "decrees": "court", "spy": "court", "council": "court", "terrain": "frontier", "flag": "triumph", "star": "triumph", "bell": "triumph", "happy": "harvest", "heart": "harvest"}
## the picture of the event itself, or of its place in its time
static var OF: Dictionary = {
	"wonders": "an_syracuse.0", "carthage_must": "an_carthage2.0", "mare_nostrum": "cl_embark.0", "hannibal": "an_alps.0", "barcid_spain": "an_carthage.0",
	"masinissa": "an_zama", "zhang_qian": "cn_flight", "huo_qubing": "st_wenji", "modu": "st_falcon", "antiochus": "pe_rustamtombs", "library": "raf.2",
	"raphia": "po_israel.0", "mithridates": "pe_nushirvan", "macedon_again": "ver.0", "roads": "tu_rome.1", "pax_romana": "pa_pantheon.0", "hadrian": "ro_savage.0",
	"marcomannia": "ro_marcus.0", "ardashir": "pe_darius", "ban_chao": "cn_flight", "one_korea": "ko2_geumgang", "ezana": "af_gospel", "teotihuacan": "ma2_duran",
	"deus_vult": "h_jerusalem", "clermont": "pie.0", "komnenoi": "me_devol.0", "queen_of_cities": "me_devol.0", "manzikert": "pe_bahman", "saladin": "h_hattin",
	"angevin": "hv_iena.0", "navas": "h_navas", "tsargrad": "roe.1", "monomakh": "sie.2", "song_press": "cn_qingming", "sixteen": "cn_flight", "sea_to_sea": "st_wenji",
	"angkor_wat": "se_angkor", "vinland": "po_coast", "lion_of_mali": "af_kanembu", "polo": "h_caravan", "pax_mongolica": "h_caravan", "kublai_wind": "jp_wave",
	"ghazan": "pe_bahman", "ain_jalut": "h_hattin", "mansa_musa": "af_caravan", "palaiologos": "me_devol.0", "ozbeg": "va_scythian.0", "crecy": "me_poitiers.0",
	"castillon": "me_nancy.0", "bannockburn": "hv_iena.0", "teutonic": "ti_grunwald.0", "lord_novgorod": "iva.2", "amda_seyon": "af_gospel", "hakata": "jp_wave",
	"palapa": "se_borobudur", "gutenberg": "br_carnival.0", "ankara": "h_ankara", "mirror_world": "ve_beggar.0", "ulugh_beg": "ve_beggar.0", "last_march": "h_ankara",
	"thunderbolt": "h_kosovo", "after_ankara": "ai_const.1", "last_emperor": "ai_const.0", "grunwald": "ti_grunwald.0", "joan": "ma_joan.0", "troyes": "h_agincourt",
	"ceuta": "br_fall.0", "bojador": "ai_storm.0", "hunyadi": "ti_varna.0", "angkor_falls": "se_angkor", "golden_pavilion": "eit.0", "magellan": "ai_ninth.0",
	"columbus": "van.0", "tenochtitlan": "h_tenochtitlan", "noche_triste": "h_tenochtitlan", "potosi": "sa_carriers", "cajamarca": "sa_pizarro", "da_gama": "af_brig",
	"cabral": "sa_tropics", "mohacs": "h_mohacs", "vienna_1529": "h_vienna", "two_cities": "jfl.0", "babur": "in_booty", "navoi": "pe_beggar", "shaybani": "ve_beggar.1",
	"ismail": "pe_chaldiran", "gathering": "av_kremlin.0", "kazan": "av_kremlin.2", "yermak": "su_ermak.0", "cabot": "po_coast", "armada": "br_fall.0", "marignano": "ucc.2",
	"charles_v": "vel.0", "copernicus": "ma_copernicus.0", "zheng_he": "cn_tour", "sekigahara": "h_sekigahara", "turtle_ships": "ko2_ferry", "askia": "af_terrace",
	"krishnadevaraya": "in_akbarhunt", "haudenosaunee": "na_secotan", "lepanto": "h_lepanto", "ridaniya": "jfl.0", "encyclopedie": "ge_louis.0",
	"window_europe": "ko_noteburg.0", "poltava": "ko_poltava.0", "charles_xii": "ko_narva.1", "vienna_1683": "h_vienna", "tulip_era": "ai_const.2", "nader": "in_durbar",
	"half_world": "pe_khaju", "bairam": "in_durbar", "eugene": "be_vienna.1", "silesia": "me_flute.0", "sandbox": "ko_noteburg.2", "sun_king": "ge_conde.0",
	"act_of_union": "vro.0", "gibraltar": "ai_gibraltar.0", "ten_campaigns": "cast.2", "genroku": "eit.0", "silent_sejm": "ma_constitution.0", "turkestan_one": "ve_beggar.1",
	"anyrakai": "st_shevcamp", "ismail_morocco": "mg_horses", "montreal_peace": "na_quebec", "austerlitz": "h_austerlitz", "four_capitals": "my_berlin.0",
	"forty_centuries": "ge_sphinx.0", "trafalgar": "tu_trafalgar.0", "waterloo": "h_waterloo", "year_1812": "h_borodino", "bistro": "hv_clichy.0", "iron_cross": "h_leipzig",
	"congress_vienna": "be_vienna.1", "bailen": "go_may2.0", "americas_kept": "go_junta.0", "san_martin": "chu.0", "nizam": "ai_const.2", "canton": "tda.0",
	"tiflis": "ro_lezgin.2", "assaye": "arm.1", "tipu": "in_twotigers", "shaka": "af_zulu", "lewis_clark": "na_lewis", "bernadotte": "da_eagles.0", "copenhagen": "eck.1",
	"bandula": "se_elephants", "sokoto": "af_bagirmi", "red_cross": "bt_roll.0", "proclaimed": "wr_versailles.0", "suez": "ai_egypt.1", "crystal_palace": "h_crystal",
	"cape_cairo": "af_bridge", "emancipation": "h_serfs", "transsib": "sav.2", "bukhara_unbowed": "h_samarkand", "turkestan_again": "ve_beggar.0",
	"union_preserved": "h_gettysburg", "golden_spike": "ph_express", "meiji": "jp_train", "self_strength": "cn_bund", "taiping": "h_taiping", "bamboo": "se_canal",
	"cinco_mayo": "ma2_puebla", "paraguay_stands": "sa_chaco", "saltpeter": "sa_nitrate", "last_spike": "bie.2", "tanzimat": "ai_const.2", "megali": "hess.0",
	"yaa_asantewaa": "af_regiment", "sarawak_rail": "tu_rain.0", "maiwand": "bt_remnants.0", "dar_ul_funun": "pe_qazvin", "bolivar": "sa_vences", "donghak": "ko2_seoul",
	"christmas_truce": "or_zonn.0", "taxis": "h_verdun", "alsace_back": "h_verdun", "yser": "or_zonn.0", "canakkale": "ph_horn", "ataturk": "ph_galata", "brusilov": "sav.0",
	"bread_lines": "ph_petrograd", "no_versailles": "wr_reichstag.0", "lawrence": "ar_damascus", "panama_canal": "ma2_paddle", "ibn_saud": "ar_tents",
	"five_races": "cn_hatamen", "queretaro": "ph_mexico", "finest_hour": "na_nash.0", "normandy": "ph_jaws", "moscow_1941": "kus.1", "victory_day": "kus.1",
	"free_france": "h_omaha", "poland_lives": "ph_ruins", "arsenal": "ph_riveter", "eight_years": "cn_gunner", "heavy_water": "ph_steel", "kokoda": "oc_guadalcanal",
	"dammam": "ar_derrick", "smallpox": "af_market", "moon": "us_pad39", "marshall": "ph_combine", "gagarin": "st_baikonur", "green_revolution": "ph_combine",
	"opening_up": "cn_bund4", "literacy": "ma2_havana4", "trente_glorieuses": "ph_steel", "mosaddegh": "pe_isfahan", "opec": "ar_derrick",
	"brasilia": "sa_buenos4", "federation": "ar_dubai", "cern": "us_cleanroom", "third_to_first": "se_singapore", "e_estonia": "us_pleiades", "gnh": "in_himalaya",
	"neutral_1815": "be_vienna.1", "coal_steel": "ph_steel", "middle_corridor": "st_balkhash2", "han_miracle": "ko2_lights", "amazon": "sa_amazon",
	"great_green_wall": "af_chad", "chandrayaan": "us_earth", "clean_power": "us_solar", "everest": "in_gemini"}
## the land where a deed was done: another picture is taken from there, and the test holds the table above to it
static var PLACE: Dictionary = {
	"med": "wonders carthage_must mare_nostrum hannibal barcid_spain library macedon_again pergamon roads pax_romana ctesiphon marcomannia tigranes bologna clermont komnenoi queen_of_cities navas tamar palaiologos vespers thunderbolt ceuta armada marignano charles_v lepanto gibraltar not_partitioned artichoke bailen americas_kept rome_capital megali albanian_golgotha vittorio_veneto partisans ohi non_aligned",
	"maghreb": "masinissa zallaqa ismail_morocco",
	"china": "zhang_qian ban_chao cai_lun song_press sixteen polo zheng_he great_wall ten_campaigns canton self_strength taiping five_races eight_years opening_up",
	"steppe": "huo_qubing modu kurultai sea_to_sea pax_mongolica anyrakai khalkhin_gol gagarin middle_corridor",
	"india": "ashoka chandragupta gupta rajendra alauddin after_timur babur krishnadevaraya nader bairam ranjit assaye tipu ironman green_revolution gnh chandrayaan everest",
	"persia": "antiochus mithridates ardashir manzikert ghazan ismail half_world dar_ul_funun persian_corridor mosaddegh",
	"egypt": "raphia two_cities ridaniya forty_centuries suez alamein",
	"turan": "yuezhi_kushan yusuf_balasaguni ankara mirror_world ulugh_beg last_march navoi shaybani turkestan_one bukhara_unbowed turkestan_again maiwand new_silk",
	"africa": "kandake ezana lion_of_mali great_zimbabwe mansa_musa amda_seyon da_gama askia wayna_daga golden_stool shaka rice_field sokoto cape_cairo adwa yaa_asantewaa cloves smallpox rainbow rwanda_rises great_green_wall",
	"arab": "incense shadow_syria himyar deus_vult saladin ain_jalut osman_dream after_ankara last_emperor damascus_spared tulip_era nizam diriyah tanzimat canakkale ataturk lawrence ibn_saud dammam opec federation",
	"europe": "alesia hadrian angevin domesday coloman dannebrog wrymouth gediminas crecy castillon bannockburn teutonic louis_great casimir golden_bull gutenberg grunwald margaret joan troyes hunyadi night_attack mohacs vienna_1529 copernicus encyclopedie vienna_1683 eugene silesia sandbox sun_king act_of_union silent_sejm jenner austerlitz four_capitals trafalgar waterloo bistro iron_cross congress_vienna bernadotte copenhagen red_cross proclaimed crystal_palace cuza sarawak_rail christmas_truce taxis alsace_back yser no_versailles viribus sisu_1917 greater_romania armed_neutrality finest_hour normandy free_france poland_lives heavy_water open_door road_not_taken marshall staatsvertrag rome_treaty trente_glorieuses folkhem round_table cern e_estonia neutral_1815 coal_steel clean_power",
	"korea": "gwanggaeto one_korea turtle_ships donghak han_miracle",
	"mesoam": "teotihuacan columbus tenochtitlan noche_triste cinco_mayo panama_canal queretaro literacy no_army pura_vida",
	"rus": "tsargrad monomakh ozbeg lord_novgorod gathering kazan yermak window_europe poltava charles_xii year_1812 tiflis emancipation transsib brusilov bread_lines sardarapat adr moscow_1941 victory_day",
	"seasia": "angkor_wat ramkhamhaeng bach_dang palapa angkor_falls malacca voc nam_tien bandula bamboo bandung third_to_first",
	"polar": "vinland cabot winter_war cod_wars oil_fund",
	"japan": "kublai_wind hakata golden_pavilion sekigahara genroku meiji",
	"samerica": "tawantinsuyu potosi cajamarca cabral san_martin paraguay_stands saltpeter bolivar brasilia amazon",
	"namerica": "haudenosaunee montreal_peace union_preserved golden_spike last_spike fourteen un_charter arsenal moon",
	"farwest": "lewis_clark",
	"oceania": "anzac kokoda"}
static var _land := {}
static func place(id: String) -> String:
	if _land.is_empty():
		for l: String in PLACE:
			for d in String(PLACE[l]).split(" "): _land[d] = l
	return String(_land.get(id, "*"))

static func key(d: Dictionary, g: TBGame) -> String:
	var id := String(d["id"])
	if OF.has(id): return OF[id]
	var y := int(d["y"]); var l := place(id)
	return TBScenes.choose(String(KIND.get(d["i"], "triumph")), TBScenes.age(y) if l == "*" else TBScenes.age_in(l, y, false), l if l != "*" else "europe", absi(hash(id)) % 997, {}, Vector2.INF, y)
static func big(d: Dictionary, g: TBGame) -> Texture2D: var k := key(d, g); return TBScenes.art(k) if k != "" else null
static func small(d: Dictionary, g: TBGame) -> Texture2D: var k := key(d, g); return TBScenes.small(k) if k != "" else null
