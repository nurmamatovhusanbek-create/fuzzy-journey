# What the regional tables left with a modern administrative name before its time. F fills only the eras no other table names, so it never overrides them.
def F(cc, modern, codes, en, ru, uz):
    used = "".join(r[2] for r in RULES if r[0] == cc and r[1] == modern)
    left = "".join(c for c in codes if c not in used)
    if left: E(cc, modern, left, en, ru, uz)
def L(cc, modern, en, ru, uz, codes=TO1500): F(cc, modern, codes, en + " Lands", "Земли " + ru, uz + " yerlari")     # a people's land before the states of today
# ---- North America
for m, en, ru, uz in (("Minnesota","Dakota","дакота","Dakota"), ("Montana","Crow","кроу","Krou"), ("North Dakota","Mandan","мандан","Mandan"), ("Idaho","Shoshone","шошонов","Shoshon"),
        ("Washington","Salish","салишей","Salish"), ("Arizona","Hopi","хопи","Xopi"), ("California","Chumash","чумашей","Chumash"), ("Colorado","Ute","юта","Yuta"), ("Nevada","Paiute","пайютов","Payut"),
        ("New Mexico","Pueblo","пуэбло","Pueblo"), ("Oregon","Chinook","чинуков","Chinuk"), ("Utah","Goshute","гошютов","Goshyut"), ("Wyoming","Arapaho","арапахо","Arapaxo"), ("Arkansas","Quapaw","куапо","Kuapo"),
        ("Iowa","Ioway","айова","Ayova"), ("Kansas","Kansa","канза","Kanza"), ("Missouri","Osage","осейджей","Oseyj"), ("Nebraska","Pawnee","пауни","Pauni"), ("Oklahoma","Wichita","уичита","Vichita"),
        ("South Dakota","Lakota","лакота","Lakota"), ("Louisiana","Chitimacha","читимача","Chitimacha"), ("Texas","Caddo","каддо","Kaddo"), ("Connecticut","Pequot","пекотов","Pekot"),
        ("New Hampshire","Pennacook","пеннакуков","Pennakuk"), ("Vermont","Abenaki","абенаки","Abenaki"), ("Alabama","Muscogee","маскоги","Maskogi"), ("Florida","Timucua","тимукуа","Timukua"),
        ("Georgia","Yamasee","ямаси","Yamasi"), ("Mississippi","Natchez","натчезов","Natchez"), ("South Carolina","Catawba","катоба","Katoba"), ("Indiana","Miami","майами","Mayami"), ("Kentucky","Shawnee","шауни","Shouni"),
        ("Ohio","Erie","эри","Eri"), ("Tennessee","Cherokee","чероки","Cheroki"), ("Virginia","Powhatan","поухатанов","Pauxatan"), ("Wisconsin","Menominee","меномини","Menomini"),
        ("West Virginia","Monongahela","мононгахела","Monongaxela"), ("Delaware","Lenape","ленапе","Lenape"), ("New Jersey","Lenape","ленапе","Lenape"), ("District of Columbia","Piscataway","пискатауэй","Piskatauey"),
        ("New York","Haudenosaunee","ходеносауни","Xodenosauni"), ("Pennsylvania","Susquehannock","саскуеханноков","Saskuexannok"),
        ("Maine","Wabanaki","вабанаки","Vabanaki"), ("Michigan","Anishinaabe","анишинаабе","Anishinaabe"), ("Massachusetts","Wampanoag","вампаноагов","Vampanoag")):
    L("usa", m, en, ru, uz)
F("usa","Illinois","MGT","Cahokia","Кахокия","Kaxokiya"); L("usa","Illinois","Illiniwek","иллинивек","Illinivek")
for m, en, ru, uz in (("Manitoba","Cree","кри","Kri"), ("Saskatchewan","Assiniboine","ассинибойнов","Assiniboyn"), ("Alberta","Siksika","сиксика","Siksika"), ("British Columbia","Haida","хайда","Xayda"), ("Nunavut","Inuit","инуитов","Inuit"),
        ("Northwest Territories","Dene","дене","Dene"), ("Yukon","Gwich'in","гвичинов","Gvichin"), ("New Brunswick","Maliseet","малиситов","Malisit"), ("Newfoundland and Labrador","Beothuk","беотуков","Beotuk")): L("can", m, en, ru, uz)
F("can","Nova Scotia",TO1500,"Mi'kma'ki","Микмаки","Mikmaki"); F("can","Prince Edward Island",TO1500,"Epekwitk","Эпеквитк","Epekvitk")
F("grl","Qaasuitsup Kommunia",TO1939,"Avannaa","Аваннаа","Avannaa"); F("grl","Kommuneqarfik Sermersooq","MGT","Western Settlement","Западное поселение","Gʻarbiy manzilgoh"); F("grl","Kommuneqarfik Sermersooq",ALL,"Sermersooq","Сермерсоок","Sermersook")
F("grl","Kommune Kujalleq","MGT","Eastern Settlement","Восточное поселение","Sharqiy manzilgoh"); F("grl","Kommune Kujalleq",ALL,"Kujalleq","Куяллек","Kuyallek"); F("grl","Qeqqata Kommunia",ALL,"Qeqqata","Кекката","Kekkata")
F("grl","Nationalparken",ALL,"Northeast Greenland","Северо-Восточная Гренландия","Shimoli-sharqiy Grenlandiya")
# ---- Middle and South America
for m, en, ru, uz in (("Baja California","Cochimí","кочими","Kochimi"), ("Baja California Sur","Guaycura","гуайкура","Guaykura"), ("Coahuila","Coahuiltec","коауильтеков","Koauiltek"), ("Durango","Tepehuan","тепеуанов","Tepeuan"),
        ("Sinaloa","Cahita","каита","Kaita"), ("Sonora","Opata","опата","Opata"), ("Zacatecas","Zacateco","сакатеков","Sakatek"), ("Nuevo León","Guachichil","гуачичилей","Guachichil"), ("Tamaulipas","Huastec","уастеков","Uastek"),
        ("Jalisco","Caxcan","кашканов","Kashkan"), ("Tabasco","Chontal","чонталей","Chontal"), ("Guanajuato","Pame","паме","Pame"), ("Querétaro","Otomí","отоми","Otomi")): L("mex", m, en, ru, uz)
F("mex","Chihuahua","MGT","Paquimé","Пакиме","Pakime"); L("mex","Chihuahua","Rarámuri","рарамури","Raramuri"); F("mex","Puebla",TO1500,"Cholula","Чолула","Cholula"); F("mex","Hidalgo",TO1500,"Tula","Тула","Tula"); F("mex","Guerrero",TO1500,"Yopitzinco","Йопицинко","Yopitsinko")
for m, en, ru, uz in (("Santa Cruz","Aónikenk","аоникенк","Aonikenk"), ("Chubut","Tehuelche","теуэльче","Teuelche"), ("Tierra del Fuego","Selk'nam","селькнамов","Selknam"), ("Buenos Aires","Querandí","керанди","Kerandi"), ("La Pampa","Puelche","пуэльче","Puelche"),
        ("Río Negro","Gününa","гунуна","Gununa"), ("Neuquén","Pehuenche","пеуэнче","Peuenche"), ("Mendoza","Huarpe","уарпе","Uarpe"), ("Córdoba","Comechingón","комечингонов","Komechingon"), ("Santa Fe","Mocoretá","мокорета","Mokoreta"),
        ("Chaco","Qom","ком","Kom"), ("Formosa","Pilagá","пилага","Pilaga"), ("Corrientes","Guaraní","гуарани","Guarani"), ("Entre Ríos","Chaná","чана","Chana"), ("Salta","Diaguita","диагита","Diagita")): L("arg", m, en, ru, uz)
for m, en, ru, uz in (("São Paulo","Tupiniquim","тупиникинов","Tupinikin"), ("Pernambuco","Caeté","каэте","Kaete"), ("Bahia","Tupinambá","тупинамба","Tupinamba"), ("Rio de Janeiro","Tamoio","тамойо","Tamoyo"), ("Minas Gerais","Botocudo","ботокудо","Botokudo"),
        ("Goiás","Goyá","гоя","Goya"), ("Maranhão","Tremembé","тремембе","Tremembe"), ("Rio Grande do Sul","Minuano","минуано","Minuano"), ("Paraná","Kaingang","каинганг","Kaingang"), ("Santa Catarina","Carijó","карижо","Karijo"),
        ("Ceará","Tabajara","табажара","Tabajara"), ("Mato Grosso","Bororo","бороро","Bororo"), ("Mato Grosso do Sul","Terena","терена","Terena"), ("Tocantins","Xerente","шеренте","Sherente"), ("Espírito Santo","Temiminó","темимино","Temimino"),
        ("Rio Grande do Norte","Potiguara","потигуара","Potiguara"), ("Roraima","Macuxi","макуши","Makushi"), ("Amapá","Palikur","паликуров","Palikur")): L("bra", m, en, ru, uz)
F("bra","Amazonas",TO1500,"Amazonia","Амазония","Amazoniya"); F("bra","Pará",TO1500,"Marajó","Маражо","Marajo"); F("bra","Rondônia",TO1939,"Guaporé","Гуапоре","Guapore")
F("chl","Aisén del General Carlos Ibáñez del Campo",TO1500,"Chonos Lands","Земли чоно","Chono yerlari"); F("chl","Aisén del General Carlos Ibáñez del Campo",ALL,"Aisén","Айсен","Aysen")
F("chl","Magallanes y Antártica Chilena",TO1500,"Kawésqar Lands","Земли кавескаров","Kaveskar yerlari"); F("chl","Magallanes y Antártica Chilena",ALL,"Magallanes","Магальянес","Magalyanes")
F("chl","Región Metropolitana de Santiago",TO1500,"Mapocho","Мапочо","Mapocho"); F("chl","Región Metropolitana de Santiago",ALL,"Santiago","Сантьяго","Santyago")
F("chl","Libertador General Bernardo O'Higgins",ALL,"Colchagua","Кольчагуа","Kolchagua"); F("chl","Arica y Parinacota",ALL,"Arica","Арика","Arika"); L("chl","La Araucanía","Mapuche","мапуче","Mapuche",TO1850)
F("fra","Guyane française",TO1500,"Guiana","Гвиана","Gviana"); F("usg","Guantanamo Bay USNB",TO1850,"Guantánamo","Гуантанамо","Guantanamo")
# ---- Europe
for m, en, ru, uz in (("Warmian-Masurian","Masuria","Мазурия","Mazuriya"), ("Pomeranian","Pomerelia","Померелия","Pomereliya"), ("Lower Silesian","Lower Silesia","Нижняя Силезия","Quyi Sileziya"), ("West Pomeranian","Pomerania","Померания","Pomeraniya"),
        ("Lubusz","Lubusz Land","Любушская земля","Lyubush yeri"), ("Kuyavian-Pomeranian","Kuyavia","Куявия","Kuyaviya"), ("Silesian","Upper Silesia","Верхняя Силезия","Yuqori Sileziya"), ("Świętokrzyskie","Sandomierz","Сандомир","Sandomir"),
        ("Podlachian","Podlachia","Подляшье","Podlyashye"), ("Subcarpathian","Przemyśl","Перемышль","Peremishl"), ("Masovian","Masovia","Мазовия","Mazoviya")): F("pol", m, ALL, en, ru, uz)
F("pol","Łódź",TO1804,"Łęczyca","Ленчица","Lenchitsa")
for m, en, ru, uz in (("Nordrhein-Westfalen","Westphalia","Вестфалия","Vestfaliya"), ("Hessen","Hesse","Гессен","Gessen"), ("Thüringen","Thuringia","Тюрингия","Tyuringiya"), ("Rheinland-Pfalz","Palatinate","Пфальц","Pfals"),
        ("Bayern","Bavaria","Бавария","Bavariya"), ("Sachsen-Anhalt","Magdeburg","Магдебург","Magdeburg"), ("Sachsen","Saxony","Саксония","Saksoniya"), ("Mecklenburg-Vorpommern","Mecklenburg","Мекленбург","Meklenburg")): F("deu", m, "MGTDUNVWX", en, ru, uz)
F("deu","Baden-Württemberg","MGTD","Swabia","Швабия","Shvabiya"); F("deu","Baden-Württemberg","UNVWX","Württemberg","Вюртемберг","Vyurtemberg")
for m, en, ru, uz in (("Hessen","Chatti","хаттов","Xatt"), ("Thüringen","Hermunduri","гермундуров","Germundur"), ("Nordrhein-Westfalen","Cherusci","херусков","Xerusk"), ("Sachsen","Semnones","семнонов","Semnon"), ("Mecklenburg-Vorpommern","Rugii","ругиев","Rugiy")): L("deu", m, en, ru, uz, ANC)
F("deu","Bayern",ANC,"Raetia","Реция","Retsiya")
for m, en, ru, uz in (("Aisne","Vermandois","Вермандуа","Vermandua"), ("Allier","Bourbonnais","Бурбонне","Burbonne"), ("Alpes-de-Haute-Provence","Upper Provence","Верхний Прованс","Yuqori Provans"), ("Ardèche","Vivarais","Виваре","Vivare"),
        ("Ardennes","Rethel","Ретель","Retel"), ("Ariège","Foix","Фуа","Fua"), ("Aube","Troyes","Труа","Trua"), ("Aveyron","Rouergue","Руэрг","Ruerg"), ("Charente","Angoumois","Ангумуа","Angumua"), ("Charente-Maritime","Saintonge","Сентонж","Sentonj"),
        ("Cher","Berry","Берри","Berri"), ("Corrèze","Limousin","Лимузен","Limuzen"), ("Drôme","Valentinois","Валентинуа","Valentinua"), ("Eure-et-Loir","Chartres","Шартр","Shartr"), ("Gers","Armagnac","Арманьяк","Armanyak"),
        ("Haute-Marne","Langres","Лангр","Langr"), ("Indre","Lower Berry","Нижний Берри","Quyi Berri"), ("Landes","Gascony","Гасконь","Gaskon"), ("Loire","Forez","Форе","Fore"), ("Lot","Quercy","Керси","Kersi"), ("Maine-et-Loire","Anjou","Анжу","Anju"),
        ("Meurthe-et-Moselle","Nancy","Нанси","Nansi"), ("Nièvre","Nivernais","Ниверне","Niverne")): F("fra", m, "MGTDU", en, ru, uz)
for m, en, ru, uz in (("Plzeňský","Plzeň","Пльзень","Plzen"), ("Jihomoravský","Moravia","Моравия","Moraviya"), ("Zlínský","Zlín","Злин","Zlin"), ("Pardubický","Pardubice","Пардубице","Pardubitse"), ("Jihočeský","South Bohemia","Южная Чехия","Janubiy Chexiya")): F("cze", m, ALL, en, ru, uz)
F("svk","Bratislavský",TO1914,"Pressburg","Пресбург","Pressburg"); F("svk","Bratislavský",ALL,"Bratislava","Братислава","Bratislava"); F("svk","Banskobystrický",ALL,"Zvolen","Зволен","Zvolen"); F("svk","Košický",ALL,"Košice","Кошице","Koshitse")
F("dnk","Midtjylland",ALL,"Jutland","Ютландия","Yutlandiya"); F("dnk","Syddanmark",ALL,"Funen","Фюн","Fyun"); F("swe","Västra Götaland",ALL,"Västergötland","Вестергётланд","Vestergotland")
for m, en, ru, uz in (("East Ayrshire","Ayrshire","Эршир","Ershir"), ("Darlington","Durham","Дарем","Darem"), ("Halton","Cheshire","Чешир","Cheshir"), ("Kingston upon Hull","Hull","Халл","Xall"), ("Highland","Highlands","Хайленд","Xaylend"), ("Argyll and Bute","Argyll","Аргайл","Argayl")): F("gbr", m, ALL, en, ru, uz)
F("cyn","Northern Cyprus",ALL,"Kyrenia","Кирения","Kireniya")
# ---- Asia and the Pacific
F("kab","Baykonur lease in Qyzylorda",TO1500,"Jankent","Джанкент","Jankent"); F("kab","Baykonur lease in Qyzylorda",ALL,"Toretam","Торетам","Toretam")
F("pak","F.A.T.A.",ALL,"Waziristan","Вазиристан","Vaziriston"); F("ind","Arunachal Pradesh",TO1850,"Monyul","Монъюл","Monyul"); F("ind","Arunachal Pradesh",ALL,"North-East Frontier","Северо-Восточная граница","Shimoli-sharqiy chegara")
F("lao","Vientiane [prefecture]",ALL,"Vientiane","Вьентьян","Ventyan"); F("iot","British Indian Ocean Territory",ALL,"Chagos","Чагос","Chagos"); F("hkg","Yau Tsim Mong",ALL,"Kowloon","Коулун","Koulun")
F("sgp","Central Singapore","GTD","Temasek","Темасек","Temasek"); F("sgp","Central Singapore",ALL,"Singapore","Сингапур","Singapur")
F("png","New Ireland",TO1804,"Latangai","Латангай","Latangay"); F("png","West New Britain",ALL,"New Britain","Новая Британия","Yangi Britaniya")
for m, en, ru, uz in (("Gisborne District","Tūranga","Туранга","Turanga"), ("Marlborough District","Wairau","Уаирау","Uairau"), ("Chatham Islands Territory","Rēkohu","Рекоху","Rekoxu"), ("Manawatu-Wanganui","Whanganui","Уонгануи","Uonganui"), ("Hawke's Bay","Heretaunga","Херетаунга","Xeretaunga"),
        ("Bay of Plenty","Te Moana-a-Toi","Те-Моана-а-Тои","Te Moana-a-Toi"), ("Northland","Tai Tokerau","Таи-Токерау","Tay Tokerau"), ("Southland","Murihiku","Мурихику","Murixiku")): F("nzl", m, TO1804, en, ru, uz)
F("nzl","Gisborne District",ALL,"Gisborne","Гисборн","Gisborn"); F("nzl","Marlborough District",ALL,"Marlborough","Марлборо","Marlboro"); F("nzl","Chatham Islands Territory",ALL,"Chatham Islands","Острова Чатем","Chatem orollari")
for m, en, ru, uz in (("K. Maras","Marash","Мараш","Marash"), ("Elazig","Harput","Харпут","Xarput"), ("Afyonkarahisar","Karahisar","Карахисар","Qorahisor"), ("Balikesir","Karasi","Караси","Qorasi"), ("Burdur","Hamid","Хамид","Hamid"), ("Artvin","Livane","Ливане","Livane"),
        ("Agri","Bayazid","Баязид","Boyazid"), ("Diyarbakir","Amid","Амид","Amid"), ("Bingöl","Chapakchur","Чапакчур","Chapakchur"), ("Yozgat","Bozok","Бозок","Bozoʻq"), ("Eskisehir","Sultanönü","Султанёню","Sultonoʻnyu"), ("Ordu","Canik","Джаник","Janik")): F("tur", m, "MGTDUN", en, ru, uz)
# ---- Africa
F("nga","Federal Capital Territory",ALL,"Gwari Lands","Земли гвари","Gvari yerlari"); F("zaf","Limpopo","M","Mapungubwe","Мапунгубве","Mapungubve")
for m, en, ru, uz, c in (("KwaZulu-Natal","Nguni","нгуни","Nguni",TO1804), ("Gauteng","Tswana","тсвана","Tsvana",TO1804), ("Mpumalanga","Pedi","педи","Pedi",TO1804), ("Limpopo","Venda","венда","Venda",TO1804), ("Northern Cape","San","сан","San",TO1804),
        ("Western Cape","Khoikhoi","кой-коин","Koykoin",TO1500), ("Eastern Cape","Xhosa","коса","Kosa",TO1804), ("North West","Rolong","ролонг","Rolong",TO1804), ("Free State","Sotho","сото","Soto",TO1804)): L("zaf", m, en, ru, uz, c)
F("zaf","Free State",ALL,"Orange Free State","Оранжевое Свободное государство","Orange Erkin Davlati")
