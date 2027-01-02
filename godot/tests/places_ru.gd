extends SceneTree
## every province, in every age, has a name in Russian and in Uzbek, in that language's letters, and no two provinces of one age share a name
func _init() -> void:
	var w := TBWorld.load_from("res://data"); var bad := 0; var n := 0
	var ru := RegEx.create_from_string("[A-Za-z()]"); var uz := RegEx.create_from_string("[А-Яа-яёЁ()'`’]")
	var years := [2024]; years.append_array(TBHistNames.ERA_CODES.keys())
	for y in years:
		var names := TBHistNames.names_for(w, int(y)); var seen := {}
		for p in w.P:
			if seen.has(names[p]): bad += 1; print(y, " twice: ", names[p], " ", w.id[p], " ", seen[names[p]])
			seen[names[p]] = w.id[p]; n += 1
		for l in ["ru", "uz"]:
			TBI18n.load_lang(l)
			for s in seen:
				var t := TBI18n.place(s)
				if (ru if l == "ru" else uz).search(t) != null or t == "": bad += 1; print(y, " ", l, ": ", s, " = ", t)
	print("PLACES ", "OK " if bad == 0 else "FAIL ", n, " names, ", bad, " bad")
	quit(1 if bad > 0 else 0)
