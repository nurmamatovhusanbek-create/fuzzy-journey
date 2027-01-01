## Words, signs and figures for what the engine measures (TBDeeds, TBGlory): the title of an ambition, what the council says of it, a line of a checklist with its figure, a reward, a deed's name and
## story in the language of the game. View helper: reads the state, changes nothing.
class_name TBGoalText
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T
static var SIGN: Dictionary = {"take": "attack", "subdue": "attack", "regain": "flag", "grow": "terrain", "region": "council", "rival": "host", "treasury": "treasury", "trade": "trade", "ally": "pact", "vassal": "crown",
	"build": "build", "learn": "research", "stab": "scales", "happy": "happy", "steps": "path", "form": "crown", "stars": "star", "rest": "peace"}
static var WHO: Dictionary = {"war": "min_army", "wealth": "min_treasury", "court": "min_foreign", "mind": "min_realm", "people": "min_police"}
static var PIC: Dictionary = {"war": "war", "wealth": "trade", "court": "court", "mind": "learn", "people": "harvest"}                     # the painting on the card of an ambition
static var PIC_OF: Dictionary = {"build": "industry", "ally": "pact", "rest": "pact", "region": "triumph", "form": "triumph", "stars": "triumph", "grow": "frontier", "regain": "frontier"}
static var BLESS_SIGN: Dictionary = {"arms": "host", "trade": "treasury", "learning": "research", "order": "scales"}
static var BLESS_PIC: Dictionary = {"arms": "war", "trade": "trade", "learning": "learn", "order": "court"}
static var ROW_SIGN: Dictionary = {"hold": "flag", "own": "flag", "city": "build", "bld": "build", "levels": "build", "kill": "attack", "beat": "attack", "above": "host", "form": "crown", "gov": "council", "region": "council", "lands": "terrain",
	"trade": "trade", "ally": "pact", "vassal": "crown", "gold": "treasury", "peace": "peace", "rest": "peace", "turn": "turn", "stab": "scales", "happy": "happy", "pop": "people", "techup": "research", "tech": "research", "lead": "research",
	"free": "crown", "cont": "globe", "steps": "path", "stars": "star", "host": "host"}

static func _l() -> int: return maxi(0, ["en", "ru", "uz"].find(TBI18n.lang))

static func deed_name(d: Dictionary) -> String: return String(d["n"][_l()])
static func deed_story(d: Dictionary) -> String: return String(d["h"][_l()])
static func deed_year(d: Dictionary) -> String: return TBI18n.year(int(d["y"]), true)
static func place(key: String) -> String:
	var p: Dictionary = TBDeeds.PLACES.get(key, {})
	return String(p["n"][_l()]) if not p.is_empty() else key

static func grade(g: int) -> String: return T.call("gw_%d" % clampi(g, 1, 3))
static func sign_of(a: Dictionary) -> String: return String(SIGN.get(a.get("k", ""), "goals"))
static func minister(a: Dictionary) -> String: return T.call(String(WHO.get(TBGlory.ROAD.get(a.get("k", ""), ""), "min_realm")))
static func quote(a: Dictionary) -> String: return T.call("am_%s_q" % a["k"])
static func pic(a: Dictionary) -> String: return String(PIC_OF.get(a["k"], PIC.get(TBGlory.ROAD.get(a["k"], ""), "court")))

static func _nat(g: TBGame, n: int) -> String: return g.dname(n) if n > 0 and n < g.N1 else ""

static func title(g: TBGame, a: Dictionary) -> String:
	var k := String(a["k"]); var x := int(a.get("x", 0)); var n := ""
	match k:
		"take", "subdue", "rival": n = _nat(g, x)
		"region": n = T.call("realm_" + String(TBRealms.LIST[x][0])) if x >= 0 and x < TBRealms.count() else ""
		"build": n = bld(x)
		"form": n = TBI18n.nation(String(TBLineage.STAGES[x]["name"])) if x >= 0 and x < TBLineage.STAGES.size() else ""
	return T.call("am_" + k, {"n": n})

static func bld(b: int) -> String: return T.call("b_" + String(TBData.BUILDINGS[clampi(b, 1, TBData.BUILDINGS.size()) - 1]["id"]))

static func _provinces(g: TBGame, ps: PackedInt32Array) -> String:
	var n := PackedStringArray()
	for p in ps:
		if n.size() == (3 if ps.size() == 3 else 2): break
		n.append(TBI18n.place_short(g.pname(p)))
	return ", ".join(n) if ps.size() <= 3 else T.call("gc_more", {"n": ", ".join(n), "k": ps.size() - n.size()})

static func _one(v: float) -> String: return ("%.1f" % v) if absf(v * 10.0 - roundf(v * 10.0)) < 0.001 else ("%.2f" % v)

## one line of a checklist: [what it asks, how it stands]. The figure is "" where it is simply so or not
static func row(g: TBGame, r: Dictionary) -> PackedStringArray:
	var c: Array = r["c"]; var k := String(c[0]); var n := ""; var have: float = r["have"]; var need: float = r["need"]
	var fig := "%s / %s" % [K.fmt(minf(have, need) if k != "stab" and k != "happy" else have), K.fmt(need)]
	match k:
		"hold": n = place(String(c[1]))
		"own": n = _provinces(g, c[1])
		"city": n = place(String(c[1]))
		"bld": n = bld(int(c[1]))
		"kill":
			n = TBI18n.nation(String(c[1])); fig = ""
			for m in range(1, g.N1): if TBDeeds._was(g, m, String(c[1])): n = g.dname(m); break
		"beat": n = _nat(g, int(c[1])); fig = ""
		"above": n = _nat(g, int(c[1]))
		"form":
			var si := TBLineage.index_of(String(c[1])); n = TBI18n.nation(String(TBLineage.STAGES[si]["name"])) if si >= 0 else ""
			fig = "" if r["ok"] or si < 0 else "%d / %d" % [TBLineage.core_held(g, g.human_id, si), TBLineage.core_need(si)]
		"gov": n = T.call("g_" + String(TBData.REGIME_ID[int(c[1])])); fig = ""
		"region": fig = "%d%% / %d%%" % [int(have), int(need)]
		"turn":
			n = TBI18n.year(int(need), true); var left := 0
			while left < 900 and g.start_year + (g.start_month + (g.turn + left) * 6) / 12 < int(need): left += 1
			fig = "" if r["ok"] else T.call("gt_year_left", {"k": left})
		"techup", "tech", "lead": fig = "%s / %s" % [_one(have), _one(need)]
		"free": fig = ""
		"stab", "happy": fig = "%d / %d" % [int(have), int(need)]
	return PackedStringArray([T.call("gc_" + k, {"n": n}), fig])

## what a deed asks for, said without a running game (the Hall): "Hold: Vienna", "Allies: 3"
static func ask(c: Array, names: Dictionary) -> String:
	var k := String(c[0]); var v: String = K.fmt(float(c[1])) if c.size() > 1 and (c[1] is int or c[1] is float) else ""
	match k:
		"hold":
			var part: float = float(c[2])
			return String(T.call("gc_hold", {"n": place(String(c[1]))})) + ("" if part > 0.99 else "  %d%%" % int(roundf(part * 100.0)))
		"city": return "%s: %s" % [T.call("gc_city", {"n": place(String(c[1]))}), K.fmt(float(c[2]))]
		"bld": return "%s: %s" % [T.call("gc_bld", {"n": bld(int(c[1]))}), K.fmt(float(c[2]))]
		"kill": return T.call("gc_kill", {"n": TBI18n.nation(String(names.get(c[1], c[1])))})
		"form":
			var si := TBLineage.index_of(String(c[1])); return T.call("gc_form", {"n": TBI18n.nation(String(TBLineage.STAGES[si]["name"])) if si >= 0 else ""})
		"gov": return T.call("gc_gov", {"n": T.call("g_" + String(TBData.REGIME_ID[int(c[1])]))})
		"turn", "free", "lead": return T.call("gc_" + k, {"n": T.call("gt_term", {"k": v})}) if k != "turn" else T.call("gt_term", {"k": v})
		"pop": return "%s: +%d%%" % [T.call("gc_pop"), int(roundf(float(c[1]) * 100.0 - 100.0))]
		"techup": return "%s: +%s" % [T.call("gc_techup"), _one(float(c[1]))]
		"gold": return T.call("gc_gold")
	return "%s: %s" % [T.call("gc_" + k), v]

static func row_sign(c: Array) -> String:
	if String(c[0]) == "bld": return "library" if int(c[1]) == TBData.B_LIBRARY else ("port" if int(c[1]) == TBData.B_PORT else ("farm" if int(c[1]) == TBData.B_FARM else ("fortress" if int(c[1]) == TBData.B_FORTRESS else ("market" if int(c[1]) == TBData.B_MARKET else "build"))))
	return String(ROW_SIGN.get(String(c[0]), "goals"))

## what an ambition pays, for TBIns.Gains: [[name, figure, tone, sign], ...]
static func reward(g: TBGame, n: int, a: Dictionary) -> Array:
	var b := String(a["boon"]); var v: float = float(a["bv"])
	var out: Array = [[T.call("renown"), "+%d" % int(a["r"]), 0, "trophy"]]
	match b:
		"research": out.append([T.call("gr_research", {"k": int(roundf(v / 10.0))}), "", 0, "research"])
		"gold": out.append([T.call("gold"), "+" + K.fmt(TBEvents.amount(g, n, b, v)), 0, "treasury"])
		"dp": out.append([T.call("dp"), "+%d" % int(v), 0, "envoys"])
		_: out.append([T.call("stability"), "+%d" % int(v), 0, "scales"])
	return out

## how near a goal is, for the order of a list: the whole first, then the part done
static func nearest(g: TBGame, n: int, undone: bool = true) -> Array:
	var e := TBGlory.of(g, n); var out: Array = []
	if e.is_empty(): return out
	for d in TBDeeds.of(g.era_id, String(e["tag"])):
		var did: bool = (e["deeds"] as Dictionary).has(d["id"])
		if undone and did: continue
		var m := TBDeeds.measure(g, n, d["c"], e)
		out.append({"d": d, "m": m, "did": did, "own": not (d["tags"] as Array).is_empty()})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if x["did"] != y["did"]: return y["did"]
		return _pull(x) > _pull(y) if not is_equal_approx(_pull(x), _pull(y)) else String(x["d"]["id"]) < String(y["d"]["id"]))
	return out
static func _pull(x: Dictionary) -> float: return float(x["m"]["f"]) + (0.15 if x["own"] else 0.0) - 0.05 * float(x["d"]["g"])
