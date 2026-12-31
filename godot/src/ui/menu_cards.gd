## Parts of the menu window's pages (TBMenuHub): the saved-game card with the realm's flag, the topic page of How to play, the honours as medals.
class_name TBMenuCards
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

# ================================================================================================================================ page head
## the head of a page: an emblem on its enamel, the title, a line under it and a rule of brass that fades out
static func head(icon: String, title: String, note: String = "") -> Control:
	var v := K.vbox(6); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := K.hbox(14); v.add_child(row)
	row.add_child(K.ring_icon(icon, 48))
	var col := K.vbox(0); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(col)
	var t := K.title(title, 21); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.custom_minimum_size.x = 40
	col.add_child(t)
	if note != "": col.add_child(TBPanel.para(note, 14, K.DIM))
	v.add_child(TBBzParts.FadeRule.new(3.0))
	return v

# ================================================================================================================================ saved games
## the round mark of a save: the realm's flag in brass; an empty slot is an engraved ring with its number, the autosave has a clock
class SlotMark extends Control:
	var tex: Texture2D
	var label := ""
	var icon := ""
	var dim := false
	func _init(flag: Texture2D, text: String, icon_id: String, off: bool, px: float = 62.0) -> void:
		tex = flag; label = text; icon = icon_id; dim = off
		custom_minimum_size = Vector2(px, px); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var ci := get_canvas_item(); var c := size * 0.5; var d: float = minf(size.x, size.y) - 4.0
		if tex != null:
			if d > 30.0: TBFlags.draw_flag_medal(self, tex, c, d)
			else: TBBz.disc(ci, c, d * 0.5 + 1.0, c, TBTokens.BZ_LO, TBTokens.BZ_LO, d); TBFlags.draw_medal(self, tex, c, d * 0.5 - 0.5)
			if d > 30.0: TBBz.glass(ci, c, d * 0.5 - 4.0, 0.22)
			if icon != "": TBBz.icon_medal(self, icon, c + Vector2(d, d) * 0.34, 22.0)
			return
		var line: Color = TBTokens.with_a(TBTokens.BZ_SCROLL, 0.75 if not dim else 0.4) if not TBTokens.is_hc() else TBTokens.c("ink_0")
		var ink: Color = (TBTokens.BZ_DIM if not dim else TBTokens.BZ_DIM2) if not TBTokens.is_hc() else TBTokens.c("ink_0")
		TBBz.disc(ci, c, d * 0.5, c, TBTokens.BZ_TRACK_BG if not TBTokens.is_hc() else TBTokens.c("paper_1"), TBTokens.BZ_TRACK_BG if not TBTokens.is_hc() else TBTokens.c("paper_1"), d * 0.5)
		TBBz.ring_stroke(ci, c, d * 0.5, 1.2, line)
		TBBz.ticks(ci, c, d * 0.5 - 3.0, 24, 3.0, 6, line)
		if icon != "":
			TBEmblem.draw(self, icon, c, d * 0.42, ink, true); return
		var f: Font = TBKit.titling(700); var z: float = d * 0.42
		TBBz.text(ci, f, Vector2(c.x - TBBz.tw(f, label, z) * 0.5, TBBz.baseline(f, z, c.y - z, z * 2.0)), label, z, ink)

## a figure with its emblem (provinces, soldiers, gold) in the line under a save's name
static func figure(icon: String, text: String) -> Control:
	var h := K.hbox(5); h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(K.glyph(icon, 16, TBTokens.c("ink_1")))
	var l := K.label(text, 14, TBTokens.c("ink_0")); l.add_theme_font_override("font", TBKit.alegreya(700)); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h

static func flag_of(meta: Dictionary) -> Texture2D:
	if not meta.has("code"): return null
	var era: String = String(meta.get("era", ""))
	var m: Texture2D = TBFlags.medal(String(meta["code"]), era)
	return m if m != null else TBFlags.texture(String(meta["code"]), int(meta.get("color", 0x808080)), era)

static func year_text(meta: Dictionary) -> String:
	var y: int = int(meta.get("year", 0))
	return "" if y == 0 else TBI18n.year(y)

static func figures(meta: Dictionary) -> Array:
	var out: Array = []
	if meta.has("lands"): out.append(["flag", str(int(meta["lands"]))])
	if meta.has("army"): out.append(["host", K.fmt(float(meta["army"]))])
	if meta.has("gold"): out.append(["treasury", K.fmt(float(meta["gold"]))])
	return out

## one slot. o: slot name, meta (empty = no save), when (text), hint (why it cannot be used / what a press does), number, auto, cb (invalid = not a button)
static func save_card(o: Dictionary) -> TBBzParts.RowBox:
	var meta: Dictionary = o.get("meta", {})
	var cb: Callable = o.get("cb", Callable())
	var full: bool = not meta.is_empty()
	var box := TBBzParts.RowBox.new(12.0, 10.0, cb, false)
	box.fill = TBTokens.BZ_WELL if full else TBTokens.with_a(TBTokens.BZ_WELL, 0.45)
	box.edge = TBTokens.with_a(TBTokens.c("brass"), 0.55) if full and cb.is_valid() else TBTokens.BZ_WELL_LINE
	box.interactive = cb.is_valid(); box.wash = cb.is_valid()
	if not cb.is_valid(): box.focus_mode = Control.FOCUS_NONE; box.mouse_default_cursor_shape = Control.CURSOR_ARROW
	box.custom_minimum_size.y = 96.0
	var row := K.hbox(14); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; box.add_child(row)
	var auto: bool = bool(o.get("auto", false))
	row.add_child(SlotMark.new(flag_of(meta) if full else null, String(o.get("number", "")), "clock" if auto else "", not cb.is_valid()))
	var col := K.vbox(2); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_SHRINK_CENTER; col.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(col)
	var top := K.hbox(10); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.add_child(top)
	var name_: String = TBI18n.nation(String(meta.get("nation", ""))) if full else String(o["slot"])
	var t := K.title(name_, 17, TBTokens.c("ink_0") if full else K.DIM); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.custom_minimum_size.x = 40
	top.add_child(t)
	if full:
		var sl := K.label(String(o["slot"]), 13, K.DIM); sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if K.text_scale >= 1.6: col.add_child(sl)                                        # the largest text: under the name, or a long realm breaks
		else: top.add_child(sl)
		var era: String = String(meta.get("era", ""))
		var bits: Array = ["%s %d" % [T.call("turn"), int(meta.get("turn", 0))]]
		if year_text(meta) != "": bits.append(year_text(meta))
		if era != "" and TBI18n.has_key("era_" + era): bits.append(T.call("era_" + era))
		col.add_child(TBPanel.para(" · ".join(bits), 14, K.DIM))
		var low := HFlowContainer.new(); low.add_theme_constant_override("h_separation", 14); low.add_theme_constant_override("v_separation", 2); low.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for f in figures(meta): low.add_child(figure(f[0], f[1]))
		if String(o.get("when", "")) != "":
			var w := K.label(String(o["when"]), 13, K.DIM); w.size_flags_vertical = Control.SIZE_SHRINK_CENTER; low.add_child(w)
		col.add_child(low)
	if String(o.get("hint", "")) != "": col.add_child(TBPanel.para(String(o["hint"]), 13, TBTokens.c("neg") if bool(o.get("bad", false)) else K.DIM))
	TBKit.a11y(box, "%s, %s" % [o["slot"], name_] if full else String(o["slot"]), "button" if cb.is_valid() else "", String(o.get("hint", "")))
	return box

# ================================================================================================================================ how to play
const TOPIC_ICON := {"scale": "people", "mass": "spread", "works": "build", "undo": "back", "aims": "attack", "infamy": "warning", "cb": "terms", "ultimatum": "envoys", "generals": "general", "battle": "wars", "supply": "supply",
	"rulers": "crown", "doctrine": "council", "trade": "trade", "realms": "flag", "history": "path", "victory": "goals", "projects": "develop", "colonies": "colonize", "standing": "star", "agents": "spy"}

## the text of a topic as its sentences: the first one says what it is, the others are points under it. A full stop inside a figure or before a small letter does not end a sentence.
static func sentences(s: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for i in s.length():
		var ch := s[i]
		if ch == "\n":
			if cur.strip_edges() != "": out.append(cur.strip_edges())
			cur = ""; continue
		cur += ch
		if not (ch == "." or ch == "!" or ch == "?") or i + 2 >= s.length() or s[i + 1] != " ": continue
		var nx := s[i + 2]
		var starts: bool = nx != nx.to_lower() or nx >= "0" and nx <= "9"
		if starts and cur.strip_edges().length() > 12: out.append(cur.strip_edges()); cur = ""
	if cur.strip_edges() != "": out.append(cur.strip_edges())
	return out

class Point extends Control:                   # the lozenge before a point
	func _init() -> void:
		custom_minimum_size = Vector2(10, ceilf(TBKit.alegreya(400).get_height(TBKit.fs(16)))); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	func _draw() -> void:
		var c := Vector2(5.0, size.y * 0.52); var r := 3.6
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), TBTokens.ink_for(TBTokens.c("brass_lt")))

const TOPIC_PIC := {"scale": "harvest", "mass": "war", "works": "industry", "undo": "learn", "aims": "war", "infamy": "burn", "cb": "court", "ultimatum": "pact", "generals": "triumph", "battle": "war", "supply": "frontier",
	"rulers": "court", "doctrine": "court", "trade": "trade", "realms": "triumph", "history": "learn", "victory": "triumph", "projects": "industry", "colonies": "voyage", "standing": "pact", "agents": "unrest"}
static func topic(v: Control, id: String) -> void:
	var tex: Texture2D = null                                                 # the page opens with a painting of what it is about; the running age does not matter here
	if not TBTokens.is_hc() and K.text_scale < 1.4 and not K.narrow(): tex = TBScenes.named(String(TOPIC_PIC.get(id, "court")), 3 + TOPIC_PIC.keys().find(id) % 2, "europe", 5 + TOPIC_PIC.keys().find(id))
	if tex == null: v.add_child(head(String(TOPIC_ICON.get(id, "info")), T.call("codex_" + id + "_t")))
	else:
		var ph := TBPic.Head.new(tex, 210.0); var row0 := K.hbox(14); row0.size_flags_vertical = Control.SIZE_SHRINK_END; row0.mouse_filter = Control.MOUSE_FILTER_IGNORE; ph.add_child(row0)
		row0.add_child(K.ring_icon(String(TOPIC_ICON.get(id, "info")), 48))
		var tt := K.title(T.call("codex_" + id + "_t"), 24, TBTokens.P_BONE); tt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tt.size_flags_vertical = Control.SIZE_SHRINK_CENTER; tt.custom_minimum_size.x = 40
		row0.add_child(tt); v.add_child(ph)
	var parts := sentences(T.call("codex_" + id + "_b"))
	var gap := Control.new(); gap.custom_minimum_size.y = 2.0; v.add_child(gap)
	for i in parts.size():
		if i == 0:
			var lead := TBPanel.para(parts[0], 18, TBTokens.c("ink_0")); lead.add_theme_font_override("font", TBKit.alegreya(500)); v.add_child(lead)
			var g2 := Control.new(); g2.custom_minimum_size.y = 2.0; v.add_child(g2)
			continue
		var row := K.hbox(8); row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(Point.new()); row.add_child(TBPanel.para(parts[i], 16, K.TEXT))
		v.add_child(row)

# ================================================================================================================================ honours
## a medal: the emblem on enamel in a star of brass rays when it is earned; dark glass with a small lock while it is not
class Medal extends Control:
	var icon := ""
	var got := false
	func _init(icon_id: String, earned: bool, px: float = 68.0) -> void:
		icon = icon_id; got = earned
		custom_minimum_size = Vector2(px, px); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var ci := get_canvas_item(); var c := size * 0.5; var R: float = minf(size.x, size.y) * 0.5 - 1.0
		var hc: bool = TBTokens.is_hc()
		if got and not hc:
			for k in 2:                                       # two crossed stars of rays, the longer one behind
				var pts := PackedVector2Array(); var cols := PackedColorArray(); var n := 16
				for i in n * 2:
					var a: float = PI * float(i) / n + (PI / n if k == 0 else 0.0); var r: float = (R if k == 1 else R * 0.93) if i % 2 == 0 else R * 0.74
					pts.append(c + Vector2.from_angle(a) * r)
					var lit: float = clampf(0.5 - 0.5 * sin(a), 0.0, 1.0)
					cols.append(TBTokens.BZ_LO.lerp(TBTokens.BZ_PRI_HA, (0.25 + 0.75 * lit) * (0.7 if k == 0 else 1.0)))
				TBBz.poly_g(ci, pts, cols)
		TBBz.icon_medal(self, icon, c, R * (1.34 if got else 1.24), 0.0, not got)
		if not got:
			var lc := c + Vector2(R, R) * 0.52
			TBBz.disc(ci, lc, 9.5, lc, TBTokens.BZ_TRACK_BG if not hc else TBTokens.c("paper_0"), TBTokens.BZ_TRACK_BG if not hc else TBTokens.c("paper_0"), 9.5)
			TBBz.ring_stroke(ci, lc, 9.5, 1.0, TBTokens.BZ_SCROLL if not hc else TBTokens.c("ink_0"))
			TBEmblem.draw(self, "lock", lc, 11.0, TBTokens.BZ_DIM if not hc else TBTokens.c("ink_0"), true)

## the row of small stones over the honours page: one for each, gold when earned
class Stones extends Control:
	var flags: Array = []
	func _init(list: Array) -> void:
		flags = list; custom_minimum_size = Vector2(120, 16); size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var n := flags.size(); if n == 0: return
		var step: float = minf(size.x / float(n), 24.0); var cy := size.y * 0.5; var r: float = minf(5.6, step * 0.42)
		for i in n:
			var c := Vector2(step * (float(i) + 0.5), cy)
			var p := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
			var on: bool = flags[i]
			if on: draw_colored_polygon(p, TBTokens.ink_for(TBTokens.c("brass_lt")))
			p.append(p[0]); draw_polyline(p, TBTokens.ink_for(TBTokens.c("brass_lt")) if on else (TBTokens.BZ_SCROLL if not TBTokens.is_hc() else TBTokens.c("ink_1")), 1.0, true)

## prog: [value, goal, unit] or []
static func honour(id: String, icon: String, got: bool, year: String, prog: Array) -> Control:
	var box := TBBzParts.RowBox.new(12.0, 10.0, Callable(), false)
	box.interactive = false; box.wash = false; box.focus_mode = Control.FOCUS_NONE; box.mouse_default_cursor_shape = Control.CURSOR_ARROW
	box.fill = TBTokens.BZ_WELL if got else TBTokens.with_a(TBTokens.BZ_WELL, 0.45)
	box.edge = TBTokens.with_a(TBTokens.c("brass"), 0.8) if got else TBTokens.BZ_WELL_LINE
	box.custom_minimum_size.y = 92.0; box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := K.hbox(14); box.add_child(row)
	row.add_child(Medal.new(icon, got))
	var col := K.vbox(2); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(col)
	var nm := K.title(T.call("honour_" + id), 17, TBTokens.c("ink_0") if got else TBTokens.c("ink_1"))
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL; nm.custom_minimum_size.x = 40
	col.add_child(nm)
	col.add_child(TBPanel.para(T.call("honour_" + id + "_d"), 14, K.DIM))
	if got: col.add_child(TBPanel.para(T.call("earned_year", {"y": year}), 14, TBTokens.c("pos")))
	elif prog.size() == 3:
		var pr := K.hbox(10)
		var mt := K.Meter.new(clampf(float(prog[0]) / float(prog[1]) * 100.0, 0.0, 100.0), TBTokens.c("brass_ink")); mt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pr.add_child(mt); pr.add_child(K.num("%s / %s" % [K.fmt(minf(float(prog[0]), float(prog[1]))), K.fmt(float(prog[1]))], 13, K.DIM))
		col.add_child(pr)
	TBKit.a11y(box, T.call("honour_" + id), "", T.call("earned_year", {"y": year}) if got else T.call("locked"))
	return box
