extends SceneTree
## Names of the men the game invents (TBPeople): of the right people, in three languages, whole, the same on every machine, kept by a save; the names of history come whole too.
var fails := 0
func _ck(ok: bool, what: String) -> void: print(("  ok  " if ok else "  FAIL  ") + what); fails += 0 if ok else 1
func _init() -> void:
	var w := TBWorld.load_from("res://data"); TBI18n.load_lang("en")
	# ---- every people can be told from its number, in every language
	var bad := 0; var total := 0
	for f in TBPeople.folk().size():
		var seen := {}
		for k in TBPeople.men(f):
			var i := TBPeople.man(f, k); total += 1
			if seen.has(i) or i < TBPeople.MEN or i >= (1 << 17): bad += 1
			seen[i] = true
			for l in ["en", "ru", "uz"]:
				TBI18n.lang = l
				if TBPeople.man_name(i) == "" or TBPeople.man_name(i) == TBI18n.T("general"): bad += 1
		if TBPeople.men(f) < 5 or TBPeople.kings(f) < 3: bad += 1
	TBI18n.load_lang("en")
	_ck(bad == 0, "%d men of %d peoples, each his own number and name" % [total, TBPeople.folk().size()])
	_ck(TBPeople.man_name(TBPeople.MEN + 255 * 256) != "" and TBPeople.king_name(999, 0) == "" and TBRulers.name_of("pk:x:y", 2) != "crash" and TBRulers.name_of("pm:-5", 1) != "", "a broken number does no harm")
	# ---- who is called how, and when
	for c in [["napoleonic", "france", "french"], ["napoleonic", "ottoman_empire", "turkish"], ["napoleonic", "qing_empire", "chinese"], ["timurid", "timurid_empire", "turan"], ["ancient", "carthage", "punic"], ["ancient", "ptolemaic_kingdom", "hellenistic"], ["ancient", "xiongnu", "mongol"],
		["roman", "roman_empire", "roman"], ["medieval", "norway", "norse"], ["medieval", "imperial_japan_fujiwara", "japanese"], ["discovery", "inca_empire", "andean"], ["discovery", "aztec_empire", "mesoamerican"], ["discovery", "iroquois", "iroquoian"], ["discovery", "maori", "maori"], ["discovery", "mixtec_empire", "oaxacan"], ["discovery", "maya_city_states", "maya"], ["discovery", "navajo", "southwest"], ["discovery", "cherookee", "southeast"], ["discovery", "delaware", "algonquian"], ["gunpowder", "teton", "plains"], ["medieval", "taino", "taino"], ["medieval", "tu_i_tonga_empire", "polynesian"], ["gunpowder", "korea", "korean"],
		["victorian", "united_states_of_america", "english"], ["victorian", "orange_free_state", "dutch"], ["napoleonic", "zulu", "southafrican"], ["ww1", "austria_hungary", "german"], ["ww1", "abyssinia", "ethiopian"], ["ww2", "finland", "finnic"], ["coldwar", "israel", "hebrew"]]:
		var g := TBGame.new(w, TBWorld.load_era("res://data", c[0]), {"seed": 3}); var n := g.nat_code.find(c[1])
		var got := String(TBPeople.folk()[TBPeople.of(g, n)]["id"]) if n > 0 else "?"
		if got != c[2]: _ck(false, "%s %s: %s, not %s" % [c[0], c[1], c[2], got])
	# ---- the same land, other lords: New Mexico before and after the settlers; a crown is numbered, the emperors of China are not
	var nm := w.id.find("usa_new_mexico")
	_ck(TBPeople.name_of(w, nm, "navajo", 1400, true) == "southwest" and TBPeople.name_of(w, nm, "usa", 1850, false) == "spanish" or TBPeople.name_of(w, nm, "usa", 1850, false) == "english", "America before and after the settlers")
	_ck(TBRulers.name_of("pk:%d:0" % TBPeople.index("french"), 3) == "Louis III" and not TBPeople.numbered(TBPeople.index("chinese")) and TBPeople.man_name(TBPeople.man(TBPeople.index("chinese"), 0)).begins_with("Zhang "), "Louis III; Zhang says his family first")
	# ---- history's own rulers: whole names, three languages, old saves
	TBI18n.load_lang("uz")
	_ck(TBRulers.name_of("Francisco Franco|Франсиско Франко|Fransisko Franko", 1) == "Fransisko Franko" and TBRulers.name_of("Franco|Франко", 1) == "Franco" and TBRulers.is_he("Franco|Франко", "Francisco Franco") and not TBRulers.is_he("pk:1:2", "Francisco Franco"), "rulers of history, also out of old saves")
	TBI18n.load_lang("en")
	# ---- a long game: every ruler keeps to his people, two machines agree
	var a := TBGame.new(w, TBWorld.load_era("res://data", "gunpowder"), {"seed": 8}); var b := TBGame.new(w, TBWorld.load_era("res://data", "gunpowder"), {"seed": 8})
	for t in 40: a.end_turn(); b.end_turn()
	var stray := ""
	for n in range(1, a.N1):
		if a.alive[n] == 0 or n == a.rebel: continue
		if a.r_name[n] != b.r_name[n]: stray += " differ:" + a.dname(n)
		var s := TBRulers.display_name(a, n)
		if s == "" or s.contains("|") or s.contains(":"): stray += " %s:%s" % [a.dname(n), s]
	_ck(stray == "" and a.state_checksum() == b.state_checksum(), "40 turns, one list of rulers on two machines" + stray)
	TBSave.save(a, "people_t"); var c := TBSave.load_game(w, "people_t"); TBSave.delete("people_t")
	_ck(c != null and c.r_name == a.r_name and c.gen == a.gen, "a save keeps them")
	print("PEOPLE ", "OK" if fails == 0 else "FAIL %d" % fails); quit(fails)
