## The attack / move order as a bar docked at the bottom of the map, in the same shape as the recruit bar (docs/WAR_DESIGN.md section 2):
## [target, odds and result] [-] slider with its preset marks [+] number [confirm] [cancel]. Same API the order flow used with the old preview chip:
## setup(place, kind, info, moves, send, ways, way), sync_picker(max_n, value), signals confirmed / cancelled / amount_picked(n) / way_picked(plan).
## An attack on an army has two rows more above it (docs/WAR_DESIGN.md section 15): the three ways to fight, each with what it would bring, and what helps or hinders you.
class_name TBMoveBar
extends PanelContainer

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

signal confirmed
signal cancelled
signal amount_picked(n: int)
signal way_picked(plan: int)

const CC = preload("res://src/ui/cmd_card.gd")

## one way to attack: its sign and name, how it would end, and what it costs both sides. The chosen one stands on a lit plate
class Way extends Button:
	static var WAY_SIGN: Array = ["move", "attack", "torch"]
	var info := {}
	var plan := 0
	var on := false
	func _init(pl: int) -> void:
		plan = pl; focus_mode = Control.FOCUS_ALL; size_flags_horizontal = Control.SIZE_EXPAND_FILL; clip_contents = true
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		custom_minimum_size = Vector2(120, ceilf(TBKit.fsf(15.0) + TBKit.fsf(13.0)) + 20.0)
		mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw); button_down.connect(queue_redraw); button_up.connect(queue_redraw)
	func show_way(w: Dictionary, chosen: bool) -> void:
		info = w["info"]; on = chosen; disabled = not bool(w["ok"])
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		tooltip_text = TBI18n.T("way_%s_d" % TBTactics.PLANS[plan]) + ("" if not disabled else "\n" + TBI18n.T(String(w["why"])))
		TBKit.a11y(self, "%s, %s, %s" % [_title(), _verdict()[0], _cost()], "option", TBI18n.T("a11y_selected") if on else ""); queue_redraw()
	func _title() -> String: return TBI18n.T("way_" + String(TBTactics.PLANS[plan]))
	func _verdict() -> Array:
		if bool(info.get("unknown", false)): return ["?", TBIns.dim()]
		if plan == TBTactics.RAID: return [CC.unit(TBTactics.RAID_MP, "u_move"), TBIns.dim()]
		return [TBI18n.T("way_win"), TBTokens.c("pos")] if bool(info.get("win", false)) else [TBI18n.T("way_fail"), TBTokens.c("neg")]
	func _cost() -> String:
		if disabled or bool(info.get("unknown", false)): return ""
		return TBI18n.T("way_line", {"a": TBKit.fmt(float(info.get("lost", 0))), "d": TBKit.fmt(float(int(info.get("enemy_lost", 0)) + int(info.get("caught", 0))))})
	func _draw() -> void:
		var ci := get_canvas_item(); var w: float = size.x; var h: float = size.y; var hc: bool = TBTokens.is_hc(); var hot: bool = is_hovered() and not disabled
		if hc:
			TBBz.poly(ci, TBBz.scoop(0, 0, w, h, 6.0), TBTokens.c("paper_2") if on else TBTokens.c("paper_1")); TBBz.outline(ci, TBBz.scoop(0, 0, w, h, 6.0, 1.0), TBTokens.c("ink_0") if on else TBTokens.c("ink_2"), 3.0 if on else 1.0)
		else:
			TBForge.plate(ci, Rect2(0, 0, w, h), "card")
			if on or hot: TBForge.plate(ci, Rect2(0, 0, w, h), "card_on", TBTokens.with_a(Color.WHITE, 1.0 if on else 0.5))
		if has_focus() and TBFrame.kbd_nav: TBBz.draw_notch_focus(ci, w, h)
		var ink: Color = TBIns.ink() if not disabled else TBTokens.P_OFF if not hc else TBTokens.c("ink_2")
		var z1: float = TBKit.fsf(15.0); var z2: float = TBKit.fsf(13.0); var cost := _cost(); var v := _verdict()
		var sz: float = minf(26.0, h - 18.0); var x0: float = 12.0
		if w >= 168.0:                                                          # a narrow plate keeps its words and lets the sign go
			TBGlyph.draw_ic(self, WAY_SIGN[plan], Vector2(x0 + sz * 0.5, h * 0.5), sz, TBTokens.with_a(TBIns.gold(), 0.4 if disabled else 1.0), 1.5); x0 += sz + 10.0
		var y1: float = h * 0.5 - z2 * 0.5 - 1.5 if cost != "" else h * 0.5; var y2: float = h * 0.5 + z1 * 0.5 + 2.0
		var vw: float = TBBz.tw(TBIns.fb(), String(v[0]), z2) if not disabled else 0.0
		TBIns.say(ci, TBKit.titling(700), x0, y1, _title(), z1, ink, 0.0, w - x0 - 16.0 - vw)
		if not disabled: TBIns.say(ci, TBIns.fb(), w - 12.0, y1, String(v[0]), z2, v[1], 1.0)
		if cost != "": TBIns.say(ci, TBIns.fr(), x0, y2, cost, z2, TBIns.dim(), 0.0, w - x0 - 12.0)

## what makes your side stronger or weaker than the bare count of men: name and figure, the weightiest first; what does not fit in the line is in its tooltip
class Why extends Control:
	var items: Array = []                                                       # [[key, percent]]; "trapped" has no figure
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS; size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = ceilf(TBKit.fsf(13.5)) + 6.0
	func show_why(info: Dictionary) -> void:
		items = (info.get("why", []) as Array).duplicate()
		items.sort_custom(func(a: Array, b: Array) -> bool: return absi(int(a[1])) > absi(int(b[1])))
		if bool(info.get("trapped", false)): items.push_front(["trapped", 0])
		var tip := PackedStringArray()
		for it in items: tip.append("%s%s: %s" % [TBI18n.T("why_" + String(it[0])), "" if int(it[1]) == 0 else " " + _fig(int(it[1])), TBI18n.T("why_%s_d" % String(it[0]))])
		tooltip_text = "\n".join(tip); TBKit.a11y(self, ", ".join(tip), "img"); visible = not items.is_empty(); queue_redraw()
	static func _fig(v: int) -> String: return ("+%d%%" % v) if v > 0 else "−%d%%" % -v
	func _draw() -> void:
		var ci := get_canvas_item(); var z: float = TBKit.fsf(13.5); var x := 4.0; var cy: float = size.y * 0.5; var gap := 22.0
		var wide: Array = []; var sum := 0.0
		for it in items:
			var nm: String = TBI18n.T("why_" + String(it[0])); var fg: String = "" if int(it[1]) == 0 else _fig(int(it[1]))
			var wd: float = TBBz.tw(TBIns.fr(), nm, z) + (TBBz.tw(TBIns.fb(), fg, z) + 6.0 if fg != "" else 0.0)
			if sum + wd > size.x - 8.0: break
			wide.append([nm, fg, wd, int(it[1])]); sum += wd + gap
		x = maxf(4.0, (size.x - (sum - gap)) * 0.5)
		for it in wide:
			if String(it[1]) == "": TBIns.say(ci, TBIns.fb(), x, cy, String(it[0]), z, TBIns.gold())
			else:
				TBIns.say(ci, TBIns.fr(), x, cy, String(it[0]), z, TBIns.dim())
				TBIns.say(ci, TBIns.fb(), x + float(it[2]), cy, String(it[1]), z, TBTokens.c("pos") if int(it[3]) > 0 else TBTokens.c("neg"), 1.0)
			x += float(it[2]) + gap

var picker: TBTroopPicker                  # how many men go; built once per army, only moved afterwards so a drag is never interrupted
var _cap: TBBz.TLabel
var _name: TBBz.TLabel
var _line: Label
var _ok: Button
var _cancel: Button
var _slot: HBoxContainer
var _is_attack := true
var _ways: HBoxContainer                   # the three ways to attack (hidden for a move and where nobody stands)
var _why: Why

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 30
	add_theme_stylebox_override("panel", TBBz.plate_box(8.0, true))
	var pad := MarginContainer.new()
	for side in ["left", "right"]: pad.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]: pad.add_theme_constant_override("margin_" + side, 10)
	add_child(pad)
	var all := VBoxContainer.new(); all.add_theme_constant_override("separation", 7); pad.add_child(all)
	_ways = HBoxContainer.new(); _ways.add_theme_constant_override("separation", 8); _ways.visible = false; all.add_child(_ways)
	for pl in TBTactics.PLANS.size():
		var wb := Way.new(pl); wb.pressed.connect(func(): way_picked.emit(pl)); _ways.add_child(wb)
	_why = Why.new(); _why.visible = false; all.add_child(_why)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); row.alignment = BoxContainer.ALIGNMENT_CENTER; all.add_child(row)
	var left := VBoxContainer.new(); left.add_theme_constant_override("separation", 1); left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.custom_minimum_size.x = 150.0 * maxf(1.0, TBKit.text_scale * 0.8)
	_cap = K.caps("", 10) as TBBz.TLabel; _cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; left.add_child(_cap)
	_name = K.title("", 14, TBTokens.c("ink_0"), 0.12, 14.0 * 1.1) as TBBz.TLabel; _name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; left.add_child(_name)
	_line = K.label("", 12.5, K.DIM); _line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; left.add_child(_line)
	row.add_child(left)
	_slot = HBoxContainer.new(); _slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(_slot)
	_ok = TBRecruitCard.plate("attack", TBBz.V.DNG, func(): confirmed.emit())
	_cancel = TBRecruitCard.plate("close", TBBz.V.SEC, func(): cancelled.emit())
	for b in [_ok, _cancel]: (b as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_ok); row.add_child(_cancel)

## kind: "attack" | anything else (a plain move); info: TBGame.combat_preview (empty for a move)
func setup(place: String, kind: String, info: Dictionary, moves: int, send: int, ways: Array = [], way: int = 0) -> void:
	_is_attack = kind == "attack"
	_ways.visible = not ways.is_empty(); _why.visible = _ways.visible
	for w in ways: (_ways.get_child(int(w["plan"])) as Way).show_way(w, int(w["plan"]) == way)
	if _ways.visible: _why.show_why(info)
	var raid: bool = _is_attack and way == TBTactics.RAID
	_name.text = place; _name.refit()
	var cap: String = T.call("pv_cap_attack") if _is_attack else T.call("pv_cap_move")
	var col: Color = TBTokens.BZ_BAD if _is_attack else TBTokens.c("brass")
	var line := ""
	var tip := ""
	if _is_attack and bool(info.get("unknown", false)):
		cap += " · ?"
		line = T.call("pv_moves") + " " + str(moves)
		tip = T.call("pv_unknown_line")
	elif raid:                                                                # no odds: a raid takes nothing and comes home
		cap = T.call("way_raid"); col = TBTokens.c("brass"); line = T.call("pv_move_line", {"m": moves}); tip = T.call("way_raid_d")
	elif _is_attack:
		var share := clampf(float(info["atk"]) / maxf(0.01, float(info["atk"]) + float(info["dfn"])), 0.0, 1.0)
		col = TBTokens.BZ_GOOD if share > 0.6 else (TBTokens.c("warn") if share > 0.45 else TBTokens.BZ_BAD)
		cap += " · %d%%" % int(roundf(share * 100.0))
		var win := bool(info["win"])
		line = T.call("cc_victory", {"k": int(info.get("hold", 0)), "l": int(info.get("lost", 0))}) if win else T.call("cc_defeat", {"a": int(info["lost"])})
		tip = line
		if _ways.visible: line = T.call("pv_move_line", {"m": moves})                                    # the plates above say how it would end
		if info.has("range"):
			var rg: Dictionary = info["range"]
			tip += "\n" + T.call("pv_range", {"b": int((rg["best"] as Dictionary)["a_left"]), "w": int((rg["worst"] as Dictionary)["a_left"])})
	else:
		line = T.call("pv_move_line", {"m": moves})
	_cap.text = cap; _cap.refit(); _cap.add_theme_color_override("font_color", col)
	_line.text = line
	tooltip_text = tip
	var v: int = TBBz.V.DNG if _is_attack else TBBz.V.PRI
	var okb := _ok as TBBz.Btn
	okb.variant = v; okb.glyph = "attack" if _is_attack else "move"
	okb.queue_redraw()
	var verb: String = (T.call("way_raid") if raid else T.call("pv_attack")) if _is_attack else T.call("move")
	_ok.tooltip_text = verb; TBKit.a11y(_ok, verb, "button")
	_cancel.tooltip_text = T.call("pv_cancel"); TBKit.a11y(_cancel, T.call("pv_cancel"), "button")
	reset_size()

## the troop picker: `max_n` men can go, `value` of them do. A new range rebuilds it, the same range only moves it.
func sync_picker(max_n: int, value: int) -> void:
	if max_n <= 1:
		if picker != null and is_instance_valid(picker): picker.queue_free()
		picker = null
		return
	if picker == null or not is_instance_valid(picker) or picker.hi != max_n:
		if picker != null and is_instance_valid(picker): picker.queue_free()
		picker = TBTroopPicker.new(); picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slot.add_child(picker)
		picker.setup(1, max_n, value, T.call("send_share"), false, true)
		picker.changed.connect(func(n: int): amount_picked.emit(n))
	elif picker.value != value:
		picker.set_value(value)

## docked at the bottom of the map, centred, above the lens bar
func dock(host: Control) -> void:
	custom_minimum_size.x = clampf(host.size.x - 48.0, 520.0, 920.0 if TBKit.text_scale < 1.4 else 1240.0)
	reset_size()
	position = Vector2(floorf((host.size.x - size.x) * 0.5), floorf(host.size.y - size.y - 84.0))
