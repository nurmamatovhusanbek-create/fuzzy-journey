## Nation pick on the map (nation-pick.md stages 2-3): the map is the hero. Top: Back, the instruction slip with the three step pips, List.
## Bottom: the great powers and then every country by part of the world, with its arms (Random first). A non-modal confirm card (ruler, size rank, army, tech, start difficulty) with the
## primary "Play as X"; tapping another nation swaps the card in place. The map stays live; Android Back closes the card first.
class_name TBPickFlow
extends Control

const GP = preload("res://src/ui/goal_parts.gd")

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T
const HOT_COLORS := [0xC63A4A, 0x3A7AC6, 0x3AA66A, 0xC6A23A]

signal play(n: int)
signal back_requested
signal list_requested
signal aggression_changed(level: int)

var g: TBGame
var map: TBMapView
var st := {}
var hot_n := 0
var hot_list := PackedInt32Array()
var sel := -1
var tier := "powers"
var _slip: PanelContainer
var _slip_label: Label
var _card: PanelContainer
var _card_sc: ScrollContainer          # the card body scrolls inside the viewport; the primary below it is pinned
var _card_v: VBoxContainer
var _card_go: VBoxContainer            # pinned footer of the card: "Play as X" (+ seat line)
var _rail: PanelContainer
var _rail_row: HBoxContainer
var _tier_seg: Control
var _back_btn: Button
var _list_btn: Button
var _shown_at := 0
var _hint_override := ""
var _agg_hint: Label
var _hov: PanelContainer              # A4: the small card of the nation under the pointer (ruler, rank, army, technology, start rating)
var _hov_v: VBoxContainer
var _hov_n := -1

func setup(game: TBGame, map_view: TBMapView, hot_count: int, picked: PackedInt32Array) -> TBPickFlow:
	g = game; map = map_view; hot_n = hot_count; hot_list = picked
	st = TBNationsScreen.compute(g)
	set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_btn = K.button(T.call("back"), func(): back_requested.emit())
	_back_btn.icon = null
	add_child(_back_btn)
	K.a11y(_back_btn, T.call("back"), "button")
	_list_btn = K.button(T.call("nations"), func(): list_requested.emit())
	add_child(_list_btn)
	# slip
	_slip = PanelContainer.new(); _slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip.add_theme_stylebox_override("panel", _aoc_box(14, 8))
	var sv := K.vbox(4); sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip.add_child(sv)
	_slip_label = K.title("", 17); _slip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _slip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _slip_label.custom_minimum_size.x = 120; _slip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_child(_slip_label)
	var steps := TBMenuParts.Steps.new(1, false); steps.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sv.add_child(steps)
	add_child(_slip)
	# rail
	_rail = PanelContainer.new()
	_rail.add_theme_stylebox_override("panel", _aoc_box(10, 8))
	var rv := K.vbox(8); _rail.add_child(rv)
	var tabs: Array = [["powers", T.call("tier_powers")]]                                  # the great powers, then every country of the world part by part
	for r in range(1, 6): if not _of(r).is_empty(): tabs.append([str(r), T.call("reg_%d" % r)])
	_tier_seg = TBPanel.seg(tabs, tier, func(id: String): tier = id; _fill_rail(); _look())
	rv.add_child(_tier_seg); _tier_seg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 74); sc.follow_focus = true
	_rail_row = K.hbox(8); sc.add_child(_rail_row)
	rv.add_child(sc)
	add_child(_rail)
	# card (non-modal)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", _aoc_box(14, 10))
	var cov := K.vbox(8); _card.add_child(cov)
	_card_sc = ScrollContainer.new(); _card_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; _card_sc.follow_focus = true; _card_sc.scroll_deadzone = 12
	_card_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; _card_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cov.add_child(_card_sc)
	_card_v = K.vbox(8); _card_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _card_sc.add_child(_card_v)
	_card_go = K.vbox(4); cov.add_child(_card_go)
	_card.visible = false
	add_child(_card)
	_card_v.minimum_size_changed.connect(_card_changed)
	_card_go.minimum_size_changed.connect(_card_changed)
	_hov = PanelContainer.new(); _hov.mouse_filter = Control.MOUSE_FILTER_IGNORE; _hov.visible = false; _hov.z_index = 5
	var hb: StyleBox = TBBz.plate_box(10, true) if TBFrame.bezel else _aoc_box(12, 10)
	if hb is TBBz.Plate: (hb as TBBz.Plate).content_margin_left = 14; (hb as TBBz.Plate).content_margin_right = 14; (hb as TBBz.Plate).content_margin_top = 11; (hb as TBBz.Plate).content_margin_bottom = 11
	_hov.add_theme_stylebox_override("panel", hb)
	_hov_v = K.vbox(5); _hov_v.mouse_filter = Control.MOUSE_FILTER_IGNORE; _hov.add_child(_hov_v)
	add_child(_hov)
	refresh_hint()
	_fill_rail()
	resized.connect(_layout)
	_layout.call_deferred()
	(func(): await get_tree().process_frame; _layout()).call_deferred()
	return self

func hot_seat() -> bool: return hot_n > 1

## AoC panel: dark translucent body, thin rule, 4 px corners
static func _aoc_box(px: int, py: int) -> StyleBox:
	if TBFrame.bezel and not TBTokens.is_hc():
		var pl: TBBz.Plate = TBBz.plate_box(12, true)
		pl.content_margin_left = px + 6; pl.content_margin_right = px + 6; pl.content_margin_top = py + 6; pl.content_margin_bottom = py + 6
		return pl
	var sb := StyleBoxFlat.new()
	sb.bg_color = TBTokens.ca("paper_0", 0.93); sb.border_color = TBTokens.c("rule"); sb.set_border_width_all(1); sb.set_corner_radius_all(4)
	sb.content_margin_left = px; sb.content_margin_right = px; sb.content_margin_top = py; sb.content_margin_bottom = py
	return sb

func refresh_hint() -> void:
	var t: String = _hint_override
	if t == "":
		t = T.call("hot_pick", {"k": hot_list.size() + 1, "n": hot_n}) if hot_seat() else T.call("pick_nation")
	_slip_label.text = t

## map tap (province p): light the whole nation and show its card; sea / unclaimed land says so
func on_map_pick(p: int) -> void:
	if p < 0 or g.owner[p] == 0:
		_hint_override = T.call("unclaimed"); refresh_hint()
		get_tree().create_timer(2.0).timeout.connect(func(): _hint_override = ""; if is_instance_valid(self): refresh_hint())
		return
	select_nation(g.owner[p], false)

## the pointer is over province p (-1: off the map): light the nation's border in brass and show its small card beside the pointer; the selected nation has its own card
func on_map_hover(p: int) -> void:
	var n: int = g.owner[p] if (p >= 0 and g != null) else 0
	if n <= 0 or n == sel or OS.has_feature("mobile"):
		_hover_off(); return
	if n != _hov_n:
		_hov_n = n
		_build_hover(n)
		map.outline_nation(n)
		_hov.reset_size()
		TBFx.tween(_hov, {"modulate:a": 1.0}, 0.12, TBFx.LIGHT, {"modulate:a": 0.0})
	_hov.visible = true
	_place_hover()

func _hover_off() -> void:
	if _hov_n < 0 and not _hov.visible: return
	_hov_n = -1; _hov.visible = false
	if map != null and is_instance_valid(map): map.outline_nation(-1)

func _place_hover() -> void:
	var vs := _vp()
	var sz: Vector2 = _hov.get_combined_minimum_size(); _hov.size = sz
	var m: Vector2 = get_local_mouse_position()
	var x: float = m.x + 28.0
	if x + sz.x > vs.x - 12.0 or (_card.visible and x + sz.x > _card.position.x - 8.0 and m.y - 12.0 < _card.position.y + _card.size.y): x = m.x - sz.x - 28.0       # flip to the other side of the pointer
	_hov.position = Vector2(clampf(x, 8.0, maxf(8.0, vs.x - sz.x - 8.0)), clampf(m.y - 24.0, 8.0, maxf(8.0, vs.y - sz.y - 8.0)))

func _build_hover(n: int) -> void:
	for c in _hov_v.get_children(): _hov_v.remove_child(c); c.queue_free()                  # detached at once: queued-free rows would still count towards the card's height
	var cap := K.label(T.call("pick_hover"), 10, K.DIM); _hov_v.add_child(cap)
	var top := K.hbox(10); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; _hov_v.add_child(top)
	top.add_child(TBFlags.chip(g, n, 1.0))
	var tv := K.vbox(1); tv.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_child(tv)
	var nl := K.title(g.dname(n), 17); nl.autowrap_mode = TextServer.AUTOWRAP_OFF; tv.add_child(nl)
	if g.r_name[n] != "":
		tv.add_child(K.label("%s %s" % [T.call(TBRulers.title_key(g, n)), TBRulers.display_name(g, n)], 13, K.DIM))
	var rt := TBNationsScreen.start_rating(g, n, st)
	var rows: Array = [
		[T.call("lands"), "#%d · %d" % [int(st["rank_p"][n]), int(st["prov"][n])]],
		[T.call("total_army"), K.fmt(float(st["army"][n]))],
		[T.call("tech"), "%.1f" % g.tech_level[n]],
		[T.call("start"), T.call("sr_" + String(rt["id"]))]]
	_hov_v.add_child(TBPanel.facts_grid(rows, 1))

func select_nation(n: int, fly: bool) -> void:
	_hover_off()
	sel = n; map.flags.chosen = n; map.flags.queue_redraw()
	var cap: int = g.capital_of[n]
	if cap < 0:
		var own := g.owned(n)
		cap = own[0] if own.size() > 0 else -1
	if map.has_method("highlight_nation"): map.call("highlight_nation", n)        # whole nation lit, the rest dimmed (map agent API)
	elif cap >= 0: map.select(cap)
	if cap >= 0 and fly: map.fly_to(g.world.vlon[cap], g.world.vlat[cap], 2.4 if map.mode == 0 else maxf(map.zoom, 3.0))
	_build_card(n)
	_card.visible = true
	_shown_at = Time.get_ticks_msec()
	_layout()
	(func(): await get_tree().process_frame; if is_instance_valid(self): _layout()).call_deferred()
	# keep the rail's selection honest
	for c in _rail_row.get_children():
		if c is RailChip:
			(c as RailChip).selected = (c as RailChip).n == n
			if (c as RailChip).n == n: ((c.get_parent().get_parent()) as ScrollContainer).ensure_control_visible.call_deferred(c)

## Back: dismiss the card first; returns true when it consumed the press
func pop() -> bool:
	if _card != null and _card.visible:
		_card.visible = false; sel = -1; map.flags.chosen = 0; map.flags.queue_redraw()
		_clear_map_highlight()
		for c in _rail_row.get_children():
			if c is RailChip: (c as RailChip).selected = false
		return true
	return false

func _card_changed() -> void:
	if _card != null and _card.visible: _layout.call_deferred()

func _clear_map_highlight() -> void:
	if map != null and is_instance_valid(map):
		if map.has_method("clear_highlight"): map.call("clear_highlight")

func _exit_tree() -> void:
	_clear_map_highlight()
	if map != null and is_instance_valid(map): map.outline_nation(-1)

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_R and not TBPanel.any_open(get_parent()):
		_random(); get_viewport().set_input_as_handled()

const LOOK := {"1": [14.0, 50.0, 2.3], "2": [84.0, 34.0, 1.45], "3": [20.0, 4.0, 1.5], "4": [-82.0, 16.0, 1.15], "5": [145.0, -18.0, 1.7]}       # where each part of the world is best seen: lon, lat, height
var _reg: Dictionary = {}
func _of(r: int) -> Array:
	if _reg.is_empty():
		for k in 6: _reg[k] = []
		for n in st["by_p"]:
			var p: int = g.capital_of[n]
			if p < 0:
				var own := g.owned(n); p = own[0] if own.size() > 0 else -1
			if p >= 0 and n != g.rebel: (_reg[TBDeeds.continent(g.world, p)] as Array).append(n)
	return _reg[r]
func _members() -> Array:
	if tier != "powers": return _of(int(tier))
	var out: Array = []
	for n in st["by_p"]:
		if TBNationsScreen.tier_of(int(st["rank_p"][n])) == tier: out.append(n)
	return out
func _look() -> void:
	if LOOK.has(tier) and map.mode == 0 and not _card.visible: map.fly_to(LOOK[tier][0], LOOK[tier][1], LOOK[tier][2])

func _random() -> void:
	var cand: Array = []
	for n in _members():
		if not hot_list.has(n): cand.append(n)
	if cand.is_empty(): return
	select_nation(cand[randi() % cand.size()], true)

class RailChip extends Button:
	var n := 0
	var title_text := ""
	var sub := ""
	var tex: Texture2D
	var age := ""                              # the age whose sheet of arms holds the medal (cell n - 1)
	var selected := false:
		set(v): selected = v; queue_redraw()
	var badge := ""
	func _init(nation: int, ttl: String, subline: String, flag: Texture2D, cb: Callable) -> void:
		n = nation; title_text = ttl; sub = subline; tex = flag
		text = ""; flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(max(132.0, TBKit.titling(700).get_string_size(ttl, HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(17)).x + 78.0, TBKit.alegreya(500).get_string_size(subline, HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(14)).x + 78.0), maxf(66.0, 24.0 + 42.0 * TBKit.text_scale))
		for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(s, TBKit._empty)
		pressed.connect(cb)
		TBKit.a11y(self, "%s, %s" % [ttl, subline], "button")
		mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
	func _draw_bz() -> void:                                                 # a card of lacquer: the flag in its brass collar, the name, the rank and size under it
		var ci := get_canvas_item()
		var ht: float = TBLife.follow(self, "hot", is_hovered() or (has_focus() and TBFrame.kbd_nav)); var on: float = TBLife.follow(self, "on", selected, 0.16, 0.2)
		TBBz.draw_notch(ci, size.x, size.y - 3.0, 0, maxf(ht, on), 0.0, false, 7.0)
		if on > 0.0: TBBz.outline(ci, TBBz.scoop(0, 0, size.x, size.y - 3.0, 7.0, 0.5), TBTokens.with_a(TBTokens.c("brass_lt"), on), 2.0)
		var cy: float = (size.y - 3.0) * 0.5
		if age != "": TBGlobeFlags.draw_cell(self, age, n - 1, Vector2(31.0, cy), 42.0 + 3.0 * maxf(ht, on), maxf(ht, on))
		else: TBBz.icon_medal(self, "globe", Vector2(31.0, cy), 42.0, ht)
		var f := TBKit.titling(700); var fs := TBKit.fs(17)
		var sz: int = TBKit.fs(14); var af := TBKit.alegreya(500); var h1: float = f.get_height(fs) * 0.86; var h2: float = af.get_height(sz) * 0.95; var y1: float = cy - (h1 + h2) * 0.5
		draw_string(f, Vector2(62.0, y1 + (h1 + f.get_ascent(fs) - f.get_descent(fs)) * 0.5), title_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 70.0, fs, TBTokens.c("cream"), TextServer.JUSTIFICATION_NONE)
		draw_string(af, Vector2(62.0, y1 + h1 + (h2 + af.get_ascent(sz) - af.get_descent(sz)) * 0.5), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 70.0, sz, TBTokens.c("smoke"), TextServer.JUSTIFICATION_NONE)
		if badge != "":
			TBBz.medallion(ci, Vector2(size.x - 12.0, 12.0), 24.0, TBTokens.enamel("gold"))
			var bw: float = TBKit.alegreya(700).get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(12)).x
			draw_string(TBKit.alegreya(700), Vector2(size.x - 12.0 - bw * 0.5, 16.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(12), TBTokens.BZ_IVORY)
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 4, 0), Rect2(0, 0, size.x, size.y))
	func _draw() -> void:
		if TBFrame.bezel and not TBTokens.is_hc(): _draw_bz(); return
		var hot := is_hovered()
		var fill: String = "paper_2" if selected else ("paper_hover" if hot else "paper_0")
		draw_style_box(TBFrame.plate(TBTokens.c(fill), TBTokens.c("ink_1") if selected else TBTokens.c("rule"), 4, 0, 0, 0), Rect2(0, 0, size.x, size.y))
		if selected: draw_rect(Rect2(4, size.y - 3, size.x - 8, 3), TBTokens.c("oxblood"))
		var ink: Color = TBTokens.c("ink_0")
		var dim: Color = TBTokens.c("ink_1")
		var x := 10.0
		if tex != null: draw_texture_rect(tex, Rect2(x, 10, 30, 20), false); x += 38.0
		else: TBGlyph.draw(self, "globe", Vector2(x + 12, 20), 22.0, ink); x += 38.0
		var f := TBKit.body_b()
		draw_string(f, Vector2(x, 25), title_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 8.0, TBKit.fs(14), ink, TextServer.JUSTIFICATION_NONE)
		var fm := TBKit.mono()
		draw_string(fm, Vector2(10, 52), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20.0, TBKit.fs(12), dim, TextServer.JUSTIFICATION_NONE)
		if badge != "":
			var bw: float = TBKit.mono_b().get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(12)).x
			draw_rect(Rect2(size.x - bw - 14.0, 4, bw + 8.0, 16), TBTokens.c("warn_bar"))
			draw_string(TBKit.mono_b(), Vector2(size.x - bw - 10.0, 17), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(12), TBTokens.c("ink_0"))
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 4, 0), Rect2(0, 0, size.x, size.y))

func _fill_rail() -> void:
	for c in _rail_row.get_children(): c.queue_free()
	var rnd := RailChip.new(-1, T.call("random"), T.call("random_sub"), null, _random)
	_rail_row.add_child(rnd)
	var members := _members()
	for i in members.size():
		var n: int = members[i]
		var chip := RailChip.new(n, g.dname(n), "#%d · %d" % [int(st["rank_p"][n]), int(st["prov"][n])], null if TBFrame.bezel and not TBTokens.is_hc() else TBFlags.texture(g.nat_code[n], g.color[n]), func(): select_nation(n, true))
		if chip.tex == null: chip.age = g.era_id
		if hot_list.has(n): chip.badge = "P%d" % (hot_list.find(n) + 1)
		chip.selected = n == sel
		_rail_row.add_child(chip)

func _vp() -> Vector2:
	return size if size.x > 2.0 else get_viewport_rect().size

func _build_card(n: int) -> void:
	for c in _card_v.get_children(): c.queue_free()
	for c in _card_go.get_children(): c.queue_free()
	var vs := _vp()
	var compact: bool = TBPanel.stacked(vs)                     # portrait and short landscape: three rows, no facts grid
	var top := K.hbox(12); _card_v.add_child(top)
	top.add_child(TBMenuCards.SlotMark.new(TBFlags.medal_of(g, n), "", "", false, 44.0) if compact else TBPic.Face.new(g, n, 92.0))
	var names := K.vbox(0); names.size_flags_horizontal = Control.SIZE_EXPAND_FILL; names.size_flags_vertical = Control.SIZE_SHRINK_CENTER; top.add_child(names)
	var nl := K.title(g.dname(n), 18 if compact else 21); nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nl.custom_minimum_size.x = 40
	names.add_child(nl)
	nl.resized.connect(func(): _fit_longest_word(nl))                      # at a large text size the longest word is set smaller, never broken in the middle
	var x := K.IconBtn.new("close", func(): pop(), 40); K.a11y(x, T.call("close"), "button"); x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; top.add_child(x)
	if g.r_name[n] != "":                       # ruler as one text line (the portrait lives in the Nation card only)
		var rl := TBPanel.para("%s %s" % [T.call(TBRulers.title_key(g, n)), TBRulers.display_name(g, n)] + (" · " if compact else "\n") + T.call("ruler_age", {"a": TBRulers.age(g, n)}), 14, K.DIM)
		names.add_child(rl)
	var count: int = st["ids"].size()
	var rt := TBNationsScreen.start_rating(g, n, st)
	var cf := TBPanel.flow(6)
	if compact:
		cf.add_child(K.chip("%d · #%d" % [int(st["prov"][n]), int(st["rank_p"][n])], "flag", "own"))
		cf.add_child(K.chip("%s · #%d" % [K.fmt(float(st["army"][n])), int(st["rank_a"][n])], "swords", "neutral"))
		cf.add_child(K.chip("%s %.1f" % [T.call("era_name_%d" % g.era[n]), g.tech_level[n]], "flask", "neutral"))
		cf.add_child(TBNationsScreen.rating_chip(rt))
		_card_v.add_child(cf)
	else:
		var cells: Container = HBoxContainer.new() if K.text_scale < 1.6 else HFlowContainer.new()          # the largest text: the figures take a second row
		for sp in ["separation", "h_separation", "v_separation"]: cells.add_theme_constant_override(sp, 6)
		cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _card_v.add_child(cells)             # what the nation is worth: its land, its army, its learning, each with its place in the world
		for ce in [["flag", str(int(st["prov"][n])), int(st["rank_p"][n]), T.call("lands")], ["host", K.fmt(float(st["army"][n])), int(st["rank_a"][n]), T.call("total_army")], ["flask", "%.1f" % g.tech_level[n], int(st["rank_t"][n]), T.call("tech")]]:
			cells.add_child(_stat_cell(ce[0], ce[1], T.call("pk_rank", {"r": ce[2], "n": count}) if K.text_scale < 1.4 else "#%d" % int(ce[2]), ce[3]))
		var rows := K.vbox(7); _card_v.add_child(rows)
		rows.add_child(_fact(T.call("govt"), TBPanel.para("%s · %s" % [T.call("g_" + TBData.REGIME_ID[g.regime[n]]), T.call("pers_" + TBData.PERSONALITIES[g.personality[n]]["id"])], 15, K.TEXT)))
		var pacts: Array = []                                      # the world as it stood: who stands with the nation, who against it, and the wars on history's calendar
		for o in range(1, g.N1): if o != n and g.alive[o] != 0 and g.get_rel(n, o) == TBData.REL_ALLY: pacts.append(o)
		pacts.sort_custom(func(a, b): return int(st["prov"][a]) > int(st["prov"][b]))
		if not pacts.is_empty(): rows.add_child(_fact(T.call("allies"), _flags(pacts)))
		var foes := TBBlocs.rivals(g, n)
		if not foes.is_empty(): rows.add_child(_fact(T.call("pk_rivals"), _flags(foes)))
		if g.overlord[n] != 0: rows.add_child(_fact(T.call("overlord"), _flags([g.overlord[n]])))
		var due := TBBlocs.ahead(g, n)
		if not due.is_empty(): rows.add_child(_fact(T.call("pk_ahead"), _flags(due.slice(0, 3).map(func(x): return int(x[1])), due.slice(0, 3).map(func(x): return TBChron.year_text(int(x[0]))))))
		_card_v.add_child(TBBzParts.FadeRule.new(1.0))
		cf.add_child(TBNationsScreen.rating_chip(rt)); _card_v.add_child(cf)
	_card_v.add_child(TBPanel.para(TBNationsScreen.rating_reason(rt), 13, K.DIM))
	var own := TBDeeds.of(g.era_id, String(g.nat_code[n])).filter(func(d): return not (d["tags"] as Array).is_empty())
	if not own.is_empty() and not compact:                         # what this nation did in this age and can do again
		var dr := K.hbox(6); _card_v.add_child(dr)
		for d in own.slice(0, 3): dr.add_child(GP.Medal.new(String(d["i"]), int(d["g"]), true, 34.0))
		var dl := TBPanel.para(", ".join(own.slice(0, 2).map(func(d): return TBGoalText.deed_name(d))) + ("…" if own.size() > 2 else ""), 14, K.TEXT); dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER; dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; dr.add_child(dl)
	var ag := K.vbox(4)                                            # the label above the control: four cells need the whole width of the card
	var al := K.label(T.call("aggr_title"), 13, K.DIM)
	ag.add_child(al)
	var items: Array = []
	for i in TBData.AGGRESSION.size(): items.append([str(i), T.call("aggr_" + String(TBData.AGGRESSION[i]["id"]))])
	var sg := TBPanel.seg(items, str(g.aggr_level), func(v: String): g.aggr_level = int(v); aggression_changed.emit(g.aggr_level); _agg_hint.text = T.call("aggr_%s_d" % TBData.AGGRESSION[g.aggr_level]["id"]))
	sg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ag.add_child(sg)
	_card_v.add_child(ag)
	_agg_hint = TBPanel.para(T.call("aggr_%s_d" % TBData.AGGRESSION[g.aggr_level]["id"]), 12, K.DIM)
	_card_v.add_child(_agg_hint)
	var taken := hot_list.has(n)
	if taken: cf.add_child(K.chip(T.call("taken_by_seat", {"p": "P%d" % (hot_list.find(n) + 1)}), "lock", "warn"))
	# pinned footer: the one primary of the card, always on screen
	var go := K.button(T.call("play_as", {"nation": g.dname(n)}), func():
		if Time.get_ticks_msec() - _shown_at < 300: return              # ignore the tap that opened the card
		play.emit(n), true)
	go.custom_minimum_size = Vector2(0, K.touch() if compact else maxi(56, K.touch()))
	go.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if taken: K.disable(go, T.call("taken_by_seat", {"p": "P%d" % (hot_list.find(n) + 1)}))
	_card_go.add_child(go)
	if hot_seat():
		var seat := K.hbox(6)
		seat.add_child(K.color_chip(HOT_COLORS[hot_list.size() % HOT_COLORS.size()]))
		seat.add_child(K.label(T.call("hot_seat_you", {"k": hot_list.size() + 1}), 13, K.DIM))
		_card_go.add_child(seat)
	if TBFrame.kbd_nav: go.grab_focus.call_deferred()

## a figure of the card: its emblem and number, the place in the world under it
func _stat_cell(icon: String, value: String, rank: String, tip: String) -> Control:
	var pc := PanelContainer.new(); pc.add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.BZ_WELL_LINE, 8.0, 8.0)); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pc.tooltip_text = tip
	var v := K.vbox(1); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; pc.add_child(v)
	var h := K.hbox(6); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h)
	h.add_child(K.ring_icon(icon, 24))
	var l := K.label(value, 18, TBTokens.c("ink_0")); l.add_theme_font_override("font", K.alegreya(700)); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(l)
	var r := TBPanel.para(rank, 12, K.DIM); v.add_child(r)
	K.a11y(pc, "%s, %s, %s" % [tip, value, rank], "")
	return pc

## a caption in its column and what it says beside it (under it at the largest text)
func _fact(cap: String, what: Control) -> Control:
	var big: bool = K.text_scale >= 1.4
	var b: BoxContainer = VBoxContainer.new() if big else HBoxContainer.new(); b.add_theme_constant_override("separation", 2 if big else 10); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var c := K.label(cap, 13, K.DIM); c.custom_minimum_size.x = 0.0 if big else 78.0; c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if big else TextServer.AUTOWRAP_OFF
	b.add_child(c); what.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_child(what)
	return b

## nations by their flags: up to three with the name (and a year), then how many more
func _flags(l: Array, years: Array = []) -> Control:
	var v := K.vbox(3)
	for i in mini(l.size(), 3):
		var h := K.hbox(6); v.add_child(h)
		h.add_child(TBMenuCards.SlotMark.new(TBFlags.medal_of(g, int(l[i])), "", "", false, 22.0))
		var t: String = g.dname(int(l[i])) + ((" · " + String(years[i])) if i < years.size() else "") + ((" +%d" % (l.size() - 3)) if i == 2 and l.size() > 3 else "")
		var lb := TBPanel.para(t, 15, K.TEXT); lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(lb)
	return v

## the width a button's own text needs (its font, tracking and size) plus the plate's margins: the buttons wrap their text, so their minimum width alone can be too small
func _text_need(b: Button) -> float:
	var sb: StyleBox = b.get_theme_stylebox("normal")
	var pad: float = (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)) if sb != null else 24.0
	return b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + pad + 6.0

## the title's longest word must fit the room the label has (TLabel sets the type smaller one unit at a time; a wrapped title would break the word in the middle)
func _fit_longest_word(nl: TBBz.TLabel) -> void: nl.fit_longest_word()

func _layout() -> void:
	if g == null: return
	var vs := _vp()
	var portrait := TBPanel.is_portrait(vs)
	var row_h: float = float(K.touch())
	_back_btn.position = Vector2(10, 10); _back_btn.size = Vector2(maxf(maxf(_back_btn.get_combined_minimum_size().x, _text_need(_back_btn)), 96.0), row_h)
	var lw: float = maxf(maxf(_list_btn.get_combined_minimum_size().x, _text_need(_list_btn)), 120.0)
	_list_btn.position = Vector2(vs.x - lw - 10.0, 10); _list_btn.size = Vector2(lw, row_h)
	_slip.reset_size()
	var line_w: float = K.titling(800).get_string_size(_slip_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _slip_label.get_theme_font_size("font_size")).x + 56.0            # the hint on one line when there is room
	var sw: float = minf(maxf(_slip.get_combined_minimum_size().x, maxf(300.0, line_w)), vs.x - 24.0 - (0.0 if portrait else (2.0 * (maxf(96.0, lw) + 20.0))))
	_slip.custom_minimum_size = Vector2(sw, 0); _slip.reset_size()
	if portrait: _slip.position = Vector2(roundf((vs.x - _slip.size.x) * 0.5), 10.0 + row_h + 8.0)
	else: _slip.position = Vector2(roundf((vs.x - _slip.size.x) * 0.5), 10.0)
	_rail.reset_size()
	var rail_w: float = vs.x - 24.0 - (0.0 if portrait or not _card.visible else 356.0)          # the whole width until a country is chosen and its card stands on the right
	_tier_seg.custom_minimum_size.x = minf(maxf(480.0, _tier_seg.get_combined_minimum_size().x), rail_w - 40.0)
	_rail.custom_minimum_size = Vector2(rail_w, 0); _rail.reset_size()
	_rail.position = Vector2(12.0, vs.y - _rail.size.y - 12.0)
	# the card is clamped to the viewport: the body scrolls, "Play as X" stays pinned. Portrait: between the slip and the rail, never over Back / Nations.
	var cw: float = vs.x - 24.0 if portrait else minf(340.0, vs.x - 24.0)
	var top_y: float = (_slip.position.y + _slip.size.y + 8.0) if portrait else (10.0 + row_h + 8.0)
	var bottom_y: float = (_rail.position.y - 8.0) if portrait else (vs.y - 12.0)
	var avail: float = maxf(bottom_y - top_y, 160.0)
	var chrome: float = 12.0 * 2.0 + 8.0 + _card_go.get_combined_minimum_size().y + 4.0           # card padding + gap + pinned footer
	var body_min: float = _card_v.get_combined_minimum_size().y
	_card_sc.custom_minimum_size = Vector2(0, clampf(body_min, 40.0, maxf(avail - chrome, 40.0)))
	_card.custom_minimum_size = Vector2(cw, 0); _card.reset_size()
	if _card.size.y > avail: _card.size.y = avail
	_card.size.x = cw
	if portrait: _card.position = Vector2(12.0, maxf(top_y, bottom_y - _card.size.y))
	else: _card.position = Vector2(vs.x - cw - 12.0, top_y)
