## The page of a wonder of the world (from the card of its province, its dossier, or the list in Goals): its picture, when it was built and whose it is, its story in two sentences.
## Also the two small things other windows borrow: the tile of a wonder and a row of several. View only.
class_name TBWonderView
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

static func title(i: int) -> String: return T.call("wd_" + TBWonders.id_of(i))
static func holder_text(g: TBGame, i: int) -> String:
	var o := TBWonders.holder(g, i)
	if o == 0: return T.call("wd_nobody")
	return T.call("wd_vassal", {"n": g.dname(o)}) if g.overlord[o] == g.human_id and g.human_id > 0 else g.dname(o)

## the picture of a wonder, lit from above on dark ground (high contrast: on plain paper)
class Scene extends Control:
	var i := 0; var year := 0; var _k := 1.0
	func _init(w: int, y: int, high: float) -> void:
		i = w; year = y; custom_minimum_size = Vector2(200, high); size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	func _ready() -> void: TBFx.run(self, 0.7, func(k: float): _k = TBIns.ease3(k); queue_redraw())
	func _draw() -> void:
		if not TBTokens.is_hc(): dusk(self, _k)
		TBMapWonders.stage(self, i, year, Rect2(20.0, 12.0 + 10.0 * (1.0 - _k), size.x - 40.0, size.y - 26.0), TBTokens.with_a(Color.WHITE, _k))
	## dusk behind a building: night, and the last light low over the ground
	static func dusk(c: Control, k: float) -> void:
		var z := c.size; var o := TBBz.scoop(0, 0, z.x, z.y, 6.0); c.draw_colored_polygon(o, TBTokens.P_NIGHT)
		for l in [[Vector2(0.5, 0.52), Vector2(0.74, 1.05), TBTokens.P_BRASS.lerp(TBTokens.P_BONE, 0.35), 0.40], [Vector2(0.5, 0.98), Vector2(0.80, 0.52), TBTokens.P_BRASS, 0.20]]:          # [middle, reach, colour, strength], the shape of the frame cuts them
			var uv := PackedVector2Array()
			for q in o: uv.append((((q / z) - (l[0] as Vector2)) / (l[1] as Vector2) * 0.5 + Vector2(0.5, 0.5)).clamp(Vector2(0.01, 0.01), Vector2(0.99, 0.99)))
			c.draw_colored_polygon(o, TBTokens.with_a(l[2], float(l[3]) * k), uv, glow())
		TBPic.rim(c.get_canvas_item(), Rect2(Vector2.ZERO, z), 6.0)
	static var _glow: GradientTexture2D = null
	static func glow() -> GradientTexture2D:                                                                                         # a soft round light, white: it takes its colour when drawn
		if _glow == null:
			var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0]); gr.colors = PackedColorArray([Color.WHITE, TBTokens.with_a(Color.WHITE, 0.55), TBTokens.with_a(Color.WHITE, 0.14), TBTokens.with_a(Color.WHITE, 0.0)])
			_glow = GradientTexture2D.new(); _glow.gradient = gr; _glow.fill = GradientTexture2D.FILL_RADIAL; _glow.fill_from = Vector2(0.5, 0.5); _glow.fill_to = Vector2(1.0, 0.5); _glow.width = 128; _glow.height = 128
		return _glow

static func open(parent: Control, g: TBGame, i: int, on_show: Callable = Callable()) -> TBPanel.Handle:
	var low: bool = parent.size.y < 560.0
	var h := TBPanel.open(parent, TBPanel.Kind.DIALOG, "", "", {"w": 560.0, "hero": true}); var b: VBoxContainer = h.body; b.add_theme_constant_override("separation", 8)
	b.add_child(Scene.new(i, g.year, 132.0 if low else 236.0))
	for l in [[T.call("wd_one"), 15, TBHall.gilt(), 0], [title(i), 25, TBTokens.c("ink_0"), 1], [T.call("wd_" + TBWonders.id_of(i) + "_d"), 17, K.TEXT, 2]]:
		var lb := TBPanel.para(l[0], l[1], l[2]); lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(lb)
		if int(l[3]) > 0: lb.add_theme_font_override("font", K.titling(700) if int(l[3]) == 1 else K.alegreya(500))
	var p: int = TBWonders.places(g.world)[i]; var rows: Array = [[T.call("wd_one"), "", ""]]; rows.clear()
	rows.append([TBI18n.place(g.pname(p)) if p >= 0 else "", T.call("wd_since", {"y": TBI18n.year(int(TBWonders.LIST[i][3]))}), ""]); rows.append([T.call("wd_holder"), holder_text(g, i), ""])
	b.add_child(K.ledger(rows))
	var e := TBGlory.of(g, g.human_id)
	if g.human_id > 0 and not e.is_empty() and not TBWonders.known(e) and TBWonders.is_held(g, g.human_id, i):                       # the only thing that gives the hidden task away
		var q := TBPanel.para(T.call("wd_hint"), 15, K.DIM); q.add_theme_font_override("font", K.alegreya(500, true)); q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_child(q)
	var ok := K.button(T.call("close"), func(): h.close(), not on_show.is_valid())
	h.actions(ok, K.button(T.call("wd_show"), func(): h.close(); on_show.call(), true) if on_show.is_valid() else null)
	h.focus_target = ok
	TBKit.announce("%s. %s" % [title(i), T.call("wd_" + TBWonders.id_of(i) + "_d")], false)
	return h

## a wonder in a list: lit when it is yours, in the dark while it is another's; pressed, its page opens
class Tile extends Button:
	var i := 0; var year := 0; var mine := false
	func _init(g: TBGame, w: int, px: float, cb: Callable) -> void:
		i = w; year = g.year; mine = TBWonders.is_held(g, g.human_id, w); custom_minimum_size = Vector2(px, px); mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: add_theme_stylebox_override(st, StyleBoxEmpty.new())
		tooltip_text = "%s\n%s" % [TBWonderView.title(w), TBWonderView.holder_text(g, w)]; TBKit.a11y(self, TBWonderView.title(w), "button", TBWonderView.holder_text(g, w))
		pressed.connect(cb); mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw); focus_entered.connect(queue_redraw); focus_exited.connect(queue_redraw)
	func _draw() -> void:
		var on: bool = is_hovered() or has_focus(); var r := Rect2(Vector2.ZERO, size); var hc := TBTokens.is_hc()
		if hc: draw_rect(r.grow(-1.0), TBTokens.c("ink_0"), false, 3.0 if mine else 1.0)
		else: draw_style_box(TBBz.well_box(TBTokens.with_a(TBTokens.c("brass"), 0.95 if on else 0.6) if mine else (TBTokens.c("brass") if on else TBTokens.BZ_WELL_LINE), 0.0, 0.0), r)
		TBMapWonders.paint(self, i, year, r.grow(-4.0), Color.WHITE if mine or hc else (TBTokens.CAST_LIT if on else TBTokens.CAST_FAR.lerp(TBTokens.CAST_LIT, 0.4)))
		if mine: TBBz.disc(get_canvas_item(), Vector2(size.x - 11.0, 11.0), 7.5, Vector2(size.x - 11.0, 11.0), TBIns.green(), TBIns.green(), 7.5); draw_polyline(PackedVector2Array([Vector2(size.x - 14.5, 11.0), Vector2(size.x - 12.0, 14.0), Vector2(size.x - 7.5, 8.0)]), TBTokens.P_NIGHT if not hc else TBTokens.c("paper_0"), 1.8, true)

## the wonders a player holds, side by side (the head of the award)
class Row extends Control:
	var list: PackedInt32Array; var year := 0; var _k := 1.0
	func _init(ids: PackedInt32Array, y: int, high: float) -> void:
		list = ids; year = y; custom_minimum_size = Vector2(200, high); size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	func _ready() -> void: TBFx.run(self, 1.1, func(k: float): _k = k; queue_redraw())
	func _draw() -> void:
		var n: int = mini(list.size(), 7)
		if n == 0: return
		if not TBTokens.is_hc(): Scene.dusk(self, minf(1.0, _k * 2.0))
		if n == 1 and size.y > 120.0: TBMapWonders.stage(self, list[0], year, Rect2(20.0, 12.0 + 12.0 * (1.0 - _k), size.x - 40.0, size.y - 24.0), TBTokens.with_a(Color.WHITE, TBIns.ease3(_k))); return
		var w: float = minf(size.y * 0.98, (size.x - 16.0) / (0.62 * (n - 1) + 1.0)); var x0: float = (size.x - w * (0.62 * (n - 1) + 1.0)) * 0.5
		for j in n: 
			var k: float = TBIns.ease3(clampf(_k * 1.9 - 0.9 * float(j) / maxf(1.0, n - 1), 0.0, 1.0))                     # one after the other they come up from the ground
			TBMapWonders.paint(self, list[j], year, Rect2(x0 + j * w * 0.62, size.y - w * 0.98 + 16.0 * (1.0 - k) - (4.0 if j % 2 == 0 else 14.0), w, w), TBTokens.with_a(Color.WHITE, k))
