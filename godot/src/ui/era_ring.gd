## The ring of ages: New game draws the title's own globe out of its corner into the middle of the ring, whose thirteen years become buttons (click, or the arrow keys). The globe carries
## the real world of the chosen age, with its borders, names and arms; it can be turned by hand, and a country on it can be taken with one press. The left column tells of the age, shows
## the arms of its states (each one a button too) and holds the difficulty and the players.
## Wide landscape windows only and cfg["era_ui"] == "ring"; everything else keeps the dialog (TBNewGame.open).
class_name TBEraRing
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

## where the globe looks for each era (lon, lat in degrees)
const VIEW := {"ancient": [38.0, 34.0], "roman": [14.0, 41.0], "medieval": [12.0, 48.0], "mongol": [75.0, 44.0], "timurid": [66.0, 38.0], "discovery": [-25.0, 28.0],
	"gunpowder": [45.0, 40.0], "napoleonic": [10.0, 47.0], "victorian": [5.0, 42.0], "ww1": [18.0, 48.0], "ww2": [24.0, 48.0], "coldwar": [30.0, 50.0], "modern": [10.0, 22.0]}

## the mood of each era: the colour of the title's atmosphere while it is chosen (F1)
static func tint(_id: String) -> Color: return TBTokens.BZ_RIM

## opts: overlay (Control), orrery (TBTitleParts.Orrery), map (TBMapView), world, era, difficulty, players, on_next(era, diff, players, code: a nation or ""), on_age(id): put this age on the globe, on_rules(diff), on_back(), hide (Array of nodes to hide while open)
static func open(opts: Dictionary) -> TBPanel.Handle:
	var overlay: Control = opts["overlay"]
	var orr: TBTitleParts.Orrery = opts["orrery"]
	var map: TBMapView = opts["map"]
	var world: TBWorld = opts["world"]
	var vs: Vector2 = overlay.size if overlay.size.x > 1.0 else overlay.get_viewport_rect().size
	var u: float = vs.y / 720.0
	var S := {"era": String(opts.get("era", "modern")), "diff": String(opts.get("difficulty", "normal")), "players": int(opts.get("players", 1))}
	if not TBNewGame.ERA_YEAR.has(S["era"]): S["era"] = "modern"
	var hide: Array = opts.get("hide", [])
	var h := TBPanel.Handle.new()
	h.kind = TBPanel.Kind.PANEL; h.form = "page"; h.modal = false; h.dismissable = true; h.bz = true
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_meta("tb_handle", h)
	h.root = root
	# the title's own column and tools step aside
	var was: Array = []
	for n in hide:
		if is_instance_valid(n): was.append([n, (n as CanvasItem).visible]); (n as CanvasItem).visible = false
	# the column
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.position = Vector2(44.0 * u, 40.0 * u); sc.size = Vector2(430.0 * u, vs.y - 80.0 * u)
	root.add_child(sc)
	var mid := CenterContainer.new(); mid.custom_minimum_size = Vector2(410.0 * u, vs.y - 80.0 * u); sc.add_child(mid)                 # the column stands in the middle of the height, scrolls when it is taller
	var col := K.vbox(int(12.0 * u)); col.custom_minimum_size.x = 410.0 * u
	mid.add_child(col)
	var steps := TBMenuParts.Steps.new(0, false, true); steps.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(steps)
	var det := K.vbox(int(14.0 * u)); det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(det)
	var leave := func(code: String):
		h.close()
		(opts["on_next"] as Callable).call(String(S["era"]), String(S["diff"]), int(S["players"]), code)
	S["changed"] = func(): (opts["on_rules"] as Callable).call(String(S["diff"]))
	var go := K.button(T.call("pick_nation_btn"), func(): leave.call(""), true)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := K.button(T.call("back"), func(): TBPanel.pop_handle(h))
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var show := func(id: String, animate: bool) -> void:
		S["era"] = id
		for c in det.get_children(): c.queue_free()
		var head := K.vbox(0); det.add_child(head)
		var nl := K.label(T.call("era_" + id), 28, TBTokens.c("brass_lt")); nl.add_theme_font_override("font", K.titling(800))          # the name of the age at its own size, off the type scale, like the wordmark
		var nz: int = int(42.0 * u)
		while nz > 18 and K.titling(800).get_string_size(T.call("era_" + id), HORIZONTAL_ALIGNMENT_LEFT, -1, nz).x > 404.0 * u: nz -= 1
		nl.add_theme_font_size_override("font_size", nz); TBTitleParts.cast(nl); head.add_child(nl)
		var yl := K.title(TBNewGame.year_text(id), 17, TBTokens.c("cream")); head.add_child(yl)
		det.add_child(TBTitleParts.Flourish.new(true))
		var art: Texture2D = TBScenes.of_era(id) if not TBTokens.is_hc() else null
		map.set_backdrop(art, 1.0, float(art.get_meta("y", 0.5)) if art != null else 0.5)                     # the painting of the age fills the screen behind the globe
		det.add_child(TBPanel.para(T.call("blurb_" + id), int(14.0 * u), TBTokens.c("cream")))
		var card := PanelContainer.new(); var pb: StyleBox = TBBz.plate_box(11.0, true)
		pb.content_margin_left = 18.0 * u; pb.content_margin_right = 18.0 * u; pb.content_margin_top = 14.0 * u; pb.content_margin_bottom = 14.0 * u
		card.add_theme_stylebox_override("panel", pb); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL; card.set_meta("tb_paper", true)
		var box := K.vbox(int(8.0 * u)); card.add_child(box); det.add_child(card)
		var f := TBNewGame.facts(id, world); var all: Array = f.get("all", [])
		box.add_child(TBPanel.section(T.call("n_nations", {"n": all.size()})))
		box.add_child(Arms.new(id, all, 374.0 * u, leave))
		box.add_child(TBPanel.para(T.call("ages_land_tip"), 13, K.DIM))
		TBNewGame.fill_settings(box, id, S, world, false, false)
		if TBTokens.on_paper():                                          # high contrast light: this column lies on the night sky, not on paper, so its own words are light
			for q in det.find_children("*", "Label", true, false):
				var host: Node = q.get_parent()
				while host != det and not (host is PanelContainer or host is BaseButton): host = host.get_parent()
				if host == det and (q as Label).get_theme_color("font_color").get_luminance() < 0.4: (q as Label).add_theme_color_override("font_color", TBTokens.c("smoke"))
		var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 2.0 * u); det.add_child(sp)
		orr.set_era(id, animate)
		orr.set_rim(tint(id), animate)
		(opts["on_age"] as Callable).call(id)
	# the ring is the picker
	orr.interactive = true; orr.mouse_filter = Control.MOUSE_FILTER_STOP
	var picked := func(id: String): show.call(id, true)
	orr.era_clicked.connect(picked)
	var order: Array = TBNewGame.ERAS.duplicate()
	order.sort_custom(func(a: String, b: String) -> bool: return TBNewGame.ERA_YEAR[a] < TBNewGame.ERA_YEAR[b])
	h.on_back = func() -> bool: return false
	h.on_dismiss = opts.get("on_back", Callable())
	# arrow keys step the era (the screen owns Left / Right while it is open)
	var keys := EraKeys.new(); keys.order = order; keys.S = S; keys.show = show
	root.add_child(keys)
	var foot := K.hbox(int(12.0 * u)); foot.add_child(back); foot.add_child(go); col.add_child(foot)
	overlay.add_child(root)
	# a country under the pointer is outlined and named; one that is pressed is taken
	var tag := LandTag.new(); root.add_child(tag)
	var at := func(p: int) -> int:
		var g := map.g
		if p < 0 or g == null or g.era_id != String(S["era"]) or map.labels.hold: return 0                       # the age is still coming over the globe
		return g.owner[p]
	var over := func(p: int):
		var n: int = at.call(p)
		map.flags.hot = n; tag.name_land(map, n)
	var press := func(p: int):
		var n: int = at.call(p)
		if n > 0 and n != map.g.rebel: leave.call(String(map.g.nat_code[n]))
	orr.land_hovered.connect(over); orr.land_clicked.connect(press)
	show.call(String(S["era"]), true)
	var ring: WeakRef = weakref(orr)                                    # the ring may be gone before this screen is (a new game clears both)
	root.tree_exiting.connect(func():
		var o: Variant = ring.get_ref()
		if o != null:
			for c in [[o.era_clicked, picked], [o.land_hovered, over], [o.land_clicked, press]]: if (c[0] as Signal).is_connected(c[1]): (c[0] as Signal).disconnect(c[1])
			o.interactive = false; o.mouse_filter = Control.MOUSE_FILTER_IGNORE; o.hover_i = -1; o._grip = Vector2.INF; o.set_rim(TBTokens.BZ_RIM, false); o.queue_redraw()
		if is_instance_valid(map): map.outline_nation(-1); map.flags.hot = 0
		for e in was: if is_instance_valid(e[0]): (e[0] as CanvasItem).visible = bool(e[1]))
	if TBPanel.wants_focus(): go.grab_focus.call_deferred()
	return h

## the arms of the age's states, the largest first, as many as two rows hold; the last place counts the rest and opens them all
class Arms extends Control:
	var age := ""
	var list: Array = []
	var cols := 7
	var step := 0.0
	var _hot := -1
	var _take: Callable
	func _init(id: String, all: Array, w: float, take: Callable) -> void:
		age = id; _take = take; step = floorf(w / float(cols)); list = all.slice(0, mini(all.size(), cols * 2 - (1 if all.size() > cols * 2 else 0)))
		var rest: int = all.size() - list.size()
		custom_minimum_size = Vector2(step * cols, step * 2.0)
		for i in list.size() + (1 if rest > 0 else 0):
			var b := Button.new(); b.flat = true; b.position = Vector2(float(i % cols), float(i / cols)) * step; b.size = Vector2(step, step); b.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
			for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: b.add_theme_stylebox_override(st, TBKit._empty)
			var nm: String = TBI18n.nation(String(list[i]["name"]), id) if i < list.size() else TBI18n.T("ages_all")
			b.tooltip_text = nm; TBKit.a11y(b, nm, "button"); b.pressed.connect(func(): _take.call(String(list[i]["code"]) if i < list.size() else ""))
			if i < list.size(): b.draw.connect(_medal.bind(b, i))
			else:
				b.draw.connect(func():
					var f := TBKit.alegreya(700); var z := TBKit.fs(16); var s := "+%d" % rest; var c := b.size * 0.5; var ht: float = TBLife.follow(b, "hot", b.is_hovered())
					b.draw_circle(c, step * 0.42, TBTokens.with_a(TBTokens.BZ_WELL, 0.8), true, -1.0, true)
					b.draw_arc(c, step * 0.42, 0.0, TAU, 48, TBTokens.P_BRASS_LO.lerp(TBTokens.P_BRASS_HI, ht), 1.6, true)
					b.draw_string(f, Vector2(c.x - f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x * 0.5, c.y + (f.get_ascent(z) - f.get_descent(z)) * 0.5).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, TBTokens.c("cream"))
					if b.has_focus() and TBFrame.kbd_nav: b.draw_style_box(TBFrame.focus(false, 4, 0), Rect2(Vector2.ZERO, b.size)))
			for sg in [b.mouse_entered, b.mouse_exited]: (sg as Signal).connect(b.queue_redraw)
			add_child(b)
	func _medal(b: Button, i: int) -> void:
		var ht: float = TBLife.follow(b, "hot", b.is_hovered())
		TBGlobeFlags.draw_cell(b, age, int(list[i]["cell"]), b.size * 0.5, step * (0.84 + 0.08 * ht), ht)
		if b.has_focus() and TBFrame.kbd_nav: b.draw_style_box(TBFrame.focus(false, 4, 0), Rect2(Vector2.ZERO, b.size))

class EraKeys extends Node:
	var order: Array = []
	var S: Dictionary = {}
	var show: Callable
	func _input(e: InputEvent) -> void:
		if not (e is InputEventKey) or not e.pressed or e.echo: return
		var f := get_viewport().gui_get_focus_owner()
		if f is TBPanel.SegCell or f is LineEdit: return                                  # a segmented control keeps its own arrows
		var step := 0
		if e.is_action_pressed("ui_left") or e.keycode == KEY_LEFT: step = -1
		elif e.is_action_pressed("ui_right") or e.keycode == KEY_RIGHT: step = 1
		if step == 0: return
		var i: int = order.find(String(S["era"]))
		show.call(order[(i + step + order.size()) % order.size()], true)
		get_viewport().set_input_as_handled()

## the small plate beside the pointer that names a country of the globe and outlines it
class LandTag extends PanelContainer:
	var _l: Label
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false; z_index = 5
		var tb: StyleBox = TBBz.plate_box(9.0, true); tb.content_margin_left = 12.0; tb.content_margin_right = 12.0; tb.content_margin_top = 6.0; tb.content_margin_bottom = 7.0
		add_theme_stylebox_override("panel", tb)
		_l = TBKit.title("", 17, TBTokens.c("cream")); _l.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_l)
	func name_land(map: TBMapView, n: int) -> void:
		map.outline_nation(n if n > 0 else -1); visible = n > 0
		if n <= 0: return
		var t: String = map.g.dname(n); var p: Control = get_parent() as Control
		if _l.text != t: _l.text = t; reset_size()
		var m: Vector2 = p.get_local_mouse_position(); var sz := get_combined_minimum_size(); size = sz
		position = Vector2(m.x + 20.0 if m.x + 32.0 + sz.x < p.size.x else m.x - sz.x - 20.0, clampf(m.y - sz.y - 8.0, 8.0, p.size.y - sz.y - 8.0)).round()
