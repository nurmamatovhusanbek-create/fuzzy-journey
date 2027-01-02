## Formats engine log entries for the Chronicle screen and toasts (view helper; reads state, never mutates).
class_name TBChron
extends RefCounted

static var T: Callable = TBI18n.T


static func category(e: Dictionary) -> String:
	match String(e["kind"]):
		"raided", "surrender", "dictated", "war", "peace", "occupied", "annexed", "liberated", "freed", "call_refused", "ceded", "eliminated", "rebels", "reconciled", "rebels_end", "independence", "ultimatum": return "war"
		"coalition", "coalition_end", "resent": return "diplo"
		"ally", "vassal", "spy", "trade", "marriage", "marriage_end", "union", "ans", "ask_void": return "diplo"
		"realm", "formed", "inst_born", "inst_embraced", "estate_courted", "reform", "path", "amb", "deed", "golden", "golden_end", "wonder", "raised", "fallen": return "events"
		"event", "event_choice", "era", "bankrupt", "ruler", "decision", "doctrine", "general_up", "general_fell": return "events"
	return "events"

static func involves(e: Dictionary, me: int) -> bool:
	return e.get("a", -1) == me or e.get("b", -1) == me

static func _loc(d: Variant) -> String:
	if d is Dictionary: return String(d.get(TBI18n.lang, d.get("en", "")))
	return String(d)

## a year alone: "1805", "218 BC"
static func year_text(y: int) -> String: return TBI18n.year(y, true)

static func date(g: TBGame, turn: int) -> String:
	var m := g.start_month + turn * 6
	var y := g.start_year + m / 12
	return TBI18n.year(y)

## a court's answer to a request (the notice's line): what = ask kind, op = peace terms, court = the nation that answered
static func ans_text(g: TBGame, what: String, op: String, ok: bool, court: int) -> String:
	var key: String = op if what == "peace" and op in ["cede", "vassal"] else what
	var cp: int = g.capital_of[court]
	return T.call("ans_%s_%s" % [key, "y" if ok else "n"], {"a": g.dname(court), "c": TBI18n.place(g.pname(cp)) if cp >= 0 else g.dname(court)})

## one-line description; empty string = not worth showing
static func text(g: TBGame, e: Dictionary) -> String:
	var a := String(g.dname(e["a"])) if int(e.get("a", 0)) > 0 else ""
	var b := String(g.dname(e["b"])) if e.has("b") and int(e["b"]) > 0 else ""
	var pn := ""
	if e.has("p") and int(e["p"]) >= 0: pn = TBI18n.place(String(g.pname(e["p"])))
	match String(e["kind"]):
		"war":
			var cbk := String(e.get("cb", ""))
			var base: String = T.call("e_war", {"a": a, "b": b})
			return base if cbk == "" or cbk == "rebels" else "%s (%s)" % [base, T.call("cb_" + cbk)]
		"coalition": return T.call("e_coalition", {"a": a})
		"coalition_end": return T.call("e_coalition_end", {"a": a})
		"peace": return T.call("e_peace", {"a": a, "b": b})
		"ally": return T.call("e_ally", {"a": a, "b": b})
		"offer_yes": return T.call("e_offer_took" if int(e.get("a", 0)) == g.human_id else "e_offer_yes", {"a": a, "b": b}) if involves(e, g.human_id) else ""
		"ask_void": return T.call("e_ask_void", {"b": b}) if int(e.get("a", 0)) == g.human_id else ""
		"offer_void": return T.call("e_offer_void", {"a": a, "b": b}) if involves(e, g.human_id) else ""
		"offer_no": return T.call("e_offer_left", {"a": a, "b": b}) if int(e.get("a", 0)) == g.human_id else ""
		"realm": return T.call("e_realm", {"a": a, "r": T.call("realm_" + String(e["id"]))})
		"marriage": return T.call("e_marriage", {"a": a, "b": b})
		"marriage_end": return T.call("e_marriage_end", {"a": a, "b": b}) if involves(e, g.human_id) else ""
		"union": return T.call("e_union", {"a": a, "b": b})
		"trade": return T.call("e_trade", {"a": a, "b": b}) if involves(e, g.human_id) else ""
		"resent": return T.call("e_resent" if int(e.get("k", 0)) == 0 else "e_resent_more", {"a": a, "b": b, "c": g.dname(int(e.get("c", 0))), "n": int(e.get("n", 0)), "k": int(e.get("k", 0))}) if e.get("a", -1) == g.human_id else ""
		"trade_end": return T.call("e_trade_end_" + String(e.get("why", "poor")), {"a": a, "b": b}) if involves(e, g.human_id) else ""
		"vassal": return T.call("e_vassal", {"a": a, "b": b})
		"inst_born": return T.call("e_inst_born", {"i": T.call("inst_" + String(TBInstitutions.LIST[int(e["i"])]["id"])), "p": TBI18n.place(g.pname(int(e["p"])))})
		"inst_embraced": return T.call("e_inst_embraced", {"a": a, "i": T.call("inst_" + String(TBInstitutions.LIST[int(e["i"])]["id"]))}) if involves(e, g.human_id) else ""
		"estate_courted": return T.call("e_estate_courted", {"a": a, "e": T.call("est_" + String(TBEstates.IDS[int(e["e"])]))}) if involves(e, g.human_id) else ""
		"path":
			if not involves(e, g.human_id): return ""
			return T.call("e_path_claims" if int(e.get("k", 0)) > 0 else "e_path", {"a": a, "s": TBPathView.name_of(g, int(e["a"]), int(e["i"])), "k": int(e.get("k", 0))})
		"reform": return T.call("e_reform", {"a": a, "r": T.call("g_" + String(TBData.REGIME_ID[int(e["r"])]))})
		"formed": return T.call("e_formed", {"a": a, "o": TBI18n.nation(String(e.get("name", "")))})
		"ceded": return T.call("e_ceded", {"a": a, "b": b, "k": int(e.get("k", 0))}) if int(e.get("k", 0)) > 0 else ""
		"independence": return T.call("e_indep", {"a": a, "b": b})
		"eliminated": return T.call("e_elim", {"a": a})
		"rebels": return T.call("e_rebels", {"a": a}) if involves(e, g.human_id) else ""
		"reconciled": return T.call("e_reconciled", {"a": a, "p": pn}) if involves(e, g.human_id) else ""
		"rebels_end": return T.call("e_rebels_end", {"a": a, "p": pn}) if involves(e, g.human_id) else ""
		"access": return T.call("e_access", {"a": a, "b": b, "k": int(e["k"])}) if involves(e, g.human_id) else ""
		"withdrew":
			if not involves(e, g.human_id): return ""
			return T.call("e_withdrew", {"a": a, "b": b, "men": TBKit.fmt(float(e["men"])), "p": TBI18n.place(g.pname(int(e["p"]))) if int(e.get("p", -1)) >= 0 else ""})
		"occupied": return T.call("e_occupied_you" if int(e.get("b", 0)) == g.human_id else "e_occupied", {"a": a, "b": b, "p": pn})
		"raided": return T.call("e_raided", {"a": a, "p": pn, "k": TBKit.fmt(float(e["k"]))}) if int(e.get("b", 0)) == g.human_id else ""
		"surrender": return T.call("e_surrender", {"b": b, "p": pn, "k": TBKit.fmt(float(e["k"]))}) if involves(e, g.human_id) else ""
		"dictated": return T.call("e_dictated_you" if int(e.get("b", 0)) == g.human_id else "e_dictated", {"a": a, "b": b, "k": int(e.get("k", 0))})
		"annexed": return T.call("e_annexed", {"a": a, "b": b, "p": pn})
		"liberated": return T.call("e_liberated", {"a": a, "b": b, "p": pn})
		"freed": return T.call("e_freed", {"a": a, "b": b, "p": pn})
		"call_refused": return T.call("e_call_refused", {"a": a, "b": b}) if involves(e, g.human_id) else ""
		"ruler":
			if String(e["k"]) == "elected" and not involves(e, g.human_id): return ""
			return T.call("e_ruler_" + String(e["k"]), {"a": a, "old": TBRulers.name_of(e["old"], int(e["oldn"])), "new": TBRulers.name_of(e["new"], int(e["num"]))})
		"ultimatum":
			if not involves(e, g.human_id): return ""
			return T.call("e_ult_" + String(e["k"]), {"a": a, "b": b, "p": pn})
		"doctrine": return T.call("e_doctrine", {"a": a, "d": T.call("doc_" + String(e["id"]))}) if involves(e, g.human_id) else ""
		"general_up", "general_fell":
			if not involves(e, g.human_id): return ""
			return T.call("e_" + String(e["kind"]), {"a": a, "g": TBGenerals.name_text(int(e["gn"])), "sk": int(e["sk"])})
		"decision": return T.call("e_decision", {"a": a, "d": T.call("dec_" + String(e["id"]))}) if involves(e, g.human_id) else ""
		"bankrupt": return T.call("e_bankrupt", {"a": a})
		"era": return T.call("e_era", {"a": a, "e": T.call("era_name_%d" % int(e["k"]))})
		"victory": return T.call("e_victory", {"a": a})
		"defeat": return T.call("e_defeat")
		"amb": return T.call("e_amb_y" if int(e.get("ok", 0)) == 1 else "e_amb_n", {"a": a, "n": TBGoalText.title(g, e["amb"])}) if int(e.get("a", 0)) == g.human_id else ""
		"deed":
			var dd := TBDeeds.deed(String(e["id"]))
			return T.call("e_deed", {"a": a, "n": TBGoalText.deed_name(dd)}) if not dd.is_empty() else ""
		"wonder": return T.call("e_wonder", {"a": a, "k": int(e["have"])}) if int(e.get("a", 0)) == g.human_id else ""
		"raised", "fallen":
			var wi := TBWonders.index_of(String(e.get("id", "")))
			return T.call("e_" + String(e["kind"]), {"w": T.call("wd_" + TBWonders.id_of(wi))}) if wi >= 0 else ""
		"golden": return T.call("e_golden", {"a": a, "n": T.call("bless_" + String(e["id"]))})
		"golden_end": return T.call("e_golden_end", {"a": a})
		"built":
			if int(e.get("a", 0)) != g.human_id: return ""
			var bn: String = T.call("b_" + TBData.BUILDINGS[int(e["b"]) - 1]["id"])
			return T.call("e_built", {"b": bn if int(e.get("lv", 1)) <= 1 else "%s %d" % [bn, int(e["lv"])], "p": pn})
		"march_stop":
			if int(e.get("a", 0)) != g.human_id: return ""
			var wk: String = "err_" + String(e.get("why", "noarmy"))
			return T.call("e_march_stop", {"p": pn, "why": T.call(wk) if TBI18n.has_key(wk) else String(e.get("why", ""))})
		"ans": return ans_text(g, String(e["what"]), String(e.get("op", "")), bool(e["ok"]), int(e["b"])) if involves(e, g.human_id) else ""
		"spy":
			if not involves(e, g.human_id): return ""
			var op: String = T.call("spy_" + String(e["op"]))
			var cutl := ""
			for cx in e.get("cut", []): cutl += (", " if cutl != "" else "") + T.call("spy_cut_" + String(cx))
			var other: String = g.dname(int(e["b"])) if int(e["a"]) == g.human_id else a
			var tx: String
			if int(e["a"]) == g.human_id:                                                   # your own agents
				tx = T.call("e_spy_done", {"b": other, "op": op}) if e["ok"] else T.call("e_spy_lost", {"b": other})
				if bool(e.get("caught", false)) or bool(e.get("traced", false)): tx += " " + T.call("e_spy_exposed")
			else:                                                                           # somebody's agents in your land
				tx = T.call("e_spy_hit", {"a": a, "op": op}) if e["ok"] else T.call("e_spy_caught", {"a": a})
				if bool(e.get("traced", false)): tx += " " + T.call("e_spy_traced")
			if cutl != "": tx += " " + T.call("e_spy_cut", {"a": other, "what": cutl})
			return tx
		"event":
			var t: String = T.call("ev_%s_t" % e["id"]) if TBI18n.has_key("ev_%s_t" % e["id"]) else _loc(e.get("title", {}))
			return t if a == "" or e.get("world", false) else "%s: %s" % [a, t]
		"event_choice":
			return ""
	return ""

## icon of an event entry as a TBGlyph id (data icons are glyph ids; old emoji values are mapped so nothing renders as tofu); "" for other entries
const EMOJI_GLYPH := {"⚔": "swords", "🗡": "swords", "🪖": "men", "💥": "swords", "🏹": "swords", "☢": "warning", "⚡": "warning", "🔥": "torch", "🌊": "warning", "⛈": "warning", "❄": "warning", "🥶": "warning", "☄": "warning",
	"👑": "crown", "⚜": "crown", "🏛": "crown", "🏰": "crown", "🌹": "crown", "🕊": "dove", "🤝": "dove", "☮": "dove", "📜": "scroll", "📨": "scroll", "🗺": "scroll", "📚": "book", "🎓": "book",
	"skull": "grave", "☠": "grave", "⚰": "grave", "🦠": "plague", "🤒": "plague", "💰": "coins", "💸": "coins", "💵": "coins", "💎": "coins", "🏦": "coins", "🛡": "shield", "🧱": "shield", "⛓": "shield",
	"🚩": "flag", "🏴": "flag", "🇮🇹": "flag", "🇫🇷": "flag", "🇪🇸": "flag", "🇩🇪": "flag", "🇺🇸": "flag", "🇮🇳": "flag", "🇨🇳": "flag", "🌍": "globe", "🌏": "globe", "⚓": "globe", "🚢": "globe", "⛵": "globe"}

static func glyph(e: Dictionary) -> String:
	if String(e.get("kind", "")) != "event": return ""
	var raw := String(e.get("icon", ""))
	if raw != "" and TBGlyph.G.has(raw): return raw
	return String(EMOJI_GLYPH.get(raw, "scroll"))

## toast severity: true = bad news for `me`
static func is_bad(e: Dictionary, me: int) -> bool:
	match String(e["kind"]):
		"war", "rebels", "bankrupt", "independence": return e.get("b", -1) == me or e.get("a", -1) == me
		"resent": return e.get("a", -1) == me
		"occupied": return e.get("b", -1) == me
		"annexed": return e.get("b", -1) == me
		"liberated", "freed": return e.get("b", -1) == me or e.get("a", -1) == me
		"ultimatum", "raided", "surrender", "dictated": return e.get("b", -1) == me
		"spy": return e.get("b", -1) == me and bool(e["ok"])
		"general_fell": return true
	return false

## which entries pop up as toasts when they happen
static func toast_worthy(g: TBGame, e: Dictionary, me: int) -> bool:
	match String(e["kind"]):
		"war", "peace", "ally", "vassal", "ceded", "independence", "occupied", "annexed", "liberated", "freed", "ultimatum", "trade", "marriage", "marriage_end", "union", "dictated": return involves(e, me)
		"surrender": return e.get("b", -1) == me
		"resent": return e.get("a", -1) == me
		"rebels", "reconciled", "rebels_end", "bankrupt", "era", "ruler", "realm", "general_up", "general_fell": return e.get("a", -1) == me
		"coalition", "coalition_end", "formed", "inst_born", "reform": return true
		"inst_embraced", "estate_courted", "path": return e.get("a", -1) == me
		"eliminated": return true
		"event": return e.get("a", 0) == me or e.get("a", 0) == 0
		"spy": return e.get("b", -1) == me
		"march_stop", "built", "withdrew", "access", "ask_void": return e.get("a", -1) == me
		"amb", "golden_end", "raised", "fallen": return e.get("a", -1) == me
		"deed", "golden": return e.get("a", -1) != me                              # your own are celebrated (TBLaurels), another player's are news
	return false
