## Map hover tooltip (art bible 5.3 / 7.5): a dark furniture plate with at most four lines: flag + place, owner and relation
## (icon + word, never colour alone), army and terrain, and in an armed state the attack outcome.
class_name TBMapTip
extends PanelContainer

const CC = preload("res://src/ui/cmd_card.gd")
const D = preload("res://src/engine/data.gd")
static var T: Callable = TBI18n.T

var _flag: TextureRect
var _name: Label
var _rel: Label
var _army: Label
var _note: Label
var _lens: Label
var _rel_glyph: Control
var _glyph_id := ""
var _glyph_tok := "foreign_bar"

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50
	var box := CC.plate("bar_0", "rule_dark", TBTokens.CUT)
	box.fill_a = 0.96
	box.content_margin_left = 15; box.content_margin_right = 15; box.content_margin_top = 12; box.content_margin_bottom = 11      # the demo tip: padding 12 15 11
	custom_minimum_size = Vector2(190, 0)
	add_theme_stylebox_override("panel", box)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2)
	add_child(v)
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 6); v.add_child(top)
	_flag = TextureRect.new(); _flag.custom_minimum_size = Vector2(24, 16); _flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _flag.stretch_mode = TextureRect.STRETCH_SCALE
	_flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_flag)
	_name = _lab("brass_lt", TBKit.tracked(TBKit.display(), 2) if TBFrame.bezel else TBKit.body_b(), 13); top.add_child(_name)       # Cinzel 700 12.5, .16em, hi
	var rel := HBoxContainer.new(); rel.add_theme_constant_override("separation", 4); v.add_child(rel)
	_rel_glyph = Control.new(); _rel_glyph.custom_minimum_size = Vector2(14, 16); _rel_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rel_glyph.draw.connect(func(): if _glyph_id != "": CC.glyph(_rel_glyph, _glyph_id, _rel_glyph.size * 0.5, 13.0, CC.tk(_glyph_tok), 1.4))
	rel.add_child(_rel_glyph)
	_rel = _lab("smoke", TBKit.body(), 15); rel.add_child(_rel)
	_army = _lab("smoke", TBKit.body(), 15); v.add_child(_army)
	_lens = _lab("ink_1", TBKit.mono(), 11); v.add_child(_lens)      # the demo's key line: JetBrains Mono 10.5, #8d826a
	_note = _lab("cream", TBKit.body_b(), 15); v.add_child(_note)

func _lab(tok: String, f: Font, size: int = 14) -> Label:
	var l := CC.label("", size, tok, f)
	return l

## `country_level`: zoomed out, another country's land is only a country: its flag, name and relation, no district name, army or terrain (those come when you zoom in)
func show_for(g: TBGame, p: int, flow: TBOrderFlow, country_level: bool = false) -> void:
	var o := g.owner[p]
	var me := g.human_id
	country_level = country_level and o != 0 and o != me
	_name.text = TBKit._cap(g.dname(o) if country_level else TBI18n.place_short(g.pname(p)))
	_flag.visible = o != 0
	if o != 0: _flag.texture = TBFlags.texture(g.nat_code[o], g.color[o])
	_glyph_id = ""; _glyph_tok = "foreign_bar"
	if o == 0: _rel.text = T.call("neutral")
	elif o == me: _rel.text = "%s · %s" % [g.dname(o), T.call("cc_tag_own")]
	else:
		var r := g.get_rel(me, o)
		var words := ["rel_peace", "cc_tag_war", "rel_nap", "rel_ally", "rel_marriage"]
		_rel.text = "%s · %s" % [g.dname(o), T.call(words[clampi(r, 0, 4)])]
		if r == D.REL_WAR: _glyph_id = "swords"; _glyph_tok = "neg_bar"
		elif r == D.REL_ALLY or r == D.REL_NAP: _glyph_id = "link"; _glyph_tok = "info_bar"
	_rel_glyph.visible = _glyph_id != ""
	_rel_glyph.queue_redraw()
	if country_level:
		var r2 := g.get_rel(me, o)
		var words2 := ["rel_peace", "cc_tag_war", "rel_nap", "rel_ally", "rel_marriage"]
		_rel.text = T.call(words2[clampi(r2, 0, 4)])
		_army.visible = false; _lens.visible = false; _note.visible = false
		if not visible and TBKit.motion_ok():
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, 0.1)
		visible = true
		reset_size()
		return
	_army.visible = true
	var seen: bool = TBVision.sees(g, p)                                  # an army out of sight is not shown (fog of war, rules >= 1)
	_army.text = "%s · %s" % [(T.call("army") + " " + TBKit.fmt(g.army[p])) if seen else T.call("army_unknown"), T.call("t_" + D.TERRAIN_ID[g.terrain[p]])]
	var lt: String = flow.map.lenses.describe(p) if (flow != null and flow.map != null and flow.map.lenses != null) else ""
	_lens.visible = lt != ""; _lens.text = lt                     # the active lens value in words (colour is never the only carrier)
	_note.visible = false
	var pv: Dictionary = flow.hover_result(p) if flow != null else {}
	if not pv.is_empty():
		_note.visible = true
		_note.text = T.call("cc_hover_win", {"k": int(pv.get("hold", 0))}) if pv.get("win", false) else T.call("cc_hover_lose", {"a": int(pv.get("lost", 0))})
		if pv.get("win", false) and pv.get("trapped", false): _note.text += " · " + T.call("why_trapped")
		_note.add_theme_color_override("font_color", CC.tk("pos_bar") if pv.get("win", false) else CC.tk("neg_bar"))
	if not visible and TBKit.motion_ok():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.1)
	visible = true
	reset_size()
