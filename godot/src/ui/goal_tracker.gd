## The goal on the map: a small plate beside the command board that says what the player is working towards and how far it is (the ambition of the reign; under it a golden age that waits or runs, or
## the nearest deed of history). Pressed, it opens the Goals window there. It lies under every window and gives way when one is opened over it. It draws only when something on it changes.
class_name TBGoalTracker
extends Control

signal opened(tab: String, deed: String)
const P = preload("res://src/ui/hud_parts.gd")
const GP = preload("res://src/ui/goal_parts.gd")
static var T: Callable = TBI18n.T

## one line of it: a medal, a name, and under the name a thin bar with where it stands, or a word
class Row extends P.Hit:
	var icon := "goals"; var tier := 1; var lit := true; var head := ""; var sub := ""; var fig := ""; var f := -1.0
	var tab := "now"; var deed := ""; var tip := ""; var key := ""
	var low := false                                                              # the second line: a smaller medal
	var _f := -1.0; var _glow := 0.0
	func d() -> float: return 38.0 if low else 46.0
	func zh() -> float: return TBKit.fsf(15.0)
	func zs() -> float: return TBKit.fsf(13.0)
	func high() -> float: return ceilf(maxf(d() + 4.0, zh() * (1.25 if _second == "" else 2.3) + zs() * 1.3 + 6.0))
	## a long name takes a second line (both about the same length) instead of losing its end
	var _first := ""; var _second := ""
	func _split(room: float) -> void:
		_first = head; _second = ""; var z := roundi(zh())
		if P.tw(TBIns.fb(), head, z) <= room: return
		var best := INF; var ws := head.split(" ", false)
		for i in range(1, ws.size()):
			var x := " ".join(ws.slice(0, i)); var y := " ".join(ws.slice(i)); var w: float = maxf(P.tw(TBIns.fb(), x, z), P.tw(TBIns.fb(), y, z))
			if w < best: best = w; _first = x; _second = y
	## takes its new state; a goal that has come nearer lets its bar run there and its medal shine once
	func put(s: Dictionary) -> void:
		var same: bool = key == String(s["key"]); var was := f
		for k in s: set(k, s[k])
		set_a11y("%s. %s %s" % [head, sub, fig])
		if same and f > was + 0.001 and TBFx.on(TBFx.LIGHT): TBFx.run(self, 0.9, func(k: float): _f = lerpf(was, f, TBIns.ease3(k)); _glow = sin(PI * k); queue_redraw(), func(): _glow = 0.0; queue_redraw())
		else: _f = f; _glow = 0.0
		queue_redraw()
	func _draw() -> void:
		var ci := get_canvas_item(); var hc := TBTokens.is_hc(); var h := heat(); var cy := size.y * 0.5; var x0: float = 57.0
		if h > 0.01: TBBz.row_light(ci, size.x, size.y, h, 0.0)
		GP.medal(self, Vector2(26.0, cy), d(), icon, tier, lit, 0.5 * _glow + 0.12 * h)
		var ink: Color = TBTokens.P_BONE if not hc else TBTokens.c("ink_0"); var dim: Color = TBTokens.P_DIM if not hc else TBTokens.c("ink_1"); var room: float = size.x - x0 - 8.0
		if not hc: dim = ink.lerp(dim, 0.45)
		var two: float = 0.0 if _second == "" else zh() * 0.55
		var y1: float = cy - zs() * 0.62 - two; var y2: float = cy + zh() * 0.66 + two; var ih: Color = ink.lerp(TBTokens.P_BRASS_HI, 0.0 if hc else 0.6 * h)
		TBIns.say(ci, TBIns.fb(), x0, y1, P.fit(TBIns.fb(), _first, roundi(zh()), room), zh(), ih)
		if _second != "": TBIns.say(ci, TBIns.fb(), x0, y1 + zh() * 1.1, P.fit(TBIns.fb(), _second, roundi(zh()), room), zh(), ih)
		var xr: float = size.x - 8.0
		if fig != "": xr -= TBIns.say(ci, TBIns.fb(), xr, y2, fig, zs(), ink, 1.0) + 9.0
		if f >= 0.0: TBIns.tube(ci, Rect2(x0, roundf(y2 - 2.5), maxf(20.0, xr - x0), 5.0), maxf(0.0, _f), TBIns.gold())
		else: TBIns.say(ci, TBIns.fr(), x0, y2, P.fit(TBIns.fr(), sub, roundi(zs()), xr - x0), zs(), TBTokens.P_BRASS_HI if not hc and lit else dim)
		if has_focus(): P.focus_ring(self, Rect2(Vector2.ZERO, size))

var a: Row; var b: Row
var covered := false
var wide := 268.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	a = Row.new(); b = Row.new(); b.low = true
	for r in [a, b]:
		var rr: Row = r; rr.press_to = 0.98; add_child(rr); rr.pressed.connect(func(): opened.emit(rr.tab, rr.deed))

static func _share(g: TBGame, m: Dictionary) -> String:
	var rows: Array = m["rows"]
	if rows.size() == 1:
		var w := TBGoalText.row(g, rows[0])
		if w[1] != "" and w[1].length() <= 13: return w[1]
	return "%d%%" % int(floorf(float(m["f"]) * 100.0))

## reads the state; nothing to say (no record: a spectator) hides it
func update(g: TBGame) -> void:
	var n := g.human_id; var e := TBGlory.of(g, n) if n > 0 else {}
	if e.is_empty() or g.alive[n] == 0: a.visible = false; b.visible = false; _fit(); return
	a.visible = true
	var cur: Dictionary = e["cur"]
	if not cur.is_empty():
		var m := TBGlory.cur_measure(g, n); var left: int = maxi(0, int(cur["until"]) - g.turn); var lines := PackedStringArray()
		for r in m["rows"]: var w := TBGoalText.row(g, r); lines.append("%s  %s" % [w[0], w[1]])
		lines.append(T.call("gt_left", {"k": left}))
		a.put({"key": "amb%d" % int(cur["since"]), "icon": TBGoalText.sign_of(cur), "tier": int(cur["g"]), "lit": true, "head": TBGoalText.title(g, cur), "sub": "", "fig": _share(g, m), "f": float(m["f"]), "tip": "\n".join(lines)})
	elif not (e["offers"] as Array).is_empty(): a.put({"key": "pick", "icon": "goals", "tier": 1, "lit": true, "head": T.call("gl_hud_pick"), "sub": T.call("gl_hud_sub"), "fig": "", "f": -1.0, "tip": T.call("gl_pick_sub")})
	else: a.put({"key": "wait", "icon": "council", "tier": 1, "lit": false, "head": T.call("gl_wait"), "sub": T.call("gt_left", {"k": maxi(1, int(e["next"]) - g.turn)}), "fig": "", "f": -1.0, "tip": ""})
	b.visible = true
	if TBGlory.age_ready(g, n): b.put({"key": "age", "icon": "star", "tier": 3, "lit": true, "head": T.call("age_ready"), "sub": T.call("gl_hud_age"), "fig": "", "f": -1.0, "tab": "now", "deed": "", "tip": T.call("age_ready_sub", {"k": TBGlory.AGE_TURNS})})
	elif TBGlory.in_age(g, n):
		var gl: int = int(e["gt"]) - g.turn
		b.put({"key": "gold", "icon": String(TBGoalText.BLESS_SIGN.get(e["gk"], "star")), "tier": 3, "lit": true, "head": T.call("age_now", {"n": T.call("bless_" + String(e["gk"]))}), "sub": T.call("gt_left", {"k": gl}), "fig": "", "f": -1.0, "tab": "now", "deed": "", "tip": T.call("bless_%s_d" % e["gk"])})
	else:
		var near := TBGoalText.nearest(g, n)
		b.visible = not near.is_empty()
		if b.visible:
			var x: Dictionary = near[0]; var ls := PackedStringArray()
			for r in x["m"]["rows"]: var w := TBGoalText.row(g, r); ls.append("%s%s  %s" % ["✓ " if r["ok"] else "", w[0], w[1]])
			b.put({"key": String(x["d"]["id"]), "icon": String(x["d"]["i"]), "tier": int(x["d"]["g"]), "lit": false, "head": TBGoalText.deed_name(x["d"]), "sub": "", "fig": "%d%%" % int(floorf(float(x["m"]["f"]) * 100.0)), "f": float(x["m"]["f"]), "tab": "hist", "deed": String(x["d"]["id"]), "tip": "\n".join(ls)})
	_fit()

func _fit() -> void:
	var y := 5.0
	for r in [a, b]:
		var rr: Row = r
		if not rr.visible: continue
		rr._split(wide - 10.0 - 57.0 - 8.0); rr.position = Vector2(5.0, y); rr.size = Vector2(wide - 10.0, rr.high()); y += rr.size.y + 2.0
	size = Vector2(wide, y + 3.0 if y > 6.0 else 0.0)
	queue_redraw()

## a window lies over this corner of the map (or has gone)
func cover(on: bool) -> void:
	if on == covered: return
	covered = on
	for r in [a, b]: (r as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP; (r as Control).focus_mode = Control.FOCUS_NONE if on else Control.FOCUS_ALL
	TBFx.tween(self, {"modulate:a": 0.0 if on else 1.0}, 0.18)

func _draw() -> void:
	if size.y < 4.0: return
	var ci := get_canvas_item()
	if TBTokens.is_hc(): draw_rect(Rect2(Vector2.ZERO, size), TBTokens.c("paper_0")); draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), TBTokens.c("ink_0"), false, 2.0)
	else: TBForge.plate(ci, Rect2(Vector2.ZERO, size), "card")
