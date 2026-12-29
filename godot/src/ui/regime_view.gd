## The Realm page's "Form of government": the forms open to the nation's era, what each means (income, stability, the order it leans on), the names it would open, and the Reform button.
class_name TBRegimeView
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

## the emblem of a form of government
static var ICON: Dictionary = {"tribal": "spread", "feudal": "fortress", "monarchy": "crown", "republic": "scales", "empire": "general", "democracy": "people", "communism": "build", "fascism": "armory", "horde": "attack", "citystate": "council"}

## what is painted on the card of a form of government
static var PIC: Dictionary = {"tribal": "frontier", "feudal": "war", "monarchy": "court", "republic": "trade", "empire": "triumph", "democracy": "pact", "communism": "industry", "fascism": "triumph", "horde": "war", "citystate": "voyage"}

static func summary(r: int) -> String:
	var reg: Dictionary = TBData.REGIMES[r]
	var top := TBRegimes._top_estate(String(TBData.REGIME_ID[r]))
	var inc := int(round(float(reg["incMul"]) * 100.0))
	return String(T.call("rg_d" if inc != 100 else "rg_d1", {"i": inc, "s": int(reg["stabCeil"]), "e": T.call("est_" + String(TBEstates.IDS[top]))}))

static func build(g: TBGame, me: int, on_command: Callable) -> Control:
	var col := GridContainer.new(); col.columns = 1 if K.narrow() or K.text_scale >= 1.4 else 2; col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("h_separation", 10); col.add_theme_constant_override("v_separation", 10)
	var open: Array = Array(TBRegimes.TARGETS).filter(func(r) -> bool: return g.regime[me] == r or String(TBRegimes.can_reform(g, me, r)["reason"]) != "reg_era")
	var pics: Array = TBScenes.cards(open.map(func(r) -> String: return String(PIC.get(String(TBData.REGIME_ID[r]), "court"))), g, 11)
	for r in open:
		var have: bool = g.regime[me] == r
		var cf := TBRegimes.can_reform(g, me, r)
		var btn := K.button(String(T.call("rg_now")) if have else String(T.call("rg_reform")), func(): on_command.call({"cmd": "regime", "r": r}), not have and bool(cf["ok"]), true, "", "" if have else K.fmt(float(cf["gold"])))
		btn.disabled = have or not bool(cf["ok"])
		btn.custom_minimum_size.x = 130
		btn.tooltip_text = "" if have or bool(cf["ok"]) else (String(T.call("err_" + String(cf["reason"]))) if TBI18n.has_key("err_" + String(cf["reason"])) else String(cf["reason"]))
		var desc := summary(r)
		var op: Array = TBRegimes.opens(g, me, r)
		if not op.is_empty():
			var names := PackedStringArray()
			for si in op: names.append(TBI18n.nation(String(TBLineage.STAGES[si]["name"])))
			desc += "\n" + String(T.call("rg_opens", {"n": ", ".join(names)}))
		col.add_child(TBPic.Card.new(pics[open.find(r)] if not pics.is_empty() else null, String(ICON.get(String(TBData.REGIME_ID[r]), "scales")), String(T.call("g_" + String(TBData.REGIME_ID[r]))), desc, btn, have))
	return col
