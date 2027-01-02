## The Hall of Honours (docs/OBJECTIVES.md): the player's own book over all games. The rank; the cabinets of medals; the deeds of history age by age, each with its story and, from the title, a way straight
## into the age and nation where it can be done; the records. Built into the Honours page of the menu window (TBMenuHub). View only.
## ctx: cfg, g (running game or null), world, on_deed(era, tags) (only from the title)
class_name TBHall
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
const GP = preload("res://src/ui/goal_parts.gd")
static var T: Callable = TBI18n.T
static var mem: Dictionary = {"page": "medals", "era": "", "deed": ""}

static func build(v: VBoxContainer, ctx: Dictionary, wide: bool) -> void:
	TBDeeds.ensure()
	v.add_child(_rank(ctx["cfg"]))
	var page := K.vbox(10); page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var draw := func() -> void:
		for c in page.get_children(): page.remove_child(c); c.queue_free()
		match String(mem["page"]):
			"deeds": _deeds(page, ctx)
			"records": _records(page, ctx)
			_: _medals(page, ctx, wide)
	var cfg: Dictionary = ctx["cfg"]
	v.add_child(K.segmented([["medals", "%s  %d / %d" % [T.call("hall_medals"), TBHonours.count(cfg), TBHonours.total(cfg)]], ["deeds", "%s  %d / %d" % [T.call("hall_deeds"), TBHonours.deed_count(cfg), TBDeeds.LIST.size()]], ["records", T.call("hall_records")]], String(mem["page"]), func(id: String): mem["page"] = id; draw.call(), true))
	v.add_child(page)
	draw.call()

## the gold of a small line; ink where the page is light (high contrast)
static func gilt() -> Color: return TBTokens.c("ink_1") if TBTokens.is_hc() else TBTokens.c("brass_lt")

static func _cap(s: String, px: int, col: Color) -> Label:
	var l := TBPanel.para(s, px, col); l.add_theme_font_override("font", K.titling(700)); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l

## the rank: its medal, its name, how far the next one is
static func _rank(cfg: Dictionary) -> Control:
	var r := TBHonours.rank(cfg); var i: int = r[0]; var h := K.hbox(16); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(GP.Medal.new("crown", clampi(1 + i / 3, 1, 3), i > 0, 92.0))
	var c := K.vbox(4); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(c)
	c.add_child(_cap(T.call("rank_%d" % i), 24, TBTokens.c("ink_0")))
	c.add_child(Bar.new(1.0 if int(r[2]) == 0 else float(r[1]) / float(r[2])))
	var foot := K.hbox(10); c.add_child(foot)
	var a := TBPanel.para(T.call("gr_points", {"k": TBHonours.points(cfg)}), 15, TBTokens.c("ink_0")); a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot.add_child(a)
	var b := TBPanel.para(T.call("gl_top_rank") if int(r[2]) == 0 else T.call("gl_points_next", {"k": int(r[2]) - int(r[1])}), 15, K.DIM); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; foot.add_child(b)
	return h

class Bar extends Control:
	var f := 0.0
	func _init(frac: float, high: float = 8.0) -> void: f = clampf(frac, 0.0, 1.0); custom_minimum_size = Vector2(60, high); size_flags_horizontal = Control.SIZE_EXPAND_FILL; size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void: TBIns.tube(get_canvas_item(), Rect2(Vector2.ZERO, size), f, TBIns.gold())

## a painting cut to a small plate
class Cut extends Control:
	var tex: Texture2D
	func _init(t: Texture2D, w: float, h: float) -> void: tex = t; custom_minimum_size = Vector2(w, h); size_flags_vertical = Control.SIZE_SHRINK_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	func _draw() -> void:
		if tex == null: return
		TBScenes.cover_shape(self, Rect2(Vector2.ZERO, size), TBBz.scoop(0, 0, size.x, size.y, 5.0), tex); TBPic.rim(get_canvas_item(), Rect2(Vector2.ZERO, size), 5.0)

# ================================================================================================================================ medals
static func _medals(page: VBoxContainer, ctx: Dictionary, wide: bool) -> void:
	var cfg: Dictionary = ctx["cfg"]; var got: Dictionary = cfg.get("honours", {}); var g: TBGame = ctx.get("g", null)
	var secret := TBHonours.found(cfg)
	for s in TBHonours.SETS + (["hidden"] if not secret.is_empty() else []):
		var mine: Array = (TBHonours.LIST + secret).filter(func(it): return String(it[3]) == s); var k: int = mine.filter(func(it): return got.has(it[0])).size()
		page.add_child(K.head("%s   %d / %d" % [T.call("hset_" + s), k, mine.size()]))
		var grid := GridContainer.new(); grid.columns = 2 if wide else 1; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 18); grid.add_theme_constant_override("v_separation", 10); page.add_child(grid)
		for it in mine: grid.add_child(_medal(it, got, cfg, g))

static func _medal(it: Array, got: Dictionary, cfg: Dictionary, g: TBGame) -> Control:
	var id := String(it[0]); var won := got.has(id); var h := K.hbox(12); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(GP.Medal.new(String(it[1]), int(it[2]), won, 64.0))
	var c := K.vbox(1); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(c)
	c.add_child(_cap(T.call("honour_" + id), 17, TBTokens.c("ink_0") if won else TBTokens.c("ink_1")))
	c.add_child(TBPanel.para(T.call("honour_" + id + "_d", {"k": TBWonders.count()}), 15, K.TEXT if won else K.DIM))
	var need: float = float(it[4]); var yr := String(got.get(id, ""))
	if won and yr != "": c.add_child(TBPanel.para(T.call("earned_year", {"y": yr}), 14, gilt()))
	elif not won and need > 1.0:
		var hv: float = minf(need, TBHonours.have(g, cfg, id)); var row := K.hbox(10); c.add_child(row)
		row.add_child(Bar.new(hv / need, 5.0)); var n := K.num("%s / %s" % [K.fmt(hv), K.fmt(need)], 14, TBTokens.c("ink_1")); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(n)
	TBKit.a11y(h, T.call("honour_" + id), "", T.call("honour_" + id + "_d", {"k": TBWonders.count()}))
	return h

# ================================================================================================================================ deeds
static func _deeds(page: VBoxContainer, ctx: Dictionary) -> void:
	var book: Dictionary = (ctx["cfg"] as Dictionary).get("deeds", {})
	for era in TBNewGame.ERAS.slice(1) + ["modern"]:                             # oldest first
		var mine: Array = TBDeeds.LIST.filter(func(d): return String(d["era"]) == era)
		if mine.is_empty(): continue
		var slot := K.vbox(4); slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL; slot.set_meta("era", era); page.add_child(slot)
		_era(slot, page, era, mine, book, ctx)

static func _era(slot: VBoxContainer, page: Control, era: String, mine: Array, book: Dictionary, ctx: Dictionary) -> void:
	for c in slot.get_children(): slot.remove_child(c); c.queue_free()
	var is_open: bool = String(mem["era"]) == era; var k: int = mine.filter(func(d): return book.has(d["id"])).size()
	slot.set_meta("fill", func(): _era(slot, page, era, mine, book, ctx))
	var b := TBBzParts.RowBox.new(10.0, 7.0, func():
		var was := String(mem["era"]); mem["era"] = "" if was == era else era; mem["deed"] = ""
		for s in page.get_children(): if String(s.get_meta("era", "")) in [was, era]: (s.get_meta("fill") as Callable).call(), false)
	slot.add_child(b); b.selected = is_open
	var h := K.hbox(14); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(h)
	if not TBTokens.is_hc() and K.text_scale < 1.6: h.add_child(Cut.new(TBScenes.small(String(TBScenes.ERA_ART.get(era, ""))), 116.0, 58.0))
	var c := K.vbox(5); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(c)
	c.add_child(_cap(T.call("era_" + era), 19, TBTokens.c("ink_0"))); c.add_child(Bar.new(float(k) / float(mine.size()), 6.0))
	var n := K.num("%d / %d" % [k, mine.size()], 18, TBTokens.c("ink_0")); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; n.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(n)
	TBKit.a11y(b, "%s, %d / %d" % [T.call("era_" + era), k, mine.size()], "button")
	if not is_open: return
	var names := _names(era, ctx)
	for d in mine:
		var s2 := K.vbox(0); s2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s2.set_meta("deed", String(d["id"])); slot.add_child(s2)
		_deed(s2, slot, d, book, names, ctx)

## who a tag is called in that age
static func _names(era: String, ctx: Dictionary) -> Dictionary:
	var out := {}; var w: TBWorld = ctx.get("world", null)
	if w != null: for i in w.nat_code.size(): out[w.nat_code[i]] = w.nat_name[i]
	if era != "modern": for n in TBWorld.load_era("res://data", era).get("nations", []): out[String(n["id"])] = String(n["name"])
	return out

static func who(d: Dictionary, names: Dictionary) -> String:
	if (d["tags"] as Array).is_empty(): return T.call("hall_anyone")
	var ls := PackedStringArray()
	for t in d["tags"]: if names.has(t): ls.append(TBI18n.nation(names[t]))
	return ", ".join(ls.slice(0, 4))

static func _deed(s: VBoxContainer, slot: Control, d: Dictionary, book: Dictionary, names: Dictionary, ctx: Dictionary) -> void:
	for c in s.get_children(): s.remove_child(c); c.queue_free()
	var id := String(d["id"]); var did := book.has(id); var is_open: bool = String(mem["deed"]) == id
	s.set_meta("fill", func(): _deed(s, slot, d, book, names, ctx))
	var b := TBBzParts.RowBox.new(12.0, 6.0, func():
		var was := String(mem["deed"]); mem["deed"] = "" if was == id else id
		for x in slot.get_children(): if x.has_meta("deed") and String(x.get_meta("deed")) in [was, id]: (x.get_meta("fill") as Callable).call(), false)
	b.fill = TBTokens.BZ_WELL if is_open else Color.TRANSPARENT; s.add_child(b)
	var v := K.vbox(10); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(v)
	var h := K.hbox(12); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(h)
	h.add_child(GP.Medal.new(String(d["i"]), int(d["g"]), did, 52.0 if not is_open else 84.0))
	var c2 := K.vbox(0); c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c2.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c2.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(c2)
	c2.add_child(_cap(TBGoalText.deed_name(d), 17 if not is_open else 20, TBTokens.c("ink_0") if did or is_open else TBTokens.c("ink_1")))
	var sub := TBPanel.para("%s  ·  %s" % [TBGoalText.deed_year(d), who(d, names)], 14, K.DIM); sub.mouse_filter = Control.MOUSE_FILTER_IGNORE; c2.add_child(sub)
	if did:
		var en: Dictionary = TBHonours.deed_entry({"deeds": book}, id)
		h.add_child(GP.Ring.new(1.0, true, 26.0))
		if en.has("y"): sub.text += "  ·  " + String(T.call("earned_year", {"y": TBI18n.year(int(en["y"]))}))
	TBKit.a11y(b, TBGoalText.deed_name(d), "button", TBGoalText.deed_story(d))
	if not is_open: return
	if not TBTokens.is_hc() and K.text_scale < 1.4:
		var tex := TBDeedPics.big(d, null)
		if tex != null: var ct := Cut.new(tex, 200.0, 168.0); ct.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_child(ct); v.move_child(ct, 0)
	var st := TBPanel.para(TBGoalText.deed_story(d), 17, K.TEXT); st.add_theme_font_override("font", K.alegreya(500)); v.add_child(st)
	for r in d["c"]: v.add_child(TBPanel.para(TBGoalText.ask(r, names), 15, TBTokens.c("ink_0")))
	if ctx.has("on_deed"):
		var go := K.button(T.call("hall_play"), func(): (ctx["on_deed"] as Callable).call(String(d["era"]), d["tags"]), true); go.size_flags_horizontal = Control.SIZE_SHRINK_END; v.add_child(go)
	TBFx.tween(b, {"modulate:a": 1.0}, 0.22, TBFx.LIGHT, {"modulate:a": 0.3})

# ================================================================================================================================ records
static func _records(page: VBoxContainer, ctx: Dictionary) -> void:
	var rec: Dictionary = (ctx["cfg"] as Dictionary).get("records", {})
	if rec.is_empty(): page.add_child(TBPanel.empty_state("annals", T.call("hall_records"), T.call("hall_no_records"))); return
	for k in [["lands", "flag"], ["renown", "trophy"], ["deeds", "annals"], ["turns", "clock"]]:
		if not (rec.get(k[0]) is Dictionary): continue
		var r: Dictionary = rec[k[0]]; var h := K.hbox(14); page.add_child(h); var names := _names(String(r.get("e", "modern")), ctx)
		h.add_child(GP.Medal.new(k[1], 3, true, 64.0))
		var c := K.vbox(1); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(c)
		c.add_child(_cap(T.call("hall_rec_" + k[0]), 18, TBTokens.c("ink_0")))
		c.add_child(TBPanel.para("%s, %s" % [TBI18n.nation(String(names.get(r.get("n", ""), r.get("n", "")))), TBI18n.year(int(r.get("y", 0)))], 15, K.DIM))
		var n := K.num(K.fmt(float(r["v"])), 28, TBTokens.c("ink_0")); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(n)

# ================================================================================================================================ the title
## the deed put before the player today: one still to be done that belongs to a nation; another every day
static func today(cfg: Dictionary) -> Dictionary:
	TBDeeds.ensure()
	var open: Array = TBDeeds.LIST.filter(func(d): return not (d["tags"] as Array).is_empty() and not TBHonours.has_deed(cfg, String(d["id"])))
	return {} if open.is_empty() else open[absi(hash("deed%d" % int(Time.get_unix_time_from_system() / 86400.0))) % open.size()]

## its plate under the title's menu; pressed, it opens the Hall at that deed
static func invite(d: Dictionary, w: float, u: float, cb: Callable) -> Control:
	var b := TBBzParts.RowBox.new(8.0 * u, 6.0 * u, func(): mem = {"page": "deeds", "era": String(d["era"]), "deed": String(d["id"])}; cb.call(), false)
	b.custom_minimum_size.x = w; b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; b.fill = TBTokens.with_a(TBTokens.BZ_WELL, 0.72)
	var h := K.hbox(int(12.0 * u)); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(h)
	if not TBTokens.is_hc(): h.add_child(Cut.new(TBDeedPics.small(d, null), 86.0 * u, 56.0 * u))
	var c := K.vbox(0); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(c)
	for l in [[T.call("hall_try"), 13.0, gilt()], [TBGoalText.deed_name(d), 15.0, TBTokens.c("ink_0")], [T.call("era_" + String(d["era"])), 13.0, K.DIM]]:
		var lb: Label = _cap(l[0], int(float(l[1]) * u), l[2]) if float(l[1]) > 14.0 else TBPanel.para(l[0], int(float(l[1]) * u), l[2]); lb.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.add_child(lb)
	TBKit.a11y(b, "%s: %s" % [T.call("hall_try"), TBGoalText.deed_name(d)], "button")
	return b
