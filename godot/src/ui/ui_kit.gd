## Shared UI kit (art bible 3, 7; accessibility A11Y-FOCUS / TXT / CON / TOUCH / MOT): flat chamfered plates, ink on paper, brass for the one primary.
## Colours come from TBTokens only (the old constant names remain as aliases); fonts per 7.2; every control that takes focus draws the focus ring.
## After changing TBTokens.mode, text_scale or touch_large call K.theme() again and rebuild the screen (the aliases refresh in theme()).
class_name TBKit
extends RefCounted

## ---- old colour names, now aliases of tokens (refreshed by sync_palette) ---------------------------------------------------
static var BG: Color
static var PANEL: Color
static var PANEL2: Color
static var LINE: Color
static var TEXT: Color
static var DIM: Color
static var GOLD: Color
static var GOLD2: Color
static var RED: Color
static var CRIMSON: Color
static var GREEN: Color
static var STEEL: Color
static var BRASS_LT: Color
static var BRASS: Color
static var CREAM: Color
static var SMOKE: Color
static var UMBER: Color
static var RED_LT: Color
static var GREEN_LT: Color
const MIN_TOUCH := 48                   # A11Y-TCH-001: unconditional (never gated on the platform); touch() returns 56 with Large targets

## ---- player-facing accessibility settings (set by apply_settings(cfg); then rebuild the screens) --------------------------------
static var text_scale: float = 1.0     # 1.0 / 1.25 / 1.5 / 2.0 (A11Y-TXT-001); independent of the layout scale (cfg "ui")
static var readable_fonts := false     # A11Y-TXT-004: no tracked capitals, Alegreya Bold instead of Cinzel
static var reduce_motion := false      # A11Y-MOT-001: ask motion_ok() before every tween / spin / pulse
static var large_targets := false      # A11Y-TCH-001: 56 instead of 48 (alias of touch_large)
static var touch_large := false
static var dp_scale := 1.0             # A11Y-TXT-005: logical px per dp
static var cvd := "off"                # A11Y-CVD: "off" | "deuter" | "protan" | "tritan" (palettes are the map / lens agents' job)
static var tts_on := false             # A11Y-SR-004: cfg["tts"]
static var confirm := "risky"          # "off" | "risky" | "all": cfg["confirm"]; the HUD / order flow asks need_confirm(risky)
static var mirror := false             # one-handed layout: HUD side controls swap sides (cfg["mirror"])
static var vis_alerts := false         # A11Y-AUD-006: show the visual alert strip (forced on while sound is muted)
static var sound_muted := false        # cfg["sound"] == false
static var allow_shake := false        # A11Y-MOT-002 bans shake; kept false, shake() is a no-op unless a test flips it

## settings bus: connect to K.settings_changed(cfg) to rebuild a screen after text size / contrast / motion / targets changed
class _Bus extends RefCounted:
	signal changed(cfg: Dictionary)
static var _bus: _Bus = _Bus.new()

static func _static_init() -> void:
	sync_palette()

static func sync_palette() -> void:
	BG = TBTokens.c("table"); PANEL = TBTokens.c("paper_0"); PANEL2 = TBTokens.c("paper_1"); LINE = TBTokens.c("rule")
	TEXT = TBTokens.c("ink_0"); DIM = TBTokens.c("ink_1"); GOLD = TBTokens.c("ink_1"); GOLD2 = TBTokens.c("oxblood")
	RED = TBTokens.c("neg"); CRIMSON = TBTokens.c("neg"); GREEN = TBTokens.c("pos"); STEEL = TBTokens.c("info")
	BRASS_LT = TBTokens.c("brass_lt"); BRASS = TBTokens.c("brass"); CREAM = TBTokens.c("cream"); SMOKE = TBTokens.c("smoke")
	UMBER = TBTokens.c("bar_1"); RED_LT = TBTokens.c("neg_bar"); GREEN_LT = TBTokens.c("pos_bar")

## Read every accessibility key of cfg into the statics, rebuild the theme and tell open screens (settings_changed).
## Returns the new Theme: `theme = K.apply_settings(cfg)` on the root Control. Missing keys fall back to defaults, "contrast": true migrates to hc "light".
static func apply_settings(cfg: Dictionary) -> Theme:
	text_scale = _snap_scale(float(cfg.get("text_scale", 1.0)))
	readable_fonts = bool(cfg.get("readable", false))
	reduce_motion = bool(cfg.get("reduce_motion", false))
	touch_large = bool(cfg.get("touch_large", false)); large_targets = touch_large
	var hc: String = String(cfg.get("hc", "off"))
	if hc == "off" and bool(cfg.get("contrast", false)): hc = "light"
	TBTokens.mode = TBTokens.mode_from_setting(hc)
	cvd = String(cfg.get("cvd", "off")) if String(cfg.get("cvd", "off")) in ["off", "deuter", "protan", "tritan"] else "off"
	TBEmblem.mode = String(cfg.get("icons", "colour")) if String(cfg.get("icons", "colour")) in ["colour", "brass", "classic"] else "colour"
	tts_on = bool(cfg.get("tts", false))
	confirm = String(cfg.get("confirm", "risky")) if String(cfg.get("confirm", "risky")) in ["off", "risky", "all"] else "risky"
	mirror = bool(cfg.get("mirror", false))
	sound_muted = not bool(cfg.get("sound", true))
	vis_alerts = bool(cfg.get("vis_alerts", false))
	if tts_on: ensure_speaker()
	var t: Theme = theme()
	_bus.changed.emit(cfg)
	return t

static func _snap_scale(v: float) -> float:
	var best: float = 1.0
	for st in [1.0, 1.25, 1.5, 2.0]:
		if absf(v - st) < absf(v - best): best = st
	return best

## the OS "reduce motion" preference where Godot 4.4 can see it (no API: the TB_REDUCE_MOTION env var and Android's animator scale hint); else false
static func os_prefers_reduced_motion() -> bool:
	if OS.get_environment("TB_REDUCE_MOTION") != "": return OS.get_environment("TB_REDUCE_MOTION") != "0"
	return false


static func fs(px: float) -> int:                       ## a font size through the text scale, never below the type floor (TBTokens.FS_FLOOR; the 12 unit floor is for map labels, min_font())
	return maxi(roundi(TBTokens.snap_fs(px) * text_scale), roundi(TBTokens.FS_FLOOR * dp_scale))
static func min_font() -> int: return roundi(12.0 * dp_scale)
static func dp(n: float) -> int: return roundi(n * dp_scale)
static func touch() -> int: return TBTokens.TOUCH_LARGE if touch_large else TBTokens.TOUCH
static func contrast(a: Color, b: Color) -> float: return TBTokens.contrast(a, b)

# ---- motion (A11Y-MOT-001/002): every tween, spin, pulse and fade asks motion_ok() first --------------------------------------------------
## false when the player chose Reduce motion (or the TB_NOANIM test override is set): skip the tween, cut instantly
static func motion_ok() -> bool: return TBMapView.animate and not reduce_motion
## the title globe may auto-spin only when this is true
static func spin_ok() -> bool: return motion_ok()
## duration through the setting: 0.0 when motion is reduced (tweens of 0 s finish at once)
static func dur(seconds: float) -> float: return seconds if motion_ok() else 0.0
## a tween that does nothing visible when motion is reduced: `K.tween(node, "modulate:a", 1.0, 0.18)`; returns null when it cut instantly
static func tween(node: Node, prop: String, to: Variant, seconds: float, from: Variant = null) -> Tween:
	if not motion_ok() or not node.is_inside_tree():
		node.set_indexed(NodePath(prop), to); return null
	var tw := node.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var tp := tw.tween_property(node, prop, to, minf(seconds, 0.25))
	if from != null: tp.from(from)
	return tw
## shake is banned (A11Y-MOT-002): a no-op unless allow_shake is flipped by a test. Show the reason inline instead.
static func shake(ctrl: Control, px: float = 4.0) -> void:
	if not allow_shake or not motion_ok() or not ctrl.is_inside_tree(): return
	var x0: float = ctrl.position.x
	var tw := ctrl.create_tween()
	tw.tween_property(ctrl, "position:x", x0 + px, 0.04); tw.tween_property(ctrl, "position:x", x0 - px, 0.08); tw.tween_property(ctrl, "position:x", x0, 0.04)

# ---- semantics and speech (A11Y-SR-001/004/005) ---------------------------------------------------------------------------------------
## accessible name / role / description: tooltip text plus meta for the later AccessKit binding. The tooltip is only set when empty or when it still
## shows the previous auto name, so a better name given later replaces a default one.
static func a11y(ctrl: Control, accessible_name: String, role: String = "", desc: String = "") -> void:
	var tip: String = accessible_name if desc == "" else "%s. %s" % [accessible_name, desc]
	var prev: Variant = ctrl.get_meta("a11y") if ctrl.has_meta("a11y") else null
	# a tooltip that only repeats what the control already says (a button with its own text, a lens tab) adds nothing: the name is kept for screen readers, not shown
	var says_so: bool = (ctrl is BaseButton and String(ctrl.get("text")) != "") or ctrl.has_meta("no_tip")
	if says_so:
		if prev is Dictionary and String((prev as Dictionary).get("tip", "")) == ctrl.tooltip_text: ctrl.tooltip_text = ""
	elif ctrl.tooltip_text == "" or (prev is Dictionary and String((prev as Dictionary).get("tip", "")) == ctrl.tooltip_text): ctrl.tooltip_text = tip
	ctrl.set_meta("a11y", {"name": accessible_name, "role": role, "desc": desc, "tip": tip})

## what a control says when it receives focus: "Name, role, state"
static func a11y_text(ctrl: Control) -> String:
	if not ctrl.has_meta("a11y"): return ""
	var m: Variant = ctrl.get_meta("a11y")
	if not (m is Dictionary): return ""
	var d: Dictionary = m
	var parts: PackedStringArray = [String(d.get("name", ""))]
	var role: String = String(d.get("role", ""))
	if role != "":
		var rk := "a11y_" + role
		parts.append(TBI18n.T(rk) if TBI18n.has_key(rk) else role)
	if String(d.get("desc", "")) != "": parts.append(String(d["desc"]))
	return ", ".join(parts)

static var tts_warning := ""             # set when the current language has no installed voice (shown beside the Test voice button)
static var _utt := 0
static func tts_available() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)

## voice id for the interface language: an exact language match, else the default voice (tts_warning says so; Uzbek often has none)
static func tts_voice() -> String:
	tts_warning = ""
	if not tts_available(): return ""
	var lang: String = TBI18n.lang
	var vs: PackedStringArray = DisplayServer.tts_get_voices_for_language(lang)
	if not vs.is_empty(): return vs[0]
	tts_warning = TBI18n.T("tts_no_voice", {"lang": {"en": "English", "ru": "Русский", "uz": "Oʻzbekcha"}.get(lang, lang)})
	var all: Array[Dictionary] = DisplayServer.tts_get_voices()
	return String(all[0]["id"]) if not all.is_empty() else ""

## speak when "Speak alerts" is on (cfg["tts"]); interrupt = cut the current phrase. Safe on headless / unsupported platforms.
static func announce(text: String, interrupt: bool = true) -> void:
	if not tts_on or text.strip_edges() == "" or not tts_available(): return
	_speak(text, interrupt)

static func _speak(text: String, interrupt: bool) -> void:
	_utt += 1
	DisplayServer.tts_speak(text, tts_voice(), 80, 1.0, 1.0, _utt, interrupt)

## the Test voice button: speaks even when the setting is off; returns false (and sets tts_warning) when speech is unavailable
static func tts_test() -> bool:
	if not tts_available():
		tts_warning = TBI18n.T("tts_unavailable"); return false
	_speak(TBI18n.T("tts_test_phrase"), true)
	return true

static func tts_stop() -> void:
	if tts_available(): DisplayServer.tts_stop()

## speaks the semantic name of whatever receives focus and stops on Esc; installed once when speech is turned on
class Speaker extends Node:
	func _ready() -> void:
		name = "TBSpeaker"; process_mode = Node.PROCESS_MODE_ALWAYS
		get_viewport().gui_focus_changed.connect(func(c: Control):
			if TBKit.tts_on and c != null: TBKit.announce(TBKit.a11y_text(c)))
	func _input(e: InputEvent) -> void:
		if TBKit.tts_on and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE: TBKit.tts_stop()

static func ensure_speaker() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or tree.root.has_node("TBSpeaker"): return
	tree.root.add_child.call_deferred(Speaker.new())

## a disabled control always says why (art bible 7.5)
static func disable(ctrl: BaseButton, reason: String = "") -> void:
	ctrl.disabled = true
	if reason != "": ctrl.tooltip_text = reason

# ---- fonts ------------------------------------------------------------------------------------------------------------------
static var _fonts := {}
static var _trk := {}
static func _font(file: String, fallbacks: Array = []) -> FontFile:
	if _fonts.has(file): return _fonts[file]
	var f: FontFile = load("res://assets/fonts/%s.woff2" % file)
	if f != null:
		f = f.duplicate()
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED     # glyphs on whole pixels: the baked HUD pieces and the live text are then the same picture
		for fb in fallbacks:
			var ff: Font = load("res://assets/fonts/%s.woff2" % fb)
			if ff != null:
				ff = ff.duplicate(); ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
				f.fallbacks.append(ff)
	_fonts[file] = f
	return f

## Alegreya: body 500, emphasis / buttons / rows 700, flavour 400 italic (Latin and Cyrillic)
## Typography. Atlas Ledger: Inter (400 body, 500 buttons, 600 titles and figures) with tabular numbers; Barlow Condensed 600 for map labels.
## The title screen keeps the Alegreya / Cinzel serif look (serif = true while it is shown).
static var serif := false
static func _inter(w: int) -> Font:
	return _font("inter-latin-%d-normal" % w, ["inter-cyrillic-%d-normal" % w])
static func body() -> Font:
	if serif and TBFrame.bezel: return alegreya(400)               # the demo's body face is Alegreya 400
	return _font("body-latin-500-normal", ["body-cyrillic-500-normal"]) if serif else _inter(400)
static func body_b() -> Font: return _ui(700) if (serif and TBFrame.bezel) else _font("body-latin-700-normal", ["body-cyrillic-700-normal"]) if serif else _inter(600)
static func body_m() -> Font: return _ui(500) if (serif and TBFrame.bezel) else _font("body-latin-700-normal", ["body-cyrillic-700-normal"]) if serif else _inter(500)
static func body_i() -> Font: return alegreya(400, true) if (serif and TBFrame.bezel) else _font("body-latin-400-italic", ["body-cyrillic-400-italic"]) if serif else _inter(400)
## Inter 600 is the heavy face for titles and figures; Barlow Condensed 600 for the map (Cyrillic falls back to Inter)
static func heavy() -> Font: return _inter(600)
## tabular figures: a variation of the font with the `tnum` feature on (columns of numbers align)
static var _tab := {}
static func tabular(base: Font) -> Font:
	var k := base.get_instance_id()
	if _tab.has(k): return _tab[k]
	var v := FontVariation.new(); v.base_font = base; v.opentype_features = {"tnum": 1}
	_tab[k] = v
	return v
static func display() -> Font:
	if readable_fonts or not serif: return body_b()
	if TBFrame.bezel: return titling(700)
	return map_face()
## names written on the map itself, and the End Turn dial: the engraver's small capitals
static func map_face() -> Font:
	return _font("display-latin-700-normal", ["display-cyrillic-700-normal"])
static func wordmark() -> Font: return _font("display-latin-900-normal", ["display-cyrillic-900-normal"])
## JetBrains Mono: figures 700, deltas 400
static func mono() -> Font: return _font("jetbrains-mono-latin-400-normal", ["jetbrains-mono-cyrillic-400-normal"]) if (serif and not TBFrame.bezel) else tabular(body())
static func mono_b() -> Font: return _font("jetbrains-mono-latin-700-normal", ["jetbrains-mono-cyrillic-700-normal"]) if (serif and not TBFrame.bezel) else tabular(body_b())
## ---- the demo's faces (bezel.css): Cinzel 500 / 700 caps, Alegreya 400 / 500 / 700 and 400 italic, JetBrains Mono. Readable fonts swap Cinzel for Alegreya Bold.
## the interface faces (tools/fonts/build.py): Alegreya Sans for labels, buttons, figures and body (lining tabular figures), Alegreya for titles and quotes. Latin, extended Latin and Cyrillic.
static func _ui(w: int) -> Font:
	var ww: int = 400 if w < 450 else (500 if w < 600 else (700 if w < 750 else 800))
	return _font("ui-latin-%d-normal" % ww, ["ui-latin-ext-%d-normal" % ww, "ui-cyrillic-%d-normal" % ww])
## labels and buttons (the name is history: these were Cinzel capitals once)
static func cinzel(w: int = 700) -> Font: return _ui(500 if w < 600 else 700)
## window titles, names of states, headlines
static func titling(w: int = 800) -> Font:
	if not readable_fonts and TBFrame.bezel: return _font("caps-latin-700-normal", ["caps-cyrillic-700-normal", "title-latin-ext-800-normal"])                  # the engraver's small capitals of the map: one voice for every title, name and button
	var ww: int = 700 if w < 750 else 800
	return _font("title-latin-%d-normal" % ww, ["title-latin-ext-%d-normal" % ww, "title-cyrillic-%d-normal" % ww])
static func alegreya(w: int = 400, italic: bool = false) -> Font:
	if italic: return _font("title-latin-500-italic", ["title-latin-ext-500-italic", "title-cyrillic-500-italic"])
	return _ui(500 if w < 450 else w)
## the End Turn dial keeps its own face
static func dial_face(w: int = 700) -> Font:
	return _font("display-latin-%d-normal" % (500 if w < 600 else 700), ["display-cyrillic-%d-normal" % (500 if w < 600 else 700)])
static func jbm(bold: bool = false) -> Font:
	var ww: int = 700 if bold else 400
	return _font("jetbrains-mono-latin-%d-normal" % ww, ["jetbrains-mono-cyrillic-%d-normal" % ww])
## the demo's phone layout (a 390 unit stage, css height < 560): 34 unit buttons, smaller leader rows, windows next to the rail. `phone_override` = 1 / 0 forces it
## (specimen sheets, tests); -1 decides by the viewport of `n` (landscape and shorter than 560 units)
static var phone_override := -1
## a screen held upright: no room for two columns, or for a button beside its text
static func narrow() -> bool:
	var t := Engine.get_main_loop() as SceneTree
	return t != null and t.root != null and t.root.get_visible_rect().size.x < 560.0

static func is_phone(n: Node = null) -> bool:
	if phone_override >= 0: return phone_override == 1
	if n == null or not n.is_inside_tree(): return false
	var vs: Vector2 = n.get_viewport().get_visible_rect().size
	return vs.y < 560.0 and vs.x > vs.y
## fractional font size through the text scale (the demo uses 11.5, 15.5 ...), never below the type floor (TBTokens.FS_FLOOR)
static func fsf(px: float) -> float: return maxf(TBTokens.snap_fs(px) * text_scale, TBTokens.FS_FLOOR)
## letter-spacing in units for a tracked face (`em` of the size, e.g. .16); none for Readable fonts
static func trk(size: float, em: float) -> float: return 0.0 if readable_fonts else size * minf(em, 0.02)          # words are set as words now: hardly any tracking is left

## letter-spaced face, created once per (font, spacing)
static func tracked(base: Font, spacing: float) -> Font:
	if TBFrame.bezel and spacing <= 3.0 and base != wordmark() and base != map_face(): return base          # words in sentence case are not letter-spaced
	var key := "%d:%d" % [base.get_instance_id(), int(spacing)]
	if _trk.has(key): return _trk[key]
	var v := FontVariation.new(); v.base_font = base; v.spacing_glyph = int(spacing)
	_trk[key] = v
	return v

# ---- text builders --------------------------------------------------------------------------------------------------------------
static func label(text: String, size: int = 0, color: Color = Color.TRANSPARENT) -> Label:
	var l := Label.new()
	l.text = text
	if size > 0: l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color if color.a > 0.0 else TEXT)
	return l

## a wrapping plain label: its longest word must fit the room it has (else the engine breaks the word in the middle): the font is set smaller one unit at a time, never below 9
static func fit_label_words(l: Label) -> void:
	var room: float = l.size.x
	if room < 60.0 or l.has_meta("fitting") or l.text == "": return
	l.set_meta("fitting", true)
	var f: Font = l.get_theme_font("font")
	var base: int = int(l.get_meta("fs0")) if l.has_meta("fs0") else l.get_theme_font_size("font_size")
	l.set_meta("fs0", base)
	var words: PackedStringArray = l.text.replace("-", " ").split(" ", false)
	var sz: int = base
	while sz > 9:
		var worst := 0.0
		for wd in words: worst = maxf(worst, f.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x)
		if worst <= room - 1.0: break
		sz -= 1
	if sz != l.get_theme_font_size("font_size"): l.add_theme_font_size_override("font_size", sz)
	l.remove_meta("fitting")

## panel / modal title: Cinzel 700, oxblood on paper (brass-lt on bar); Cyrillic falls back to Alegreya SC one px larger
static func title(text: String, size: int = 20, color: Color = Color.TRANSPARENT, em: float = -1.0, line_h: float = -1.0) -> Label:
	if TBFrame.bezel:                                   # a title: Alegreya 800 in sentence case; a small one is a label in the sans
		var big: bool = size >= 17
		var px: float = float(size) * (1.12 if big else 1.06)
		var tl := TBBz.TLabel.new(titling(800) if big else cinzel(700), px, 0.0, (px if line_h < 0.0 else maxf(line_h, px)), false)
		tl.text = text
		tl.add_theme_color_override("font_color", color if color.a > 0.0 else TEXT)
		tl.refit()
		return tl
	var l := label(text, size + (1 if TBI18n.lang == "ru" and not readable_fonts else 0), color if color.a > 0.0 else GOLD2)
	l.add_theme_font_override("font", display() if readable_fonts else tracked(display(), 1))
	return l

## figure in JetBrains Mono 700
static func num(text: String, size: int = 16, color: Color = Color.TRANSPARENT) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", mono_b())
	return l

## signed delta under a figure: Mono 400 12
static func delta(text: String, color: Color = Color.TRANSPARENT) -> Label:
	var l := label(text, 12, color if color.a > 0.0 else DIM)
	l.add_theme_font_override("font", mono())
	return l

## caption / unit / label: Alegreya 700 caps, 12 px floor (Cyrillic keeps sentence case and no tracking)
static func caps(text: String, size: int = 12, color: Color = Color.TRANSPARENT) -> Label:
	if TBFrame.bezel:                                   # a caption: the sans in sentence case (TLabel sets what used to be small capitals)
		var tl := TBBz.TLabel.new(cinzel(700), float(11 if size == 12 else size), 0.2, 0.0, true)
		tl.text = text
		tl.add_theme_color_override("font_color", color if color.a > 0.0 else DIM)
		tl.refit()
		return tl
	var up: bool = TBI18n.lang != "ru" and not readable_fonts
	var l := label(text, maxi(size, 12), color if color.a > 0.0 else DIM)
	l.add_theme_font_override("font", tracked(body_b(), 1) if up else body_b())
	return l

static func hbox(sep: int = 6) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); return h

static func vbox(sep: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v

## 1 px hairline divider (grouping aid, never relied on alone; removed in high contrast)
static func hair() -> Control:
	var r := ColorRect.new(); r.color = TBTokens.c("hair") if not TBTokens.is_hc() else Color.TRANSPARENT
	r.custom_minimum_size = Vector2(0, TBBz.hair_w if TBFrame.bezel else 1.0); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## 12 x 12 colour square with a 1 px ink outline (nation colour in lens legends, art bible 5.4)
class ColorChip extends Control:
	var color := Color.WHITE
	func _init(c: Color = Color.WHITE, px: int = 12) -> void:
		color = c; custom_minimum_size = Vector2(px, px); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), TBTokens.c("ink_0"))
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), color)

static func color_chip(rgb: int) -> Control:
	return ColorChip.new(Color.hex((rgb << 8) | 0xFF))

## +608 / −42 (true minus), the sign always shown
static func signed(v: float) -> String:
	var n := int(round(v))
	if absi(n) >= 10000: return ("+" if n > 0 else "−") + fmt(absf(v))
	return "+%d" % n if n > 0 else ("−%d" % -n if n < 0 else "0")

static func fmt(v: float) -> String:
	var a := absf(v)
	var s: String
	if a >= 1000000.0: s = "%.1fM" % (a / 1000000.0)
	elif a >= 10000.0: s = "%.1fk" % (a / 1000.0)
	else: s = str(int(round(a)))
	return ("−" + s) if v < 0.0 and s != "0" else s

# ---- vector textures for theme icons (no Image is ever allocated) ----------------------------------------------------------------
## a Texture2D that paints itself: slider thumb, slider tick, check box
class VecTex extends Texture2D:
	var kind := "thumb"
	var px := 24
	var c1 := Color.WHITE
	var c2 := Color.BLACK
	func _init(k: String, size_px: int, a: Color, b: Color) -> void:
		kind = k; px = size_px; c1 = a; c2 = b
	func _draw(to_canvas_item: RID, pos: Vector2, _modulate: Color, _transpose: bool) -> void:
		match kind:
			"thumb":
				var key := Vector2i(px, 24)
				var g: Variant = TBFrame._geo_get(key)
				if g == null:
					var c := Vector2(px * 0.5, px * 0.5)
					g = [TBFrame._circle(c, px * 0.5 - 0.5, 40), TBFrame._closed(TBFrame._circle(c, px * 0.5 - 1.0, 40))]
					TBFrame._geo_put(key, g)
				RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D(0.0, pos.round()))
				RenderingServer.canvas_item_add_polygon(to_canvas_item, g[0], TBFrame._pc(c1))
				RenderingServer.canvas_item_add_polyline(to_canvas_item, g[1], TBFrame._pc(c2), 2.0 if TBTokens.is_hc() else 1.0, true)
				RenderingServer.canvas_item_add_set_transform(to_canvas_item, Transform2D.IDENTITY)
			"tick":
				RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(pos.round(), Vector2(1, px)), c1)
			"box_on", "box_off":
				var r := Rect2(pos.round() + Vector2(2, 2), Vector2(px - 4, px - 4))
				RenderingServer.canvas_item_add_rect(to_canvas_item, r, c2)
				RenderingServer.canvas_item_add_rect(to_canvas_item, r.grow(-1), c1 if kind == "box_off" else c2)
				if kind == "box_on":
					var cx := r.position.x; var cy := r.position.y; var s := r.size.x
					RenderingServer.canvas_item_add_polyline(to_canvas_item, _tick_pts(cx, cy, s), TBFrame._pc(c1), 2.0, true)
	static func _tick_pts(cx: float, cy: float, s: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(cx + s * 0.22, cy + s * 0.52), Vector2(cx + s * 0.44, cy + s * 0.74), Vector2(cx + s * 0.80, cy + s * 0.28)])

# ---- theme -------------------------------------------------------------------------------------------------------------------------
static var _empty := StyleBoxEmpty.new()
static var _flat := {}
## borderless chamfered fill (hover / pressed squares of icon buttons), cached per colour
static func flat_plate(fill: Color, cut_px: int = 4) -> TBFrame:
	var key := "%s%d" % [fill.to_html(true), cut_px]
	if _flat.has(key): return _flat[key]
	var f := TBFrame.plate(fill, Color.TRANSPARENT, cut_px, 0, 0, 0, false, 0)
	_flat[key] = f
	return f

static func _pl(fill_tok: String, border_tok: String, cut_px: int = 4, elev: int = 0, px: float = 16.0, py: float = 10.0, pressed: bool = false, alpha: float = 1.0, mask: int = TBFrame.ALL, border_px: int = 1) -> TBFrame:
	var f := TBFrame.plate(TBTokens.ca(fill_tok, alpha) if fill_tok != "" else Color.TRANSPARENT, TBTokens.ca(border_tok, alpha) if border_tok != "" else Color.TRANSPARENT, cut_px, elev, px, py, pressed, border_px, mask)
	return f

## Bezel buttons are notched plates 38 px tall inside the 48 px hit area (A11Y-TCH-001 keeps the target, the plate stays tight)
static func _bpl(fill_tok: String, border_tok: String, px: float, pressed: bool, bw: int) -> TBFrame:
	var f: TBFrame = _pl(fill_tok, border_tok, 4, 0, px, 8, pressed, 1.0, TBFrame.ALL, bw)
	if TBFrame.bezel: f.vis_h = 38
	return f

## the Bezel notched button as theme styleboxes (for plain Button nodes; K.button() draws the same plate itself with exact text)
static func _bz_button_set(t: Theme, cls: String, variant: int, left_pad: float = 14.0) -> void:
	var states := {"normal": [false, false, false], "hover": [true, false, false], "pressed": [true, true, false], "hover_pressed": [true, true, false], "disabled": [false, false, true]}
	for st in states:
		var a: Array = states[st]
		var sb := TBBz.Notch.new(variant, a[0], a[1], a[2])
		sb.content_margin_left = left_pad; sb.content_margin_right = 14.0; sb.content_margin_top = 8.0; sb.content_margin_bottom = 8.0
		t.set_stylebox(st, cls, sb)
	t.set_stylebox("focus", cls, _empty)
	var c1: Dictionary = TBBz.btn_colors_hc(variant, false) if TBTokens.is_hc() else TBBz.btn_colors(variant, 0.0)
	var c2: Dictionary = TBBz.btn_colors_hc(variant, true) if TBTokens.is_hc() else TBBz.btn_colors(variant, 1.0)
	t.set_color("font_color", cls, c1["tx"]); t.set_color("font_focus_color", cls, c1["tx"])
	t.set_color("font_hover_color", cls, c2["tx"]); t.set_color("font_pressed_color", cls, c2["tx"]); t.set_color("font_hover_pressed_color", cls, c2["tx"])
	t.set_color("font_disabled_color", cls, TBBz.dim(c1["tx"]))
	t.set_font("font", cls, cinzel(700)); t.set_font_size("font_size", cls, roundi(fsf(15.0)))

static func _button_set(t: Theme, cls: String, fill: String, hover: String, press: String, border: String, text_tok: String, dis_alpha: float, ring_on_bar: bool, left_pad: float = 16.0, border_px: int = 1) -> void:
	if TBFrame.bezel:
		var vr: int = TBBz.V.SEC
		if fill == "act": vr = TBBz.V.PRI
		elif fill == "wax": vr = TBBz.V.DNG
		_bz_button_set(t, cls, vr, 44.0 if left_pad > 40.0 else 14.0)
		return
	var bw: int = border_px
	var hb: String = border
	if TBFrame.bezel and fill.begins_with("paper"): border = "rule"; hb = "brass_lt"
	elif TBFrame.bezel and fill == "act": hb = "act_rim"
	t.set_stylebox("normal", cls, _bpl(fill, border, left_pad, false, bw))
	t.set_stylebox("hover", cls, _bpl(hover, hb, left_pad, false, bw))
	t.set_stylebox("pressed", cls, _bpl(press, hb, left_pad, true, bw))
	t.set_stylebox("hover_pressed", cls, _bpl(press, hb, left_pad, true, bw))
	if fill == "act":          # a disabled primary drops to the locked secondary look (the dark slab must never look available)
		t.set_stylebox("disabled", cls, _pl("paper_1", "ink_off", 4, 0, left_pad, 8, false, 1.0))
	else:
		t.set_stylebox("disabled", cls, _pl(fill, "ink_off" if fill.begins_with("paper") else border, 4, 0, left_pad, 8, false, dis_alpha, TBFrame.ALL, bw))
	t.set_stylebox("focus", cls, TBFrame.focus(ring_on_bar, 4, 0, "on_act", "act_rim") if fill == "act" else TBFrame.focus(ring_on_bar, 4, 0))
	t.set_color("font_color", cls, TBTokens.c(text_tok)); t.set_color("font_hover_color", cls, TBTokens.c(text_tok))
	t.set_color("font_pressed_color", cls, TBTokens.c(text_tok)); t.set_color("font_focus_color", cls, TBTokens.c(text_tok))
	t.set_color("font_hover_pressed_color", cls, TBTokens.c(text_tok))
	t.set_color("font_disabled_color", cls, TBTokens.c("ink_off") if (fill.begins_with("paper") or fill == "act") else TBTokens.ca(text_tok, 0.7))
	if TBFrame.bezel: t.set_font("font", cls, tracked(display(), 1)); t.set_font_size("font_size", cls, fs(13))
	else: t.set_font("font", cls, body_b()); t.set_font_size("font_size", cls, fs(15))

static func theme() -> Theme:
	sync_palette()
	TBFrame.ensure_watch()
	var t := Theme.new()
	t.default_font = body()
	t.default_font_size = fs(15)
	t.set_color("font_color", "Label", TEXT)
	# native tooltips (guide 6.9): ink-700, hairline, radius 10, 13 px
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = TBTokens.c("bar_1"); tsb.border_color = TBTokens.c("rule"); tsb.set_border_width_all(1); tsb.set_corner_radius_all(10)
	tsb.content_margin_left = 12; tsb.content_margin_right = 12; tsb.content_margin_top = 8; tsb.content_margin_bottom = 8
	t.set_stylebox("panel", "TooltipPanel", tsb)
	t.set_font_size("font_size", "TooltipLabel", 13); t.set_color("font_color", "TooltipLabel", TBTokens.c("ink_0"))
	# secondary button: the default for everything that is not the one primary of its container
	for cls in ["Button", "OptionButton", "MenuButton"]:
		_button_set(t, cls, "paper_1", "paper_hover", "paper_2", "paper_1", "ink_0", 0.6, false)
	# primary (brass) and danger (flat wax) are theme variations: K.button(..., true), K.danger(...)
	t.set_type_variation("PrimaryButton", "Button")
	_button_set(t, "PrimaryButton", "act", "act_hover", "act_press", "act", "on_act", 0.4, false, 16.0, 1)       # Atlas: signal fill, ink text
	t.set_type_variation("DangerButton", "Button")
	_button_set(t, "DangerButton", "wax", "wax_hover", "wax_press", "wax", "on_wax", 0.4, true)
	t.set_type_variation("DangerGlyphButton", "Button")
	_button_set(t, "DangerGlyphButton", "wax", "wax_hover", "wax_press", "wax", "on_wax", 0.4, true, 44.0)
	# check box / switch: a square box with a tick, never colour alone
	for cls in ["CheckBox", "CheckButton"]:
		for st in ["normal", "hover", "pressed", "disabled", "hover_pressed"]: t.set_stylebox(st, cls, _empty)
		t.set_stylebox("focus", cls, TBFrame.focus(false, 2, 0))
		t.set_color("font_color", cls, TEXT); t.set_color("font_hover_color", cls, TEXT); t.set_color("font_pressed_color", cls, TEXT); t.set_color("font_hover_pressed_color", cls, TEXT)
		t.set_color("font_disabled_color", cls, TBTokens.c("ink_off")); t.set_color("font_focus_color", cls, TEXT)
		t.set_font("font", cls, body_b()); t.set_font_size("font_size", cls, fs(15))
		t.set_constant("h_separation", cls, 10)
		var on := VecTex.new("box_on", 24, TBTokens.c("cream"), TBTokens.c("ink_0")); var off := VecTex.new("box_off", 24, TBTokens.c("paper_1"), TBTokens.c("rule"))
		for ic in ["checked", "checked_mirrored", "radio_checked"]: t.set_icon(ic, cls, on)
		for ic in ["unchecked", "unchecked_mirrored", "radio_unchecked"]: t.set_icon(ic, cls, off)
		for ic in ["checked_disabled", "checked_disabled_mirrored", "radio_checked_disabled"]: t.set_icon(ic, cls, VecTex.new("box_on", 24, TBTokens.c("paper_1"), TBTokens.c("ink_off")))
		for ic in ["unchecked_disabled", "unchecked_disabled_mirrored", "radio_unchecked_disabled"]: t.set_icon(ic, cls, VecTex.new("box_off", 24, TBTokens.c("paper_1"), TBTokens.c("ink_off")))
	# panels are flat plates: paper-0, 1 px rule, cut 6, one hard shadow
	t.set_stylebox("panel", "PanelContainer", _pl("paper_0", "rule", TBTokens.CUT_PANEL, 1, 16, 12))
	t.set_stylebox("panel", "Panel", _pl("paper_0", "rule", TBTokens.CUT_PANEL, 1, 16, 12))
	# inputs: paper-1 plate, 1 px rule, cut 4
	var le := _pl("paper_1", "rule", 4, 0, 12, 10)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", TBFrame.focus(false, 4, 0))
	t.set_stylebox("read_only", "LineEdit", _pl("paper_1", "hair", 4, 0, 12, 10, false, 0.6))
	t.set_color("font_color", "LineEdit", TEXT); t.set_color("caret_color", "LineEdit", GOLD2); t.set_font("font", "LineEdit", body()); t.set_font_size("font_size", "LineEdit", fs(15))
	t.set_color("font_placeholder_color", "LineEdit", DIM); t.set_color("font_uneditable_color", "LineEdit", TBTokens.c("ink_off"))
	t.set_color("selection_color", "LineEdit", TBTokens.ca("brass", 0.45))
	t.set_constant("minimum_character_width", "LineEdit", 4)
	# slider: 4 px track, 24 px vector thumb (the thumb is a self-drawing texture, no Image)
	var rail := StyleBoxFlat.new(); rail.bg_color = TBTokens.c("paper_1"); rail.border_color = TBTokens.c("rule"); rail.set_border_width_all(1)
	rail.content_margin_top = 2; rail.content_margin_bottom = 2
	var fillbox := StyleBoxFlat.new(); fillbox.bg_color = TBTokens.c("brass_lt" if TBFrame.bezel else "ink_0"); fillbox.content_margin_top = 2; fillbox.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", rail); t.set_stylebox("grabber_area", "HSlider", fillbox); t.set_stylebox("grabber_area_highlight", "HSlider", fillbox)
	t.set_stylebox("focus", "HSlider", TBFrame.focus(false, 4, 0))
	t.set_icon("grabber", "HSlider", VecTex.new("thumb", TBTokens.THUMB, TBTokens.c("brass"), TBTokens.c("ink_0")))
	t.set_icon("grabber_highlight", "HSlider", VecTex.new("thumb", TBTokens.THUMB, TBTokens.c("brass_hover"), TBTokens.c("ink_0")))
	t.set_icon("grabber_disabled", "HSlider", VecTex.new("thumb", TBTokens.THUMB, TBTokens.c("paper_1"), TBTokens.c("ink_off")))
	t.set_icon("tick", "HSlider", VecTex.new("tick", 6, TBTokens.c("rule"), TBTokens.c("rule")))
	# scrollbars: a slim flat rule-coloured grabber
	var sb := StyleBoxEmpty.new(); sb.content_margin_left = 6; sb.content_margin_right = 6; sb.content_margin_top = 6; sb.content_margin_bottom = 6
	var grab := StyleBoxFlat.new(); grab.bg_color = TBTokens.c("rule"); grab.content_margin_left = 6; grab.content_margin_right = 6; grab.content_margin_top = 6; grab.content_margin_bottom = 6
	var grab_hot := StyleBoxFlat.new(); grab_hot.bg_color = TBTokens.c("ink_1"); grab_hot.content_margin_left = 6; grab_hot.content_margin_right = 6; grab_hot.content_margin_top = 6; grab_hot.content_margin_bottom = 6
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", cls, sb); t.set_stylebox("scroll_focus", cls, sb)
		t.set_stylebox("grabber", cls, grab); t.set_stylebox("grabber_highlight", cls, grab_hot); t.set_stylebox("grabber_pressed", cls, grab_hot)
	# popups (option lists, context menus): a paper plate, rows at least 44 high
	t.set_stylebox("panel", "PopupMenu", _pl("paper_0", "rule", 4, 0, 6, 6))
	t.set_stylebox("hover", "PopupMenu", _pl("paper_hover", "", 0, 0, 0, 0))
	t.set_stylebox("separator", "PopupMenu", _hline())
	t.set_font("font", "PopupMenu", body_b()); t.set_font_size("font_size", "PopupMenu", fs(15))
	t.set_color("font_color", "PopupMenu", TEXT); t.set_color("font_hover_color", "PopupMenu", TEXT); t.set_color("font_disabled_color", "PopupMenu", TBTokens.c("ink_off"))
	t.set_constant("v_separation", "PopupMenu", maxi(18, touch() - roundi(fs(15) * 1.25)))
	t.set_stylebox("separator", "HSeparator", TBBz.HairBox.new(TBTokens.c("hair")) if TBFrame.bezel else _hline())
	# tooltips: dark plate, cream text
	t.set_stylebox("panel", "TooltipPanel", _pl("bar_0", "rule_dark", 4, 0, 10, 6, false, 0.96))
	t.set_color("font_color", "TooltipLabel", TBTokens.c("cream")); t.set_font("font", "TooltipLabel", body()); t.set_font_size("font_size", "TooltipLabel", fs(14))
	if TBFrame.bezel: _bz_theme(t)
	return t

## Bezel overrides of the base theme: thin brass-brown scrollbars (scrollbar-color #5a4a26), tooltip plate (#tip), inputs as engraved wells, popups as plates
static func _bz_theme(t: Theme) -> void:
	t.default_font = alegreya(400)
	var gb := StyleBoxFlat.new(); gb.bg_color = TBTokens.with_a(TBTokens.BZ_LO, 0.75) if not TBTokens.is_hc() else TBTokens.c("ink_1"); gb.set_corner_radius_all(4)
	var gh := StyleBoxFlat.new(); gh.bg_color = TBTokens.c("brass") if not TBTokens.is_hc() else TBTokens.c("ink_0"); gh.set_corner_radius_all(4)
	for sb in [gb, gh]:
		(sb as StyleBoxFlat).content_margin_left = 4; (sb as StyleBoxFlat).content_margin_right = 4; (sb as StyleBoxFlat).content_margin_top = 4; (sb as StyleBoxFlat).content_margin_bottom = 4
	var tr := StyleBoxFlat.new(); tr.bg_color = TBTokens.with_a(TBTokens.BZ_TRACK_BG, 0.7) if not TBTokens.is_hc() else Color.TRANSPARENT; tr.set_corner_radius_all(4); tr.content_margin_left = 4; tr.content_margin_right = 4; tr.content_margin_top = 4; tr.content_margin_bottom = 4
	for cls in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", cls, tr); t.set_stylebox("scroll_focus", cls, tr)
		t.set_stylebox("grabber", cls, gb); t.set_stylebox("grabber_highlight", cls, gh); t.set_stylebox("grabber_pressed", cls, gh)
	var tp := TBBz.Plate.new(6.0, true)
	tp.content_margin_left = 16.0; tp.content_margin_right = 16.0; tp.content_margin_top = 12.0; tp.content_margin_bottom = 11.0
	t.set_stylebox("panel", "TooltipPanel", tp)
	t.set_font("font", "TooltipLabel", alegreya(400)); t.set_font_size("font_size", "TooltipLabel", fs(15.5)); t.set_color("font_color", "TooltipLabel", DIM)
	var le := TBBz.Well.new(TBTokens.BZ_WELL_LINE if not TBTokens.is_hc() else TBTokens.c("ink_0"), 12.0, 8.0)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("read_only", "LineEdit", TBBz.Well.new(TBTokens.BZ_WELL_LINE, 12.0, 8.0))
	t.set_font("font", "LineEdit", alegreya(400)); t.set_font_size("font_size", "LineEdit", fs(16))
	var pp := TBBz.Plate.new(8.0, true)
	pp.content_margin_left = 7.0; pp.content_margin_right = 7.0; pp.content_margin_top = 6.0; pp.content_margin_bottom = 6.0
	t.set_stylebox("panel", "PopupMenu", pp)
	t.set_font("font", "PopupMenu", cinzel(700)); t.set_font_size("font_size", "PopupMenu", fs(12.5))
	t.set_stylebox("hover", "PopupMenu", TBBz.Well.new(TBTokens.BZ_ROW_HOT, 0, 0, TBTokens.BZ_ROW_HOT))

static func _hline() -> StyleBoxLine:
	var sep := StyleBoxLine.new(); sep.color = TBTokens.c("hair"); sep.thickness = 1
	return sep

# ---- buttons -----------------------------------------------------------------------------------------------------------------------
## secondary by default, `primary` = the ink slab with brass text (one per container). Focusable, >= 48 high, activates on release.
## (buttons used to be set in capitals; words are read faster as words)
static func _cap(text: String) -> String:
	return text

static func button(text: String, cb: Callable = Callable(), primary: bool = false, small: bool = false, icon: String = "", sub: String = "", kbd: String = "") -> Button:
	var b: Button
	if TBFrame.bezel:                                   # the demo's notched plate (.bt): 32 units, exact text, 5 unit hit margin
		var bb := TBBz.Btn.new(_cap(text), TBBz.V.PRI if primary else TBBz.V.SEC, small)
		bb.glyph = icon; bb.sub = sub; bb.kbd = kbd
		if text_scale >= 1.4: bb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART          # large text: a long label wraps rather than widening the panel (native text, same plate)
		b = bb
	else:
		b = Button.new()
		b.text = _cap(text)
		b.custom_minimum_size = Vector2(96, touch())
		b.focus_mode = Control.FOCUS_ALL
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		if text_scale >= 1.4: b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART        # large text: a long label wraps rather than widening the panel
	if primary: b.theme_type_variation = &"PrimaryButton"
	if cb.is_valid(): b.pressed.connect(cb)
	a11y(b, text, "button")
	return b

## flat wax button for irreversible verbs (declare war, attack, break pact); a left glyph is drawn when given
class DangerBtn extends TBBz.Btn:
	signal confirmed
	const HOLD_T := 0.6
	var hold_confirm := false         ## destructive confirm: hold 600 ms, or press Enter twice
	var _hold := 0.0
	var _holding := false
	var _armed := false
	var _text0 := ""
	func _init(g: String) -> void:
		super._init("", TBBz.V.DNG, false)
		glyph = g
		if not TBFrame.bezel: make_legacy()           # the title screen keeps the old flat wax button (theme styleboxes, glyph at the left)
	## turns the button into a hold-to-confirm control; `confirmed` fires instead of `pressed`
	func make_hold() -> void:
		hold_confirm = true; _text0 = text
		tooltip_text = TBI18n.T("hold_confirm")
		set_process(false)
	func _gui_input(e: InputEvent) -> void:
		if not hold_confirm or disabled: return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if e.pressed: _holding = true; _hold = 0.0; set_process(true)
			else:
				if _holding and _hold < HOLD_T: _flash_hint()
				_holding = false; _hold = 0.0; queue_redraw()
		elif e is InputEventScreenTouch:
			accept_event()
		elif e.is_action_pressed("ui_accept") and not e.is_echo():
			accept_event()
			if _armed: _armed = false; text = _text0; confirmed.emit()
			else:
				_armed = true; text = TBI18n.T("press_again")
				get_tree().create_timer(3.0).timeout.connect(func():
					if is_instance_valid(self) and _armed: _armed = false; text = _text0)
	func _flash_hint() -> void:
		text = TBI18n.T("hold_confirm")
		get_tree().create_timer(1.4).timeout.connect(func(): if is_instance_valid(self) and not _armed: text = _text0)
	func _process(delta: float) -> void:
		if not _holding: set_process(false); return
		_hold += delta
		queue_redraw()
		if _hold >= HOLD_T:
			_holding = false; _hold = 0.0; set_process(false); queue_redraw(); confirmed.emit()
	func _draw() -> void:
		if not legacy:
			hold = clampf(_hold / HOLD_T, 0.0, 1.0) if (hold_confirm and _hold > 0.0) else 0.0
			super._draw()
			return
		if hold_confirm and _hold > 0.0:
			var w: float = size.x * clampf(_hold / HOLD_T, 0.0, 1.0)
			var by: float = size.y - 4.0
			draw_rect(Rect2(0, by, w, 4.0), TBTokens.HOLD_BAR)
		if glyph == "": return
		var col := get_theme_color("font_disabled_color" if disabled else "font_color")
		var dy: float = 1.0 if get_draw_mode() == BaseButton.DRAW_PRESSED else 0.0
		TBGlyph.draw(self, glyph, Vector2(roundf(22.0), roundf(size.y * 0.5 + dy)), 20.0, col)

static func danger(text: String, cb: Callable = Callable(), glyph: String = "swords") -> Button:
	var b := DangerBtn.new(glyph)
	b.text = _cap(text)
	if TBFrame.bezel: b._refit()
	if not TBFrame.bezel:
		b.custom_minimum_size = Vector2(96, touch())
		b.focus_mode = Control.FOCUS_ALL
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	b.theme_type_variation = &"DangerGlyphButton" if glyph != "" else &"DangerButton"
	if cb.is_valid(): b.pressed.connect(cb)
	a11y(b, text, "button")
	return b

## a drawn glyph as a Control: K.glyph("coin", 20, K.TEXT)
class GlyphIcon extends Control:
	var glyph := ""
	var col := Color.WHITE
	var filled := false
	var px := 20
	func _init(g: String, size_px: int, c: Color, fill: bool = false) -> void:
		glyph = g; px = size_px; col = c; filled = fill
		var pad_px: int = 0 if TBFrame.bezel else 2                  # the demo's svg icons are exactly their size
		custom_minimum_size = Vector2(size_px + pad_px, size_px + pad_px); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var c := Vector2(roundf(size.x * 0.5), roundf(size.y * 0.5))
		if TBFrame.bezel and TBGlyph.ic_name(glyph) != "":              # the demo's icon set (round caps, 1.7 stroke on the 24 grid)
			TBGlyph.draw_ic(self, glyph, size * 0.5, float(px), col); return
		if filled: TBGlyph.draw_filled(self, glyph, c, float(px), col)
		else: TBGlyph.draw(self, glyph, c, float(px), col)

static func glyph(g: String, size_px: int = 20, color: Color = Color.TRANSPARENT, filled: bool = false) -> Control:
	return GlyphIcon.new(g, size_px, color if color.a > 0.0 else TEXT, filled)

## square button with only a drawn glyph (close, back...). Hit area >= 48, visual square 40 (art bible 7.5).
class IconBtn extends Button:
	var glyph := "close"
	var on_bar := false
	var active := false
	var preview_state := ""          # "hover" / "pressed" / "focus": freezes a state for specimen sheets and tests
	var _px := 40
	func _init(g: String, cb: Callable, px: int = 40, bar: bool = false) -> void:
		glyph = g; on_bar = bar; _px = px
		var hit := maxi(px, TBKit.touch())
		if TBFrame.bezel:                  # `.xbtn`: a 36 unit round button; the hit area grows to the touch size around it
			custom_minimum_size = Vector2(px, px); size_flags_vertical = Control.SIZE_SHRINK_CENTER; size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		else:
			custom_minimum_size = Vector2(hit, hit)
		focus_mode = Control.FOCUS_ALL; flat = true
		action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		if cb.is_valid(): pressed.connect(cb)
		var nm: String = {"gear": "settings"}.get(g, g)
		TBKit.a11y(self, TBI18n.T(nm) if TBI18n.has_key(nm) else nm.replace("_", " ").capitalize(), "button")     # icon-only: always named (callers may refine with K.a11y)
	func _has_point(p: Vector2) -> bool:
		if not TBFrame.bezel: return Rect2(Vector2.ZERO, size).has_point(p)
		var grow: float = maxf((float(TBKit.touch()) - minf(size.x, size.y)) * 0.5, 0.0)
		return Rect2(-grow, -grow, size.x + 2.0 * grow, size.y + 2.0 * grow).has_point(p)
	func _draw() -> void:
		var mode := get_draw_mode()
		if preview_state == "hover": mode = BaseButton.DRAW_HOVER
		elif preview_state == "pressed": mode = BaseButton.DRAW_PRESSED
		if TBFrame.bezel:
			var hot: bool = (mode == BaseButton.DRAW_HOVER or mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED) and not disabled
			var ht: float = (1.0 if hot else 0.0) if preview_state != "" else TBLife.follow(self, "hot", hot)
			var d: float = minf(size.x, size.y)
			var c: Vector2 = (size * 0.5)
			var ci := get_canvas_item()
			TBBz.round_btn(ci, c, d, TBTokens.with_a(TBTokens.c("rule"), 0.9).lerp(TBTokens.c("brass_lt"), ht), ht)
			var ink: Color = TBTokens.c("ink_0").lerp(TBTokens.BZ_WHITE, ht)
			if TBTokens.is_hc(): ink = TBTokens.c("ink_0")
			if disabled: ink = TBTokens.c("ink_off")
			var gs: float = roundf(d * 0.42) if glyph in ["close", "back"] else roundf(d * 0.6)
			if glyph == "back": TBGlyph.draw(self, "back", c, gs, ink)
			else: TBGlyph.draw_ic(self, glyph, c, gs, ink)
			if has_focus() and TBFrame.kbd_nav or preview_state == "focus": TBBz.ring_stroke(ci, c, d * 0.5 + 4.0, 2.0, TBTokens.c("brass_lt") if not TBTokens.is_hc() else TBTokens.c("ink_0"))
			return
		var vis := float(mini(int(minf(size.x, size.y)), TBTokens.ICON_VISUAL))
		var r := Rect2(roundf((size.x - vis) * 0.5), roundf((size.y - vis) * 0.5), vis, vis)
		var fill := Color.TRANSPARENT
		if mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED: fill = TBTokens.c("bar_2" if on_bar else "paper_2")
		elif mode == BaseButton.DRAW_HOVER: fill = TBTokens.c("bar_2" if on_bar else "paper_hover")
		if fill.a > 0.0: draw_style_box(TBKit.flat_plate(fill, 4), r)
		var col: Color = TBTokens.c("ink_off" if not on_bar else "smoke") if disabled else TBTokens.c("cream" if on_bar else "ink_0")
		if active and on_bar: col = TBTokens.c("brass_lt")
		var dy: float = 1.0 if mode == BaseButton.DRAW_PRESSED else 0.0
		var gs: float = 24.0 if vis >= 32.0 else roundf(vis * 0.6)
		if active: TBGlyph.draw_filled(self, glyph, r.get_center().round() + Vector2(0, dy), gs, col)
		else: TBGlyph.draw(self, glyph, r.get_center().round() + Vector2(0, dy), gs, col)
		if has_focus() or preview_state == "focus": draw_style_box(TBFrame.focus(on_bar, 4, 0), r)


# ---- Bezel instruments for headers -------------------------------------------------------------------------------------------------------------
## a brass instrument ring with a glyph in its face: the icon of a window header (round = instrument)
class RingIcon extends Control:
	var glyph := ""
	var muted := false
	var icon_px := 0.0               # explicit icon size (0 = .48 of the ring)
	func _init(g: String, px: int = 38) -> void:
		glyph = g; custom_minimum_size = Vector2(px, px); mouse_filter = Control.MOUSE_FILTER_IGNORE; size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var c := (size * 0.5)
		if TBFrame.bezel:                                         # the emblem on the enamel of its domain
			var d: float = minf(size.x, size.y)
			TBBz.icon_medal(self, glyph, c, d, 0.0, muted)
			return
		var fr: float = TBBezel.ring(self, c, minf(size.x, size.y) * 0.5 - 1.5, 0, TBTokens.c("bar_0"))
		TBGlyph.draw(self, glyph, c.round(), fr * 1.2, TBTokens.c("ink_off") if muted else TBTokens.ink_for(TBTokens.c("brass_lt")), 1.6)

static func ring_icon(g: String, px: int = 38, muted: bool = false) -> Control:
	var r := RingIcon.new(g, px); r.muted = muted
	return r

## a rule between parts of a page
class TickRule extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 10); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if TBTokens.is_hc():
			draw_rect(Rect2(0, 8, size.x, 2), TBTokens.c("rule")); return
		draw_rect(Rect2(0, roundf(size.y * 0.5), size.x, 1.0), TBTokens.P_LINE)

## header rule: the graduated brass rule inset 22 units on each side in the Bezel look, a hairline otherwise
static func header_rule(inset: int = 22) -> Control:
	if TBFrame.bezel:
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", inset); m.add_theme_constant_override("margin_right", inset); m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(TickRule.new())
		return m
	var r := ColorRect.new(); r.color = TBTokens.c("rule"); r.custom_minimum_size = Vector2(0, 1); r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# ---- ornament, ledger rows, pips, meters ---------------------------------------------------------------------------------------------------
## a thin ornamental rule: --- + --- . Hero sheets and the title screen only (D3): never on panels or plain modals.
class OrnamentRule extends Control:
	var col := Color.TRANSPARENT
	func _init() -> void:
		custom_minimum_size = Vector2(0, 12); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		TBGlyph.rule(self, 0.0, size.x, 6.0, col if col.a > 0.0 else TBTokens.ca("ink_0", 0.45))

## dotted leader between a caption and its figure (ledger line)
class Leader extends Control:
	func _init() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL; custom_minimum_size = Vector2(8, 16); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var y := size.y - 5.0
		var x := 2.0
		var c := TBTokens.c("hair") if not TBTokens.is_hc() else TBTokens.c("ink_1")
		while x < size.x - 2.0:
			draw_rect(Rect2(x, y, 1, 1), c)
			x += 4.0

## n of max engraved diamonds, filled; empty ones are 1 px outlines
class Pips extends Control:
	var n := 0
	var maxn := 5
	var col := Color.TRANSPARENT
	func _init(value: int, max_value: int = 5, c: Color = Color.TRANSPARENT) -> void:
		n = value; maxn = max_value; col = c if c.a > 0.0 else TBTokens.c("oxblood"); custom_minimum_size = Vector2(max_value * 14, 16); mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in maxn:
			var c := Vector2(7 + i * 14, roundf(size.y * 0.5))
			if i < n: draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5.5), c + Vector2(5.5, 0), c + Vector2(0, 5.5), c + Vector2(-5.5, 0)]), col)
			else:
				var o: Color = TBTokens.with_a(col, 0.5)
				var pts: Array = [Vector2(0, -5.5), Vector2(5.5, 0), Vector2(0, 5.5), Vector2(-5.5, 0)]
				for k in 4: draw_line(c + pts[k], c + pts[(k + 1) % 4], o, 1.0, true)

## meter 0..100: 8 px track, ticks at 30 and 50, fill coloured by threshold (>= 50 pos, 30-49 warn, < 30 neg); below 30 the fill is hatched
class Meter extends Control:
	var v := 0.0
	var col := Color.TRANSPARENT
	var auto := true
	const _TICKS := [30.0, 50.0]
	func _init(value: float, c: Color = Color.TRANSPARENT) -> void:
		v = value; col = c; auto = c.a <= 0.0
		custom_minimum_size = Vector2(0, 12); size_flags_horizontal = Control.SIZE_EXPAND_FILL; mouse_filter = Control.MOUSE_FILTER_IGNORE
	func low() -> bool: return auto and v < 30.0
	func _draw() -> void:
		if TBFrame.bezel and not TBTokens.is_hc():          # the demo's thin bar: a 3 unit track (#2a2318) with the fill in the tone colour
			var fb: Color = col
			if auto: fb = TBTokens.c("pos") if v >= 50.0 else (TBTokens.c("warn") if v >= 30.0 else TBTokens.c("neg"))
			TBIns.tube(get_canvas_item(), Rect2(1.0, size.y * 0.5 - 3.0, size.x - 2.0, 6.0), v / 100.0, fb)
			return
		var y := roundf((size.y - 8.0) * 0.5)
		var w := roundf(size.x)
		draw_rect(Rect2(0, y, w, 8), TBTokens.c("rule"))
		draw_rect(Rect2(1, y + 1, w - 2, 6), TBTokens.c("paper_1"))
		var f: Color = col
		if auto: f = TBTokens.c("pos") if v >= 50.0 else (TBTokens.c("warn") if v >= 30.0 else TBTokens.c("neg"))
		var fw := roundf((w - 2.0) * clampf(v / 100.0, 0.0, 1.0))
		if fw > 0.0: draw_rect(Rect2(1, y + 1, fw, 6), f)
		if low() and fw > 0.0:                                   # 45 degree hatch, 2 px lines every 6 px, clipped to the fill
			var hc: Color = TBTokens.c("paper_0")
			var k := -6.0
			while k < fw:
				var a := Vector2(1.0 + k, y + 7.0); var b := Vector2(1.0 + k + 6.0, y + 1.0)
				if b.x > 1.0 and a.x < 1.0 + fw:
					var t0 := maxf(0.0, (1.0 - a.x) / 6.0); var t1 := minf(1.0, (1.0 + fw - a.x) / 6.0)
					draw_line(a.lerp(b, t0), a.lerp(b, t1), hc, 2.0, true)
				k += 6.0
		for tv in _TICKS:
			var x := roundf(1.0 + (w - 2.0) * tv / 100.0)
			draw_rect(Rect2(x, y - 2, 1, 12), TBTokens.c("ink_0"))

## caption ........ figure
static func row(caption: String, value: String, value_col: Color = Color.TRANSPARENT, extra: Control = null) -> HBoxContainer:
	if TBFrame.bezel: return TBBzParts.FxRow.new(caption, value, value_col if value_col.a > 0.0 else TEXT, extra)      # `.x2`
	var h := hbox(6)
	var c := label(caption, 13, DIM); h.add_child(c)
	if text_scale >= 1.4:                    # large text in a narrow column: the caption wraps instead of pushing the panel wider
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; c.custom_minimum_size.x = 40; c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(Leader.new())
	if extra != null: h.add_child(extra)
	if value != "":
		var n := num(value, 14, value_col if value_col.a > 0.0 else TEXT); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(n)
	return h


## the demo's fxl(): a list of leader rows [[caption, figure, sign (1 good, -1 bad, 0 zero, 2 info)], ...]; cols > 1 lays them out in a grid with a 26 unit column gap
static func fxl(items: Array, cols: int = 0) -> Control:
	var rows: Array = []
	for it in items:
		var sg: int = int(it[2]) if it.size() > 2 else 0
		var tone: Color = TBTokens.c("pos") if sg == 1 else (TBTokens.c("neg") if sg == -1 else (TBTokens.c("info") if sg == 2 else TBTokens.c("ink_off")))
		var fig: String = String(it[1])
		if fig == "": fig = "✓" if sg > 0 else ("✕" if sg < 0 else "")          # neither good nor bad: a plain line, no leader that ends in a dot
		rows.append(row(String(it[0]), fig, tone))
	if cols > 1 and not narrow():
		var g := GridContainer.new(); g.columns = cols
		g.add_theme_constant_override("h_separation", 26); g.add_theme_constant_override("v_separation", 0); g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for r in rows: (r as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(r)
		return _fxl_wrap(g)
	var v := vbox(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for r in rows: v.add_child(r)
	return _fxl_wrap(v)

## `.fxl{margin:2px 0}`: the top margin collapses into the block's own margin in CSS, the bottom one stays
static func _fxl_wrap(c: Control) -> Control:
	var m := MarginContainer.new(); m.add_theme_constant_override("margin_bottom", 2); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(c)
	return m

## wrapped paragraph at the demo's exact size / line-height with [b] [i] [color=#hex] markup (px 17, lh 1.4 = a modal text; px 15.5, lh 1.3 = a tooltip body)
## a Cinzel label (K.title / K.caps) that may wrap onto several lines instead of widening its card (narrow screens, large text)
static func wrappable(c: Control) -> Control:
	if c is TBBz.TLabel:
		(c as TBBz.TLabel).wrap_ok = true; c.custom_minimum_size.x = 40.0; c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(c as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER                    # room for two lines was asked for: a single one stands in its middle, level with what is beside it
	return c
## a dictionary shared between a window's closures holds the closures that hold it: it is emptied when the window's body is gone, or the window (and the game it shows) would never be freed
static func let_go(body: Node, shared: Dictionary) -> void:
	var id := body.get_instance_id()
	body.tree_exited.connect(func() -> void: (func() -> void:
		var b := instance_from_id(id) as Node
		if b == null or not b.is_inside_tree(): shared.clear()).call_deferred())
static func para_bz(markup: String, px: float = 17.0, lh: float = 1.4, color: Color = Color.TRANSPARENT) -> Control: return TBBzParts.Para.new(markup, px, lh, color if color.a > 0.0 else DIM)
## `.tbl` ledger: [[label, figure], ..., [label, figure, true]] (true = the sum row with a rule above it)
static func tbl(rows: Array, auto_tone: bool = false) -> Control: return TBBzParts.Tbl.new(rows, auto_tone)
## the dossier ledger (`F()`): [[caption, figure], [caption, figure, "pos" | "neg"], ...] with a dotted rule under each row
static func ledger(rows: Array) -> Control: return TBBzParts.Ledger.new(rows)
## `#tip` tooltip plate: title (Cinzel), body (Alegreya, dim) and an optional key hint (mono); bbcode = rich body ([b]..[/b], [color=#69B3A2]..[/color])
static func tip(title_text: String, body_text: String, key: String = "", bbcode: bool = false) -> Control: return TBBzParts.tip(title_text, body_text, key, bbcode)
## `.tz` notice (alerts and toasts): kind bad | dip | info | good, icon = a demo icon; signals activated / dismissed
static func notice(kind: String, icon: String, text: String) -> Control: return TBBzParts.Notice.new(kind, icon, text)
## gaugeSvg: radius r (the control is 2 * (r + 12) square), the figure, a caption under it, fill 0..1, colour
static func gauge(r: float, value: String, delta: String, frac: float, col: Color) -> Control: return TBBzParts.Gauge.new(r, value, delta, frac, col)
## `.row` container: free-form content with the demo's hover wash / selected wash + brass bar; `activated` fires on click or Enter
static func row_box(pad_x: float = 12.0, pad_y: float = 10.0, cb: Callable = Callable(), phone_pad: bool = true) -> TBBzParts.RowBox: return TBBzParts.RowBox.new(pad_x, pad_y, cb, phone_pad)      # phone_pad: 10 / 8 on a phone like `.phone .row`; false for rows with their own padding
## the demo's `.mk` status mark (engraved diamond + italic text): kind good | bad | info | zero
static func mark(text_: String, kind: String = "zero") -> Control:
	var col: Color = {"good": TBTokens.c("pos"), "bad": TBTokens.c("neg"), "info": TBTokens.c("info")}.get(kind, TBTokens.c("ink_off"))
	return TBBzParts.Mark.new(text_, col, kind == "zero")
## `.srow`: ring icon, caption, effect line, the figure, and [-] slider [+] below. effect(v) -> String is called on every change
static func srow(icon: String, caption: String, min_v: float, max_v: float, step_v: float, value: float, cb: Callable = Callable(), fmt: Callable = Callable(), effect: Callable = Callable(), zone_from: float = -1.0) -> TBBzParts.SRow:
	var r := TBBzParts.SRow.new(icon, caption, min_v, max_v, step_v, value, fmt, effect, zone_from)
	if cb.is_valid(): r.changed.connect(cb)
	return r

## the title of a part of a window: brass, with air above it (none when it opens the page), so every window groups its rows the same way
const HEAD_AIR := 10.0
static func head(text: String, air: float = HEAD_AIR) -> Control: return section(text, air)

## section caption: small caps label and one hairline (no ornament)
static func section(text: String, air: float = HEAD_AIR) -> HBoxContainer:
	var h := hbox(8)
	var cp := caps(text, 12, TBTokens.c("ink_1") if TBFrame.bezel else GOLD)            # a heading is told by its place, its air and the rule after it, not by a colour
	if TBFrame.bezel:
		cp.size_flags_vertical = Control.SIZE_SHRINK_END; h.custom_minimum_size.y = cp.custom_minimum_size.y + air
		h.tree_entered.connect(func() -> void: if h.get_index() == 0: h.custom_minimum_size.y = 0.0)
	if text_scale >= 1.4: cp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cp.custom_minimum_size.x = 40; cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(cp)
	var l := Control.new(); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; l.custom_minimum_size = Vector2(8, 1); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.draw.connect(func(): l.draw_rect(Rect2(0, 0, l.size.x, 1), TBTokens.c("hair")))
	h.add_child(l)
	return h

# ---- list row ----------------------------------------------------------------------------------------------------------------------------
## flat list row: name left (ellipsis, full text in the tooltip), figure right, hairline below; 48 high.
## selected = paper-2 + 3 px oxblood bar + check. Focus ring inset 2.
class ListRow extends Button:
	var left := "":
		set(v): left = v; _dirty = true; queue_redraw()
	var right := "":
		set(v): right = v; _dirty = true; queue_redraw()
	var left_col := Color.TRANSPARENT
	var right_col := Color.TRANSPARENT
	var selected := false:
		set(v): selected = v; _slot = true; _dirty = true; queue_redraw()
	var emblem := "":                  # an emblem on its enamel before the words
		set(v): emblem = v; _dirty = true; queue_redraw()
	var preview_state := ""          # "hover" / "pressed" / "focus": freezes a state for specimen sheets and tests
	var _slot := false
	var _dirty := true
	var _tl := TextLine.new()
	var _trt := TextLine.new()
	func _init(l: String, r: String, cb: Callable, col: Color = Color.TRANSPARENT) -> void:
		left = l; right = r; left_col = col; flat = true; focus_mode = Control.FOCUS_ALL
		action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(0, maxf(float(TBKit.touch()), ceilf(TBKit.body_b().get_height(TBKit.fs(15))) + 16.0))     # grows with the text size
		if TBFrame.bezel:                                  # `.row` of plain text: padding 10 12, 16 unit Alegreya, the line box of the font
			custom_minimum_size = Vector2(0, maxf(float(TBKit.touch()) if TBKit.touch_large else 0.0, ceilf(TBKit.alegreya(400).get_height(TBKit.fs(16))) + 20.0))
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		if cb.is_valid(): pressed.connect(cb)
		TBKit.a11y(self, l if r == "" else "%s, %s" % [l, r], "button")
	func _slot_w() -> float: return (34.0 if emblem != "" else 0.0) if TBFrame.bezel else float(maxi(16, TBKit.fs(16))) + 6.0
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: _dirty = true
	func _rebuild() -> void:
		_dirty = false
		var lf: Font = TBKit.alegreya(400) if TBFrame.bezel else TBKit.body_b()
		var rf: Font = TBKit.alegreya(700) if TBFrame.bezel else TBKit.mono_b()
		var lsz: int = TBKit.fs(16) if TBFrame.bezel else TBKit.fs(15)
		_trt.clear(); _trt.add_string(right, rf, TBKit.fs(16) if TBFrame.bezel else TBKit.fs(14))
		var x0 := 12.0 + (_slot_w() if _slot or emblem != "" else 0.0)
		_tl.clear(); _tl.add_string(left, lf, lsz)
		_tl.width = maxf(size.x - x0 - _trt.get_line_width() - 24.0, 24.0)
		_tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tooltip_text = left if lf.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, lsz).x > _tl.width else ""
	func _draw() -> void:
		if _dirty: _rebuild()
		var w := size.x; var h := size.y
		var mode := get_draw_mode()
		if preview_state == "hover": mode = BaseButton.DRAW_HOVER
		elif preview_state == "pressed": mode = BaseButton.DRAW_PRESSED
		var ink: Color = TBTokens.c("ink_0")
		if TBFrame.bezel:                                  # `.row`: hover wash, selected wash + 3 unit brass bar, radius 3, no hairline
			var hot: bool = (mode == BaseButton.DRAW_HOVER or mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED) and not disabled
			if TBTokens.is_hc():
				if selected: draw_rect(Rect2(0, 0, w, h), TBTokens.c("paper_2")); draw_rect(Rect2(0, 0, 4, h), TBTokens.c("ink_0"))
				elif hot: draw_rect(Rect2(0, 0, w, h), TBTokens.c("paper_hover"))
			else: TBBz.row_light(get_canvas_item(), w, h, TBLife.follow(self, "hot", hot) if preview_state == "" else float(hot), TBLife.follow(self, "on", selected, 0.16, 0.2))
			var lc2: Color = TBTokens.c("ink_off") if disabled else (left_col if left_col.a > 0.0 else ink)
			if emblem != "": TBBz.icon_medal(self, emblem, Vector2(24.0, h * 0.5), 26.0, TBLife.value(self, "hot"))
			_tl.draw(get_canvas_item(), Vector2(12.0 + _slot_w(), roundf((h - _tl.get_size().y) * 0.5)), lc2)
			_trt.draw(get_canvas_item(), Vector2(roundf(w - 12.0 - _trt.get_line_width()), roundf((h - _trt.get_size().y) * 0.5)), TBTokens.c("ink_off") if disabled else (right_col if right_col.a > 0.0 else ink))
			if (has_focus() and TBFrame.kbd_nav) or preview_state == "focus": draw_style_box(TBFrame.focus(false, 3, 0), Rect2(0, 0, w, h))
			return
		if selected: draw_rect(Rect2(0, 0, w, h - 1), TBTokens.c("paper_2"))
		elif disabled: pass
		elif mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED: draw_rect(Rect2(0, 0, w, h - 1), TBTokens.c("paper_2"))
		elif mode == BaseButton.DRAW_HOVER: draw_rect(Rect2(0, 0, w, h - 1), TBTokens.c("paper_1"))
		if selected: draw_rect(Rect2(0, 0, 3, h - 1), TBTokens.c("oxblood"))
		if not TBTokens.is_hc(): draw_rect(Rect2(0, h - 1, w, 1), TBTokens.c("hair"))
		var x0 := 12.0 + (_slot_w() if _slot else 0.0)
		if selected: TBGlyph.draw_filled(self, "check", Vector2(12.0 + _slot_w() * 0.5 + 1.0, roundf(h * 0.5)), float(maxi(16, TBKit.fs(16))), TBTokens.c("oxblood"))
		var lc: Color = TBTokens.c("ink_off") if disabled else (left_col if left_col.a > 0.0 else ink)
		_tl.draw(get_canvas_item(), Vector2(x0, roundf((h - 1.0 - _tl.get_size().y) * 0.5)), lc)
		_trt.draw(get_canvas_item(), Vector2(roundf(w - 12.0 - _trt.get_line_width()), roundf((h - 1.0 - _trt.get_size().y) * 0.5)), TBTokens.c("ink_off") if disabled else (right_col if right_col.a > 0.0 else ink))
		if has_focus() or preview_state == "focus": draw_style_box(TBFrame.focus(false, 0, 2), Rect2(0, 0, w, h))

## "Paris: 44.7k men" as a row: the name at the left edge, what is known of it at the right one
static func fact_split(s: String) -> PackedStringArray:
	var i := s.find(": ")
	return PackedStringArray([s, ""]) if i <= 0 else PackedStringArray([s.substr(0, i), s.substr(i + 2)])

static func list_row(l: String, r: String, cb: Callable, col: Color = Color.TRANSPARENT) -> Button: return ListRow.new(l, r, cb, col)

# ---- segmented control and tabs ---------------------------------------------------------------------------------------------------------------
## Equal cells in one 1 px rule frame (cut 4). Items: [[id, label], ...]. Selected = paper-2 fill + 3 px oxblood underline + filled check + ink text
## (never a black slab, art review A-2); in high contrast also a 2 px ink outline. Cells are >= touch() high and >= 48 wide. When the labels do not fit one
## row (long words, 150 / 200 % text, narrow phones) the cells wrap into a grid, and a cell grows in HEIGHT before its text is ever truncated.
## compact = filter-chip density: 13 px text, tighter padding, no check glyph (the underline and fill still carry the state).
class Segmented extends Container:
	signal chosen(id: String)
	var current := ""
	var compact := false
	var _btns := {}
	var _order: Array = []
	var _items: Array = []
	var _cell_h := 0.0
	var _last_min := Vector2.ZERO
	var _sig := ""
	var GAP := 1.0
	var _track := TBBz.Track.new()
	func setup(items: Array, cur: String, compact_cells: bool = false) -> Segmented:
		current = cur; compact = compact_cells; _items = items
		if TBFrame.bezel: GAP = 6.0 if TBTokens.is_hc() else 1.0                       # the options stand side by side in one track (high contrast: separate plates)
		var n := items.size()
		for i in n:
			var id: String = items[i][0]
			var b := Button.new(); b.text = items[i][1]; b.focus_mode = Control.FOCUS_ALL; b.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.add_theme_font_size_override("font_size", (roundi(TBKit.fsf(13.5)) if TBFrame.bezel else TBKit.fs(13 if compact else 15)))
			b.pressed.connect(func(): select(id, true))
			b.draw.connect(func(): _draw_cell(id, b))
			add_child(b); _btns[id] = b; _order.append(id)
		_restyle()
		return self
	func select(id: String, emit: bool = false) -> void:
		current = id; _restyle(); _to_plate(true); queue_redraw()
		if emit: chosen.emit(id)
	func _h0() -> float:
		if TBFrame.bezel: return float(TBKit.touch()) if TBKit.touch_large else maxf(30.0, ceilf(TBKit.fsf(13.5) + 14.0))
		return float(TBKit.touch())
	func _pad_x() -> float: return 8.0 if compact else 14.0
	func _nat(i: int) -> float:
		if TBFrame.bezel:
			var cell: Button = _btns[_order[i]]                       # the width of the text as the button really draws it (its own font, tracking and size), plus the plate's margins and a little air
			var wtxt: float = cell.get_theme_font("font").get_string_size(TBKit._cap(String(_items[i][1])), HORIZONTAL_ALIGNMENT_LEFT, -1, cell.get_theme_font_size("font_size")).x
			return maxf(wtxt + 22.0 + 4.0, 40.0)
		var f: Font = TBKit.body_b()
		return maxf(f.get_string_size(String(_items[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(13 if compact else 15)).x + 2.0 * _pad_x(), float(TBKit.MIN_TOUCH))
	## Layout for a width: {"rows": [[cell index, ...], ...], "prop": bool, "h": cell height}. Preferred: one equal-width grid (columns as many as fit);
	## when packing the cells by their own widths needs fewer rows (one short word beside long ones) the proportional rows win.
	func _plan(w: float) -> Dictionary:
		var n := _order.size()
		if n == 0: return {"rows": [], "prop": false, "h": _h0()}
		var nat := PackedFloat32Array(); var widest: float = 0.0
		for i in n:
			nat.append(_nat(i)); widest = maxf(widest, nat[i])
		var rows_eq: Array = []
		var cols := 1
		if w <= 1.0: cols = n
		else:
			for c in range(n, 0, -1):
				if widest <= (w - (c - 1) * GAP) / c: cols = c; break
			while cols > 2 and n % cols == 1 and ceili(float(n) / (cols - 1)) == ceili(float(n) / cols): cols -= 1          # no option alone in the last row: four are two and two
		var r0 := 0
		while r0 < n:
			var row: Array = []
			for k in range(r0, mini(r0 + cols, n)): row.append(k)
			rows_eq.append(row); r0 += cols
		var rows: Array = rows_eq; var prop := false
		if w > 1.0 and cols < n:
			var rows_pk: Array = []; var cur: Array = []; var used: float = 0.0
			for i in n:
				var need: float = nat[i] + (GAP if not cur.is_empty() else 0.0)
				if not cur.is_empty() and used + need > w: rows_pk.append(cur); cur = []; used = 0.0; need = nat[i]
				cur.append(i); used += need
			if not cur.is_empty(): rows_pk.append(cur)
			if rows_pk.size() < rows_eq.size(): rows = rows_pk; prop = true
		var f: Font = TBKit.body_b()
		var fsz: int = TBKit.fs(13 if compact else 15)
		var lh: float = f.get_height(fsz)
		var h: float = _h0()
		for row in rows:
			if TBFrame.bezel: break
			var widths := _row_widths(row, nat, w, prop)
			for k in row.size():
				var tw: float = f.get_string_size(String(_items[row[k]][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
				var lines: int = maxi(1, ceili(tw / maxf(widths[k] - 2.0 * _pad_x(), 16.0)))
				h = maxf(h, ceilf(lines * lh) + (18.0 if lines > 1 else 16.0))
		return {"rows": rows, "prop": prop, "h": h, "nat": nat}
	func _row_widths(row: Array, nat: PackedFloat32Array, w: float, prop: bool) -> PackedFloat32Array:
		var out := PackedFloat32Array()
		var m: int = row.size()
		var free: float = w - (m - 1) * GAP
		if w <= 1.0: free = 0.0
		if not prop:
			for k in m: out.append(free / m)
		else:
			var sum: float = 0.0
			for k in m: sum += nat[row[k]]
			var extra: float = maxf(free - sum, 0.0) / m
			for k in m: out.append(nat[row[k]] + extra if sum <= free else free * nat[row[k]] / sum)
		return out
	func _get_minimum_size() -> Vector2:
		var p := _plan(size.x)
		var widest: float = 40.0 if TBFrame.bezel else float(TBKit.MIN_TOUCH)
		for i in _order.size(): widest = maxf(widest, minf(_nat(i), 140.0))
		var rn: int = (p["rows"] as Array).size()
		return Vector2(widest, rn * float(p["h"]) + maxi(rn - 1, 0) * GAP)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN: _sort()
	func _sort() -> void:
		var n := _order.size()
		if n == 0: return
		var p := _plan(size.x)
		var rows: Array = p["rows"]; var h: float = p["h"]
		var nat: PackedFloat32Array = p["nat"]
		var sig := "%d,%d,%s" % [rows.size(), int(h), str(rows)]
		var mask_changed: bool = sig != _sig
		_sig = sig; _cell_h = h
		for r in rows.size():
			var row: Array = rows[r]
			var widths := _row_widths(row, nat, size.x, bool(p["prop"]))
			var x: float = 0.0
			for c in row.size():
				var b: Button = _btns[_order[row[c]]]
				var cw: float = roundf(widths[c]) if c < row.size() - 1 else size.x - x
				fit_child_in_rect(b, Rect2(x, r * (h + GAP), cw, h))
				x += cw + GAP
				var m := 0
				if r == 0 and c == 0: m |= TBFrame.TL
				if r == 0 and c == row.size() - 1: m |= TBFrame.TR
				if r == rows.size() - 1 and c == 0: m |= TBFrame.BL
				if r == rows.size() - 1 and c == row.size() - 1: m |= TBFrame.BR
				if int(b.get_meta("mask", -1)) != m: b.set_meta("mask", m); mask_changed = true
		var need := Vector2(_get_minimum_size().x, rows.size() * h + (rows.size() - 1) * GAP)
		if mask_changed: _restyle()
		if need != _last_min: _last_min = need; update_minimum_size()
		_to_plate(false); queue_redraw()
	func _to_plate(slide: bool) -> void:
		var b: Button = _btns.get(current)
		if TBFrame.bezel and b != null and b.size.x > 1.0: _track.go(self, Rect2(b.position, b.size), slide)
	func _draw() -> void:
		if TBFrame.bezel:
			var cells: Array = []
			for id in _order: cells.append(Rect2(_btns[id].position, _btns[id].size))
			_track.draw(get_canvas_item(), Rect2(Vector2.ZERO, size), cells, _order.find(current)); return
		draw_style_box(TBFrame.plate(TBTokens.c("rule"), TBTokens.c("rule"), 4, 0, 1, 1), Rect2(Vector2.ZERO, size))
	func _draw_cell(id: String, b: Button) -> void:
		if TBFrame.bezel or id != current: return
		var w: float = b.size.x; var h: float = b.size.y
		if TBTokens.is_hc(): b.draw_rect(Rect2(0, 0, w, h), TBTokens.c("ink_0"), false, 2.0)
		b.draw_rect(Rect2(0, h - 3.0, w, 3.0), TBTokens.c("oxblood"))
		if compact: return
		var f: Font = TBKit.body_b()
		var fsz: int = TBKit.fs(15)
		var tw: float = minf(f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x, w - 2.0 * _pad_x())
		var gs: float = float(maxi(14, int(fsz * 0.95)))
		var x: float = (w - tw) * 0.5 - gs * 0.5 - 6.0
		if x >= gs * 0.5 + 2.0 and tw < w - 2.0 * _pad_x() - 1.0:
			TBGlyph.draw_filled(b, "check", Vector2(roundf(x), roundf((h - 3.0) * 0.5)), gs, TBTokens.c("oxblood"))
	func _bz_cell(b: Button, on: bool) -> void: TBBz.style_cell(b, on)
	func _restyle() -> void:
		for k in _btns:
			var b: Button = _btns[k]
			var on: bool = k == current
			var m: int = int(b.get_meta("mask", TBFrame.ALL))
			if TBFrame.bezel:
				_bz_cell(b, on)
				continue
			var fills: Array = ["paper_2", "paper_2", "paper_2"] if on else ["paper_1", "paper_hover", "paper_2"]
			var py: float = 6.0
			b.add_theme_stylebox_override("normal", TBKit._pl(fills[0], "", 4, 0, _pad_x(), py, false, 1.0, m))
			b.add_theme_stylebox_override("hover", TBKit._pl(fills[1], "", 4, 0, _pad_x(), py, false, 1.0, m))
			b.add_theme_stylebox_override("pressed", TBKit._pl(fills[2], "", 4, 0, _pad_x(), py, false, 1.0, m))
			b.add_theme_stylebox_override("hover_pressed", TBKit._pl(fills[2], "", 4, 0, _pad_x(), py, false, 1.0, m))
			b.add_theme_stylebox_override("focus", TBFrame.focus(false, 0, 2))
			var tc: Color = TBTokens.c("ink_0")
			for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(fc, tc)
			b.set_pressed_no_signal(false)
			b.tooltip_text = ""                                              # a tab says its own name: no tooltip repeating it
			TBKit.a11y(b, b.text, "option", TBI18n.T("a11y_selected") if on else "")
			b.queue_redraw()

static func segmented(items: Array, current: String, cb: Callable, compact: bool = false) -> Control:
	var s := Segmented.new().setup(items, current, compact)
	s.chosen.connect(cb)
	return s

## text tab: 3 px oxblood underline with square ends under the active one
class TabBtn extends Button:
	var active := false
	var _key := ""
	func _init(txt: String) -> void:
		text = txt; flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(0, TBKit.touch())
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_stylebox_override("normal", TBKit._empty); add_theme_stylebox_override("disabled", TBKit._empty)
		if TBFrame.bezel:                                    # `.tabs a`: drawn here (exact Cinzel 12 at .18em), the native text is hidden
			for st in ["hover", "pressed", "hover_pressed", "focus"]: add_theme_stylebox_override(st, TBKit._empty)
			add_theme_font_size_override("font_size", 1)
			for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]: add_theme_color_override(fc, Color.TRANSPARENT)
			_refit()
		else:
			add_theme_stylebox_override("hover", TBKit._pl("paper_1", "", 0, 0, 12, 8))
			add_theme_stylebox_override("pressed", TBKit._pl("paper_2", "", 0, 0, 12, 8)); add_theme_stylebox_override("hover_pressed", TBKit._pl("paper_2", "", 0, 0, 12, 8))
			add_theme_stylebox_override("focus", TBFrame.focus(false, 0, 2))
		TBKit.a11y(self, txt, "tab")
	func _z() -> float: return TBKit.fsf(16.0)
	func _lh() -> float: return roundf(TBBz.ascent(TBKit.cinzel(700), _z())) + roundf(TBBz.descent(TBKit.cinzel(700), _z()))
	func _refit() -> void:
		_key = "%s|%f" % [text, TBKit.text_scale]
		custom_minimum_size = Vector2(TBBz.tw(TBKit.cinzel(700), text, _z()) + 24.0, 10.0 + _lh() + 12.0)
	func _draw() -> void:
		if TBFrame.bezel and not TBTokens.is_hc():
			if "%s|%f" % [text, TBKit.text_scale] != _key: _refit()
			var ci := get_canvas_item()
			var f: Font = TBKit.cinzel(700); var z: float = _z()
			var tw: float = TBBz.tw(f, text, z)
			var mode := get_draw_mode()
			var ht: float = TBLife.follow(self, "hot", (mode == BaseButton.DRAW_HOVER or mode == BaseButton.DRAW_PRESSED or mode == BaseButton.DRAW_HOVER_PRESSED) and not active)
			var lit: float = TBLife.follow(self, "on", active, 0.16, 0.16)
			if ht > 0.0:
				var cell := TBBz.scoop(3, 3, size.x - 3.0, size.y - 3.0, 6.0)
				TBBz.poly(ci, cell, TBTokens.with_a(TBTokens.BZ_BTN_HA, 0.35 * ht))
			var col: Color = TBTokens.c("ink_1").lerp(TBTokens.c("ink_0"), maxf(ht, lit))
			TBBz.text(ci, f, Vector2(roundf((size.x - tw) * 0.5), TBBz.baseline(f, z, 0.0, size.y)), text, z, col)
			if has_focus() and TBFrame.kbd_nav: draw_rect(Rect2(2, 2, size.x - 4, size.y - 4), TBTokens.c("brass_lt"), false, 2.0)
			return
		if TBFrame.bezel and TBTokens.is_hc():
			if "%s|%f" % [text, TBKit.text_scale] != _key: _refit()
			var f2: Font = TBKit.cinzel(700); var z2: float = _z(); var sp2: float = TBKit.trk(z2, 0.18)
			var t2: String = TBKit._cap(text)
			var tw2: float = TBBz.tw(f2, t2, z2, sp2)
			TBBz.text(get_canvas_item(), f2, Vector2((size.x - tw2) * 0.5, TBBz.baseline(f2, z2, 9.0, _lh(), _lh())), t2, z2, TBTokens.c("ink_0"), sp2)
			if active: draw_rect(Rect2(0, size.y - 3, size.x, 3), TBTokens.c("ink_0"))
			if has_focus() and TBFrame.kbd_nav: draw_rect(Rect2(2, 2, size.x - 4, size.y - 4), TBTokens.c("ink_0"), false, 2.0)
			return
		if active: draw_rect(Rect2(0, size.y - 3, size.x, 3), TBTokens.c("oxblood"))

class Tabs extends HBoxContainer:
	signal chosen(id: String)
	var current := ""
	var _btns := {}
	var _mx := Vector2(-1.0, 0.0)                    # where the marker is now: x, width
	var _mtw: Tween
	func _mark_to() -> Vector2:
		var b: Control = _btns.get(current)
		return Vector2(b.position.x + 8.0, maxf(8.0, b.size.x - 16.0)) if b != null else Vector2(-1.0, 0.0)
	## the brass marker slides from the old tab to the new one
	func _slide() -> void:
		var to := _mark_to()
		if _mtw != null and _mtw.is_valid(): _mtw.kill()
		if _mx.x < 0.0 or not TBFx.on(TBFx.LIGHT) or not is_inside_tree(): _mx = to; queue_redraw(); return
		_mtw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_mtw.tween_method(func(v: Vector2): _mx = v; queue_redraw(), _mx, to, 0.24)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN and TBFrame.bezel: (func(): if is_inside_tree() and (_mtw == null or not _mtw.is_running()): _mx = _mark_to(); queue_redraw()).call_deferred()
	func _draw() -> void:
		if not TBFrame.bezel or TBTokens.is_hc(): return
		TBBz.draw_well(get_canvas_item(), size.x, size.y, TBTokens.BZ_TRACK_BG, TBTokens.BZ_WELL_LINE, 7.0)
		if _mx.x < 0.0: return
		var ci := get_canvas_item(); var pw: float = _mx.y + 10.0; var ph: float = size.y - 6.0; var po := TBBz.scoop(0, 0, pw, ph, 6.0)          # the chosen tab is a raised bronze plaque in the tray
		TBBz.shift(ci, Vector2(_mx.x - 5.0, 3.0))
		TBBz.poly_g(ci, po, TBBz.vgrad(po, 0.0, ph, TBTokens.P_HOVER.lerp(TBTokens.P_BRASS_LO, 0.40), TBTokens.P_RAISED))
		TBBz.bevel(ci, TBBz.scoop(0, 0, pw, ph, 6.0, 0.6), TBTokens.P_BRASS_HI, TBTokens.P_BRASS_LO, 1.3)
		TBBz.unshift(ci)
	func setup(items: Array, cur: String) -> Tabs:
		current = cur
		add_theme_constant_override("separation", 2 if TBFrame.bezel else 4)
		for it in items:
			var id: String = it[0]
			var b := TabBtn.new(it[1])
			b.pressed.connect(func(): select(id, true))
			add_child(b); _btns[id] = b
		_restyle()
		return self
	func select(id: String, emit: bool = false) -> void:
		current = id; _restyle()
		if TBFrame.bezel: _slide()
		if emit: chosen.emit(id)
	func _restyle() -> void:
		for k in _btns:
			var b: TabBtn = _btns[k]
			b.active = k == current
			if not TBFrame.bezel:                      # the bezel TabBtn draws itself (ink-off / ink text, ticks, rust pointer)
				for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
					b.add_theme_color_override(fc, TBTokens.c("ink_0") if b.active or fc != "font_color" else TBTokens.c("ink_1"))
				b.add_theme_font_override("font", TBKit.body_b())
			b.queue_redraw()

static func tabs(items: Array, current: String, cb: Callable) -> Control:
	var s := Tabs.new().setup(items, current)
	s.chosen.connect(cb)
	s.chosen.connect(func(_id: String): _page_in.call_deferred(s))
	return s

## the page under a row of tabs comes up out of the dark when another tab is chosen: whatever stands after the tabs in the window
static func _page_in(s: Control) -> void:
	if not is_instance_valid(s) or not TBFx.on(TBFx.LIGHT): return
	var n: Node = s
	for _lv in 6:
		var par := n.get_parent()
		if par == null or par is Window: return
		var hit := false
		for i in range(n.get_index() + 1, par.get_child_count()):
			var c := par.get_child(i)
			if c is Control and (c as Control).visible and par is Container and (c as Control).size.y > 40.0:
				hit = true; TBFx.tween(c, {"modulate:a": 1.0}, 0.22, TBFx.LIGHT, {"modulate:a": 0.15})
		if hit: return
		n = par

# ---- slider -----------------------------------------------------------------------------------------------------------------------------------------
## HSlider with a 48 px hit height; the thumb is drawn by the theme texture, the focus ring follows the thumb
class KSlider extends HSlider:
	func _init() -> void:
		custom_minimum_size = Vector2(0, TBKit.touch()); focus_mode = Control.FOCUS_ALL
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_stylebox_override("focus", TBKit._empty)
	func _draw() -> void:
		if TBFrame.bezel and not TBTokens.is_hc():                       # the graduated scale under the track
			var half: float = TBTokens.THUMB * 0.5
			TBBezel.ruler_h(self, half, size.x - half, size.y * 0.5 + 10.0, (size.x - TBTokens.THUMB) / 20.0, 5, TBTokens.ca("rule", 0.9), 3.0)
		if not (has_focus() and TBFrame.kbd_nav): return
		var span := size.x - TBTokens.THUMB
		var ratio := 0.0 if max_value <= min_value else (value - min_value) / (max_value - min_value)
		var c := Vector2(roundf(TBTokens.THUMB * 0.5 + span * ratio), roundf(size.y * 0.5))
		draw_arc(c, TBTokens.THUMB * 0.5 + 2.5, 0.0, TAU, 36, TBTokens.c("paper_0"), 1.0, true)
		draw_arc(c, TBTokens.THUMB * 0.5 + 4.0, 0.0, TAU, 36, TBTokens.c("ink_0"), 2.0, true)

static func slider(min_v: float, max_v: float, step_v: float, value: float, cb: Callable = Callable(), accessible_name: String = "") -> HSlider:
	var s: HSlider = TBBzParts.BzSlider.new() if TBFrame.bezel else KSlider.new()
	s.min_value = min_v; s.max_value = max_v; s.step = step_v; s.value = value
	if cb.is_valid(): s.value_changed.connect(cb)
	a11y(s, accessible_name if accessible_name != "" else TBI18n.T("a11y_slider"), "slider")
	return s

## [-] [slider] [+] [value]: a slider with 48 px steppers (A11Y-TCH-004); dragging is optional. Value text through `fmt` (default "NN%").
class SliderRow extends HBoxContainer:
	signal changed(v: float)
	var slider: HSlider
	var value_label: Label
	var _fmt := Callable()
	var _name := ""
	func _init(min_v: float, max_v: float, step_v: float, value: float, label_text: String, fmt: Callable = Callable()) -> void:
		_fmt = fmt; _name = label_text
		add_theme_constant_override("separation", 6)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var minus: Button; var plus: Button
		if TBFrame.bezel:
			minus = TBBzParts.Stp.new("−", func(): _nudge(-step_v)); plus = TBBzParts.Stp.new("+", func(): _nudge(step_v))
		else:
			minus = TBKit.button("−", func(): _nudge(-step_v)); minus.custom_minimum_size = Vector2(TBKit.touch(), TBKit.touch())
			plus = TBKit.button("+", func(): _nudge(step_v)); plus.custom_minimum_size = Vector2(TBKit.touch(), TBKit.touch())
		TBKit.a11y(minus, TBI18n.T("step_down", {"s": label_text}), "button")
		TBKit.a11y(plus, TBI18n.T("step_up", {"s": label_text}), "button")
		slider = TBKit.slider(min_v, max_v, step_v, value, Callable(), label_text)
		value_label = TBKit.num(_text(value), 14)
		value_label.custom_minimum_size.x = maxf(48.0, TBKit.mono_b().get_string_size("100%", HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(14)).x + 12.0)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var sm := MarginContainer.new(); sm.size_flags_horizontal = Control.SIZE_EXPAND_FILL                       # the thumb at either end keeps clear of the stepper plates (as in the budget row)
		sm.add_theme_constant_override("margin_left", 14); sm.add_theme_constant_override("margin_right", 14)
		sm.add_child(slider)
		add_child(minus); add_child(sm); add_child(plus); add_child(value_label)
		slider.value_changed.connect(func(v: float):
			value_label.text = _text(v); TBKit.a11y(slider, "%s %s" % [_name, _text(v)], "slider")
			changed.emit(v))
	func _text(v: float) -> String: return String(_fmt.call(v)) if _fmt.is_valid() else "%d%%" % int(round(v))
	func _nudge(d: float) -> void:
		slider.value = clampf(slider.value + d, slider.min_value, slider.max_value)
	func set_value(v: float) -> void:
		slider.set_value_no_signal(v); value_label.text = _text(v)

static func slider_row(label_text: String, min_v: float, max_v: float, step_v: float, value: float, cb: Callable = Callable(), fmt: Callable = Callable()) -> SliderRow:
	var r := SliderRow.new(min_v, max_v, step_v, value, label_text, fmt)
	if cb.is_valid(): r.changed.connect(cb)
	return r

## Switch row: the whole row is the target (>= touch() high, grows with the text), label left, the state as the WORD On / Off plus a drawn switch whose
## knob carries a check (on) or a dash (off): never colour alone. cb(value: bool). Announces the new state when speech is on.
class ToggleRow extends Button:
	signal toggled_to(v: bool)
	var on := false
	var _word: Label
	var _sw: Control
	func _init(label_text: String, value: bool, cb: Callable, inset: float = 12.0) -> void:
		on = value
		flat = true; focus_mode = Control.FOCUS_ALL; action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
		custom_minimum_size = Vector2(0, TBKit.touch())
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: add_theme_stylebox_override(st, TBKit._empty)
		var row := TBKit.hbox(10); row.set_anchors_preset(Control.PRESET_FULL_RECT); row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.offset_left = inset; row.offset_right = -inset
		add_child(row)
		var l := TBKit.label(label_text, 15); l.add_theme_font_override("font", TBKit.body_b())
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.custom_minimum_size.x = 40; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l); _l = l
		resized.connect(_fit); l.minimum_size_changed.connect(_fit)
		_word = TBKit.label("", 15); _word.add_theme_font_override("font", TBKit.body_b()); _word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_word.custom_minimum_size.x = TBKit.body_b().get_string_size(TBI18n.T("off"), HORIZONTAL_ALIGNMENT_LEFT, -1, TBKit.fs(15)).x
		row.add_child(_word)
		_sw = Control.new(); _sw.custom_minimum_size = Vector2(44, 26); _sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sw.draw.connect(_draw_switch)
		row.add_child(_sw)
		pressed.connect(func():
			set_on(not on)
			if cb.is_valid(): cb.call(on)
			toggled_to.emit(on)
			TBKit.announce("%s %s" % [label_text, TBI18n.T("on") if on else TBI18n.T("off")]))
		_label_text = label_text
		_sync()
	var _label_text := ""
	var _l: Label
	func set_on(v: bool) -> void:
		on = v; _sync()
	func _sync() -> void:
		_word.text = TBI18n.T("on") if on else TBI18n.T("off")
		TBKit.a11y(self, _label_text, "switch", _word.text)
		if _sw != null: _sw.queue_redraw()
		queue_redraw()
	func _draw_switch() -> void:
		var w: float = _sw.size.x; var h: float = _sw.size.y
		if TBFrame.bezel and not TBTokens.is_hc(): TBBzParts.draw_switch(_sw, Rect2(0, 0, w, h), TBLife.follow(_sw, "on", on, 0.14, 0.14), TBLife.follow(_sw, "hot", is_hovered())); return
		_sw.draw_rect(Rect2(0, 0, w, h), TBTokens.c("rule"))
		_sw.draw_rect(Rect2(1, 1, w - 2, h - 2), TBTokens.c("act") if on else TBTokens.c("paper_1"))
		var k: float = h - 6.0
		var kx: float = w - 3.0 - k if on else 3.0
		_sw.draw_rect(Rect2(kx, 3, k, k), TBTokens.c("on_act") if on else TBTokens.c("ink_0"))
		var c := Vector2(kx + k * 0.5, 3.0 + k * 0.5)
		var ink: Color = TBTokens.c("act") if on else TBTokens.c("paper_1")
		if on: TBGlyph.draw_filled(_sw, "check", c.round(), k - 2.0, ink)
		else: _sw.draw_rect(Rect2(c.x - 4.0, c.y - 1.0, 8.0, 2.0), ink)
	func _draw() -> void:
		var w := size.x; var h := size.y
		var mode := get_draw_mode()
		if mode == BaseButton.DRAW_HOVER: draw_rect(Rect2(0, 0, w, h - 1), TBTokens.c("paper_1"))
		elif mode == BaseButton.DRAW_PRESSED: draw_rect(Rect2(0, 0, w, h - 1), TBTokens.c("paper_2"))
		if not TBTokens.is_hc(): draw_rect(Rect2(0, h - 1, w, 1), TBTokens.c("hair"))
		if has_focus() and TBFrame.kbd_nav: draw_style_box(TBFrame.focus(false, 0, 2), Rect2(0, 0, w, h))
	func _fit() -> void:                  # a wrapped label makes the row taller (never truncates)
		if _l == null: return
		var want: float = maxf(float(TBKit.touch()), _l.get_combined_minimum_size().y + 16.0)
		if absf(custom_minimum_size.y - want) > 0.5: custom_minimum_size.y = want
		if size.y > want + 0.5 and want <= float(TBKit.touch()) + 0.5: reset_size()

## `inset`: the row's content sits this far from the row's own edges (12 in a list of rows; 0 where the row shares a column with plates and buttons, so its label and its switch land on the column's edges)
## The box the ink of `txt` really covers when drawn at pen position (0, baseline) in font `f` at `size`: x from the pen, y relative to the baseline (negative is up).
## Centring on the advance width or the line box leaves type off centre (a "1" has empty space on its left, figures stand on the baseline): centre the ink with this.
static var _ink_cache := {}
static func ink_box(f: Font, size: int, txt: String) -> Rect2:
	var key := "%d|%d|%s" % [f.get_instance_id(), size, txt]
	if _ink_cache.has(key): return _ink_cache[key]
	var ts := TextServerManager.get_primary_interface()
	var rids: Array[RID] = f.get_rids()
	var box := Rect2(0, -float(size) * 0.7, f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, float(size) * 0.7)      # fallback: the advance and a figure's height
	if not rids.is_empty() and txt != "":
		var mn := Vector2(1e9, 1e9); var mx := Vector2(-1e9, -1e9)
		for i in txt.length():
			var pen: float = f.get_string_size(txt.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if i > 0 else 0.0          # where the glyph is drawn: the width of what comes before it, spacing and kerning included
			var gi: int = ts.font_get_glyph_index(rids[0], size, txt.unicode_at(i), 0)
			var c: Dictionary = ts.font_get_glyph_contours(rids[0], size, gi)
			var pts: PackedVector3Array = c.get("points", PackedVector3Array())
			for q in pts:
				mn = Vector2(minf(mn.x, pen + q.x), minf(mn.y, q.y)); mx = Vector2(maxf(mx.x, pen + q.x), maxf(mx.y, q.y))
		if mx.x > mn.x and mx.y > mn.y: box = Rect2(mn, mx - mn)
	_ink_cache[key] = box
	return box

static func toggle(text: String, value: bool, cb: Callable = Callable(), inset: float = 12.0) -> Button:
	return ToggleRow.new(text, value, cb, inset)


# ---- command card, chip, glyph label -------------------------------------------------------------------------------------------------------------------
static var _card_styles := {}
static func card_style(state: String, recommended: bool, armed: bool) -> StyleBox:
	var key := "%s%d%d%d" % [state, int(recommended), int(armed), TBTokens.sig()]
	if _card_styles.has(key): return _card_styles[key]
	if TBFrame.bezel:                                    # the engraved well: #100d0a with a 1 unit inset line (brass when advised / armed, lit on hover)
		var ln: Color = TBTokens.BZ_WELL_LINE
		if state == "hover": ln = TBTokens.c("rule")
		if state == "pressed": ln = TBTokens.c("brass")
		if recommended: ln = TBTokens.c("brass")
		if armed: ln = TBTokens.c("brass_lt")
		if TBTokens.is_hc(): ln = TBTokens.c("ink_0") if (armed or state == "hover") else TBTokens.c("rule")
		var wb := TBBz.Well.new(ln, 12.0, 9.0)
		_card_styles[key] = wb
		return wb
	var fill := "paper_1"
	match state:
		"hover": fill = "paper_hover"
		"pressed": fill = "paper_2"
	var f := TBFrame.plate(TBTokens.ca(fill, 0.6 if state == "disabled" else 1.0), TBTokens.c("brass_ink" if armed else ("ink_off" if state == "disabled" else "rule")), 4, 0, 12, 8, state == "pressed", 2 if armed else 1)
	if armed or recommended: f.accent = TBTokens.c("brass" if not armed else "brass_ink"); f.accent_w = 3
	if armed or recommended: f.set_content_margin(SIDE_LEFT, 16)
	_card_styles[key] = f
	return f




## status chip, cut 2, 28 high. tone: neutral | pos | neg | warn | info | own. Glyph backs every hue (default per tone).
## On paper by default; on_bar = dark furniture. Warning is an amber FILL with ink text (never amber text).
## Bezel status mark: no capsule. An engraved diamond in the tone colour, an optional small glyph, then the text in italic
class Mark extends HBoxContainer:
	var tone_col := Color.WHITE
	func _init(txt: String, glyph_id: String, col: Color, ink: Color, height: int) -> void:
		add_theme_constant_override("separation", 5); alignment = BoxContainer.ALIGNMENT_BEGIN; mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, mini(height, 24)); tone_col = col
		var dm := Control.new(); dm.custom_minimum_size = Vector2(12, 12); dm.size_flags_vertical = Control.SIZE_SHRINK_CENTER; dm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dm.draw.connect(func():
			var c := (dm.size * 0.5).round()
			dm.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4.5), c + Vector2(4.5, 0), c + Vector2(0, 4.5), c + Vector2(-4.5, 0)]), col))
		add_child(dm)
		if glyph_id != "" and not (glyph_id in ["tri_up", "tri_down", "info", "check", "close", "warning"]): add_child(TBKit.glyph(glyph_id, 15, col))
		var l := TBKit.label(txt, 14, ink); l.add_theme_font_override("font", TBKit.body_i() if TBFrame.bezel else TBKit.body_b())
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)

static var _fig_re: RegEx
## an effect as a leader row: "−3 happiness" -> happiness ......... −3 (figure bold in the tone colour; the sign is never the only cue: the dotted rule carries it to the figure)
## an effect in words taken apart: [what it touches, its figure ("" when it has none)]
static func fx_split(txt: String) -> PackedStringArray:
	if _fig_re == null:
		_fig_re = RegEx.new(); _fig_re.compile("[+−-]?\\d[\\d.,]*(?:[kMB]\\b)?\\s?%?")
	var m := _fig_re.search(txt)
	if m == null: return PackedStringArray([txt.substr(0, 1).to_upper() + txt.substr(1), ""])
	var lab := (txt.substr(0, m.get_start()) + txt.substr(m.get_end())).strip_edges().trim_prefix("·").trim_prefix(":").strip_edges().replace("  ", " ")
	return PackedStringArray([lab.substr(0, 1).to_upper() + lab.substr(1), m.get_string().strip_edges()])
## the effects of a choice as coins with figures (TBIns.Gains); items = [[text, icon, tone], ...]
static func gains(items: Array, small: bool = false) -> Control:
	var out: Array = []
	for it in items:
		var sp := fx_split(String(it[0])); var tn: String = String(it[2]) if it.size() > 2 else "neutral"
		out.append([sp[0] if sp[0] != "" else String(it[0]), sp[1], 1 if tn == "pos" else (-1 if tn in ["neg", "warn"] else 0), String(it[3]) if it.size() > 3 else ""])          # a fourth entry names the sign; without it the words decide
	return TBIns.Gains.new(out, small)
static func fx_row(txt: String, tone: String) -> Control:
	if _fig_re == null:
		_fig_re = RegEx.new(); _fig_re.compile("[+−-]?\\d[\\d.,]*(?:[kMB]\\b)?\\s?%?")
	var m := _fig_re.search(txt)
	var fig := ""; var lab := txt
	if m != null:
		fig = m.get_string().strip_edges(); lab = (txt.substr(0, m.get_start()) + txt.substr(m.get_end())).strip_edges()
		lab = lab.trim_prefix("·").trim_prefix(":").strip_edges().replace("  ", " ")
	if TBFrame.bezel and lab != "": lab = lab.substr(0, 1).to_upper() + lab.substr(1)
	var col: Color = TBTokens.c("pos") if tone == "pos" else (TBTokens.c("neg") if tone == "neg" else (TBTokens.c("warn") if tone == "warn" else TBTokens.c("ink_0")))
	if TBFrame.bezel:                        # the demo's fxRow: a figure, or a mark (check / cross / dot) when the effect has none
		var zero: Color = TBTokens.c("ink_off")
		if fig == "": fig = "✓" if tone == "pos" else ("✕" if tone == "neg" else "")
		return row(lab if lab != "" else txt, fig, col if tone in ["pos", "neg", "warn", "info"] else zero)
	if fig == "":                            # no figure to lead to: a plain line, not a leader that ends in nothing
		var pl := label(txt, 13, col); pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; pl.custom_minimum_size.x = 40
		return pl
	return row(lab if lab != "" else txt, fig, col)

static func _mark(txt: String, glyph_id: String, tone: String, on_bar: bool, height: int) -> Control:
	var suffix := "_bar" if on_bar else ""
	var col: Color = TBTokens.c("brass_lt")
	var ink: Color = TBTokens.c("ink_0") if not on_bar else TBTokens.c("cream")
	match tone:
		"pos": col = TBTokens.c("pos" + suffix); ink = col
		"neg": col = TBTokens.c("neg" + suffix); ink = col
		"warn": col = TBTokens.c("warn" + suffix); ink = col
		"info": col = TBTokens.c("info" + suffix); ink = col
		"own": col = TBTokens.c("brass_lt")
		_: col = TBTokens.c("rule") if tone == "neutral" and false else TBTokens.c("brass_lt")
	return Mark.new(txt, glyph_id, col, ink, height)

static func chip(text: String, glyph_id: String = "", tone: String = "neutral", on_bar: bool = false, height: int = 28) -> Control:
	var suffix := "_bar" if on_bar else ""
	var tone_tok := {"pos": "pos", "neg": "neg", "warn": "warn", "info": "info", "own": "brass_lt" if on_bar else "brass_ink"}
	var fill_tok := "bar_1" if on_bar else "paper_1"
	var border_tok := "" if on_bar else "rule"
	var text_tok := "cream" if on_bar else "ink_0"
	var gl := glyph_id
	if tone != "neutral":
		var tk: String = tone_tok[tone]
		var colour: String = tk + suffix if tone != "own" else tk
		if tone == "warn":
			fill_tok = "warn_bar"; border_tok = "warn" if not on_bar else ""; text_tok = "on_brass"
			if gl == "": gl = "warning"
		else:
			border_tok = colour; text_tok = colour
			if gl == "": gl = {"pos": "tri_up", "neg": "tri_down", "info": "info", "own": ""}[tone]
	if TBFrame.bezel:                                    # `.chip`: engraved diamond (rust by default) and italic ivory text
		var cc: Color = {"pos": TBTokens.c("pos"), "neg": TBTokens.BZ_BAD, "info": TBTokens.c("info"), "warn": TBTokens.c("warn"), "own": TBTokens.c("brass_lt")}.get(tone, TBTokens.c("ink_1"))
		return TBBzParts.Mark.new(text, cc, tone == "neutral")
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _pl(fill_tok, border_tok, TBTokens.CUT_CHIP, 0, 8, 2))
	pc.custom_minimum_size = Vector2(0, height); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := hbox(4); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink: Color = TBTokens.c(text_tok)
	if gl != "": h.add_child(glyph(gl, maxi(16, fs(16)), ink))
	var l := label(text, 13, ink); l.add_theme_font_override("font", body_b()); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	pc.add_child(h)
	return pc

## the demo's `<span class="chip i">${ico('envoys',13)}2</span>`: a Mark with a 13 unit demo icon after the diamond (bezel only; elsewhere a plain chip)
static func chip_icon(text: String, icon_id: String, tone: String = "neutral") -> Control:
	if not TBFrame.bezel: return chip(text, "", tone)
	var cc: Color = {"pos": TBTokens.c("pos"), "neg": TBTokens.BZ_BAD, "info": TBTokens.c("info"), "warn": TBTokens.c("warn"), "own": TBTokens.c("brass_lt")}.get(tone, TBTokens.c("ink_1"))
	return TBBzParts.Mark.new(text, cc, tone == "neutral", Color.TRANSPARENT, icon_id)

## tiny drawn glyph followed by a Mono figure
class GlyphLabel extends HBoxContainer:
	func _init(g: String, text: String, col: Color, size_px: int = 13) -> void:
		add_theme_constant_override("separation", 4)
		add_child(TBKit.glyph(g, maxi(size_px, 16), col))
		add_child(TBKit.num(text, size_px, col))

static func glyph_label(g: String, text: String, col: Color = Color.TRANSPARENT, size_px: int = 13) -> Control: return GlyphLabel.new(g, text, col if col.a > 0.0 else GOLD2, size_px)

static func ornament() -> Control: return OrnamentRule.new()

static func glyph_label_big(g: String) -> Control:
	if TBFrame.bezel: return ring_icon(g, 38)
	var ic := glyph(g, 24, GOLD2)
	ic.custom_minimum_size = Vector2(30, 30)
	return ic

# ---- modal ---------------------------------------------------------------------------------------------------------------------------------------------------
## Esc closes the top modal (unless it is a decision: no title), Tab / arrows stay inside it, focus returns to the opener
class ModalGuard extends Node:
	var back: Control
	var dismissable := true
	func _is_top() -> bool:
		var par := back.get_parent()
		if par == null: return false
		var top: Node = null
		for ch in par.get_children():
			if ch.has_meta("tb_modal") and not ch.is_queued_for_deletion(): top = ch
		return top == back
	func _input(e: InputEvent) -> void:
		if not (e is InputEventKey) or not e.pressed or e.echo or not _is_top(): return
		var vp := get_viewport()
		if e.is_action_pressed("ui_cancel"):
			if dismissable: back.queue_free()
			vp.set_input_as_handled(); return
		var f := vp.gui_get_focus_owner()
		var inside: bool = f != null and back.is_ancestor_of(f)
		if e.is_action_pressed("ui_accept") and f != null and not inside:       # nothing behind the scrim may be activated
			vp.set_input_as_handled(); return
		var tab_n: bool = e.is_action_pressed("ui_focus_next")
		var tab_p: bool = e.is_action_pressed("ui_focus_prev")
		var arrow_n: bool = e.is_action_pressed("ui_down") or e.is_action_pressed("ui_right")
		var arrow_p: bool = e.is_action_pressed("ui_up") or e.is_action_pressed("ui_left")
		if not (tab_n or tab_p or arrow_n or arrow_p): return
		if inside and (arrow_n or arrow_p):
			if f is LineEdit or f is TextEdit: return                              # the caret keeps its arrows (Tab still leaves)
			if f is Range and (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right")): return
		var nxt: bool = tab_n or arrow_n
		var list: Array = TBKit.focusables(back)
		if list.is_empty(): return
		var i: int = list.find(f) if inside else -1
		var j: int = 0
		if i < 0: j = 0 if nxt else list.size() - 1
		else: j = (i + (1 if nxt else -1) + list.size()) % list.size()
		(list[j] as Control).grab_focus()
		vp.set_input_as_handled()

static func focusables(root: Node) -> Array:
	var out: Array = []
	for ch in root.get_children():
		if ch is Control:
			var c := ch as Control
			if not c.visible: continue
			if c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and (c as BaseButton).disabled) and not (c is LineEdit and not (c as LineEdit).editable): out.append(c)
		out.append_array(focusables(ch))
	return out

static func _focus_first(back: Control) -> void:
	if not is_instance_valid(back) or not back.is_inside_tree(): return
	var list := focusables(back)
	var pick: Control = null
	for c in list:
		if c is Button and (c as Button).theme_type_variation == &"PrimaryButton": pick = c; break
	if pick == null:
		for c in list:
			if not (c is Button and (c as Button).theme_type_variation in [&"DangerButton", &"DangerGlyphButton"]) and not (c is IconBtn): pick = c; break
	if pick == null and not list.is_empty(): pick = list[0]
	if pick != null: pick.grab_focus()




## centred modal card over the scrim; returns [backdrop, body_vbox, footer_hbox].
## Landscape: card up to 920 wide. Portrait: full-width bottom sheet <= 92 %. Header bar = title (Cinzel 700 22 oxblood) + close (48 hit).
## `hero` = the one hero sheet (ceremony only) with its single ornament rule. Enter 180 ms, no scale (respects reduce motion).
static func modal(parent: Control, title_text: String = "", width: int = 520, glyph_id: String = "", hero: bool = false) -> Array:
	if TBFrame.bezel:                                   # the demo's modal plate (header, rule, body, foot), one implementation: TBPanel
		var mh: TBPanel.Handle = TBPanel.open(parent, TBPanel.Kind.DIALOG, title_text, glyph_id, {"w": float(clampi(width, 380, 640)), "hero": hero, "dismissable": title_text != ""})
		return [mh.root, mh.body, mh.footer]
	TBFrame.ensure_watch()
	var vp := parent.get_viewport_rect().size
	var portrait := vp.y > vp.x
	var pad: int = 16 if portrait else 24
	var back := ColorRect.new()
	back.color = TBTokens.ca("table", TBTokens.SCRIM_ALPHA)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	back.set_meta("tb_modal", true)
	back.z_index = TBTokens.Z_MODAL
	var card := PanelContainer.new()
	var holder: Control
	if portrait:
		holder = Control.new(); holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.add_child(card)
		card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	else:
		holder = CenterContainer.new(); holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		card.custom_minimum_size = Vector2(mini(mini(420 if width <= 520 else width, TBTokens.MODAL_W_MAX), int(vp.x) - 32), 0)
		holder.add_child(card)
	back.add_child(holder)
	var outer := vbox(12)
	var head: Control = null
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var footer := hbox(8)          # pinned below the scrolling body: primary right, secondary left (callers add)
	var v := vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	if hero:
		card.add_theme_stylebox_override("panel", TBFrame.hero(pad + 4, pad))
		card.add_child(outer)
		if title_text != "":
			var hh := hbox(12)
			if glyph_id != "": hh.add_child(glyph_label_big(glyph_id))
			var t := title(title_text, 20 if portrait else 22)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t.size_flags_vertical = Control.SIZE_SHRINK_CENTER; t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hh.add_child(t)
			hh.add_child(IconBtn.new("close", func(): if is_instance_valid(back): back.queue_free(), 40))
			outer.add_child(hh); head = hh
			outer.add_child(ornament())
		outer.add_child(scroll)
		outer.add_child(footer)
	else:
		# Atlas dialog (guide 6.10): card (ink-800, hairline, radius 16), 52 px header (icon + 20/600 title + close), scrolling body, footer: secondary left, primary right
		back.color = TBTokens.ca("table", 0.55)
		card.add_theme_stylebox_override("panel", TBFrame.plate(TBTokens.c("paper_0"), TBTokens.c("rule"), TBTokens.CUT_PANEL, 2, 0, 0, false, 1, (TBFrame.TL | TBFrame.TR) if portrait else TBFrame.ALL))
		outer.add_theme_constant_override("separation", 0)
		card.add_child(outer)
		var hh2 := hbox(10)
		hh2.custom_minimum_size = Vector2(0, 52)
		if glyph_id != "": hh2.add_child(glyph_label_big(glyph_id))
		var t2 := title(title_text, 20, TBTokens.c("ink_0"))
		t2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; t2.size_flags_vertical = Control.SIZE_SHRINK_CENTER; t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hh2.add_child(t2)
		if title_text != "": hh2.add_child(IconBtn.new("close", func(): if is_instance_valid(back): back.queue_free(), 36))
		var hm2 := MarginContainer.new()
		hm2.add_theme_constant_override("margin_left", 16); hm2.add_theme_constant_override("margin_right", 10)
		hm2.add_child(hh2)
		if title_text != "":
			outer.add_child(hm2); head = hm2
			outer.add_child(header_rule())
		var body_m := MarginContainer.new()
		body_m.add_theme_constant_override("margin_left", pad); body_m.add_theme_constant_override("margin_right", pad)
		body_m.add_theme_constant_override("margin_top", 16); body_m.add_theme_constant_override("margin_bottom", 8)
		body_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body_m.add_child(scroll)
		outer.add_child(body_m)
		var fpc := MarginContainer.new()
		fpc.add_theme_constant_override("margin_left", pad); fpc.add_theme_constant_override("margin_right", pad)
		fpc.add_theme_constant_override("margin_top", 8); fpc.add_theme_constant_override("margin_bottom", 16)
		footer.add_theme_constant_override("separation", 8)
		fpc.add_child(footer)
		outer.add_child(fpc)
	var opener := parent.get_viewport().gui_get_focus_owner()
	parent.add_child(back)
	var guard := ModalGuard.new(); guard.back = back; guard.dismissable = title_text != ""
	back.add_child(guard)
	if opener != null: parent.get_viewport().gui_release_focus()
	var opener_w: WeakRef = weakref(opener)                                                           # a weak reference: a lambda capturing a node that was freed meanwhile logs an error
	back.tree_exiting.connect(func():
		var o: Control = opener_w.get_ref() as Control
		if o != null and o.is_inside_tree() and o.focus_mode != Control.FOCUS_NONE: o.grab_focus.call_deferred())
	if TBFrame.kbd_nav: _focus_first.call_deferred(back)
	if motion_ok():                       # sheet rises 8 px while the scrim fades in; no scale
		back.modulate.a = 0.0
		var tw := back.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(back, "modulate:a", 1.0, 0.18)
		tw.tween_property(holder, "offset_top", 0.0, 0.18).from(8.0)
		tw.tween_property(holder, "offset_bottom", 0.0, 0.18).from(8.0)
	# a ScrollContainer reports zero height: size it to its content, capped to the viewport
	var fit := func():
		if not is_instance_valid(back) or not back.is_inside_tree(): return
		var vh: float = back.get_viewport_rect().size.y
		var mh: float = vh * 0.92 if back.get_viewport_rect().size.y > back.get_viewport_rect().size.x else vh - 96.0
		var head_h: float = head.get_combined_minimum_size().y + 12.0 if head != null else 0.0
		var cap: float = mh - 2.0 * pad - head_h - footer.get_combined_minimum_size().y - 30.0
		scroll.custom_minimum_size.y = minf(v.get_combined_minimum_size().y + 4.0, cap)
	v.minimum_size_changed.connect(fit)
	footer.minimum_size_changed.connect(fit)
	back.resized.connect(fit)
	fit.call_deferred()
	return [back, v, footer]
