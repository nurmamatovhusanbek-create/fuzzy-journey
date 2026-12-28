extends SceneTree
## The world a campaign starts in, checked against what everybody knows: governments and titles, capitals and their names, who has industry. Usage: -s tests/start_world.gd [-- list]
var fails := 0
func _eq(got: Variant, want: Variant, what: String) -> void:
	if got != want: fails += 1; print("FAIL: %s: %s, not %s" % [what, str(got), str(want)])
func _init() -> void:
	TBI18n.load_lang("en")
	var list: bool = OS.get_cmdline_user_args().has("list")
	var w := TBWorld.load_from("res://data")
	# era -> nation -> [title, capital]
	var want := {
		"ancient": {"rome": ["Consul", "Rome"], "ptolemaic_kingdom": ["Pharaoh", "Alexandria"], "carthage": ["Consul", "Carthage"]},
		"medieval": {"byzantine_empire": ["Emperor", "Constantinople"], "france": ["King", "Paris"], "holy_roman_empire": ["Emperor", ""], "papal_states": ["Pope", "Rome"], "kievan_rus": ["Grand Prince", "Kyiv"]},
		"discovery": {"ottoman_empire": ["Sultan", "Constantinople"], "venice": ["Doge", "Venice"], "japan": ["Shogun", "Kyoto"], "aztec_empire": ["Emperor", "Tenochtitlan"], "england": ["King", "London"]},
		"gunpowder": {"tokugawa_shogunate": ["Shogun", "Edo"], "safavid_empire": ["Shah", "Isfahan"], "tsardom_of_muscovy": ["Tsar", "Moscow"], "netherlands": ["Stadtholder", "Amsterdam"], "england_and_ireland": ["King", "London"], "polish_lithuanian_commonwealth": ["King", "Warsaw"]},
		"napoleonic": {"france": ["Emperor", "Paris"], "uk": ["King", "London"], "russian_empire": ["Tsar", "Saint Petersburg"], "united_states_of_america": ["President", "Washington"], "rattanakosin_kingdom": ["King", "Bangkok"]},
		"victorian": {"british_empire": ["Queen", "London"], "united_states_of_america": ["President", "Washington"], "ottoman_empire": ["Sultan", "Constantinople"], "canada": ["Governor", ""]},
		"ww1": {"british_empire": ["King", "London"], "france": ["President", "Paris"], "russia": ["Tsar", ""], "ottoman_empire": ["Sultan", "Constantinople"], "empire_of_japan": ["Emperor", "Tokyo"], "bolivia": ["President", ""], "italy": ["King", "Rome"],
			"romania": ["King", "Bucharest"], "canada": ["Prime Minister", ""], "kamerun": ["Governor", ""]},
		"ww2": {"british_empire": ["Prime Minister", "London"], "netherlands": ["Queen", "Amsterdam"], "ussr": ["General Secretary", "Moscow"], "germany": ["Leader", "Berlin"], "iran": ["Shah", "Tehran"], "turkey": ["President", "Ankara"]},
		"coldwar": {"british_empire": ["Prime Minister", "London"], "usa": ["President", "Washington"], "china": ["President", "Beiping"], "poland": ["General Secretary", "Warsaw"]},
		"": {"gbr": ["King", "London"], "usa": ["President", "Washington"], "chn": ["General Secretary", "Beijing"], "jpn": ["Emperor", "Tokyo"], "fra": ["President", "Paris"], "can": ["Prime Minister", ""]}}
	for e in want:
		var g := TBGame.new(w, TBWorld.load_era("res://data", e) if e != "" else {}, {"seed": 5})
		var codes: Array = Array(g.nat_code).map(func(c): return String(c).to_lower())
		if list: print("## %s: %s" % [g.era_id, "; ".join(range(1, g.N1).filter(func(n): return g.alive[n] and g.own_count(n) >= 3).map(func(n): return "%s %s, %s @%s i%d" % [g.dname(n), TBI18n.T(TBRulers.title_key(g, n)), TBRulers.display_name(g, n), g.pname(g.capital_of[n]), TBInstitutions.lag(g, n)]))])
		for c in want[e]:
			var n: int = codes.find(c)
			if n < 0: fails += 1; print("FAIL: %s has no %s" % [e, c]); continue
			_eq(TBI18n.T(TBRulers.title_key(g, n)), want[e][c][0], "%s %s, title" % [e, c])
			if want[e][c][1] != "": _eq(g.pname(g.capital_of[n]), want[e][c][1], "%s %s, capital" % [e, c])
		var ind := TBInstitutions.index_of("industry")
		for c in {"ww1": ["british_empire", "france", "german_empire", "united_states", "empire_of_japan", "russia"], "": ["usa", "chn", "ind", "bra", "jpn", "rus", "gbr", "deu", "kor", "aus"], "napoleonic": ["uk"]}.get(e, []):
			_eq(TBInstitutions.embraced(g, codes.find(c), ind), true, "%s %s has industry" % [e, c])
		if e == "napoleonic": _eq(TBInstitutions.embraced(g, codes.find("qing_empire"), ind), false, "China of 1804 has industry")
	print("START_WORLD OK" if fails == 0 else "START_WORLD FAIL %d" % fails)
	quit(fails)
