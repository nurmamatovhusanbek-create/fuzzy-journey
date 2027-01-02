## Modal container system (design/ux/modal-system.md): ONE factory for the three presentations and one pop-stack.
##   DIALOG  centred card over a scrim (blocking, one screen): events, confirms, pass-device, briefing, tutorial, game over
##   DRAWER  right-rail drawer on landscape / bottom sheet on portrait; non-modal, the map stays live (Budget, Annals, Council)
##   PANEL   wide panel on landscape (two columns) / full-screen page with a header Back arrow on portrait (Nations, Menu hub, New game, Decisions)
## Anatomy everywhere: header (glyph, title, context chip, X) / optional tab row / scrolling body / pinned footer (no Back button).
## Android Back, Esc and X share TBPanel.pop(). Plain panels carry no ornament; only `hero` dialogs use the hero sheet.
class_name TBPanel
extends RefCounted

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

enum Kind { DIALOG, DRAWER, PANEL }
const DRAWER_TOP := 56            ## drawer top = bottom edge of the top bar (HUD may raise it)
const DRAWER_BOTTOM := 108        ## drawer ends above End Turn (80 seal + 16 margin + 12 gap)
const SHEET_BOTTOM := 88          ## portrait sheet rises above the dock rail and End Turn
## windows the player moved or resized, by screen key: {key: {x, y, w, h}} (kept in the settings file by the interface)
static var win_mem: Dictionary = {}
static var win_changed: Callable = Callable()
const Z_WINDOW := 20             ## draw layer of a non-modal window: above the map and its labels, below the End Turn dial (40) and every modal (80)
static var drawer_opened_fn: Callable           ## called when a side drawer opens (the HUD hides the inspector when the two cannot share the width)
const RAIL_CLEAR := 210.0         ## a window never starts left of this: the left rail and its words
static var seal_rect_fn: Callable             ## () -> Rect2 : the End Turn dial with its label (the HUD)
static var right_floor_fn: Callable            ## () -> float : the lowest y a window docked at the right may reach (the HUD: above the End Turn seal)
static var drawer_rect_fn: Callable             ## () -> Rect2 : the HUD's drawer slot (right of the rail), null rect = use the legacy right-hand slot
const SNAP_LOW := 0.56
const SNAP_HIGH := 0.92

## everything a caller needs about an open container
class Handle extends RefCounted:
	var head_art := false              # the head shows a picture
	var root: Control
	var holder: Control
	var backdrop: ColorRect
	var card: PanelContainer
	var kind := 0
	var form := "dialog"                 # dialog | drawer | sheet | panel | page
	var wide := false
	var hero := false
	var announce := false                # the announcement presentation of a plain dialog: medallion, centred title and rule, wider card, centred buttons
	var modal := true
	var dismissable := true
	var on_back := Callable()            # returns true when it consumed a Back press (drill-in inside the screen)
	var on_dismiss := Callable()         # called after X / Esc / Back closed it (not after close())
	var focus_target: Control
	var head: Control
	var back_btn: Control
	var title_label: Label
	var sub_label: Label                 # the italic subtitle under the title (bezel header)
	var bz_w := 0.0                      # bezel: card width in units (the demo's per-screen widths)
	var bz_h := 0.0                      # bezel: maximum card height in units (0 = the demo's panel height)
	var bz_pos := Vector2(-1, -1)        # bezel: fixed top-left (tests, specimen sheets); (-1, -1) = docked by `dock`
	var movable := false                 # a non-modal window: dragged by its header, resized from its right / bottom edge and corner, remembered per screen
	var mem_key := ""
	var user_pos := Vector2(-1, -1)      # where the player put the window (-1 = docked by `dock`)
	var user_size := Vector2(-1, -1)     # the size the player gave it (-1 = as tall / wide as its content)
	var resizers: Array = []
	var on_forced: Callable = Callable()  # (forced: bool): a screen that sizes a part to its whole content lets go of it while the player sets the height
	var give: Control                    # the picture of the window: it takes what the words and the buttons leave, between `give_min` and `give_max`
	var give_min := 96.0
	var give_max := 290.0
	var dock := "left"                   # bezel: left (next to the rail) | right | center
	var bz := false                      # drawn as the demo's plate
	var phone := false                   # the demo's phone metrics (a landscape viewport shorter than 560 units)
	var chip_slot: HBoxContainer
	var action_slot: HBoxContainer
	var tabs_slot: PanelContainer
	var tabs_ctl: Control
	var scroll: ScrollContainer
	var body_wrap: MarginContainer
	var body: VBoxContainer
	var footer_wrap: Control
	var footer: BoxContainer
	var handle_ctl: Control
	var head_row: HBoxContainer          # header row (tabs and actions move into it on short screens)
	var short := false                   # viewport height < 480u: page presentation, merged header, no footer
	var pinned: VBoxContainer            # split dialogs: choices pinned beside / beneath the scrolling narrative
	var pinned_sc: ScrollContainer
	var split_wide := false
	var narrow := false                  # viewport narrower than 480u: footer buttons may wrap
	var snap := 0.56
	var pad := 24
	var fit_pending := false
	var stage: Array = []                # the entrance tweens still running (B1 staging)
	var stage_end: Array = []            # [node, property path, end value]: what "any click completes it" sets
	var closing := false                 # fading out (0.15 s); already gone for every other purpose
	func is_open() -> bool: return is_instance_valid(root) and not root.is_queued_for_deletion() and not closing
	func close() -> void:
		if not is_open(): return
		if form == "dialog" and bz and modal and TBFx.on(TBFx.LIGHT) and root.is_inside_tree(): TBPanel._fade_close(self)
		else: root.queue_free()
	func set_title(t: String) -> void:
		if title_label != null: title_label.text = t; title_label.tooltip_text = t
	func set_sub(t: String) -> void:
		if sub_label != null: sub_label.text = t; sub_label.visible = t != ""
	func set_chip(c: Control) -> void:
		if narrow and K.text_scale >= 1.4:               # no room for a context chip in the header at large text
			if c != null: c.queue_free()
			return
		for ch in chip_slot.get_children(): ch.queue_free()
		if c != null: chip_slot.add_child(c)
	func set_tabs(c: Control) -> void:
		for ch in tabs_slot.get_children(): ch.queue_free()
		tabs_ctl = c
		var sc := ScrollContainer.new()               # overflowing tabs scroll sideways (no scrollbar), the active one is kept in view
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true; sc.custom_minimum_size = Vector2(0, 0 if bz else TBKit.touch())
		if bz and body_wrap != null: body_wrap.add_theme_constant_override("margin_top", 12)
		sc.add_child(c); c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if short and head_row != null:                 # short screens: the tabs live in the header row (title, tabs, chip, actions)
			sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head_row.add_child(sc); head_row.move_child(sc, title_label.get_index() + 1)
			title_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			tabs_slot.visible = false
		else:
			tabs_slot.add_child(sc); tabs_slot.visible = true
		(func():
			var tb := c as TBKit.Tabs
			if tb != null and is_instance_valid(sc) and tb._btns.has(tb.current): sc.ensure_control_visible(tb._btns[tb.current])).call_deferred()
	func clear_actions() -> void:
		for c in footer.get_children(): c.queue_free()
		if action_slot != null:
			for c in action_slot.get_children(): c.queue_free()
	## secondary left, primary right (the primary takes the larger share of the free width). Short pages put the actions in the header.
	func actions(secondary: Control, primary: Control) -> void:
		if short and action_slot != null and form == "page":
			if secondary != null: action_slot.add_child(secondary)
			if primary != null: action_slot.add_child(primary)
			return
		for b in [secondary, primary]:                   # long labels wrap instead of widening the card (narrow screens, text size 150 / 200 %)
			if K.text_scale >= 1.4 and b is Button and (b as Button).autowrap_mode == TextServer.AUTOWRAP_OFF: (b as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; (b as Button).clip_text = false
		if footer.vertical and announce:                  # an announcement stacked on purpose: the main control first, each on the axis at its own width
			footer.alignment = BoxContainer.ALIGNMENT_BEGIN
			for b4 in [primary, secondary]:
				if b4 == null: continue
				var c4 := b4 as Control
				c4.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				c4.custom_minimum_size.x = maxf(c4.custom_minimum_size.x, 150.0 if phone else 210.0)
				footer.add_child(c4)
			return
		if footer.vertical:                               # narrow + large text: stacked, the primary first (top)
			for b2 in [primary, secondary]:
				if b2 != null: (b2 as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL; footer.add_child(b2)
			return
		if announce:                                      # an announcement: the buttons sit together on the card's axis, the main one first and larger
			footer.alignment = BoxContainer.ALIGNMENT_CENTER
			for b3 in [primary, secondary]:
				if b3 == null: continue
				var c3 := b3 as Control
				c3.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				c3.custom_minimum_size.x = maxf(c3.custom_minimum_size.x, 150.0 if phone else 210.0)
				c3.custom_minimum_size.y = maxf(c3.custom_minimum_size.y, 40.0 if phone else 46.0)
				footer.add_child(c3)
			return
		if bz:                                            # `.foot{justify-content:space-between}`: buttons keep their own width
			var room: float = minf(bz_w if bz_w > 0.0 else 460.0, TBPanel._vs(self).x - 32.0) - 36.0 - 10.0
			var need := 0.0
			for b0 in [secondary, primary]:
				if b0 == null: continue
				if K.text_scale >= 1.4 and b0 is TBBz.Btn and not (b0 as TBBz.Btn).legacy:          # set to wrap for large text: without a width of its own it would be a strip one word wide
					var bn := b0 as TBBz.Btn
					if not bn._native: bn._go_native()
					bn.custom_minimum_size.x = maxf(bn.custom_minimum_size.x, TBKit.alegreya(700).get_string_size(bn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(bn.fsz())).x + 44.0)
				need += (b0 as Control).custom_minimum_size.x
			if need > room:                               # a narrow screen: the labels wrap instead of pushing the card off the screen
				for b1 in [secondary, primary]:
					if b1 != null and K.text_scale >= 1.4: (b1 as Control).custom_minimum_size.x = 0.0
					if b1 is TBBz.Btn and not (b1 as TBBz.Btn).legacy: (b1 as TBBz.Btn).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; (b1 as TBBz.Btn)._go_native(); (b1 as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if secondary != null: footer.add_child(secondary)
			var sp0 := Control.new(); sp0.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sp0.mouse_filter = Control.MOUSE_FILTER_IGNORE
			footer.add_child(sp0)
			if primary != null: footer.add_child(primary)
			return
		if secondary != null: footer.add_child(secondary)
		var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sp.size_flags_stretch_ratio = 0.35; sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		footer.add_child(sp)
		if primary != null:
			primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL; primary.size_flags_stretch_ratio = 1.0
			if primary is Button and not (primary as Button).text.is_empty():          # never narrower than its own label (+ glyph / padding)
				var pb := primary as Button
				var tw: float = pb.get_theme_font("font").get_string_size(pb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pb.get_theme_font_size("font_size")).x
				pb.custom_minimum_size.x = maxf(pb.custom_minimum_size.x, ceilf(tw) + 64.0)
			footer.add_child(primary)
	## the message of an announcement: a centred lead paragraph (a plain paragraph in the other presentations)
	func lead(text: String) -> Label:
		var l: Label = TBPanel.para(text, 15)
		if announce:
			l = K.label(text, 17 if phone else 21, TBTokens.c("ink_0"))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.custom_minimum_size.x = 40
		body.add_child(l)
		return l
	## a labelled block under the lead: a brass ring glyph, a small tracked label and the words ("what it costs", "ready now"); tone "warn" paints it amber
	func fact(glyph_id: String, label_text: String, text: String, tone: String = "") -> Control:
		var pc := TBPanel.fact_row(glyph_id, label_text, text, tone, phone)
		body.add_child(pc)
		return pc

# ---------------------------------------------------------------------------------------------------------------------------------------
## size profile of the viewport (logical px): P portrait, S short landscape, L landscape phone, D desktop / tablet
## close every open side drawer under `parent` (dialogs stay)
static func close_drawers(parent: Node) -> void:
	for ch in parent.get_children():
		if ch.has_meta("tb_handle") and not ch.is_queued_for_deletion():
			var oh: Handle = ch.get_meta("tb_handle")
			if oh.kind == Kind.DRAWER: oh.close()

static func profile(vs: Vector2) -> String:
	if vs.y > vs.x: return "P"
	if vs.y <= 400.0: return "S"
	if vs.y <= 520.0: return "L"
	return "D"

static func is_portrait(vs: Vector2) -> bool: return vs.y > vs.x

## below this height (logical px) wide panels and drawers become full-screen pages (modal-system.md 5.2)
const SHORT_H := 480.0
static func is_short(vs: Vector2) -> bool: return vs.y < SHORT_H and vs.y <= vs.x

## page presentation (list / detail stacked with a Back arrow): portrait phones and short landscape screens
static func stacked(vs: Vector2) -> bool: return vs.y > vs.x or vs.y < SHORT_H

## hardware input expected (desktop, or a keyboard / pad was used): modals focus their first control so Tab / arrows / Enter work from a cold start
static func wants_focus() -> bool: return TBFrame.kbd_nav or not OS.has_feature("mobile")

static func top(overlay: Node) -> Handle:
	var t: Handle = null
	for ch in overlay.get_children():
		if ch.has_meta("tb_handle") and not ch.is_queued_for_deletion(): t = ch.get_meta("tb_handle")
	return t

## any modal currently open?
static func any_open(overlay: Node) -> bool: return top(overlay) != null

## one step of the back stack: "none" | "back" (consumed inside the screen) | "closed" | "locked" (an answer is required)
static func pop(overlay: Node) -> String:
	var h := top(overlay)
	if h == null: return "none"
	return pop_handle(h)

static func pop_handle(h: Handle) -> String:
	if not h.is_open(): return "none"
	if h.on_back.is_valid() and bool(h.on_back.call()): return "back"
	if not h.dismissable: return "locked"
	h.close(); TBAudio.cue("close")
	if h.on_dismiss.is_valid(): h.on_dismiss.call()
	return "closed"

static func is_top(h: Handle) -> bool:
	var par := h.root.get_parent() if is_instance_valid(h.root) else null
	if par == null: return false
	var t: Handle = top(par)
	return t == h

# ---- keyboard: Esc = pop, Tab / arrows trapped inside modal kinds, [ ] / Ctrl+Tab switch tabs --------------------------------------------
class Guard extends Node:
	var h: Handle
	func _input(e: InputEvent) -> void:
		if TBNegotiate.active and e is InputEventKey and e.pressed:           # a negotiation dial owns the keyboard: any key skips the needle, nothing reaches the panel
			if not e.echo and TBNegotiate.skip_fn.is_valid(): TBNegotiate.skip_fn.call()
			get_viewport().set_input_as_handled(); return
		if h != null and not h.stage.is_empty() and ((e is InputEventKey and e.pressed) or (e is InputEventMouseButton and e.pressed)): TBPanel._stage_finish(h)       # any click or key completes the entrance
		if not (e is InputEventKey) or not e.pressed or e.echo or h == null or not h.is_open() or not TBPanel.is_top(h): return
		var vp := get_viewport()
		if e.is_action_pressed("ui_cancel"):
			TBPanel.pop_handle(h)
			vp.set_input_as_handled(); return
		var f := vp.gui_get_focus_owner()
		var inside: bool = f != null and h.root.is_ancestor_of(f)
		if h.tabs_ctl != null and h.tabs_ctl is TBKit.Tabs and not (f is LineEdit):
			var ke := e as InputEventKey
			var step := 0
			if ke.keycode == KEY_BRACKETRIGHT or (ke.keycode == KEY_TAB and ke.ctrl_pressed and not ke.shift_pressed): step = 1
			elif ke.keycode == KEY_BRACKETLEFT or (ke.keycode == KEY_TAB and ke.ctrl_pressed and ke.shift_pressed): step = -1
			if step != 0:
				var tb: TBKit.Tabs = h.tabs_ctl
				var ids: Array = tb._btns.keys()
				var i: int = ids.find(tb.current)
				tb.select(ids[(i + step + ids.size()) % ids.size()], true)
				vp.set_input_as_handled(); return
		if not h.modal: return
		if e.is_action_pressed("ui_accept") and f != null and not inside:
			vp.set_input_as_handled(); return
		var tab_n: bool = e.is_action_pressed("ui_focus_next")
		var tab_p: bool = e.is_action_pressed("ui_focus_prev")
		var arrow_n: bool = e.is_action_pressed("ui_down") or e.is_action_pressed("ui_right")
		var arrow_p: bool = e.is_action_pressed("ui_up") or e.is_action_pressed("ui_left")
		if not (tab_n or tab_p or arrow_n or arrow_p): return
		if inside and (arrow_n or arrow_p):
			if f is LineEdit or f is TextEdit: return
			if f is Range and (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right")): return
		var nxt: bool = tab_n or arrow_n
		var list: Array = TBKit.focusables(h.root)
		if list.is_empty(): return
		var i2: int = list.find(f) if inside else -1
		var j: int = 0
		if i2 < 0: j = 0 if nxt else list.size() - 1
		else: j = (i2 + (1 if nxt else -1) + list.size()) % list.size()
		(list[j] as Control).grab_focus()
		vp.set_input_as_handled()

# ---------------------------------------------------------------------------------------------------------------------------------------
## Opens a container. opts: width (dialog, default 440), wide (wide dialog 640 on landscape), hero, dismissable, scroll (default true),
## on_back (Callable -> bool), backdrop_dismiss, opaque, focus (Control to focus first), padded (default true), no_close.
static func open(parent: Control, kind: int, title_text: String = "", glyph_id: String = "", opts: Dictionary = {}) -> Handle:
	TBFrame.ensure_watch()
	var h := Handle.new()
	h.kind = kind
	h.hero = bool(opts.get("hero", false))
	h.dismissable = bool(opts.get("dismissable", true))
	h.on_back = opts.get("on_back", Callable())
	h.on_dismiss = opts.get("on_dismiss", Callable())
	var vp0: Vector2 = parent.size if parent.size.x > 1.0 else parent.get_viewport_rect().size
	var portrait := is_portrait(vp0)
	var short := is_short(vp0)
	h.wide = bool(opts.get("wide", false))
	match kind:
		Kind.DIALOG: h.form = "dialog"
		Kind.DRAWER: h.form = "sheet" if portrait else ("page" if (short and not TBFrame.bezel) else "drawer")      # the demo keeps floating windows on a phone in landscape
		_: h.form = "page" if (portrait or (short and not TBFrame.bezel)) else "panel"
	h.modal = kind != Kind.DRAWER or h.form == "page"
	h.movable = TBFrame.bezel and kind != Kind.DIALOG and h.form in ["panel", "drawer"]
	if h.movable: h.modal = false                    # the windows (Nations, Budget, Decrees...) leave the map and the HUD usable: End Turn, the rail, other countries on the map
	h.short = short and h.form in ["page", "dialog"]
	h.narrow = vp0.x < 480.0
	h.pad = 16 if portrait else (12 if short else 24)
	h.bz = TBFrame.bezel
	h.announce = h.bz and kind == Kind.DIALOG and title_text != "" and not h.hero and not h.wide and not (bool(opts.get("split", false))) and not bool(opts.get("classic", false))
	h.bz_w = float(opts.get("w", 0.0)); h.bz_h = float(opts.get("h", 0.0))
	h.dock = String(opts.get("dock", "center" if kind == Kind.DIALOG else "left"))
	h.bz_pos = opts.get("pos", Vector2(-1, -1))
	h.phone = h.bz and K.is_phone(parent)
	if h.bz: h.pad = 14 if h.phone else 22
	# at most one panel: a new drawer / panel replaces the old one (dialogs may stack above a panel)
	if kind != Kind.DIALOG:
		for ch in parent.get_children():
			if ch.has_meta("tb_handle") and not ch.is_queued_for_deletion():
				var oh: Handle = ch.get_meta("tb_handle")
				if oh.kind != Kind.DIALOG: oh.close()
	if h.form == "drawer" and drawer_opened_fn.is_valid(): drawer_opened_fn.call()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP if h.modal else Control.MOUSE_FILTER_IGNORE
	root.set_meta("tb_handle", h)
	root.set_meta("tb_modal", true)
	root.z_index = Z_WINDOW if h.movable else TBTokens.Z_MODAL                  # a modal sits above every HUD tooltip / popover (60-70); a window below the End Turn dial
	h.root = root
	if h.modal and bool(opts.get("scrim", true)):
		var bd := ColorRect.new()
		bd.set_anchors_preset(Control.PRESET_FULL_RECT)
		bd.color = TBTokens.c("table") if bool(opts.get("opaque", false)) else TBTokens.ca("table", 0.55 if h.form == "dialog" else 0.40)
		bd.mouse_filter = Control.MOUSE_FILTER_STOP
		root.add_child(bd); h.backdrop = bd
		if bool(opts.get("backdrop_dismiss", false)):
			bd.gui_input.connect(func(e: InputEvent): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: pop_handle(h))
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT); holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder); h.holder = holder
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_meta("tb_paper", true)                          # in high contrast light the card is paper: Bezel text colours inside it are turned into inks (TBBz.TLabel)
	holder.add_child(card); h.card = card
	var pad := h.pad
	if h.bz and h.form in ["dialog", "drawer", "panel"]:
		card.add_theme_stylebox_override("panel", TBBz.plate_box(12.0, true))
	elif h.hero:
		card.add_theme_stylebox_override("panel", TBFrame.hero(pad + 4, pad))
	elif h.form == "page":
		card.add_theme_stylebox_override("panel", TBFrame.plate(TBTokens.c("paper_0"), Color.TRANSPARENT, 0, 0, 0, 0, false, 0))
	elif h.form == "sheet":
		card.add_theme_stylebox_override("panel", TBFrame.plate(TBTokens.c("paper_0"), TBTokens.c("rule"), TBTokens.CUT_PANEL, 2, 0, 0, false, 1, TBFrame.TL | TBFrame.TR))
	else:
		card.add_theme_stylebox_override("panel", TBFrame.plate(TBTokens.c("paper_0"), TBTokens.c("rule"), TBTokens.CUT_PANEL, 2 if h.modal else 1, 0, 0))
	var outer := K.vbox(0)
	card.add_child(outer)
	var padded: bool = (not h.hero or h.bz) and bool(opts.get("padded", true))
	# ---- sheet handle
	if h.form == "sheet":
		var hd := Control.new(); hd.custom_minimum_size = Vector2(0, 24); hd.mouse_filter = Control.MOUSE_FILTER_STOP
		hd.draw.connect(func():
			var w: float = hd.size.x
			hd.draw_rect(Rect2(roundf(w * 0.5 - 18.0), 10, 36, 4), TBTokens.c("rule")))
		hd.mouse_default_cursor_shape = Control.CURSOR_VSIZE
		var drag := {"y0": 0.0, "down": false}
		hd.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
				if e.pressed: drag["y0"] = e.global_position.y; drag["down"] = true
				elif drag["down"]:
					drag["down"] = false
					var dy: float = e.global_position.y - float(drag["y0"])
					if absf(dy) < 12.0: _snap(h, SNAP_HIGH if h.snap < 0.7 else SNAP_LOW)
					elif dy > 12.0:
						if h.snap > 0.7: _snap(h, SNAP_LOW)
						else: pop_handle(h)
					else: _snap(h, SNAP_HIGH))
		K.a11y(hd, T.call("sheet_handle"), "button")
		hd.focus_mode = Control.FOCUS_ALL
		hd.gui_input.connect(func(e: InputEvent):
			if e.is_action_pressed("ui_accept"): _snap(h, SNAP_HIGH if h.snap < 0.7 else SNAP_LOW)
			elif e.is_action_pressed("ui_down"): _snap(h, SNAP_LOW)
			elif e.is_action_pressed("ui_up"): _snap(h, SNAP_HIGH))
		outer.add_child(hd); h.handle_ctl = hd
	# ---- header
	if h.bz and title_text != "" and h.form != "sheet":
		_bz_header(h, outer, title_text, glyph_id, opts, vp0)
	elif title_text != "" and not h.hero:
		var hm := MarginContainer.new()
		hm.add_theme_constant_override("margin_left", 12 if h.form == "page" else 16); hm.add_theme_constant_override("margin_right", 6)
		var hb := K.hbox(10 if not h.short else 8); hb.custom_minimum_size = Vector2(0, K.touch() + (4 if not h.short else 0))
		hm.add_child(hb); h.head_row = hb
		if h.form == "page":
			var bb := K.IconBtn.new("back", func(): pop_handle(h), 40)
			K.a11y(bb, T.call("back"), "button"); hb.add_child(bb); h.back_btn = bb
		elif glyph_id != "":
			var gl: Control = K.ring_icon(glyph_id, 40 if not h.short else 34) if TBFrame.bezel else K.glyph(glyph_id, 24, TBTokens.c("oxblood"))
			if not TBFrame.bezel: gl.custom_minimum_size = Vector2(28, 28)
			hb.add_child(gl)
		var tl := K.title(title_text, 20, TBTokens.c("ink_0"))
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tl.custom_minimum_size.x = 40; tl.tooltip_text = title_text
		if h.form == "dialog": tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART           # a dialog title wraps (a confirm names the act), page titles ellipsize
		else: tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if h.short: tl.custom_minimum_size.x = 120
		hb.add_child(tl); h.title_label = tl
		var chips := K.hbox(6); chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(chips); h.chip_slot = chips
		var acts := K.hbox(4); hb.add_child(acts); h.action_slot = acts
		if h.dismissable and h.form != "page" and not bool(opts.get("no_close", false)):
			var xb := K.IconBtn.new("close", func(): pop_handle(h), 40)
			K.a11y(xb, T.call("close"), "button"); hb.add_child(xb)
		h.head = hm
		outer.add_child(hm)
		outer.add_child(K.header_rule())
	# ---- tab row (filled by set_tabs)
	var tp := PanelContainer.new()
	if h.bz:                                               # the demo's `.tabs` sit in the body: no band, the body's own padding above
		var tsb := StyleBoxEmpty.new(); tsb.content_margin_left = float(pad); tsb.content_margin_right = float(pad); tsb.content_margin_top = 10.0 if h.phone else 16.0; tsb.content_margin_bottom = 0.0
		tp.add_theme_stylebox_override("panel", tsb)
	else:
		tp.add_theme_stylebox_override("panel", TBFrame.plate(TBTokens.c("paper_1"), Color.TRANSPARENT, 0, 0, 8, 0, false, 0))
	tp.visible = false
	outer.add_child(tp); h.tabs_slot = tp
	# ---- body
	var wrap := MarginContainer.new()
	var side: int = pad if padded else 0
	wrap.add_theme_constant_override("margin_left", side); wrap.add_theme_constant_override("margin_right", side)
	wrap.add_theme_constant_override("margin_top", (12 if not h.short else 6) if padded else 0); wrap.add_theme_constant_override("margin_bottom", (12 if not h.short else 6) if padded else 0)
	if h.bz and padded:                                    # `.body{padding:16px 22px 20px}` (phone 10 14 12)
		var ph0: bool = h.phone
		wrap.add_theme_constant_override("margin_top", 10 if ph0 else 16); wrap.add_theme_constant_override("margin_bottom", 12 if ph0 else 20)
	var body := K.vbox(10 if not h.short else 8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_child(body)
	h.body_wrap = wrap; h.body = body
	var split: bool = bool(opts.get("split", false)) and kind == Kind.DIALOG
	if split:
		# hero dialog with pinned choices: the narrative scrolls, the choices (h.pinned) stay on screen beside it (wide) or beneath it
		h.split_wide = bool(opts.get("split_wide", false))
		var sp := BoxContainer.new(); sp.vertical = not h.split_wide
		sp.add_theme_constant_override("separation", 24 if h.split_wide else 8)
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sc0 := ScrollContainer.new()
		sc0.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc0.follow_focus = true; sc0.scroll_deadzone = 12
		sc0.size_flags_vertical = Control.SIZE_EXPAND_FILL; sc0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc0.add_child(wrap); wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.add_child(sc0); h.scroll = sc0
		sc0.add_child(EdgeFade.new())
		var psc := ScrollContainer.new()
		psc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		psc.follow_focus = true; psc.scroll_deadzone = 12
		psc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; psc.size_flags_vertical = Control.SIZE_EXPAND_FILL if h.split_wide else Control.SIZE_SHRINK_END
		var pv := K.vbox(10 if not h.short else 8); pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		psc.add_child(pv); sp.add_child(psc)
		h.pinned = pv; h.pinned_sc = psc
		outer.add_child(sp)
	elif bool(opts.get("scroll", true)):
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true; sc.scroll_deadzone = 12
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.add_child(wrap); wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		outer.add_child(sc); h.scroll = sc
		sc.add_child(EdgeFade.new())
	else:
		wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		outer.add_child(wrap)
	# ---- footer (pinned; hidden while empty)
	var fw := VBoxContainer.new(); fw.add_theme_constant_override("separation", 0); fw.visible = false
	var frule := ColorRect.new(); frule.color = TBTokens.c("hair") if not TBTokens.is_hc() else TBTokens.c("rule")
	if h.bz and not TBTokens.is_hc(): frule.color = TBTokens.BZ_FOOT_LINE
	frule.custom_minimum_size = Vector2(0, 1); frule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fw.add_child(frule)
	var fm := MarginContainer.new()
	fm.add_theme_constant_override("margin_left", side if padded else pad); fm.add_theme_constant_override("margin_right", side if padded else pad)
	fm.add_theme_constant_override("margin_top", 8 if not h.short else 4); fm.add_theme_constant_override("margin_bottom", 12 if not h.short else 4)
	if h.bz:                                               # `.foot{padding:10px 18px 14px;gap:10px}` (phone: tighter)
		var ph1: bool = h.phone
		fm.add_theme_constant_override("margin_left", 12 if ph1 else 18); fm.add_theme_constant_override("margin_right", 12 if ph1 else 18)
		fm.add_theme_constant_override("margin_top", 8 if ph1 else 10); fm.add_theme_constant_override("margin_bottom", 10 if ph1 else 14)
	var foot := BoxContainer.new(); foot.add_theme_constant_override("separation", 10 if h.bz else 8)
	foot.vertical = K.text_scale >= 1.4 and vp0.x < 700.0               # narrow and large text: the buttons stack instead of overflowing
	fm.add_child(foot); fw.add_child(fm)
	outer.add_child(fw); h.footer_wrap = fw; h.footer = foot
	foot.child_order_changed.connect(func(): fw.visible = foot.get_child_count() > 0; _queue_fit(h))
	# ---- hooks
	var opener := parent.get_viewport().gui_get_focus_owner()
	parent.add_child(root)
	var guard := Guard.new(); guard.h = h
	root.add_child(guard)
	if opener != null and h.modal: parent.get_viewport().gui_release_focus()
	var opener_ref: WeakRef = weakref(opener)                    # a weak reference: the opener (a title entry, a card) may be gone when this closes
	root.tree_exiting.connect(func():
		var op: Object = opener_ref.get_ref()
		if op is Control and is_instance_valid(op) and (op as Control).is_inside_tree() and (op as Control).focus_mode != Control.FOCUS_NONE: (op as Control).grab_focus.call_deferred())
	h.focus_target = opts.get("focus", null)
	if wants_focus(): _focus_first.call_deferred(h)
	root.resized.connect(func(): _layout(h))
	body.minimum_size_changed.connect(func(): _queue_fit(h))
	if h.pinned != null: h.pinned.minimum_size_changed.connect(func(): _queue_fit(h))
	foot.minimum_size_changed.connect(func(): _queue_fit(h))
	if h.movable: _setup_window(h, title_text, glyph_id, opts)
	_layout(h)
	_queue_fit(h)
	if h.bz and h.form == "dialog" and h.modal and TBFx.on(TBFx.LIGHT):
		_stage_begin.call_deferred(h)                  # B1: after the caller has filled the body (still before the first frame is drawn)
	elif K.motion_ok():
		root.modulate.a = 0.0
		var tw := root.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(root, "modulate:a", 1.0, 0.18 if h.bz else 0.16)
		if h.bz and h.form in ["drawer", "panel"]:
			tw.tween_property(holder, "position:x", 0.0, 0.26).from(-22.0)     # the window slides out from the dock's side
			_cascade.call_deferred(h)
		elif h.bz and h.form == "dialog":
			card.scale = Vector2(0.97, 0.97)                                                                          # `.scr.modal`: scale(.97) -> 1
			tw.tween_property(card, "scale", Vector2.ONE, 0.22)
		else:
			match h.form:
				"drawer": tw.tween_property(holder, "position:x", 0.0, 0.18).from(24.0)
				"sheet": tw.tween_property(holder, "position:y", 0.0, 0.2).from(40.0)
				"page": tw.tween_property(holder, "position:x", 0.0, 0.2).from(24.0)
				_: tw.tween_property(holder, "position:y", 0.0, 0.18).from(8.0)
	return h

## the pages of a window arrive one block after another, a quarter of a second in all (Full effects); a click never waits for it
static func _cascade(h: Handle) -> void:
	if not h.is_open() or h.body == null or not TBFx.on(TBFx.FULL): return
	var i := 0
	for c in h.body.get_children():
		if not (c is Control) or not (c as Control).visible or i >= 8: continue
		if (c as Control).modulate.a < 1.0: continue
		TBFx.tween(c, {"modulate:a": 1.0}, 0.22, TBFx.FULL, {"modulate:a": 0.0}, 0.03 * float(i))
		i += 1

## B1 staging of a dialog (docs/screens/popup_mocks/sheet_D_staging.png): the veil comes up in 0.2 s, the card fades in and rises 14 px, then (Full) the header, the body blocks and the
## footer appear one after the other (0.32 s in all). Any click or key completes it at once. Effects Off / Reduce motion: nothing here runs.
static func _stage_begin(h: Handle) -> void:
	if not h.is_open() or h.holder == null: return
	var full := TBFx.on(TBFx.FULL)
	var tws: Array = []
	var ends: Array = []
	if h.backdrop != null:
		var a: float = h.backdrop.color.a
		h.backdrop.color.a = 0.0
		tws.append(TBFx.tween(h.backdrop, {"color:a": a}, 0.2, TBFx.LIGHT)); ends.append([h.backdrop, "color:a", a])
	h.holder.modulate.a = 0.0; h.holder.position.y = 14.0
	tws.append(TBFx.tween(h.holder, {"modulate:a": 1.0}, 0.16, TBFx.LIGHT, {}, 0.04)); ends.append([h.holder, "modulate:a", 1.0])
	tws.append(TBFx.tween(h.holder, {"position:y": 0.0}, 0.24, TBFx.LIGHT)); ends.append([h.holder, "position:y", 0.0])
	if full:
		var groups: Array = []
		if h.head != null: groups.append(h.head)
		if h.body != null:
			for c in h.body.get_children(): if c is CanvasItem and (c as CanvasItem).visible: groups.append(c)
		if h.footer_wrap != null: groups.append(h.footer_wrap)
		var n: int = mini(groups.size(), 7)
		for i in groups.size():
			var c: CanvasItem = groups[i]
			var keep: float = c.modulate.a
			var delay: float = 0.08 + 0.24 * float(mini(i, n)) / float(maxi(n, 1))
			c.modulate.a = 0.0
			tws.append(TBFx.tween(c, {"modulate:a": keep}, 0.14, TBFx.FULL, {}, delay)); ends.append([c, "modulate:a", keep])
	h.stage = tws.filter(func(t): return t != null); h.stage_end = ends
	h.holder.get_tree().create_timer(0.55).timeout.connect(func(): _stage_finish(h))        # everything has run its course by now: exact end states, nothing left running

## complete the entrance now (a click, a key, or the dialog is being closed)
static func _stage_finish(h: Handle) -> void:
	if h.stage.is_empty(): return
	for t in h.stage: if t != null and (t as Tween).is_valid(): (t as Tween).kill()
	for e in h.stage_end:
		if is_instance_valid(e[0]): (e[0] as Node).set_indexed(NodePath(e[1]), e[2])
	h.stage = []; h.stage_end = []

## the reverse of the entrance, 0.15 s: the dialog is already closed for the rest of the game (no handle, no modal meta) and only fades out
static func _fade_close(h: Handle) -> void:
	_stage_finish(h)
	h.closing = true
	var root: Control = h.root
	root.remove_meta("tb_handle"); root.remove_meta("tb_modal"); root.set_meta("tb_closing", true)
	_ignore_mouse(root)
	var tw := root.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)                 # bound to the node: it dies with it, so the callback never meets a freed node
	tw.tween_property(root, "modulate:a", 0.0, 0.15)
	tw.tween_callback(root.queue_free)

static func _ignore_mouse(n: Node) -> void:
	if n is Control: (n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE; (n as Control).focus_mode = Control.FOCUS_NONE
	for c in n.get_children(): _ignore_mouse(c)

## the head of a window: the title on the bare surface, and under it the graduated limb with the brass pointer standing under the title (a window is a sheet of the same chart).
class HeadBand extends PanelContainer:
	var glyph := ""
	var at_x := 45.0                   # where the title starts
	var spray := false                  # the title stands in the middle over a cast spray
	var centred := false                # an announcement: the title stands in the middle
	var cut := 12.0                     # the hollow of the window's corners
	var art: Texture2D                  # the window's picture (opts "art"): it fills the head, darkens towards the words and melts into the sheet
	var name_label: Control             # the title: the dark of the picture begins above its first line, however many it takes
	func _init(g: String) -> void:
		glyph = g; clip_contents = true; add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	func _draw() -> void:
		var w: float = size.x; var h: float = size.y
		if w < 20.0 or h < 10.0: return
		if TBTokens.is_hc():
			draw_rect(Rect2(6, h - 2.0, w - 12.0, 2.0), TBTokens.c("rule")); return
		if art != null:
			var m := 8.0                                                                       # inside the whole moulding, engraved line and all: the frame runs unbroken round picture and page
			var o := TBBz.scoop(m, m, w - m, h + 60.0, cut - 3.0); for i in o.size(): o[i].y = minf(o[i].y, h)
			var r := Rect2(m, m, w - 2.0 * m, h - m)
			TBScenes.melt(self, r, o, art, 0.46)                                             # the picture melts into the leather of the page: no edge where it ends
			if centred or spray: TBScenes.veil(self, o, r, TBTokens.P_NIGHT, (0.10 if h > 130.0 else 0.52) if spray else 0.30, 0.42 if h > 130.0 else 0.62)
			else: TBScenes.veil(self, o, Rect2(m, m, w * 0.55, h - m), TBTokens.P_NIGHT, 0.55, 0.0, true)
			var top: float = h * 0.36; var full: float = h * 0.76
			if name_label != null and is_instance_valid(name_label) and name_label.size.y > 44.0:
				var ty: float = (get_global_transform().affine_inverse() * name_label.global_position).y; top = clampf(ty - 26.0, m, top); full = clampf(ty + 14.0, top + 20.0, full)
			TBScenes.veil(self, o, Rect2(m, top, w - 2.0 * m, full - top), TBTokens.P_NIGHT, 0.0, 0.62)      # the dark under the title ...
			TBScenes.veil(self, o, Rect2(m, full, w - 2.0 * m, h - full), TBTokens.P_NIGHT, 0.62, 0.0)      # ... thins out where the page begins
		var a: float = w * 0.5 - 28.0 if centred else at_x
		if (centred or spray) and w > 220.0 and TBForge.piece(get_canvas_item(), "flourish", Vector2(roundf(w * 0.5), h - 13.0), clampf((w - 60.0) / 520.0, 0.62, 1.15)): return
		TBBz.limb(get_canvas_item(), at_x if not centred else 28.0, w - (at_x if not centred else 28.0), h - 1.0, -1.0, a, a + 56.0)

## the head: medallion, title over an italic line, close key, all on the enamel band
static func _bz_header(h: Handle, outer: VBoxContainer, title_text: String, glyph_id: String, opts: Dictionary, vp0: Vector2) -> void:
	if h.announce:
		_announce_header(h, outer, title_text, glyph_id, opts); return
	var phone: bool = h.phone
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 0)
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 14 if phone else 22); hm.add_theme_constant_override("margin_right", 14 if phone else 22)
	hm.add_theme_constant_override("margin_top", 9 if phone else 16); hm.add_theme_constant_override("margin_bottom", 12 if phone else 18)
	var hb := K.hbox(12 if phone else 14)
	hm.add_child(hb); h.head_row = hb
	if h.form == "page":
		var bb := K.IconBtn.new("back", func(): pop_handle(h), 36)
		K.a11y(bb, T.call("back"), "button"); hb.add_child(bb); h.back_btn = bb
	var mid: bool = not phone and not TBTokens.is_hc() and h.form != "page"            # the head of a window on a desktop: its name in the middle, over a cast spray
	if mid:
		hm.add_theme_constant_override("margin_bottom", 30)
		if h.dismissable and not bool(opts.get("no_close", false)): var ls := Control.new(); ls.custom_minimum_size = Vector2(36, 1); ls.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(ls)
	var tb := K.vbox(0)
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var slim: bool = TBKit.narrow() and mid
	var tl := K.title(title_text, 18 if phone else (21 if slim else 25), TBTokens.BZ_WHITE if not TBTokens.is_hc() else TBTokens.c("ink_0"))
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if mid: tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tl.add_theme_color_override("font_color", TBTokens.P_BRASS_HI.lerp(TBTokens.P_BONE, 0.35))
	tl.custom_minimum_size.x = 40; tl.tooltip_text = title_text
	if h.form == "dialog": (tl as TBBz.TLabel).wrap_ok = true                           # a dialog title wraps when it does not fit (a confirm names the act), page titles ellipsize
	else: tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tb.add_child(tl); h.title_label = tl
	var gap5 := Control.new(); gap5.custom_minimum_size = Vector2(0, 1); gap5.mouse_filter = Control.MOUSE_FILTER_IGNORE; tb.add_child(gap5)            # `.s{margin-top:5px}` is there even when the subtitle is empty
	var sub := TBBz.TLabel.new(K.alegreya(400, true), 15.0 if phone else 18.0, 0.0)
	sub.add_theme_color_override("font_color", K.DIM); sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; sub.custom_minimum_size.x = 40
	sub.visible = false; sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mid: sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if slim: sub.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING; sub.wrap_ok = true; sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sub.px = 16.0          # an upright phone: the small line takes two lines rather than being cut
	if slim:                                                                     # and it has the whole width of the window, under the row with the name and the button
		var rows := K.vbox(0); hm.remove_child(hb); hm.add_child(rows); rows.add_child(hb); rows.add_child(sub)
	else: tb.add_child(sub)
	h.sub_label = sub
	if opts.has("sub"): h.set_sub(String(opts["sub"]))
	hb.add_child(tb)
	var chips := K.hbox(6); chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(chips); h.chip_slot = chips
	var acts := K.hbox(4); acts.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hb.add_child(acts); h.action_slot = acts
	if mid:                                                                     # an empty slot still takes the gap of the row: the title would stand beside the middle
		for sl: HBoxContainer in [chips, acts]: sl.visible = false; sl.child_entered_tree.connect(func(_n: Node): sl.visible = true)
	if h.dismissable and h.form != "page" and not bool(opts.get("no_close", false)):
		var xb := K.IconBtn.new("close", func(): pop_handle(h), 36)
		K.a11y(xb, T.call("close"), "button"); hb.add_child(xb)
		if slim: xb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var band := HeadBand.new(glyph_id); band.name_label = tl; tl.resized.connect(band.queue_redraw); band.spray = mid; band.at_x = 14.0 if phone else 22.0
	var pic: Texture2D = opts.get("art")
	var side: bool = opts.get("dock", "") == "right"                              # a window at the side is lower: its picture is a strip, and only where the page still fits beneath it
	if pic != null and not phone and not h.short and vp0.y >= (880.0 if side else 760.0) and K.text_scale < 1.3 and not TBTokens.is_hc():
		h.head_art = true; band.art = pic; band.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; band.custom_minimum_size.y = 106.0 if side else ART_H
		tb.size_flags_vertical = Control.SIZE_SHRINK_END; hm.add_theme_constant_override("margin_bottom", 26)
		for c in hb.get_children(): if c is K.IconBtn: (c as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	band.add_child(hm); box.add_child(band)
	h.head = box
	outer.add_child(box)

const ART_H := 178.0                    # how high a window's head with a picture is

## the announcement header: a brass medallion with the dialog's glyph, an optional tracked kicker (opts eyebrow), the title centred in large caps, the graduated rule
## (a close button sits at the right of the medallion row; a spacer of the same size on the left keeps the medallion on the card's axis)
static func _announce_header(h: Handle, outer: VBoxContainer, title_text: String, glyph_id: String, opts: Dictionary) -> void:
	var phone: bool = h.phone
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 0)
	var hm := MarginContainer.new()
	var side_m: int = 14 if phone else 28
	hm.add_theme_constant_override("margin_left", side_m); hm.add_theme_constant_override("margin_right", side_m)
	hm.add_theme_constant_override("margin_top", 10 if phone else 22); hm.add_theme_constant_override("margin_bottom", 6 if phone else (12 if TBTokens.is_hc() else 32))
	var col := K.vbox(0)
	hm.add_child(col)
	var med_px: int = 52 if phone else 76
	var btn_px: int = 36 if phone else 44
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 0)
	var lead := Control.new(); lead.custom_minimum_size = Vector2(btn_px, btn_px); lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(lead)
	var cc := CenterContainer.new(); cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not bool(opts.get("no_medal", false)): cc.add_child(K.ring_icon(glyph_id if glyph_id != "" else "info", med_px))            # no_medal: the window shows its sign further down
	top.add_child(cc)
	if h.dismissable and not bool(opts.get("no_close", false)):
		var xb := K.IconBtn.new("close", func(): pop_handle(h), btn_px)
		K.a11y(xb, T.call("close"), "button")
		xb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		top.add_child(xb)
	else:
		var trail := Control.new(); trail.custom_minimum_size = Vector2(btn_px, btn_px); trail.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_child(trail)
	col.add_child(top)
	var gap0 := Control.new(); gap0.custom_minimum_size = Vector2(0, 8 if phone else 14); gap0.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.add_child(gap0)
	var eyebrow: String = String(opts.get("eyebrow", ""))
	if eyebrow != "":
		var ey := TBBz.TLabel.new(K.cinzel(500), 11.0 if phone else 14.0, 0.0, 0.0, true)
		ey.text = eyebrow; ey.add_theme_color_override("font_color", TBTokens.with_a(TBTokens.BZ_IVORY, 0.9) if not TBTokens.is_hc() else TBTokens.c("brass")); ey.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ey.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ey.wrap_ok = true; ey.refit()
		col.add_child(ey)
		var gap1 := Control.new(); gap1.custom_minimum_size = Vector2(0, 4); gap1.mouse_filter = Control.MOUSE_FILTER_IGNORE; col.add_child(gap1)
	var tl := K.title(title_text, 21 if phone else 30, TBTokens.c("ink_0"), 0.08)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.custom_minimum_size.x = 40; tl.tooltip_text = title_text
	(tl as TBBz.TLabel).wrap_ok = true
	col.add_child(tl); h.title_label = tl
	var sub := TBBz.TLabel.new(K.alegreya(400, true), 16.0 if phone else 19.0, 0.0)
	sub.add_theme_color_override("font_color", K.DIM); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.visible = false; sub.mouse_filter = Control.MOUSE_FILTER_IGNORE; sub.custom_minimum_size.x = 40
	col.add_child(sub); h.sub_label = sub
	if opts.has("sub"): h.set_sub(String(opts["sub"]))
	var chips := K.hbox(6); chips.alignment = BoxContainer.ALIGNMENT_CENTER; col.add_child(chips); h.chip_slot = chips
	var acts := K.hbox(4); acts.visible = false; col.add_child(acts); h.action_slot = acts
	var band := HeadBand.new(glyph_id if glyph_id != "" else "info"); band.centred = true
	if opts.get("art") != null and not phone and not TBTokens.is_hc(): band.art = opts["art"]; band.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	band.name_label = h.title_label; h.title_label.resized.connect(band.queue_redraw)
	band.add_child(hm); box.add_child(band)
	h.head = box
	outer.add_child(box)

## the title of an announcement stays on one line when a smaller size makes it fit (down to 70 % of its size), and only then wraps
static func _fit_announce_title(h: Handle, w: float) -> void:
	var tl := h.title_label as TBBz.TLabel
	if tl == null: return
	var base: float = 21.0 if h.phone else 30.0
	tl.px = base
	var avail: float = w - 2.0 * (14.0 if h.phone else 28.0) - 4.0
	var need: float = tl.exact_w()
	if need > avail and need > 0.0: tl.px = maxf(base * 0.7, floorf(base * avail / need))
	tl.refit()

## where a window's top edge sits (the same rule _fit_bz places it by)
static func _top_y(h: Handle) -> float:
	var phone: bool = h.phone
	var y: float = 8.0 if phone else 150.0
	if h.form == "dialog":
		if h.dock != "left": return 8.0 if phone else 100.0
	elif h.dock != "right" and h.dock != "center" and drawer_rect_fn.is_valid() and not phone:
		var dr: Rect2 = drawer_rect_fn.call()
		if dr.size.x > 100.0: y = dr.position.y
	if h.bz_pos.x >= 0.0: y = h.bz_pos.y
	return y

## the most a window may be tall: down to a small margin above the bottom of the screen, whatever the stage (a phone drawn on a 760 unit stage has less room than a desktop)
static func avail_h(h: Handle) -> float:
	var vs := _vs(h)
	if h.phone: return vs.y - 16.0
	var top_y: float = _top_y(h)
	if h.movable and h.user_pos.y > -1.0: top_y = clampf(h.user_pos.y, 0.0, maxf(0.0, vs.y - 56.0))
	var room: float = minf(vs.y - 186.0, vs.y - top_y - 8.0)
	if h.dock == "right" and right_floor_fn.is_valid(): room = minf(room, float(right_floor_fn.call()) - top_y)      # beside the End Turn seal, not over it
	return maxf(room, 200.0)

## bezel placement and size of a dialog / drawer / panel: the width of the screen (opts w), as tall as its content up to the demo's panel height,
## docked next to the rail (x 340, y 190), to the right (x = W - w - 28) or, for modals, at x centred / y = max(100, (H - h) / 2 - 20)
static func _fit_bz(h: Handle) -> void:
	if not h.is_open() or not h.bz: return
	var vs := _vs(h)
	var phone: bool = h.phone
	var wdef: float = {"dialog": 460.0, "drawer": 560.0, "panel": 900.0}.get(h.form, 460.0)
	var w: float = h.bz_w if h.bz_w > 0.0 else (600.0 if (h.wide and h.form == "dialog") else wdef)
	if h.announce: w = maxf(w, clampf(vs.x * 0.46, 480.0 if phone else 600.0, 820.0))                  # an announcement has room to say its message
	w = minf(w, vs.x - (12.0 if phone else 32.0))
	var panel_h: float = avail_h(h)                                                            # as tall as the room under the window's top edge (a card that is taller scrolls inside)
	if h.announce or (h.give != null and h.form == "dialog"): panel_h = vs.y - (16.0 if phone else 48.0)                                    # an announcement is centred: it may use the screen's height
	if h.announce: _fit_announce_title(h, w)
	var hmax: float = minf(h.bz_h if h.bz_h > 0.0 else panel_h, panel_h) if (phone or h.form == "dialog") else panel_h      # a desktop panel is as tall as its content, up to the whole room
	var forced_h: bool = false
	if h.movable and h.user_size.x > 0.0: w = clampf(h.user_size.x, WIN_MIN.x, maxf(WIN_MIN.x, vs.x - 8.0))                 # the player's size wins over the demo's width / content height
	if h.movable and h.user_size.y > 0.0: hmax = clampf(h.user_size.y, WIN_MIN.y, maxf(WIN_MIN.y, vs.y - 8.0)); forced_h = true
	var c := h.card
	c.custom_minimum_size = Vector2(w, 0)
	if h.on_forced.is_valid(): h.on_forced.call(forced_h)
	if h.scroll != null:
		var chrome: float = 0.0
		if h.head != null: chrome += h.head.get_combined_minimum_size().y
		if h.tabs_slot.visible: chrome += h.tabs_slot.get_combined_minimum_size().y
		if h.footer_wrap.visible: chrome += h.footer_wrap.get_combined_minimum_size().y
		var body_min: float = h.body_wrap.get_combined_minimum_size().y
		if h.give != null and not forced_h:
			var rest: float = body_min - h.give.custom_minimum_size.y; var gh: float = floorf(clampf((hmax - 2.0) - chrome - rest, h.give_min, h.give_max))
			if absf(gh - h.give.custom_minimum_size.y) > 1.0: h.give.custom_minimum_size.y = gh
			body_min = rest + h.give.custom_minimum_size.y
		if forced_h: body_min = 100000.0                                      # a window of a set height is exactly that tall: the body scrolls or leaves room
		var avail: float = (hmax - 2.0) - chrome
		if h.pinned != null:
			var pm: float = h.pinned.get_combined_minimum_size().y
			if h.split_wide:
				h.scroll.custom_minimum_size.y = clampf(maxf(body_min, pm), 40.0, maxf(avail, 40.0))
				h.pinned_sc.custom_minimum_size.y = 0.0
			else:
				var ph: float = minf(pm, avail * 0.6)
				h.pinned_sc.custom_minimum_size.y = ph
				h.scroll.custom_minimum_size.y = clampf(body_min, 40.0, maxf(avail - ph - 8.0, 40.0))
		else:
			h.scroll.custom_minimum_size.y = maxf(minf(body_min, avail), 40.0)
	if h.scroll == null and forced_h: c.custom_minimum_size.y = hmax               # a window without its own body scroll (Nations): a height the player set is exactly that tall, the columns scroll inside
	c.size = Vector2(w, 0)
	c.reset_size()
	var x: float
	var y: float
	if h.form == "dialog":
		x = floorf((vs.x - w) * 0.5); y = maxf(8.0 if phone else 100.0, (vs.y - hmax) * 0.5 - 20.0)
		if h.announce or h.give != null: y = maxf(8.0, floorf((vs.y - minf(c.size.y, hmax)) * 0.5))                       # centred on the screen, whatever its height
		if h.dock == "left":
			x = 60.0 if phone else 340.0; y = 8.0 if phone else 150.0
	else:
		x = 60.0 if phone else 340.0; y = 8.0 if phone else 150.0
		if h.dock == "right": x = vs.x - w - (8.0 if phone else 28.0)
		elif h.dock == "center": x = floorf((vs.x - w) * 0.5)
		elif drawer_rect_fn.is_valid() and not phone:
			var dr: Rect2 = drawer_rect_fn.call()
			if dr.size.x > 100.0:
				x = dr.position.x; y = dr.position.y
	if x + w > vs.x - 4.0: x = maxf(4.0, vs.x - w - 4.0)
	if h.bz_pos.x < 0.0 and not phone and not h.announce and h.dock != "right" and seal_rect_fn.is_valid():
		var sr: Rect2 = seal_rect_fn.call()                                     # a wide window at a small screen would hide the End Turn dial: slide it left, clear of the rail, when that is enough
		if sr.size.x > 0.0 and y + c.size.y > sr.position.y and x + c.size.x > sr.position.x - 12.0:
			var nx: float = sr.position.x - 12.0 - c.size.x
			if nx >= RAIL_CLEAR: x = nx
	if h.bz_pos.x >= 0.0: x = h.bz_pos.x; y = h.bz_pos.y
	if h.movable and h.user_pos.x > -1.0:                                      # where the player left it, kept so that the header stays reachable
		x = clampf(h.user_pos.x, 120.0 - c.size.x, vs.x - 120.0); y = clampf(h.user_pos.y, 0.0, maxf(0.0, vs.y - 56.0))
	c.position = Vector2(x, y).floor()
	c.pivot_offset = c.size * 0.5
	if h.movable: _place_resizers(h)

# ---- movable / resizable windows ------------------------------------------------------------------------------------------------------------
const WIN_MIN := Vector2(360.0, 260.0)
const RZ_EDGE := 10.0

## on a touch screen the resize handles are fat enough for a finger, and the corner shows a grip (a mouse keeps the thin invisible edges of the demo)
static func _touch() -> bool: return TBHudParts.touch_phys > 0.0
static func _rz_edge() -> float: return 24.0 if _touch() else RZ_EDGE
static func _rz_corner() -> float: return 60.0 if _touch() else 20.0

## the corner grip: three diagonal strokes inside the window's bottom right corner (the control is centred on the corner)
class ResizeGrip extends Control:
	func _draw() -> void:
		if not TBPanel._touch(): return
		var c := size * 0.5
		var col: Color = TBTokens.P_EDGE if not TBTokens.is_hc() else TBTokens.c("ink_1")
		for k in 3:
			var d: float = 9.0 + 8.0 * float(k)
			draw_line(c + Vector2(-5.0 - d, -5.0), c + Vector2(-5.0, -5.0 - d), col, 1.8, true)

## a settings file is hand-editable: a saved window's x/y/w/h is used only when it is a finite number (never an Array/Dictionary, which `float()` would throw on, or NAN/INF)
static func _num(v: Variant) -> Variant:
	return float(v) if (v is int or v is float) and is_finite(float(v)) else null

## remember / restore this screen's place and size, make the header a drag handle and add the right / bottom / corner resize handles
static func _setup_window(h: Handle, title_text: String, glyph_id: String, opts: Dictionary) -> void:
	h.mem_key = String(opts.get("key", glyph_id if glyph_id != "" else title_text))
	var m: Variant = win_mem.get(h.mem_key)
	if m is Dictionary:
		var md: Dictionary = m
		if _num(md.get("x")) != null and _num(md.get("y")) != null: h.user_pos = Vector2(_num(md["x"]), _num(md["y"]))
		if _num(md.get("w")) != null and _num(md.get("h")) != null: h.user_size = Vector2(_num(md["w"]), _num(md["h"]))
	if h.head != null:
		h.head.mouse_filter = Control.MOUSE_FILTER_PASS
		h.head.mouse_default_cursor_shape = Control.CURSOR_MOVE
		var st := {"down": false, "off": Vector2.ZERO}
		h.head.gui_input.connect(func(e: InputEvent):
			if not h.is_open(): return
			if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				var mb := e as InputEventMouseButton
				if mb.double_click: _forget_window(h); return                    # a double click puts the window back where it was docked
				st["down"] = mb.pressed
				st["off"] = h.card.position - _local(h, mb) if mb.pressed else Vector2.ZERO
				if not mb.pressed: _save_window(h)
			elif e is InputEventMouseMotion and bool(st["down"]):
				var pos: Vector2 = _local(h, e) + (st["off"] as Vector2)
				h.user_pos = pos.floor()
				_fit_bz(h))
	for side in ["r", "b", "br"]:
		var rz: Control = ResizeGrip.new() if side == "br" else Control.new()
		rz.mouse_filter = Control.MOUSE_FILTER_STOP
		rz.mouse_default_cursor_shape = {"r": Control.CURSOR_HSIZE, "b": Control.CURSOR_VSIZE, "br": Control.CURSOR_FDIAGSIZE}[side]
		rz.set_meta("side", side)
		var rs := {"down": false, "from": Vector2.ZERO, "size0": Vector2.ZERO}
		rz.gui_input.connect(func(e: InputEvent):
			if not h.is_open(): return
			if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				var mb := e as InputEventMouseButton
				rs["down"] = mb.pressed
				if mb.pressed:
					rs["from"] = _local(h, mb); rs["size0"] = h.card.size
				else: _save_window(h)
			elif e is InputEventMouseMotion and bool(rs["down"]):
				var d: Vector2 = _local(h, e) - (rs["from"] as Vector2)
				var s0: Vector2 = rs["size0"]
				var nw: float = s0.x + (d.x if side != "b" else 0.0)
				var nh: float = s0.y + (d.y if side != "r" else 0.0)
				h.user_size = Vector2(nw if side != "b" else (h.user_size.x if h.user_size.x > 0.0 else s0.x), nh if side != "r" else (h.user_size.y if h.user_size.y > 0.0 else s0.y))
				if h.user_pos.x < -0.5: h.user_pos = h.card.position
				_fit_bz(h))
		h.holder.add_child(rz); h.resizers.append(rz)

## a mouse event's position in the window layer's own coordinates
static func _local(h: Handle, e: InputEvent) -> Vector2:
	return h.holder.get_global_transform().affine_inverse() * (e as InputEventMouse).global_position

static func _place_resizers(h: Handle) -> void:
	var c := h.card
	var r := Rect2(c.position, c.size)
	for rz in h.resizers:
		var ctl: Control = rz
		match String(ctl.get_meta("side")):
			"r": ctl.position = Vector2(r.end.x - _rz_edge() * 0.5, r.position.y + 16.0); ctl.size = Vector2(_rz_edge(), maxf(8.0, r.size.y - 32.0 - (_rz_corner() * 0.5 if _touch() else 0.0)))
			"b": ctl.position = Vector2(r.position.x + 16.0, r.end.y - _rz_edge() * 0.5); ctl.size = Vector2(maxf(8.0, r.size.x - 32.0 - (_rz_corner() * 0.5 if _touch() else 0.0)), _rz_edge())
			"br":
				if _touch(): ctl.position = r.end - Vector2(_rz_corner() * 0.5, _rz_corner() * 0.5); ctl.size = Vector2(_rz_corner(), _rz_corner()); ctl.queue_redraw()
				else: ctl.position = r.end - Vector2(14.0, 14.0); ctl.size = Vector2(20.0, 20.0)

static func _save_window(h: Handle) -> void:
	if h.mem_key == "": return
	var d := {}
	if h.user_pos.x > -1.0: d["x"] = h.user_pos.x; d["y"] = h.user_pos.y
	if h.user_size.x > 0.0: d["w"] = h.user_size.x; d["h"] = h.user_size.y
	win_mem[h.mem_key] = d
	if win_changed.is_valid(): win_changed.call()

## double click on the header: back to the docked place and the content size
static func _forget_window(h: Handle) -> void:
	h.user_pos = Vector2(-1, -1); h.user_size = Vector2(-1, -1)
	win_mem.erase(h.mem_key)
	if win_changed.is_valid(): win_changed.call()
	_fit_bz(h)

static func _focus_first(h: Handle) -> void:
	if not h.is_open() or not h.root.is_inside_tree(): return
	if h.scroll != null and is_instance_valid(h.scroll): h.scroll.follow_focus = false                 # the first focus must not scroll the page to the first control (a window opens at its top)
	if h.focus_target != null and is_instance_valid(h.focus_target) and h.focus_target.is_visible_in_tree(): h.focus_target.grab_focus()
	else: K._focus_first(h.root)
	if h.scroll != null and is_instance_valid(h.scroll):
		h.scroll.set_deferred("scroll_vertical", 0)
		h.root.get_tree().create_timer(0.25).timeout.connect(func(): if is_instance_valid(h.scroll): h.scroll.follow_focus = true)

# ---- layout ------------------------------------------------------------------------------------------------------------------------------
static func _vs(h: Handle) -> Vector2:
	if is_instance_valid(h.root) and h.root.size.x > 1.0: return h.root.size
	return h.root.get_viewport_rect().size if h.root.is_inside_tree() else Vector2(1280, 720)

static func _layout(h: Handle) -> void:
	if not h.is_open(): return
	var vs := _vs(h)
	var prof := profile(vs)
	var c := h.card
	if h.bz and h.form in ["dialog", "drawer", "panel"]:
		_fit_bz(h); return
	match h.form:
		"panel":
			var w: float = minf(vs.x - 16.0, clampf(vs.x * 0.9, 640.0, 960.0))
			var hh: float = minf(vs.y * 0.88, 600.0) if prof == "D" else vs.y * 0.92
			c.position = ((vs - Vector2(w, hh)) * 0.5).floor(); c.size = Vector2(w, hh)
			c.custom_minimum_size = Vector2(w, hh)
		"page":
			c.position = Vector2.ZERO; c.size = vs; c.custom_minimum_size = vs
		"drawer":
			if drawer_rect_fn.is_valid() and prof != "P":
				var dr: Rect2 = drawer_rect_fn.call()
				if dr.size.x > 100.0:
					c.position = dr.position; c.size = dr.size; c.custom_minimum_size = dr.size
					return
			var w2: float = {"D": 400.0, "L": 340.0, "S": 320.0}.get(prof, 400.0)
			var top_y := float(DRAWER_TOP); var bot := float(DRAWER_BOTTOM)
			var hh2: float = maxf(vs.y - top_y - bot, 220.0)
			c.position = Vector2(vs.x - w2 - 12.0, top_y); c.size = Vector2(w2, hh2); c.custom_minimum_size = Vector2(w2, hh2)
		"sheet":
			var avail: float = vs.y - float(SHEET_BOTTOM)
			var hs: float = clampf(vs.y * h.snap, 240.0, avail)
			c.position = Vector2(0, vs.y - float(SHEET_BOTTOM) - hs); c.size = Vector2(vs.x, hs); c.custom_minimum_size = Vector2(vs.x, hs)
		_:
			_fit_dialog(h)
	if h.form == "sheet" and h.root != null:
		h.root.mouse_filter = Control.MOUSE_FILTER_STOP if h.snap > 0.6 else Control.MOUSE_FILTER_IGNORE      # above 60 %: the map must not take orders

static func _queue_fit(h: Handle) -> void:
	if h.fit_pending or not h.is_open() or not (h.form == "dialog" or h.bz): return
	h.fit_pending = true
	_deferred_fit.call_deferred(h)

static func _deferred_fit(h: Handle) -> void:
	h.fit_pending = false
	if h.is_open(): _fit_bz(h) if (h.bz and h.form in ["dialog", "drawer", "panel"]) else _fit_dialog(h)

## where a page goes on beyond the edge of its window it sinks into the window's ground there instead of being cut through its words. Drawn over the page by an item of its own
## (a ScrollContainer draws beneath its children); redrawn only when the page moves or changes size
class EdgeFade extends Node:
	const DEEP := 30.0
	var _it := RID()
	var _sc: ScrollContainer
	func _enter_tree() -> void:
		_sc = get_parent() as ScrollContainer
		_it = RenderingServer.canvas_item_create(); RenderingServer.canvas_item_set_parent(_it, _sc.get_canvas_item()); RenderingServer.canvas_item_set_z_index(_it, 1)
		var b := _sc.get_v_scroll_bar()
		if not b.value_changed.is_connected(_paint): b.value_changed.connect(_paint); b.changed.connect(_paint); _sc.resized.connect(_paint)
		_paint()
	func _exit_tree() -> void:
		if _it.is_valid(): RenderingServer.free_rid(_it); _it = RID()
	func _paint(_v: float = 0.0) -> void:
		if not _it.is_valid(): return
		RenderingServer.canvas_item_clear(_it)
		var b := _sc.get_v_scroll_bar(); var most := b.max_value - b.page
		if most < 2.0 or TBTokens.is_hc() or _sc.size.y < DEEP * 3.0: return                     # high contrast keeps every word at full strength
		var w := _sc.size.x - (b.size.x if b.visible else 0.0)
		_edge(w, _sc.size.y, -1.0, clampf((most - b.value) / DEEP, 0.0, 1.0))
		_edge(w, 0.0, 1.0, clampf(b.value / DEEP, 0.0, 1.0))
	func _edge(w: float, y: float, dir: float, k: float) -> void:
		if k <= 0.0: return
		var on := TBTokens.with_a(TBTokens.P_GROUND, 0.96 * k); var mid := TBTokens.with_a(TBTokens.P_GROUND, 0.55 * k); var no := TBTokens.with_a(TBTokens.P_GROUND, 0.0)
		var m := y + dir * DEEP * 0.45; var e := y + dir * DEEP
		RenderingServer.canvas_item_add_polygon(_it, PackedVector2Array([Vector2(0, y), Vector2(w, y), Vector2(w, m), Vector2(0, m)]), PackedColorArray([on, on, mid, mid]))
		RenderingServer.canvas_item_add_polygon(_it, PackedVector2Array([Vector2(0, m), Vector2(w, m), Vector2(w, e), Vector2(0, e)]), PackedColorArray([mid, mid, no, no]))

## a dialog is as tall as its content, capped to the viewport (a ScrollContainer reports zero height, so it is sized by hand)
static func _fit_dialog(h: Handle) -> void:
	if not h.is_open() or h.form != "dialog": return
	var vs := _vs(h)
	var portrait := is_portrait(vs)
	var w: float
	var aoc_side: bool = false
	if h.wide and not portrait and vs.x >= 720.0: w = minf(vs.x - 32.0, 700.0)
	elif aoc_side: w = clampf(TBHudParts.R(620.0), 420.0, vs.x * 0.42)
	else: w = minf(vs.x - 32.0, 460.0 if portrait else 420.0)
	var c := h.card
	c.custom_minimum_size = Vector2(w, 0)
	var cap: float = vs.y - (24.0 if (portrait or h.short) else 40.0)
	if h.scroll != null:
		var chrome: float = 0.0
		if h.head != null: chrome += h.head.get_combined_minimum_size().y + 1.0
		if h.tabs_slot.visible: chrome += h.tabs_slot.get_combined_minimum_size().y
		if h.footer_wrap.visible: chrome += h.footer_wrap.get_combined_minimum_size().y
		var frame: float = 4.0 if not h.hero else float(h.pad * 2 + 8)
		var body_min: float = h.body_wrap.get_combined_minimum_size().y
		var avail: float = cap - chrome - frame
		if h.pinned != null:
			var pm: float = h.pinned.get_combined_minimum_size().y
			if h.split_wide:
				h.scroll.custom_minimum_size.y = clampf(maxf(body_min, pm), 40.0, maxf(avail, 40.0))
				h.pinned_sc.custom_minimum_size.y = 0.0
			else:
				var ph: float = minf(pm, avail * 0.6)
				h.pinned_sc.custom_minimum_size.y = ph
				h.scroll.custom_minimum_size.y = clampf(body_min, 40.0, maxf(avail - ph - 8.0, 40.0))
		else:
			h.scroll.custom_minimum_size.y = maxf(minf(body_min, avail), 40.0)
	c.size = Vector2(w, 0)
	c.reset_size()
	c.position = ((vs - c.size) * 0.5).floor()
	if aoc_side:
		var top_y: float = maxf(TBHudParts.R(112.0), 64.0)
		c.position = Vector2(vs.x - c.size.x - maxf(TBHudParts.R(150.0), 24.0), minf(top_y, maxf(8.0, vs.y - c.size.y - 8.0))).floor()

static func _snap(h: Handle, to: float) -> void:
	if not h.is_open(): return
	h.snap = to
	var vs := _vs(h)
	var avail: float = vs.y - float(SHEET_BOTTOM)
	var hs: float = clampf(vs.y * to, 240.0, avail)
	var target_pos := Vector2(0, vs.y - float(SHEET_BOTTOM) - hs)
	h.card.custom_minimum_size = Vector2(vs.x, hs)
	if K.motion_ok():
		var tw := h.card.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(h.card, "position", target_pos, 0.2); tw.tween_property(h.card, "size", Vector2(vs.x, hs), 0.2)
	else:
		h.card.position = target_pos; h.card.size = Vector2(vs.x, hs)
	h.root.mouse_filter = Control.MOUSE_FILTER_STOP if to > 0.6 else Control.MOUSE_FILTER_IGNORE

# ---- small shared builders ---------------------------------------------------------------------------------------------------------------
## wrapping paragraph
## a fact row of an announcement (see Handle.fact)
static func fact_row(glyph_id: String, label_text: String, text: String, tone: String = "", phone: bool = false) -> Control:
	var col_t: Color = TBTokens.c("warn") if tone == "warn" else TBTokens.c("ink_1")
	var pc := PanelContainer.new(); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()                                        # a row on the sheet itself, parted from the next by a hairline: no box in the box
	sb.bg_color = TBTokens.with_a(TBTokens.P_NIGHT, 0.0); sb.border_color = TBTokens.P_LINE if not TBTokens.is_hc() else TBTokens.c("ink_0")
	sb.border_width_top = 1; sb.content_margin_top = 10 if phone else 14; sb.content_margin_bottom = 8 if phone else 10; sb.content_margin_left = 4; sb.content_margin_right = 4
	pc.add_theme_stylebox_override("panel", sb)
	var row := K.hbox(12 if phone else 18)
	var ic := K.ring_icon(glyph_id, 34 if phone else 46)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var col := K.vbox(3 if phone else 4); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lb := TBBz.TLabel.new(K.cinzel(500), 11.0 if phone else 13.0, 0.16, 0.0, true)
	lb.text = label_text; lb.add_theme_color_override("font_color", col_t); lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lb.wrap_ok = true; lb.refit()
	col.add_child(lb)
	var tx := K.label(text, 15 if phone else 18, TBTokens.c("ink_0"))
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tx.custom_minimum_size.x = 40
	col.add_child(tx)
	row.add_child(col); pc.add_child(row)
	return pc

static func para(text: String, size: int = 15, color: Color = Color.TRANSPARENT) -> Label:
	var l := K.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 40
	return l

## section caption + hairline; at large text the caption wraps instead of widening the page
static func section(text: String) -> HBoxContainer:
	var h := K.section(text)
	if K.text_scale >= 1.4 and h.get_child_count() > 0 and h.get_child(0) is Label:
		var l: Label = h.get_child(0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 40; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h

## row of equal wrapping chips
static func flow(sep: int = 6) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", sep); f.add_theme_constant_override("v_separation", sep)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return f

## glyph + line + (why or next) + optional action (P-18)
static func empty_state(glyph_id: String, line: String, why: String = "", action_text: String = "", cb: Callable = Callable()) -> Control:
	var v := K.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gl := K.glyph(glyph_id, 40, TBTokens.c("ink_1")); gl.custom_minimum_size = Vector2(0, 46); gl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gl.custom_minimum_size = Vector2(46, 46)
	v.add_child(gl)
	var l1 := para(line, 15, K.TEXT); l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l1)
	if why != "":
		var l2 := para(why, 13, K.DIM); l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l2)
	if action_text != "":
		var b := K.button(action_text, cb); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(b)
	return v

## caption left, figure right (ledger line without leader) as a 2-column grid
static func facts_grid(rows: Array, cols_pairs: int = 1) -> GridContainer:
	var g := GridContainer.new(); g.columns = 2 * cols_pairs if TBKit.text_scale < 1.6 else cols_pairs          # at the largest text the value stands under its caption: beside it there is no room for a word
	g.add_theme_constant_override("h_separation", 14); g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for r in rows:
		var cap := K.label(String(r[0]), 13, K.DIM)
		g.add_child(cap)
		var val := K.label(String(r[1]), 15, r[2] if r.size() > 2 else K.TEXT)
		val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; val.size_flags_horizontal = Control.SIZE_EXPAND_FILL; val.custom_minimum_size.x = 40
		val.resized.connect(func(): K.fit_label_words(val))             # a long word (Russian) is set smaller, not broken
		g.add_child(val)
	return g

# ---- toggle row (P-14): whole row is the target, label left, switch + visible On / Off word right ---------------------------------------------
class ToggleRow extends Button:
	var label_text := ""
	var on := false
	var cb := Callable()
	func _init(l: String, value: bool, callback: Callable) -> void:
		label_text = l; on = value; cb = callback
		flat = true; toggle_mode = false; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(0, TBKit.touch())
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		pressed.connect(func():
			on = not on; queue_redraw()
			if cb.is_valid(): cb.call(on))
		TBKit.a11y(self, l, "switch")
	func _draw() -> void:
		var w := size.x; var h := size.y
		var mode := get_draw_mode()
		if mode == BaseButton.DRAW_HOVER: draw_rect(Rect2(0, 0, w, h - 1), TBTokens.c("paper_1"))
		elif mode == BaseButton.DRAW_PRESSED: draw_rect(Rect2(0, 0, w, h - 1), TBTokens.c("paper_2"))
		if not TBTokens.is_hc(): draw_rect(Rect2(0, h - 1, w, 1), TBTokens.c("hair"))
		var f := TBKit.body_b()
		var fsz := TBKit.fs(15)
		var word: String = TBI18n.T("on") if on else TBI18n.T("off")
		var ww: float = f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var ink: Color = TBTokens.c("ink_0")
		var ty := roundf((h - 1.0 - f.get_height(fsz)) * 0.5 + f.get_ascent(fsz))
		draw_string(f, Vector2(12, ty), label_text, HORIZONTAL_ALIGNMENT_LEFT, maxf(w - 24.0 - ww - 70.0, 40.0), fsz, ink, TextServer.JUSTIFICATION_NONE)
		draw_string(f, Vector2(roundf(w - 12.0 - ww), ty), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, ink)
		# switch: 40 x 22 plate; on = ink fill with a cream square at the right, off = paper with an ink square at the left (position + word, not colour)
		var sx: float = roundf(w - 12.0 - ww - 12.0 - 40.0); var sy: float = roundf((h - 1.0 - 22.0) * 0.5)
		if TBFrame.bezel and not TBTokens.is_hc():
			TBBzParts.draw_switch(self, Rect2(sx, sy, 40, 22), TBLife.follow(self, "on", on, 0.14, 0.14), TBLife.follow(self, "hot", is_hovered()))
			if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 0, 2), Rect2(0, 0, w, h))
			return
		draw_rect(Rect2(sx, sy, 40, 22), TBTokens.c("rule"))
		draw_rect(Rect2(sx + 1, sy + 1, 38, 20), TBTokens.c("ink_0") if on else TBTokens.c("paper_1"))
		var kx: float = sx + (21.0 if on else 3.0)
		draw_rect(Rect2(kx, sy + 3, 16, 16), TBTokens.c("cream") if on else TBTokens.c("ink_0"))
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 0, 2), Rect2(0, 0, w, h))

static func toggle(label_text: String, value: bool, cb: Callable) -> Button:
	return ToggleRow.new(label_text, value, cb)

# ---- confirmation dialog (P-16): L1 consequence / L2 data loss; default focus Cancel, the confirm names the act -------------------------------
static func confirm(parent: Control, title_text: String, text: String, confirm_label: String, on_yes: Callable, danger: bool = true, glyph_id: String = "warning", cancel_label: String = "", extra: Control = null) -> Handle:
	var h := open(parent, Kind.DIALOG, title_text, glyph_id, {"width": 420})
	h.lead(text)
	if extra != null: h.body.add_child(extra)
	var cancel := K.button(cancel_label if cancel_label != "" else T.call("cancel"), func(): h.close())
	var yes: Button
	if danger:                                                   # destructive: hold 600 ms (or Enter twice)
		var db := K.danger(confirm_label, Callable(), "warning") as K.DangerBtn
		db.make_hold()
		db.confirmed.connect(func(): h.close(); on_yes.call())
		yes = db
	else:
		yes = K.button(confirm_label, func(): h.close(); on_yes.call(), true)
	h.actions(cancel, yes)
	h.focus_target = cancel
	if wants_focus(): cancel.grab_focus.call_deferred()
	return h

# ---- card: command-card look with effect / cost chips (event choices, diplomacy and spy actions) ------------------------------------------------
class Card extends PanelContainer:
	signal activated
	var disabled := false
	var recommended := false
	var _hover := false
	var _down := false
	var _cb := Callable()
	## chips: [[text, glyph, tone], ...]; `below` puts them under the title (effects), otherwise at the right (cost)
	func _init(glyph_id: String, title_text: String, detail: String, chips: Array, cb: Callable, reason: String = "", rec: bool = false, below: bool = true) -> void:
		recommended = rec; _cb = cb; disabled = reason != ""
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_ALL; mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(0, 56)
		var row := TBKit.hbox(12); add_child(row)
		var ink: Color = TBTokens.c("ink_off") if disabled else TBTokens.c("ink_0")
		if glyph_id != "" and TBFrame.bezel:
			row.add_child(TBKit.ring_icon(glyph_id, 36, disabled))
		elif glyph_id != "":
			var tile := Control.new(); tile.custom_minimum_size = Vector2(32, 32); tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER; tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ts := TBFrame.plate(TBTokens.c("paper_0"), TBTokens.c("hair"), 2, 0, 0, 0)
			tile.draw.connect(func():
				tile.draw_style_box(ts, Rect2(Vector2.ZERO, tile.size))
				TBGlyph.draw(tile, glyph_id, (tile.size * 0.5).round(), 20.0, ink))
			row.add_child(tile)
		var col := TBKit.vbox(3); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_SHRINK_CENTER; col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := TBKit.label(TBKit._cap(title_text), 13 if TBFrame.bezel else 15, ink); t.add_theme_font_override("font", TBKit.tracked(TBKit.display(), 1) if TBFrame.bezel else TBKit.body_b())
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.custom_minimum_size.x = 40
		col.add_child(t)
		if detail != "":
			var d := TBKit.label(detail, 13, TBTokens.c("ink_off") if disabled else TBTokens.c("ink_1")); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE; d.size_flags_horizontal = Control.SIZE_EXPAND_FILL; d.custom_minimum_size.x = 40
			col.add_child(d)
		var cf := HFlowContainer.new(); cf.add_theme_constant_override("h_separation", 6); cf.add_theme_constant_override("v_separation", 4); cf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for c in chips:
			var cc: Control = TBKit.chip(String(c[0]), String(c[1]) if c.size() > 1 else "", String(c[2]) if c.size() > 2 else "neutral")
			cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cf.add_child(cc)
		if TBFrame.bezel and not chips.is_empty():
			var fxv := TBKit.vbox(0); fxv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var rest: Array = []
			for c2 in chips:
				var gl2: String = String(c2[1]) if c2.size() > 1 else ""
				if gl2 == "tri_up" or gl2 == "tri_down":
					var fr: Control = TBKit.fx_row(String(c2[0]), String(c2[2]) if c2.size() > 2 else "neutral"); fr.mouse_filter = Control.MOUSE_FILTER_IGNORE; fxv.add_child(fr)
				else: rest.append(c2)
			if fxv.get_child_count() > 0: col.add_child(fxv)
			else: fxv.free()
			for c3 in cf.get_children(): c3.queue_free()
			for c4 in rest:
				var cc4: Control = TBKit.chip(String(c4[0]), String(c4[1]) if c4.size() > 1 else "", String(c4[2]) if c4.size() > 2 else "neutral")
				cc4.mouse_filter = Control.MOUSE_FILTER_IGNORE; cf.add_child(cc4)
			if not rest.is_empty(): col.add_child(cf)
		elif below and not chips.is_empty(): col.add_child(cf)
		if reason != "":
			var rr := TBKit.hbox(4); rr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rr.add_child(TBKit.glyph("lock", 14, TBTokens.c("neg")))
			var rl := TBKit.label(reason, 13, TBTokens.c("neg")); rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rl.custom_minimum_size.x = 40
			rr.add_child(rl); col.add_child(rr)
			tooltip_text = reason
		row.add_child(col)
		if not below and not TBFrame.bezel and not chips.is_empty():
			cf.size_flags_horizontal = Control.SIZE_SHRINK_END; cf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(cf)
		mouse_entered.connect(func(): _hover = true; _apply())
		mouse_exited.connect(func(): _hover = false; _apply())
		_apply()
	func _apply() -> void:
		var st := "disabled" if disabled else ("pressed" if _down else ("hover" if _hover else "normal"))
		add_theme_stylebox_override("panel", TBKit.card_style(st, recommended, false))
	func _draw() -> void:
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 4, 0), Rect2(Vector2.ZERO, size))
	func _gui_input(e: InputEvent) -> void:
		if disabled: return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_down = true; _apply()
			else:
				var fire := _down and Rect2(Vector2.ZERO, size).has_point(e.position)
				_down = false; _apply()
				if fire: _fire()
			accept_event()
		elif e.is_action_pressed("ui_accept"):
			_fire(); accept_event()
	func _fire() -> void:
		activated.emit()
		if _cb.is_valid(): _cb.call()

static func card(glyph_id: String, title_text: String, detail: String, chips: Array, cb: Callable, reason: String = "", rec: bool = false, below: bool = true) -> Card:
	return Card.new(glyph_id, title_text, detail, chips, cb, reason, rec, below)

# ---- selectable chip button (filters, tiers, legend toggles): selected = paper-2 fill + 3 px oxblood bar + check glyph (never a black slab, never colour alone) ----
class ChipBtn extends Button:
	var on := false
	func _init(txt: String, selected: bool, cb: Callable) -> void:
		text = txt; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(0, TBKit.touch() - 8)
		if cb.is_valid(): pressed.connect(cb)
		set_on(selected)
	func set_on(v: bool) -> void:
		on = v
		var fills: Array = ["paper_2", "paper_2", "paper_2"] if on else ["paper_0", "paper_hover", "paper_2"]
		var border: String = "ink_1" if on else "rule"
		var sf := TBKit._pl(fills[0], border, 4, 0, 10.0, 6); if on: sf.set_content_margin(SIDE_LEFT, 28.0)
		var hf := TBKit._pl(fills[1], border, 4, 0, 10.0, 6); if on: hf.set_content_margin(SIDE_LEFT, 28.0)
		var pf := TBKit._pl(fills[2], border, 4, 0, 10.0, 6); if on: pf.set_content_margin(SIDE_LEFT, 28.0)
		add_theme_stylebox_override("normal", sf); add_theme_stylebox_override("hover", hf)
		add_theme_stylebox_override("pressed", pf); add_theme_stylebox_override("hover_pressed", pf)
		add_theme_font_size_override("font_size", TBKit.fs(14))
		add_theme_font_override("font", TBKit.body_b() if on else TBKit.body())
		add_theme_stylebox_override("focus", TBFrame.focus(false, 4, 0))
		var tc: Color = TBTokens.c("ink_0")
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: add_theme_color_override(fc, tc)
		queue_redraw()
	func _draw() -> void:
		if on:
			TBGlyph.draw_filled(self, "check", Vector2(15, roundf(size.y * 0.5)), 14.0, TBTokens.c("oxblood"))
			draw_rect(Rect2(4, size.y - 3, size.x - 8, 3), TBTokens.c("oxblood"))


# ---- compact segmented control: 40 high, selected = paper-2 fill + heavier text + 3 px oxblood bottom bar (the lighter treatment of art review A-2) ----
class SegCell extends Button:
	var on := false
	func _draw() -> void:
		if on and not TBFrame.bezel: draw_rect(Rect2(0, size.y - 3, size.x, 3), TBTokens.c("oxblood"))

class Seg extends PanelContainer:
	signal chosen(id: String)
	var current := ""
	var _btns := {}
	var _order: Array = []
	var _vb: VBoxContainer
	var _sig := ""
	var _track := TBBz.Track.new()
	func setup(items: Array, cur: String) -> Seg:
		current = cur
		add_theme_stylebox_override("panel", TBKit._empty if TBFrame.bezel else TBFrame.plate(TBTokens.c("rule"), TBTokens.c("rule"), 4, 0, 1, 1))
		_vb = VBoxContainer.new(); _vb.add_theme_constant_override("separation", 6 if TBFrame.bezel and TBTokens.is_hc() else 1); add_child(_vb)
		var n := items.size()
		for i in n:
			var id: String = items[i][0]
			var b := SegCell.new(); b.text = String(items[i][1]); b.focus_mode = Control.FOCUS_ALL; b.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size = Vector2(0, (TBKit.touch() if TBKit.touch_large else 28) if TBFrame.bezel else TBKit.touch() - 8)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.set_meta("mask", (TBFrame.TL | TBFrame.BL if i == 0 else 0) | (TBFrame.TR | TBFrame.BR if i == n - 1 else 0))
			b.pressed.connect(func(): select(id, true))
			_btns[id] = b; _order.append(id)
		_place_rows([_order.duplicate()])
		_restyle()
		_fit_cells()
		return self

	## lay the cells out in the given rows (arrays of ids); each cell is as wide as its longest word at least, the rest of the row's width goes to the longer labels
	func _place_rows(rows: Array) -> void:
		for r in _vb.get_children():
			for c in r.get_children(): r.remove_child(c)
			_vb.remove_child(r); r.queue_free()
		for ids in rows:
			var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6 if TBFrame.bezel and TBTokens.is_hc() else 1); _vb.add_child(row)
			row.sort_children.connect(func(): _to_plate.call_deferred(false))
			for id in ids:
				var b: SegCell = _btns[id]
				b.custom_minimum_size.x = float(b.get_meta("wmin", 0.0))
				row.add_child(b)
		var sig := ""
		for ids in rows: sig += str(ids.size()) + ","
		_sig = sig

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and TBFrame.bezel: _relayout.call_deferred()
		elif what == NOTIFICATION_SORT_CHILDREN and TBFrame.bezel: _to_plate.call_deferred(false)
	func _cell_rect(b: Control) -> Rect2: return Rect2(b.position + (b.get_parent() as Control).position + _vb.position, b.size)
	func _to_plate(slide: bool) -> void:
		var b: SegCell = _btns.get(current)
		if not is_inside_tree() or b == null or b.size.x < 2.0 or b.get_parent() == null: return
		_track.go(self, _cell_rect(b), slide); queue_redraw()
	func _draw() -> void:
		if not TBFrame.bezel or _vb == null: return
		var cells: Array = []
		for id in _order:
			if _btns[id].get_parent() == null: return
			cells.append(_cell_rect(_btns[id]))
		_track.draw(get_canvas_item(), Rect2(_vb.position, _vb.size), cells, _order.find(current))

	## cells are packed into rows from the width the Seg was given: as many per row as fit with every word whole. A narrow card or a long label ("DEUTERANOPIA")
	## makes a second row instead of squeezing a cell until a word breaks in the middle. (The cells only get their minimum width here: a container can never be
	## given less than its minimum, so setting it earlier would just make the Seg wider than its place.)
	func _relayout() -> void:
		if not is_inside_tree() or size.x < 8.0 or _order.is_empty(): return
		var rows: Array = []; var cur: Array = []; var w := 0.0
		for id in _order:
			var cw: float = float((_btns[id] as Button).get_meta("wmin", 0.0))
			if not cur.is_empty() and w + 6.0 + cw > size.x + 0.5: rows.append(cur); cur = []; w = 0.0
			w += (6.0 if not cur.is_empty() else 0.0) + cw; cur.append(id)
		if not cur.is_empty(): rows.append(cur)
		if rows.size() == 2 and (rows[1] as Array).size() == 1 and (rows[0] as Array).size() >= 3 and float(_btns[rows[0][-1]].get_meta("wmin", 0.0)) + 6.0 + float(_btns[rows[1][0]].get_meta("wmin", 0.0)) <= size.x: (rows[1] as Array).push_front((rows[0] as Array).pop_back())          # no cell alone in the second row
		var most := 0.0                                                             # equal cells whenever every label fits one; otherwise the longer labels get more
		for id in _order: most = maxf(most, float((_btns[id] as Button).get_meta("wmin", 0.0)))
		for ids in rows:
			var even: bool = (most + 1.0) * ids.size() <= size.x
			for id in ids: (_btns[id] as Button).size_flags_stretch_ratio = 1.0 if even else float((_btns[id] as Button).get_meta("ratio", 1.0))
		var sig := ""
		for ids in rows: sig += str(ids.size()) + ","
		if sig != _sig:
			_place_rows(rows); _restyle()
			_fit_cells()

	## the width a cell needs: its longest word (in the cell's own font, tracking included) plus the plate's margins; recorded, applied by _place_rows
	func _fit_cells() -> void:
		if not TBFrame.bezel: return
		for k in _btns:
			var b: SegCell = _btns[k]
			var f: Font = b.get_theme_font("font"); var fsz: int = b.get_theme_font_size("font_size")
			var sb: StyleBox = b.get_theme_stylebox("normal")
			var pad: float = (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)) if sb != null else 22.0
			var longest := 0.0; var whole: float = f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			for wd in b.text.split(" ", false): longest = maxf(longest, f.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x)
			b.set_meta("wmin", ceilf(longest + pad + 2.0))
			b.set_meta("ratio", maxf(1.0, whole * 0.5 + longest * 0.5)); b.size_flags_stretch_ratio = float(b.get_meta("ratio"))
	func select(id: String, emit: bool = false) -> void:
		current = id; _restyle(); _to_plate(true)
		if emit: chosen.emit(id)
	func _restyle() -> void:
		for k in _btns:
			var b: SegCell = _btns[k]
			var on: bool = k == current
			if TBFrame.bezel:
				TBBz.style_cell(b, on); b.on = on; continue
			var m: int = b.get_meta("mask")
			var fills: Array = ["paper_2", "paper_2", "paper_2"] if on else ["paper_0", "paper_hover", "paper_2"]
			b.add_theme_stylebox_override("normal", TBKit._pl(fills[0], "", 4, 0, 10.0, 6, false, 1.0, m))
			b.add_theme_stylebox_override("hover", TBKit._pl(fills[1], "", 4, 0, 10.0, 6, false, 1.0, m))
			b.add_theme_stylebox_override("pressed", TBKit._pl(fills[2], "", 4, 0, 10.0, 6, false, 1.0, m))
			b.add_theme_stylebox_override("hover_pressed", TBKit._pl(fills[2], "", 4, 0, 10.0, 6, false, 1.0, m))
			b.add_theme_stylebox_override("focus", TBFrame.focus(false, 0, 2))
			b.add_theme_font_override("font", TBKit.body_b() if on else TBKit.body())
			b.add_theme_font_size_override("font_size", TBKit.fs(14))
			var tc: Color = TBTokens.c("ink_0")
			for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(fc, tc)
			b.on = on
			b.set_pressed_no_signal(false)
			b.tooltip_text = ""                                              # a tab says its own name: no tooltip repeating it
			b.queue_redraw()

static func seg(items: Array, current: String, cb: Callable) -> Seg:
	var s := Seg.new().setup(items, current)
	s.chosen.connect(cb)
	return s

static func chip_button(txt: String, selected: bool, cb: Callable) -> ChipBtn:
	return ChipBtn.new(txt, selected, cb)


## flag + name (+ a mono figure) as a static tag, e.g. the great powers of an era
static func flag_tag(tex: Texture2D, text: String, figure: String = "") -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", TBBz.well_box(TBTokens.BZ_WELL_LINE, 10.0, 4.0) if TBFrame.bezel else TBFrame.plate(TBTokens.c("paper_1"), TBTokens.c("rule"), TBTokens.CUT_CHIP, 0, 8, 4))
	pc.custom_minimum_size = Vector2(0, 32); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := K.hbox(6); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; pc.add_child(h)
	if tex != null:
		var tr := TextureRect.new(); tr.texture = tex; tr.custom_minimum_size = Vector2(24, 16); tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER; tr.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(tr)
	var l := K.label(text, 14, TBTokens.c("ink_0")); l.add_theme_font_override("font", K.body_b()); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(l)
	if figure != "":
		var n := K.num(figure, 12, TBTokens.c("ink_1")); n.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(n)
	return pc

# ---- flat entry: a wrapping text row with an optional leading glyph, hairline below, whole row is the target (Annals, alerts) --------------------------
class Entry extends PanelContainer:
	signal activated
	var _cb := Callable()
	var _hover := false
	var _down := false
	func _init(text: String, glyph_id: String, text_col: Color, cb: Callable, glyph_col: Color = Color.TRANSPARENT, trailing: String = "") -> void:
		_cb = cb
		custom_minimum_size = Vector2(0, TBKit.touch())
		var interactive := cb.is_valid()
		focus_mode = Control.FOCUS_ALL if interactive else Control.FOCUS_NONE
		if interactive: mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		add_theme_stylebox_override("panel", TBFrame.plate(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0, 10, 8, false, 0))
		var row := TBKit.hbox(10); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(row)
		if glyph_id != "":
			var gl := TBKit.glyph(glyph_id, 18, glyph_col if glyph_col.a > 0.0 else text_col); gl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; gl.custom_minimum_size = Vector2(20, 22)
			row.add_child(gl)
		var l := TBKit.label(text, 14, text_col); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.custom_minimum_size.x = 40
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		if trailing != "":
			var tg := TBKit.glyph(trailing, 18, TBTokens.c("ink_1")); tg.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(tg)
		if interactive:
			mouse_entered.connect(func(): _hover = true; queue_redraw())
			mouse_exited.connect(func(): _hover = false; queue_redraw())
			TBKit.a11y(self, text, "button")
	func _draw() -> void:
		TBBz.row_light(get_canvas_item(), size.x, size.y - 1.0, TBLife.follow(self, "hot", _hover), 0.6 if _down else 0.0)
		if not TBTokens.is_hc(): draw_rect(Rect2(0, size.y - 1, size.x, 1), TBTokens.c("hair"))
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 0, 2), Rect2(Vector2.ZERO, size))
	func _gui_input(e: InputEvent) -> void:
		if not _cb.is_valid(): return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: _down = true; queue_redraw()
			else:
				var fire := _down and Rect2(Vector2.ZERO, size).has_point(e.position)
				_down = false; queue_redraw()
				if fire: activated.emit(); _cb.call()
			accept_event()
		elif e.is_action_pressed("ui_accept"):
			activated.emit(); _cb.call(); accept_event()

static func entry(text: String, glyph_id: String, text_col: Color, cb: Callable, glyph_col: Color = Color.TRANSPARENT, trailing: String = "") -> Entry:
	return Entry.new(text, glyph_id, text_col, cb, glyph_col, trailing)
