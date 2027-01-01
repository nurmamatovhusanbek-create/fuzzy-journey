## The country plate: at country level a tap on a country's land gives its plate (the army and the district are not asked for yet): the flag, the name, the ruler, three facts
## (provinces, army, income: the army stays "?" until agents have looked) and what can be done with it: its card, diplomacy, trade; for your own country the realm, the budget and the decrees.
## Standing is not in the plate: it is the stars under each capital on the map (TBStanding). Opens beside the capital, inside the screen, clear of the HUD.
class_name TBCountryPlate
extends PanelContainer

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

signal act(what: String, nation: int)
signal closed

var _g: TBGame
var _n := 0
var _env: Dictionary = {}

## a fact: its figure, and what it counts under it ("208 provinces": 208 over provinces)
class Fact extends Control:
	var txt := ""
	var dim := false
	var icon := ""; var _k := 1.0
	func _ready() -> void: TBFx.run(self, 0.6, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _ix() -> float: return 36.0 if icon != "" and not TBTokens.is_hc() and not TBKit.narrow() else 0.0
	func _init(t: String, is_dim: bool = false, ic: String = "") -> void:
		txt = t; dim = is_dim; icon = ic
		var sp := _split(); var w: float = maxf(TBKit.titling(700).get_string_size(sp[0], HORIZONTAL_ALIGNMENT_LEFT, -1, _z(19.0)).x, TBKit.body().get_string_size(sp[1], HORIZONTAL_ALIGNMENT_LEFT, -1, _z(14.0)).x)
		custom_minimum_size = Vector2(ceilf(w) + 4.0 + _ix(), ceilf(_z(19.0) * 1.12 + _z(14.0) * 1.35))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE
		TBKit.a11y(self, t, "img")
	func _z(px: float) -> int: return int(TBKit.fsf(px))
	## the figure is the word with a digit in it (or "?"), wherever the language puts it
	func _split() -> PackedStringArray:
		var words := txt.split(" ", false); var fig := ""; var rest := PackedStringArray()
		for w in words:
			if fig == "" and (w == "?" or RegEx.create_from_string("[0-9]").search(w) != null): fig = w
			else: rest.append(w)
		var cap := " ".join(rest).trim_suffix(":")
		return PackedStringArray([fig, cap.left(1).to_upper() + cap.substr(1)])
	func _draw() -> void:
		var sp := _split(); var hc: bool = TBTokens.is_hc(); var tf: Font = TBKit.titling(700)
		if _ix() > 0.0: TBBz.icon_medal(self, icon, Vector2(14.0, size.y * 0.5), 30.0)
		draw_string(tf, Vector2(_ix(), _z(19.0) * 0.92), TBIns.roll(sp[0], _k), HORIZONTAL_ALIGNMENT_LEFT, -1, _z(19.0), TBTokens.c("ink_0") if hc else (TBTokens.P_DIM if dim else TBTokens.P_BONE))
		draw_string(TBKit.body(), Vector2(_ix(), _z(19.0) * 1.12 + _z(14.0) * 0.98), sp[1], HORIZONTAL_ALIGNMENT_LEFT, -1, _z(14.0), TBTokens.c("ink_1") if hc else TBTokens.P_DIM)

func setup(g: TBGame, n: int, anchor: Vector2, env: Dictionary) -> void:
	_g = g; _n = n; _env = env
	top_level = true; z_index = 58
	custom_minimum_size.x = minf(400.0 if not TBKit.is_phone(self) else 340.0, get_viewport_rect().size.x - 16.0)          # never wider than a portrait phone
	add_theme_stylebox_override("panel", TBBz.plate_box(8.0, true))
	var m := MarginContainer.new()
	for side in ["left", "right"]: m.add_theme_constant_override("margin_" + side, 12 if TBKit.narrow() else 18)
	m.add_theme_constant_override("margin_top", 16); m.add_theme_constant_override("margin_bottom", 18)
	add_child(m)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 18)
	var medal := TBPic.Face.new(g, n, 76.0)
	top.add_child(medal)
	var tv := VBoxContainer.new(); tv.add_theme_constant_override("separation", 6); tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nl: Label = K.wrappable(K.title(g.dname(n), 19, TBTokens.c("ink_0"), 0.06, 19.0 * 1.15))
	tv.add_child(nl)
	if g.r_name[n] != "":
		tv.add_child(K.para_bz("[i]%s %s[/i]" % [T.call(TBRulers.title_key(g, n)), TBRulers.display_name(g, n)], 15.0, 1.25))
	top.add_child(tv)
	v.add_child(top)
	var rule := ColorRect.new(); rule.color = TBTokens.c("rule") if TBTokens.is_hc() else TBTokens.P_LINE; rule.custom_minimum_size.y = 1.0; rule.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(rule)
	var facts := HBoxContainer.new(); facts.add_theme_constant_override("separation", 14)
	var prov := 0
	for p in g.P: if g.owner[p] == n: prov += 1
	facts.add_child(Fact.new(T.call("cp_provinces", {"n": prov}), false, "flag"))
	var own: bool = n == g.human_id
	var seen: bool = own or TBVision.nation_seen(g, g.human_id, n)               # a friend, a pact, or a report from their court (the Survey operation) shows the army
	if seen:
		var men := 0
		for p in g.P: if g.controller(p) == n: men += g.army[p]
		facts.add_child(Fact.new(T.call("cp_men", {"n": K.fmt(float(men))}), false, "army"))
	else:
		facts.add_child(Fact.new(T.call("cp_army_hidden"), true, "army"))
	var inc: int = int(g.income(n)["gold"])
	facts.add_child(Fact.new(T.call("cp_gold", {"n": ("+%d" % inc) if inc >= 0 else str(inc)}), false, "gold"))
	v.add_child(facts)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 5 if TBKit.narrow() else 10)
	var acts: Array = [["realm", "cp_realm"], ["budget", "cp_budget"], ["decrees", "cp_decrees"]] if own else [["nation", "cp_nation"], ["diplo", "cp_diplo"], ["trade", "cp_trade"]]
	for a in acts:
		var key: String = a[0]
		var b: Button = K.button(T.call(String(a[1])), func(): act.emit(key, n); queue_free(); closed.emit(), a == acts[0], TBKit.narrow())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	v.add_child(row)
	_line = Node2D.new(); _line.show_behind_parent = true; add_child(_line); _line.draw.connect(func(): TBProvinceCard.pointer(_line, _anchor - position, Rect2(Vector2.ZERO, size)))
	_place(anchor)
	_place.bind(anchor).call_deferred()

var _line: Node2D
func stem() -> Rect2: return TBProvinceCard.stem_of(_anchor, get_global_rect())          # its pointer (global): no name runs through it
var _anchor := Vector2.ZERO
## beside the country (its half width away from the capital, `env.reach`), tied to the capital by the same pointer as a province card; inside the screen, clear of the HUD
func _place(anchor: Vector2) -> void:
	if not is_inside_tree(): return
	reset_size(); size = get_combined_minimum_size()
	var bounds: Rect2 = _env.get("bounds", Rect2(Vector2.ZERO, get_viewport_rect().size)); var top: float = bounds.position.y + 8.0; var rects: Array = []
	for k in _env.get("keep", []):
		var r: Rect2 = k
		if r.get_center().y < 150.0 and r.size.y < 140.0 and r.position.y < 60.0: top = maxf(top, r.end.y + 16.0)
		else: rects.append(r)
	var lo := Vector2(bounds.position.x + 8.0, top); var hi := bounds.end - size - Vector2(8.0, 66.0 if bounds.size.y >= 560.0 else 8.0); hi = Vector2(maxf(lo.x, hi.x), maxf(lo.y, hi.y))
	if hi.y <= lo.y: lo.y = bounds.position.y + 8.0; hi.y = maxf(lo.y, bounds.end.y - size.y - 8.0)
	_anchor = anchor; position = TBProvinceCard.place(anchor, size, clampf(float(_env.get("reach", 0.0)) + 14.0, 34.0, 170.0), lo, hi, rects)[0]
	if _line != null: _line.queue_redraw()

func _input(e: InputEvent) -> void:
	if not visible: return
	if e is InputEventMouseButton and e.pressed:
		if not get_global_rect().has_point(e.position): closed.emit(); queue_free()
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		closed.emit(); queue_free(); get_viewport().set_input_as_handled()
