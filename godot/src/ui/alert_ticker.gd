## Alert ticker (zone C of design/ux/hud.md): a priority-sorted stack of notices for what needs an answer. Notices are state-based:
## the HUD re-feeds the current entries (TBAdvisor.ticker) after every change; a notice whose condition cleared shows a tick
## for 600 ms and collapses. Look: a despatch (TBBz.despatch): an enamel end piece in the colour of the matter with its emblem, or the flag of the country it is about,
## a headline, and under it one line that says what can be done. Messages about orders and the turn report are the same slip.
## Tap a notice = look at its cause; offers answer inline.
class_name TBAlertTicker
extends Control

const K = preload("res://src/ui/ui_kit.gd")
const P = preload("res://src/ui/hud_parts.gd")
const BZ = preload("res://src/ui/bezel.gd")

signal activated(entry: Dictionary)         ## notice tapped: entry.cls / .p / .n / .uid say where to look
signal answered(uid: int, choice: int)      ## inline Accept (0) / Decline (1) on an offer notice
signal overflow_pressed                     ## the "+n" pill: open the full list
signal report_pressed                       ## the turn-report notice: open the Annals
signal layout_changed                       ## stack height changed (keep-outs)
signal answer_dismissed(key: String)        ## a court's answer was tapped away (it stays until then)
signal tip_requested(anchor: Control, pair: Array)
signal tip_hidden

var gap: float = 14.0                       ## space between notices (the demo: 14, phone 10)
var compact: bool = false                   ## phone landscape: 34 high, medallion 38, text 13
var max_rows: int = 4
var row_w: float = 280.0
var inline_pill: bool = false               ## 1-row layouts: the "+n" pill sits beside the row instead of under it
var rows: Dictionary = {}                   ## key -> AlertRow
var order: Array = []                       ## display order of row keys (live and lingering)
var overflow: int = 0
var dismissed: Dictionary = {}
var _turn: int = -1
var _pill: Pill
var info: InfoRow
var _info_gen: int = 0
var _entries: Array = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func row_h() -> float: return 34.0 if compact else 40.0

# ---------------------------------------------------------------- look of an entry
## the emblem of an entry (what it is about)
const ICONS := {"bankrupt": "treasury", "low_treasury": "treasury", "capital_lost": "crown", "coalition": "nations", "war_declared": "wars", "threat": "host", "occupied": "flag", "unrest": "warning", "attrition": "supply",
	"truce_end": "clock", "nap_end": "pact", "access_end": "move", "ally": "envoys", "nap": "pact", "marry": "heart", "peace": "peace", "trade": "trade", "ultimatum": "terms", "call": "wars", "cede": "terms", "vassal": "crown", "spy": "spy"}
static func icon_of(e: Dictionary) -> String:
	if String(e["cls"]) == "event": return "decrees"
	return String(ICONS.get(String(e["id"]), "envoys" if String(e["cls"]) in ["offer", "answer"] else "warning"))
## the enamel it is set in: red for what hurts, green for a yes, otherwise the domain of the matter
static func tone_of(e: Dictionary) -> String:
	match String(e["cls"]):
		"answer": return "people" if bool(e["ok"]) else "war"
		"war", "revolt": return "war"
		"event": return "state"
		"offer": return "war" if bool(e.get("ult", false)) or String(e["id"]) == "call" else "gold"
	return "ink"

# ---------------------------------------------------------------- rows
## what every slip has in common: the plate with its end piece, the emblem or flag, a headline of one or two lines, one line under it
class Slip extends P.Hit:
	var text: String = ""
	var detail: String = ""              # dropped when the headline needs both lines
	var tone: String = "ink"            # what it is about (TBTokens.ENAMEL): war = harm, gold = yours to answer, ink = news
	var icon: String = "info"
	var tex: Texture2D = null            # a flag in the end piece; the emblem becomes a small badge on it
	var badge: String = ""
	var badge_tone: String = "ink"
	var lines: int = 1
	var ap: float = 1.0                  # appear 0..1
	var pop: float = 1.0                 # the emblem's size while it arrives
	var life: float = -1.0               # 1 -> 0: how long it stays (a line that runs out along its lower edge); < 0 = none
	var compact: bool = false
	var arrow: bool = false              # leads somewhere: a chevron comes with the pointer
	var squeeze: bool = false            # the headline stays on one line and is set a little smaller when it must (its second line matters too)
	func cap_w() -> float: return 42.0 if compact else 52.0
	func fz() -> int: return P.fu(13.5 if compact else 15.5)
	func dz() -> int: return P.fu(12.0 if compact else 13.0)
	func font() -> Font: return P.fal(700)
	func dfont() -> Font: return P.fal(400)
	func slip_h() -> float: return TBAlertTicker.uniform_h(font(), fz(), 40.0 if compact else 50.0)          # every notice is the same shape whatever it says
	func text_x() -> float: return cap_w() + (10.0 if compact else 13.0)
	func fit_lines(avail: float) -> void:
		var n: int = 1 if squeeze or P.tw(font(), text, fz()) <= avail else 2
		if n != lines: lines = n; queue_redraw()
	## the light runs over it once, the emblem settles into its enamel
	func arrive() -> void:
		TBLife.flash(self, "shine", 0.7, TBFx.FULL)
		if TBFx.on(TBFx.LIGHT): pop = 0.6; create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_method(func(v: float): pop = v; queue_redraw(), 0.6, 1.0, 0.42)
	func paint(r: Rect2, right: float, muted: bool = false) -> void:
		var ci := get_canvas_item(); var ht: float = heat(); var h: float = r.size.y
		var hc: bool = TBTokens.is_hc()
		var en: Array = TBTokens.enamel(tone)
		TBBz.despatch(ci, r, en, cap_w(), ht, TBLife.value(self, "shine"))
		var c := r.position + Vector2(cap_w() * 0.5, h * 0.5)
		var ivory: Color = TBTokens.BZ_IVORY if not hc else TBTokens.c("cream")
		var z: float = (26.0 if compact else 32.0) * pop
		if tex != null:
			TBFlags.draw_flag_medal(self, tex, c, (32.0 if compact else 40.0) * pop)
			if badge != "":
				var b := c + Vector2(13.0, 13.0) * (0.85 if compact else 1.0); var bd: float = 17.0 if compact else 19.0
				if hc: TBBz.bar_disc(ci, b, bd)
				else: TBBz.medallion(ci, b, bd, TBTokens.enamel(badge_tone))
				if not TBEmblem.draw(self, badge, b, bd * 0.68, ivory, true): TBBzIcons.draw(self, badge, b, bd * 0.6, ivory, 2.0)
		else:
			if not TBEmblem.draw(self, icon, c, z, ivory, true): TBBzIcons.draw(self, icon, c, z * 0.8, ivory, 1.8)
		var f: Font = font(); var fz_: int = fz(); var x: float = r.position.x + text_x(); var w: float = r.end.x - x - right
		var col: Color = TBTokens.c("cream") if not muted else TBTokens.c("smoke")
		var dcol: Color = TBTokens.BZ_DIM if not hc else TBTokens.c("smoke")
		if squeeze:
			while fz_ > 13 and P.tw(f, text, fz_) > w: fz_ -= 1
		if lines <= 1:
			var hh: float = f.get_height(fz_); var df: Font = dfont(); var dz_: int = dz()
			var tot: float = hh + (df.get_height(dz_) - 1.0 if detail != "" else 0.0)
			var y: float = r.position.y + (h - tot) * 0.5
			draw_string(f, Vector2(x, y + f.get_ascent(fz_)), TBHudParts.fit(f, text, fz_, w), HORIZONTAL_ALIGNMENT_LEFT, -1, fz_, col)
			if detail != "": draw_string(df, Vector2(x, y + hh - 1.0 + df.get_ascent(dz_)), TBHudParts.fit(df, detail, dz_, w), HORIZONTAL_ALIGNMENT_LEFT, -1, dz_, dcol)
		else:
			draw_multiline_string(f, Vector2(x, r.position.y + (h - 2.0 * f.get_height(fz_)) * 0.5 + f.get_ascent(fz_)), TBAlertTicker.two_lines(f, fz_, text, w), HORIZONTAL_ALIGNMENT_LEFT, w, fz_, 2, col, TextServer.BREAK_WORD_BOUND)
		if life > 0.0:
			var x0: float = r.position.x + cap_w() + 2.0
			draw_rect(Rect2(x0, r.end.y - 3.5, (r.end.x - 9.0 - x0) * life, 2.0), TBTokens.with_a(en[2], 0.75) if not hc else TBTokens.c("cream"))
		if has_focus() and TBFrame.kbd_nav: TBHudParts.focus_box(self, r.grow(3.0))
	func paint_close(r: Rect2) -> void:
		var ht: float = heat(); var c := Vector2(r.end.x - 19.0, r.position.y + r.size.y * 0.5)
		var col: Color = TBTokens.BZ_DIM2 if not TBTokens.is_hc() else TBTokens.c("smoke")
		if not TBTokens.is_hc() and ht > 0.0: TBBz.round_btn(get_canvas_item(), c, 20.0, TBTokens.with_a(TBTokens.c("brass"), 0.8 * ht), ht)
		TBBzIcons.draw(self, "close", c, 9.0, col.lerp(TBTokens.c("cream"), ht), 1.6)

class AlertRow extends Slip:
	signal answered(uid: int, choice: int)
	signal dismiss_pressed
	var entry: Dictionary = {}
	var done: bool = false
	var collapse: float = 1.0            # 1 -> 0 when cleared
	var flash: float = 0.0
	var expanded: bool = false
	var cycle: int = 0
	var dismissible: bool = true
	var drawer: bool = false
	var _buttons: HBoxContainer
	var _w: float = 0.0
	func base_h() -> float: return slip_h()
	func inline() -> bool: return bool(entry.get("inline", false))
	func btn_d() -> float: return 28.0 if compact else 34.0
	func text_right() -> float:
		if inline(): return 12.0 + 2.0 * btn_d() + 6.0 + 10.0                          # room for the cross and the tick
		return 10.0 + (0.0 if drawer else 26.0)             # the x slot is always there; it is drawn only when the notice can be dismissed
	func set_width(w: float) -> void:
		if inline(): w = maxf(w, 364.0 if compact else 440.0)                              # a call to arms has two round buttons: it takes the room they need
		_w = w
		fit_lines(maxf(40.0, w - text_x() - text_right()))
	## the width this row takes in the stack
	func natural_w() -> float: return _w
	func full_h() -> float: return base_h() + ((P.touch() if compact else 32.0) + 8.0 if expanded else 0.0)
	func set_entry(e: Dictionary, t: String) -> void:
		squeeze = bool(e.get("inline", false))
		entry = e; text = t; detail = String(e.get("sub", e.get("detail", "")))
		tone = TBAlertTicker.tone_of(e); icon = TBAlertTicker.icon_of(e)
		tex = e.get("tex") as Texture2D
		badge = icon; badge_tone = tone
		if String(e["cls"]) == "answer": badge = "check" if bool(e["ok"]) else "close"
		if _w > 0.0: set_width(_w)
		dismissible = (int(e["uid"]) < 0 and String(e["cls"]) != "offer" and String(e["cls"]) != "event") or bool(e.get("soft", false)) or bool(e.get("news", false))
		set_a11y(t + (". " + detail if detail != "" else ""))
		queue_redraw()
	func build_buttons(on_answer: Callable) -> void:
		if _buttons != null: return
		_buttons = HBoxContainer.new(); _buttons.add_theme_constant_override("separation", 8)
		_buttons.position = Vector2(cap_w() + 4.0, base_h() + 5.0)
		var ult: bool = bool(entry["ult"])
		var yes: Button = TBHudParts.btn(TBI18n.T("mp_yield") if ult else TBI18n.T("mp_accept"), "primary", func(): on_answer.call(int(entry["uid"]), 0), true, 14)
		var no: Button = TBHudParts.btn(TBI18n.T("mp_defy") if ult else TBI18n.T("mp_decline"), "secondary", func(): on_answer.call(int(entry["uid"]), 1), true, 14)
		var bh: float = TBHudParts.touch() if compact else 32.0
		yes.custom_minimum_size = Vector2(96, bh); no.custom_minimum_size = Vector2(96, bh)
		_buttons.add_child(yes); _buttons.add_child(no)
		add_child(_buttons)
	func clear_flash() -> void:
		flash = 0.0; queue_redraw()
	func set_expanded(on: bool) -> void:
		expanded = on
		if _buttons != null: _buttons.visible = on
	func _has_point(p: Vector2) -> bool:
		return Rect2(0.0, 0.0, size.x, base_h()).has_point(p) or (expanded and Rect2(Vector2.ZERO, size).has_point(p))
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (e as InputEventMouseButton).pressed and dismissible and not drawer:
			var pos: Vector2 = (e as InputEventMouseButton).position
			if pos.x > size.x - 34.0 and pos.y < base_h() and down:
				down = false; TBLife.press(self, false); queue_redraw(); dismiss_pressed.emit(); accept_event(); return
		if inline() and e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not (e as InputEventMouseButton).pressed:
			var q: Vector2 = (e as InputEventMouseButton).position
			var d: float = btn_d(); var cy: float = base_h() * 0.5
			var yes_c := Vector2(size.x - 10.0 - d * 0.5, cy); var no_c := Vector2(yes_c.x - d - 6.0, cy)
			var pad: float = maxf(0.0, (TBHudParts.touch() - d) * 0.5)
			if q.distance_to(yes_c) <= d * 0.5 + pad: down = false; TBLife.press(self, false); queue_redraw(); answered.emit(int(entry["uid"]), 0); accept_event(); return
			if q.distance_to(no_c) <= d * 0.5 + pad: down = false; TBLife.press(self, false); queue_redraw(); answered.emit(int(entry["uid"]), 1); accept_event(); return
		super(e)

	func _draw() -> void:
		var bh: float = base_h()
		var pr := Rect2(0.0, 0.0, size.x, bh)
		if done:                                                                           # settled: green enamel and a tick, then it folds away
			var keep := [tone, icon, tex, detail]
			tone = "ink"; icon = "check"; tex = null; detail = ""
			paint(pr, text_right(), true)
			tone = keep[0]; icon = keep[1]; tex = keep[2]; detail = keep[3]
		else: paint(pr, text_right())
		if inline() and not done:
			var ci := get_canvas_item(); var hc: bool = TBTokens.is_hc()
			var d: float = btn_d(); var cy: float = bh * 0.5
			var yes_c := Vector2(size.x - 10.0 - d * 0.5, cy); var no_c := Vector2(yes_c.x - d - 6.0, cy)
			for b in [[no_c, "ink", "close", 0.40], [yes_c, "gold", "check", 0.56]]:
				if hc: TBBz.bar_disc(ci, b[0], d - 4.0)
				else: TBBz.medallion(ci, b[0], d - 2.0, TBTokens.enamel(b[1]), 0.5 * heat())
				if not TBEmblem.draw(self, b[2], b[0], d * float(b[3]), (TBTokens.P_NIGHT if b[1] == "gold" else TBTokens.P_BONE) if not hc else TBTokens.c("cream"), true): TBBzIcons.draw(self, b[2], b[0], d * float(b[3]), (TBTokens.P_NIGHT if b[1] == "gold" else TBTokens.P_BONE) if not hc else TBTokens.c("cream"), 2.0)
		elif dismissible and not drawer and not done: paint_close(pr)
		elif not dismissible and not drawer and not done: TBBzIcons.draw(self, "chevrons", Vector2(size.x - 18.0 + 2.0 * heat(), bh * 0.5), 12.0, TBTokens.c("brass").lerp(TBTokens.BZ_HI, heat()) if not TBTokens.is_hc() else TBTokens.c("cream"), 1.8)
		if flash > 0.0:
			var line: PackedVector2Array = TBBz.scoop(0, 0, size.x, bh, 8.0, -1.5)
			line.append(line[0])
			draw_polyline(line, TBHudParts.al(TBHudParts.tk("brass_lt"), flash), 2.0, true)

## how many more there are: a small slip under the stack that opens the full list
class Pill extends P.Hit:
	var count: int = 0
	func _nf() -> Font: return P.fal(700)
	func desired_w() -> float: return ceilf(TBHudParts.tw(_nf(), _t(), TBHudParts.fu(14.0)) + 14.0 + 26.0)
	func _t() -> String: return "%s: %d" % [TBI18n.T("tk_more"), count]
	func _draw() -> void:
		var ht: float = heat()
		var r := Rect2(0, 3, size.x, size.y - 6)
		if TBTokens.is_hc(): TBBz.bar_plate(get_canvas_item(), r, 6.0)
		else: TBBz.draw_plate(get_canvas_item(), r, 6.0, true, TBTokens.with_a(TBTokens.c("brass"), 0.7).lerp(TBTokens.BZ_HI, ht))
		var cy: float = size.y * 0.5; var fsz: int = TBHudParts.fu(14.0)
		var x: float = 13.0 + TBHudParts.txt(self, _nf(), Vector2(13.0, TBHudParts.base(_nf(), fsz, cy)), _t(), fsz, TBTokens.c("cream"))
		TBHudParts.tri(self, Vector2(x + 11.0, cy + ht), 8.0, TBTokens.c("brass_lt"), false)
		if has_focus() and TBFrame.kbd_nav: TBHudParts.focus_ring(self, Rect2(Vector2.ZERO, size))

## a message about an order just given, or the turn report: the same slip, with a line along its lower edge that runs out as its time does
class InfoRow extends Slip:
	var kind: String = "info"            # info | warn | report
	var closable: bool = true
	var _w: float = 0.0
	func set_msg(t: String, k: String, d: String = "", ic: String = "") -> void:
		text = t; kind = k; detail = d
		icon = ic if ic != "" else ("warning" if k == "warn" else ("annals" if k == "report" else "check"))
		tone = "war" if k == "warn" else "ink"
		set_a11y(t + (". " + d if d != "" else "")); queue_redraw()
	## height for a max row width (also decides the line count)
	func measure(w: float) -> float:
		_w = w
		fit_lines(w - text_x() - 10.0 - (26.0 if closable else 0.0))
		return slip_h()
	func natural_w() -> float: return _w
	## as wide as its own text wants (a slip that stands by itself)
	func own_w(most: float) -> float: return minf(most, text_x() + P.tw(font(), text, fz()) + 24.0 + (26.0 if closable else 0.0))
	func _has_point(p: Vector2) -> bool: return Rect2(Vector2.ZERO, size).has_point(p)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		paint(r, 10.0 + (26.0 if closable else 0.0))
		if closable: paint_close(r)

## the one height of every notice: two lines of text and their padding (a one line notice sits in the middle of the same plate)
static func uniform_h(f: Font, z: int, plate: float) -> float:
	return ceilf(maxf(plate, 2.0 * f.get_height(z) + 12.0))

## the text cut to what fits two lines of width w, ending in an ellipsis when words had to go (the plate shows two lines at most)
static func two_lines(f: Font, z: int, text: String, w: float) -> String:
	var lim: float = 2.0 * f.get_multiline_string_size("Ag", HORIZONTAL_ALIGNMENT_LEFT, -1, z).y + 1.0          # two lines as the font itself measures them
	if f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, z, -1, TextServer.BREAK_WORD_BOUND).y <= lim: return text
	var words: PackedStringArray = text.split(" ")
	while words.size() > 1:
		words.remove_at(words.size() - 1)
		var t: String = " ".join(words) + "…"
		if f.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, w, z, -1, TextServer.BREAK_WORD_BOUND).y <= lim: return t
	return text

# ---------------------------------------------------------------- feeding
## entries: TBAdvisor.ticker() output, each with "text" (one line) added by the caller; turn clears "dismissed for this turn"
func update(entries: Array, turn: int) -> void:
	var new_turn: bool = turn != _turn
	if new_turn:
		dismissed.clear(); _turn = turn
	_entries = entries
	var live: Array = []
	var seen: Dictionary = {}
	for e in entries:
		if dismissed.has(String(e["key"])): continue
		live.append(e); seen[String(e["key"])] = true
	for k in rows.keys():
		var rw: AlertRow = rows[k]
		if not seen.has(k) and not rw.done: _resolve(String(k))
	var new_order: Array = []
	for e in live:
		var k: String = String(e["key"])
		if rows.has(k):
			var rw2: AlertRow = rows[k]
			rw2.set_entry(e, String(e["text"]))
			if rw2.done: rw2.done = false
			if new_turn: _expire_later(e)                  # a notice that is still true in the new turn shows again, and goes again after its 7 seconds
		else:
			_add(e)
			_expire_later(e)
		new_order.append(k)
	for k in order:                                    # lingering (ticked) rows keep their slot until they collapse
		if rows.has(k) and rows[k].done and not new_order.has(k): new_order.insert(mini(order.find(k), new_order.size()), k)
	order = new_order
	_layout()

const FADE_AFTER := 7.0                       ## a situation notice (war, revolt, supply) leaves the stack after 7 seconds; it stays in the advisor and the alert chip

## situation notices go away on their own; offers, events and the courts' answers wait for the player
func _expire_later(e: Dictionary) -> void:
	if String(e["cls"]) in ["offer", "event", "answer"] or not is_inside_tree(): return
	var key: String = String(e["key"])
	var turn: int = _turn
	get_tree().create_timer(FADE_AFTER).timeout.connect(func():
		if turn != _turn or not rows.has(key): return
		dismissed[key] = _turn
		update(_entries, _turn))

func _add(e: Dictionary) -> void:
	var rw := AlertRow.new()
	rw.compact = compact
	rw.set_entry(e, String(e["text"]))
	rw.pressed.connect(_on_row.bind(rw))
	rw.answered.connect(func(uid: int, c: int): answered.emit(uid, c))
	rw.dismiss_pressed.connect(_on_dismiss.bind(rw))
	rw.tip_on.connect(func(): tip_requested.emit(rw, rw.entry.get("tip", [])))
	rw.tip_off.connect(func(): tip_hidden.emit())
	if String(e["cls"]) == "offer" and not bool(e.get("soft", false)) and not bool(e.get("inline", false)):
		rw.build_buttons(func(uid: int, c: int): answered.emit(uid, c))
		rw._buttons.visible = false
	rows[String(e["key"])] = rw
	add_child(rw)
	rw.arrive()
	if not P.reduced_motion():
		rw.ap = 0.0
		var tw := rw.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float): rw.ap = v; _layout(), 0.0, 1.0, 0.3)          # .slide-in: .3 s from 24 to the right

func _resolve(k: String) -> void:
	if not rows.has(k): return
	var rw: AlertRow = rows[k]
	rw.done = true; rw.set_expanded(false); rw.queue_redraw()
	if P.reduced_motion():
		_drop(k); return
	var tw := rw.create_tween()
	tw.tween_interval(0.6)
	tw.tween_method(func(v: float): rw.collapse = v; _layout(), 1.0, 0.0, 0.4)
	tw.tween_callback(_drop.bind(k))

func _drop(k: String) -> void:
	if not rows.has(k): return
	var rw: AlertRow = rows[k]
	if not rw.done: return                           # condition came back while the tick was showing
	rows.erase(k); order.erase(k)
	rw.queue_free()
	_layout()

func _on_row(rw: AlertRow) -> void:
	var e: Dictionary = rw.entry
	if String(e["cls"]) == "answer":                 # an answer is read, then gone (the demo: a tap removes the note)
		_on_dismiss(rw); return
	if String(e["cls"]) == "offer" and bool(e.get("soft", false)):       # a quiet notice: a tap accepts it
		answered.emit(int(e["uid"]), 0); return
	if String(e["cls"]) == "offer" and bool(e.get("inline", false)): return
	if String(e["cls"]) == "offer":
		rw.set_expanded(not rw.expanded)
		_layout()
		if not rw.expanded: return
		return
	var out: Dictionary = e.duplicate()
	var ps: Array = e["ps"]
	if ps.size() > 1:                                # a merged notice cycles through its provinces
		rw.cycle = (rw.cycle + 1) % ps.size()
		out["p"] = int(ps[rw.cycle])
	activated.emit(out)

func _on_dismiss(rw: AlertRow) -> void:
	if String(rw.entry["cls"]) == "offer" and bool(rw.entry.get("soft", false)): answered.emit(int(rw.entry["uid"]), 1); return          # the cross on a quiet notice declines it
	if bool(rw.entry.get("news", false)): answered.emit(int(rw.entry["uid"]), 0); return                                                     # read and put away
	if String(rw.entry["cls"]) == "answer": answer_dismissed.emit(String(rw.entry["key"]))
	dismissed[String(rw.entry["key"])] = _turn
	update(_entries, _turn)


## one attention pulse on the notices of a class ("offer", "event"); static ring when motion is reduced
func pulse(cls: String) -> void:
	for k in rows:
		var rw: AlertRow = rows[k]
		if String(rw.entry["cls"]) != cls: continue
		if TBHudParts.reduced_motion():
			rw.flash = 1.0; rw.queue_redraw()
			get_tree().create_timer(0.8).timeout.connect(rw.clear_flash)
		else:
			var tw := rw.create_tween()
			tw.tween_method(func(v: float): rw.flash = v; rw.queue_redraw(), 0.0, 1.0, 0.25)
			tw.tween_method(func(v: float): rw.flash = v; rw.queue_redraw(), 1.0, 0.0, 0.45)

# ---------------------------------------------------------------- the info row (toast / turn report)
func show_info(text: String, kind: String, seconds: float, detail: String = "", icon: String = "") -> void:
	var fx: bool = TBFx.on(TBFx.LIGHT)
	if info != null and fx: _ghost_info()                        # the old toast leaves while the new one slides in (B8)
	if info == null:
		info = InfoRow.new()
		info.compact = compact
		info.pressed.connect(func():
			var was: String = info.kind
			hide_info()
			if was == "report": report_pressed.emit())
		add_child(info)
	info.set_msg(text, kind, detail, icon)
	info.arrive()
	_info_gen += 1
	var gen: int = _info_gen
	info.ap = 1.0
	if fx:                                                       # the same entrance as a notice: .3 s from 24 to the right, fading in
		info.ap = 0.0; info.modulate.a = 0.0
		var row: InfoRow = info
		var tw := row.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_parallel(true)
		tw.tween_method(func(v: float): row.ap = v; _layout(), 0.0, 1.0, 0.3)
		tw.tween_property(row, "modulate:a", 1.0, 0.2).set_delay(0.08)
	elif not P.reduced_motion():
		info.modulate.a = 0.0
		create_tween().tween_property(info, "modulate:a", 1.0, 0.3)
	else:
		info.modulate.a = 1.0
	info.queue_redraw()
	_layout()
	info.life = -1.0
	if TBFx.on(TBFx.FULL):
		var me: InfoRow = info
		me.create_tween().tween_method(func(v: float): if gen == _info_gen: me.life = v; me.queue_redraw(), 1.0, 0.0, seconds)
	get_tree().create_timer(seconds).timeout.connect(func(): if gen == _info_gen: hide_info())

func hide_info() -> void:
	if info == null: return
	_info_gen += 1
	if TBFx.on(TBFx.LIGHT): _ghost_info()
	else: info.queue_free()
	info = null
	_layout()

## the toast row stops belonging to the stack and fades out where it stands (6 px to the right, 0.1 s: gone before the next one is readable, so two never stand on each other)
func _ghost_info() -> void:
	var row: InfoRow = info
	info = null
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.focus_mode = Control.FOCUS_NONE
	var tw := row.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_parallel(true)
	tw.tween_property(row, "modulate:a", 0.0, 0.1)
	tw.tween_property(row, "position:x", row.position.x + 6.0, 0.1)
	tw.chain().tween_callback(row.queue_free)

# ---------------------------------------------------------------- layout
## stack bounds in ticker-local coordinates (top-left origin); notices are right-aligned in the row width (the demo: flex-end)
func _layout() -> void:
	order = order.filter(func(k): return rows.has(k))              # a key whose row is gone (dropped while a timer was pending) has no place
	var rh: float = row_h()
	var y: float = 0.0
	var shown: int = 0
	var live_total: int = 0
	for k in order:
		if not rows[k].done: live_total += 1
	var pill_x: float = 0.0
	var pill_y: float = 0.0
	for k in order:
		var rw: AlertRow = rows[k]
		rw.compact = compact
		var fw: float = row_w if not (inline_pill and live_total > max_rows) else row_w - 60.0
		rw.set_width(fw)
		var fh: float = rw.full_h()
		if not rw.done and shown >= max_rows:
			rw.visible = false; continue
		rw.visible = true
		if not rw.done: shown += 1
		var h: float = fh * rw.collapse
		var nw: float = rw.natural_w()
		rw.size = Vector2(nw, fh)
		rw.position = Vector2(fw - nw + 24.0 * (1.0 - rw.ap), y)
		rw.modulate.a = rw.ap * (1.0 if rw.collapse > 0.999 else rw.collapse)
		rw.custom_minimum_size = Vector2.ZERO
		if rw.collapse < 1.0: rw.size.y = maxf(1.0, h)
		pill_x = rw.position.x + rw.size.x + gap; pill_y = y
		y += h + gap
	overflow = maxi(0, live_total - shown)
	if overflow > 0:
		if _pill == null:
			_pill = Pill.new(); _pill.pressed.connect(func(): overflow_pressed.emit()); _pill.set_a11y(TBI18n.T("tk_more")); add_child(_pill)
		_pill.count = overflow
		_pill.visible = true
		var pw: float = _pill.desired_w()
		if inline_pill and shown > 0:
			_pill.position = Vector2(pill_x, pill_y); _pill.size = Vector2(pw, rh)
		else:
			_pill.position = Vector2(row_w - pw, y); _pill.size = Vector2(pw, rh)
			y += rh + gap
		_pill.queue_redraw()
	elif _pill != null:
		_pill.visible = false
	if info != null:
		info.compact = compact
		var ih: float = info.measure(row_w)
		var iw: float = info.natural_w()
		if not order.is_empty(): y += (10.0 if compact else 16.0) - gap                    # a little apart from the notices: it goes by itself
		info.position = Vector2(row_w - iw + 24.0 * (1.0 - info.ap), y); info.size = Vector2(iw, ih)
		y += ih + gap
	var h_total: float = maxf(0.0, y - gap)
	custom_minimum_size = Vector2(row_w, h_total)
	size = Vector2(row_w, h_total)
	layout_changed.emit()


## bounds of everything the ticker currently draws (global), for map-label keep-outs
func occupied_rect() -> Rect2:
	if order.is_empty() and info == null: return Rect2()
	return Rect2(global_position, size)
