## App root: screen flow (menu -> era -> pick nation -> game), input routing, async end-turn, persistence.
extends Control

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

var world: TBWorld
var g: TBGame
var map: TBMapView
var hud: TBHud
var panel: TBProvincePanel
var flow: TBOrderFlow          # orders on the map (select -> targets -> preview -> confirm)
var tip: TBMapTip
var mode := "boot"             # menu | pick | game
var selected := -1
var move_from := -1
var cfg := {"perf": false, "seal_seen": false, "sound": true, "quality": "auto", "lang": "en", "view": "globe", "difficulty": "normal", "aggression": 1, "tutorial": false, "theme": "standard", "map_look": "relief", "ui": "normal", "honours": {}, "deeds": {}, "tally": {}, "records": {}, "era": "modern", "players": 1, "text_scale": 1.0, "readable": false, "reduce_motion": false, "touch_large": false, "hc": "off", "cvd": "off", "tts": false, "confirm": "risky", "mirror": false, "vis_alerts": false, "vol_master": 80, "vol_music": 80, "vol_sfx": 80, "vol_ui": 80, "comfort_seen": false, "navpad": "auto", "icons": "colour", "fx": "full", "era_ui": "ring", "tips": true, "turn_check": true, "alert_mute": [], "pins": [], "win": {}}
var _overlay: Control          # screens/modals live here
var _turn_thread: Thread
var _busy := false
var _log_idx := 0
var _spin := true
var _spin_rate := 0.12                          # radians a second the title globe turns at
const SPIN_STAGE1 := 0.035                      # the title's quiet turn (2 degrees a second)
var _wars_seen := {}                              # wars (pairs of nations) whose first battle has already pulled the camera out: later battles of the same war leave the zoom alone
var _title_col: Control = null                  # the wordmark and menu column of the title stage on screen (its entrance)
var _no_intro := false                          # the morph from the first stage brings the second one in itself
var mp: TBMpController
var sfx: TBAudio
var _perf_label: Label
var _perf_t := 0.0
var _turn_ms := 0
var _turn_t0 := 0

## the parts of the screen that lie over the map (global): cards, lists and names keep clear of them
func screen_parts() -> Array:
	var r: Array = hud.keepouts()
	if nav_pad != null and nav_pad.visible: r.append(nav_pad.get_global_rect().grow(4.0))
	return r

func _ready() -> void:
	theme = K.theme()
	TBTypo.install(get_tree()); TBLife.install(get_tree())
	_load_cfg()
	TBI18n.load_lang(cfg["lang"])
	_apply_a11y()
	world = TBAges.world0 if TBAges.world0 != null else TBWorld.load_from("res://data"); TBAges.world0 = null
	map = TBMapView.new()
	map.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(map)
	map.province_picked.connect(_on_pick)
	map.province_hovered.connect(_on_hover)
	map.province_peeked.connect(_on_peek)
	map.performance_low.connect(_on_perf_low)
	sfx = TBAudio.new(); add_child(sfx); sfx.enabled = cfg.get("sound", true)
	music = TBMusic.new(); add_child(music); music.enabled = cfg.get("sound", true)
	hud = TBHud.new(); hud.map_view = map; add_child(hud); hud.visible = false; TBBake.watch(hud)
	panel = TBProvincePanel.new(); add_child(panel)
	map.keepout_fn = func() -> Array:
		var r: Array = screen_parts()
		if panel.visible: r.append(panel.get_global_rect())
		if card != null and card.visible:
			var lr: Rect2 = card.box()
			if lr.size != Vector2.ZERO: r.append(lr)
		if _country_plate != null and is_instance_valid(_country_plate): r.append(_country_plate.get_global_rect())
		return r
	map.stem_fn = func() -> Array:
		if _country_plate != null and is_instance_valid(_country_plate): return [_country_plate.stem()]
		return [card.stem()] if card != null and card.visible else []
	flow = TBOrderFlow.new(); flow.map = map; flow.panel = panel; flow.host = self
	flow.do_move = func(from: int, to: int): _do_move(from, to)
	flow.is_busy = func() -> bool: return _busy
	panel.flow = flow
	panel.busy_fn = func() -> bool: return _busy
	panel.blocked_fn = func() -> bool: return mode != "game" or _modal_open()
	panel.command.connect(func(c: Dictionary): _on_command(c, true)); panel.amount_requested.connect(_open_amount); panel.move_requested.connect(_on_move_requested); panel.closed.connect(func(): _select(-1))
	panel.insp_fn = hud.inspector_rect; panel.sheet_fn = hud.sheet_mode; TBPanel.drawer_rect_fn = hud.drawer_rect; TBPanel.right_floor_fn = hud.right_floor; TBPanel.seal_rect_fn = hud.end_turn_rect
	TBPanel.drawer_opened_fn = func() -> void:
		if hud.exclusive_panels() and panel != null: panel.show_province(g, -1)
	panel.select_requested.connect(func(q: int): _select(q))
	card = TBProvinceCard.new(); card.map = map; add_child(card)
	card.avoid_fn = func() -> Array:
		var r: Array = screen_parts()
		if panel.visible: r.append(panel.get_global_rect())
		return r
	panel.verbs_ready.connect(func(sp: int, vs: Array): card.g = g; card.show_verbs(sp, vs))
	panel.picker_env = func() -> Dictionary: return {"anchor": card.box(), "bounds": get_global_rect(), "keep": screen_parts()}
	panel.visibility_changed.connect(func(): if not panel.visible: card.clear())
	card.pressed.connect(func(i: int): panel._press(i))
	card.wonder_requested.connect(func(i: int): _open_wonder(i))
	card.dossier_requested.connect(func(q: int): _open_dossier(q))
	card.hovered.connect(func(i: int): panel._set_focus_verb(i))
	tip = TBMapTip.new(); add_child(tip)
	TBMapCursor.install(self)                       # keyboard map cursor + on-screen nav pad (accessibility)
	_overlay = Control.new(); _overlay.set_anchors_preset(Control.PRESET_FULL_RECT); _overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_laurels = TBLaurels.Notes.new(); add_child(_laurels); _laurels.pressed.connect(func(): if mode == "game": _open_menu_hub("honours")); _laurels.struck.connect(func(): sfx.play("stamp"))
	for sg in [_overlay.child_entered_tree, _overlay.child_exiting_tree]: (sg as Signal).connect(func(_c: Node): _goal_cover.call_deferred())
	_overlay.child_entered_tree.connect(func(_c: Node):
		if hud != null: hud.dismiss_floating()
		_dismiss_map_info())      # a screen or dialog opens: the HUD tooltip / popover goes
	mp = TBMpController.new(); add_child(mp); mp.setup(self)
	hud.end_turn_pressed.connect(func():
		if _loose_check(): return
		sfx.play("turn"); _dismiss_map_info(); end_turn()
		if not cfg.get("seal_seen", false): cfg["seal_seen"] = true; _save_cfg(); hud.set_seal_pulse(false))
	hud.tapped.connect(func(): sfx.play("tap"); _dismiss_map_info())       # any button, gauge, menu or alert: what a district showed goes (the zoom buttons play the cue only: same map)
	hud.cue.connect(func(n: String): sfx.play(n))
	hud.lens_selected.connect(func(n): map.set_lens(n); hud.set_lens_legend(n))
	hud.nations_pressed.connect(func(): if not _toggle_window("nations"): _open_nations())
	hud.path_pressed.connect(func(): if not _toggle_window("path") and g != null: TBPathView.open(_overlay, g, func(c: Dictionary): _on_command(c)))
	hud.goals_pressed.connect(func(): if not _toggle_window("goals"): _open_council("goals"))
	hud.goal_opened.connect(func(tab: String, deed: String): if not _toggle_window("goals"): _open_goals(tab, deed))
	hud.host_pressed.connect(func(): if not _toggle_window("host") and g != null: TBHostPanel.open(_overlay, g, _goto_province, func(c: Dictionary): _on_command(c, false), func(pp: int): _open_amount("disband", pp)))
	hud.outliner_pressed.connect(func(): if not _toggle_window("outliner") and g != null: TBOutliner.open(_overlay, g, cfg, selected, _goto_province, _save_cfg, _light_province))
	hud.decisions_pressed.connect(func(): if not _toggle_window("decrees"): _open_decisions())
	TBReplay.opener = open_replay
	hud.chronicle_pressed.connect(func(): if not _toggle_window("annals"): _open_annals())
	hud.advisor_pressed.connect(func(): if not _toggle_window("council"): _open_council("advice"))
	hud.wars_pressed.connect(func():                                                   # the Wars chip: the list of wars; pressed again while that list is up, it closes
		var w: TBPanel.Handle = _nations_window()
		if w != null and _nations_filter == "war": w.close(); _nations_filter = ""
		else: _open_nations(-1, "war"))
	panel.nation_requested.connect(_open_nation)
	panel.terms_requested.connect(func(e: int): _open_terms(e))
	panel.commander_requested.connect(func(p: int): TBCommanderSheet.open(_overlay, g, p, func(c: Dictionary): _on_command(c, true)))
	panel.access_requested.connect(func(o: int): TBModals.access_picker(_overlay, g, o, func(c: Dictionary): _on_command(c)))
	hud.budget_pressed.connect(func(): if not _toggle_window("treasury"): _open_budget())
	hud.save_pressed.connect(func(): _open_menu_hub("saves"))
	hud.settings_pressed.connect(func(): _open_menu_hub("settings"))
	hud.exit_pressed.connect(show_menu)
	hud.input_blocked_fn = func() -> bool: return mode != "game" or _modal_open()
	hud.mp_waiting_fn = func() -> bool: return mp.in_game
	hud.goto_province.connect(_goto_province)
	hud.nation_pressed.connect(_open_nation)
	hud.realm_pressed.connect(func(): if not _toggle_window("realm"): _open_realm_page())
	hud.offer_answered.connect(func(uid: int, i: int): _on_command({"cmd": "eventChoice", "uid": uid, "i": i}))
	hud.event_requested.connect(func(uid: int): _shown_events.erase(uid); _asked_event = uid; show_events())
	panel.band_fn = hud.card_band; panel.reserve_fn = hud.bottom_reserve; panel.confirm_fn = func() -> String: return _confirm_mode()
	resized.connect(func(): hud.layout_for(size); panel.layout_for(size))        # the HUD first: the card fits the band the End Turn seal leaves
	hud.layout_changed.connect(func(): panel.layout_for(size))
	get_window().size_changed.connect(_update_ui_scale); _update_ui_scale()
	var touch_scroll := TBTouchScroll.new(); touch_scroll.root_ctl = self; add_child(touch_scroll)         # a finger drags every list
	_apply_quality()
	_new_demo_game()
	show_menu()
	panel.layout_for(size)
	_offer_comfort.call_deferred()

func _scripted_run() -> bool:
	return ("-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args()) and OS.get_environment("TB_FRONT") == ""

## first run: one "Comfort and access" page (text size, contrast, motion), offered once. Not in script runs (tests) unless TB_COMFORT=1.
func _offer_comfort() -> void:
	if bool(cfg.get("comfort_seen", false)): return
	var scripted: bool = ("-s" in OS.get_cmdline_args() or "--script" in OS.get_cmdline_args()) and OS.get_environment("TB_COMFORT") == ""
	if scripted: return
	TBMenuHub.comfort(_overlay, cfg, _on_setting_changed)

## The UI is laid out in the Bezel demo's design units: a stage 1180 units tall on a desktop (390 on a phone held in landscape), scaled to the window.
## So a number in the demo (a 46 unit medallion, a 22 unit title) is the same number here. cfg "ui" is the demo's S / M / L (taller stage = smaller UI).
const PHONE_STAGE := 760.0
static func phone_stage() -> float:
	var env := OS.get_environment("TB_PHONE_STAGE")                                  # tests: try another stage height
	return clampf(float(env), 400.0, 1400.0) if env != "" else PHONE_STAGE
func _update_ui_scale() -> void:
	var w := get_window()
	var s := w.size
	var k: float = float(TBTokens.UI_STAGE_K.get(cfg.get("ui", "normal"), 1.0))
	var ppu: float = _px_per_unit(s, k)
	w.content_scale_size = Vector2i(maxi(320, int(round(s.x / ppu))), maxi(240, int(round(s.y / ppu))))
	TBBz.hair_w = maxf(1.2, 1.08 / maxf(ppu, 0.3))                                     # a hairline is at least one pixel thick at this scale
	var dpi_env := OS.get_environment("TB_DPI")
	if dpi_env != "" or DisplayServer.is_touchscreen_available():                       # a touch screen: the invisible hit area is ~7 mm whatever the stage (HUD controls; see TBHudParts.touch_phys)
		var ppl: float = float(s.x) / float(w.content_scale_size.x)
		TBHudParts.touch_phys = ceilf(0.276 * (float(dpi_env) if dpi_env != "" else float(DisplayServer.screen_get_dpi())) / maxf(0.3, ppl))
	else: TBHudParts.touch_phys = 0.0
	_apply_safe_area()

## One interface: a phone in landscape (css height < 560 and width < 1300) gets the desktop layout on a PHONE_STAGE unit stage, tall enough that the whole desktop layout fits.
## On Android the css size is the window in dp (dpi / 160). TB_UI_SCALE (px per unit) overrides it for tests that emulate a density.
func _px_per_unit(s: Vector2i, k: float = 1.0) -> float:
	var env := OS.get_environment("TB_UI_SCALE")
	if env != "": return clampf(float(env), 0.3, 4.0) / k
	var dpr: float = 1.0
	if OS.get_name() in ["Android", "iOS"]: dpr = clampf(DisplayServer.screen_get_dpi() / 160.0, 1.0, 4.0)
	if OS.get_environment("TB_DPR") != "": dpr = clampf(float(OS.get_environment("TB_DPR")), 1.0, 4.0)      # tests: emulate a phone's density
	var vw: float = s.x / dpr; var vh: float = s.y / dpr
	if s.y > s.x: return clampf(s.x / 360.0, 1.0, 3.0) / k                    # portrait: 360 unit wide column
	var phone: bool = vh < 560.0 and vw < 1300.0
	var kp: float = float(TBTokens.UI_STAGE_K_PHONE.get(String(cfg.get("ui", "normal")), 1.0))
	var laptop: float = 1.0 + (TBTokens.UI_STAGE_LAPTOP - 1.0) * (1.0 - clampf((float(s.y) - TBTokens.UI_STAGE_LAPTOP_PX) / (TBTokens.UI_STAGE_DESKTOP_PX - TBTokens.UI_STAGE_LAPTOP_PX), 0.0, 1.0))
	var dh: float = (phone_stage() * kp if phone else clampf(float(s.y) / 0.8, 760.0, 1180.0) * k * laptop)          # a small desktop window (a 1366 x 768 laptop) gets a shorter stage: no less than 0.8 px a unit, so the words stay readable
	return s.y / dh

## keep UI clear of notches / rounded corners / gesture bars on phones
func _apply_safe_area() -> void:
	var emu := OS.get_environment("TB_SAFE")          # "left,top,right,bottom" in logical units: cutout emulation for screenshots / tests
	if emu != "":
		var p := emu.split_floats(",")
		if p.size() == 4:
			offset_left = p[0]; offset_top = p[1]; offset_right = -p[2]; offset_bottom = -p[3]; return
	if not (OS.get_name() in ["Android", "iOS"]):
		offset_left = 0; offset_top = 0; offset_right = 0; offset_bottom = 0; return
	var w := get_window()
	var safe := DisplayServer.get_display_safe_area()
	var scr := DisplayServer.screen_get_size()
	if safe.size == Vector2i.ZERO or scr.x == 0: return
	var k := minf(float(w.size.x) / w.content_scale_size.x, float(w.size.y) / w.content_scale_size.y)   # physical px per logical px
	offset_left = safe.position.x / k; offset_top = safe.position.y / k
	offset_right = -(scr.x - safe.end.x) / k; offset_bottom = -(scr.y - safe.end.y) / k

## a modal (dialog, menu, pick screen...) is up: the map, the rail and the hotkeys wait. The movable windows (Nations, Budget...) are not modal.
func _modal_open() -> bool:
	for c in _overlay.get_children():
		if c.is_queued_for_deletion() or c.has_meta("tb_closing"): continue
		if c.has_meta("tb_handle") and not (c.get_meta("tb_handle") as TBPanel.Handle).modal: continue
		return true
	return false

## the open Nations window (a non-modal window whose screen key is "nations"), or null
## a rail tab pressed while its window is open closes it (the same press opens and closes); true when it closed one
func _toggle_window(key: String) -> bool:
	for c in _overlay.get_children():
		if c.is_queued_for_deletion() or not c.has_meta("tb_handle"): continue
		var h: TBPanel.Handle = c.get_meta("tb_handle")
		if h.mem_key == key and h.is_open():
			h.close(); sfx.play("close"); return true
	if key != "annals": sfx.play("open")                                                     # (the Annals turn a page)
	return false

## the Realm page is open and its state changed (an institution embraced, an estate courted): build it again in place, at the same scroll
func _refresh_realm() -> void:
	for c in _overlay.get_children():
		if c.is_queued_for_deletion() or not c.has_meta("tb_handle"): continue
		var h: TBPanel.Handle = c.get_meta("tb_handle")
		if h.mem_key != "realm" or not h.is_open(): continue
		var sv := 0
		for sc in c.find_children("*", "ScrollContainer", true, false):
			sv = (sc as ScrollContainer).scroll_vertical; break
		h.close()
		_open_realm_page()
		for i in 3: await get_tree().process_frame
		for c2 in _overlay.get_children():
			if c2.is_queued_for_deletion() or not c2.has_meta("tb_handle"): continue
			if (c2.get_meta("tb_handle") as TBPanel.Handle).mem_key != "realm": continue
			for sc2 in c2.find_children("*", "ScrollContainer", true, false):
				(sc2 as ScrollContainer).scroll_vertical = sv; break
		return

func _nations_window() -> TBPanel.Handle: return _window("nations")

func _load_cfg() -> void:
	var f := TBCfgGuard.read_file()
	if f.has_section("tb"):
		for k in cfg: cfg[k] = TBCfgGuard.accept(k, f.get_value("tb", k, cfg[k]), cfg[k])
		if not f.has_section_key("tb", "fx"): cfg["fx"] = TBFx.default_for(_guess_quality() if String(cfg["quality"]) == "auto" else String(cfg["quality"]))       # an older settings file: pick by the machine
		if f.get_value("tb", "contrast", false) is bool and f.get_value("tb", "contrast", false) and cfg["hc"] == "off": cfg["hc"] = "light"          # the old boolean became hc off / light / dark
		if not f.has_section_key("tb", "reduce_motion"): cfg["reduce_motion"] = K.os_prefers_reduced_motion()
		if cfg["win"] is Dictionary: TBPanel.win_mem = cfg["win"]
	else:
		cfg["quality"] = _guess_quality()
		cfg["fx"] = TBFx.default_for(cfg["quality"])
		cfg["reduce_motion"] = K.os_prefers_reduced_motion()
	TBHonours.mend(cfg)
	TBAlertPrefs.sync(cfg)

func _save_cfg() -> void:
	cfg["win"] = TBPanel.win_mem
	TBCfgGuard.write_section("tb", cfg)

var _auto_tier := -1

## the map reports sustained slow frames: step the auto tier down once per ~30 interactions
func _on_perf_low() -> void:
	if cfg["quality"] != "auto" or _auto_tier <= 0: return
	_auto_tier -= 1
	_apply_quality()
	if hud != null and hud.visible: hud.toast(T.call("q_auto_down"))

## the map's first quality tier by what the machine is: software renderers start low; integrated GPUs and CPUs with four threads or fewer start medium (the auto tier steps
## down further on its own when frames stay slow); phones medium; everything else high
func _guess_quality() -> String:
	if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS": return "medium"
	var gpu: String = (RenderingServer.get_video_adapter_name() + " " + RenderingServer.get_video_adapter_vendor()).to_lower()
	for soft in ["llvmpipe", "swiftshader", "software", "basic render", "microsoft basic", "softpipe", "vmware", "virtualbox"]:
		if gpu.contains(soft): return "low"
	var integrated: bool = (gpu.contains("intel") and not gpu.contains("arc")) or gpu.contains("uhd") or gpu.contains("iris") or gpu.contains("vega 3") or gpu.contains("vega 6") or gpu.contains("vega 8") or gpu.contains("radeon graphics")
	if integrated or OS.get_processor_count() <= 4: return "medium"
	return "high"

func _apply_quality() -> void:
	if cfg["quality"] == "auto" and _auto_tier < 0: _auto_tier = {"low": 0, "medium": 1, "high": 2}.get(_guess_quality(), 1)
	var q: int = _auto_tier if cfg["quality"] == "auto" else {"low": 0, "medium": 1, "high": 2}.get(cfg["quality"], 1)
	map.quality = q
	map.map_theme = {"parchment": 1, "hc": 2}.get(cfg.get("theme", "standard"), 0)
	TBMapView.relief = String(cfg.get("map_look", "relief")) == "relief"
	map.render_scale = [0.6, 0.85, 1.0][q]      # fraction of logical resolution the map shader renders at
	map.apply_a11y(cfg)

# ---------------------------------------------------------------- screens
## the first world on the title's globe: the age of your campaign or the one last chosen (the loading screen has already made it)
func _new_demo_game() -> void:
	ages = TBAges.new(); ages.world = world; add_child(ages); ages.built.connect(_age_built)
	TBDeeds.ensure(); TBDeeds.continent(world, 0)                            # read before any worker thread may ask for them
	g = TBAges.first; TBAges.first = null
	if g == null or g.world != world: g = TBAges.make(world, TBAges.HOME, {"seed": TBAges.seed_now(), "difficulty": String(cfg["difficulty"]), "aggression": int(cfg.get("aggression", 1))})
	_age_id = g.era_id; TBFlags.cur_era = _age_id; ages.put(_age_id, g)
	map.setup(g)
	map.set_mode(0 if cfg["view"] == "globe" else 1)

func _clear_overlay() -> void:
	_ft_gen += 1                                   # a briefing waiting for the camera (A5b) is cancelled by anything that clears the screen
	for c in _overlay.get_children(): c.queue_free()

var _ft_gen := 0

## A5b: the nation-pick screen dissolves (0.25 s) instead of vanishing; its controls stop taking the mouse at once and the game ignores it (tb_closing)
func _dissolve_overlay() -> void:
	_ft_gen += 1
	for c in _overlay.get_children():
		if c.is_queued_for_deletion(): continue
		c.set_meta("tb_closing", true)
		TBPanel._ignore_mouse(c)
		TBFx.tween(c, {"modulate:a": 0.0}, 0.25, TBFx.LIGHT)
		get_tree().create_timer(0.3).timeout.connect(c.queue_free)                    # bound to the node itself: if something frees it sooner the connection goes with it (a lambda capturing it would log "capture was freed")

const MP_ = preload("res://src/ui/menu_parts.gd")
var _bezel: Control
var nav_pad: TBNavPad                     # the buttons that move the map (large text, touch)
var card: TBProvinceCard

## everything the game interface needs before it is shown: sans fonts, the Atlas Ledger palette with the player's accent, darker land colours
func _enter_game_visuals() -> void:
	_undo.clear(); _shown_events.clear(); _asked_event = -1; _loose_told.clear(); _loose_turn = -1            # nothing of the game before: an order of that one cannot be taken back in this one
	if hud != null: hud.forget(true)
	_counted_turn = g.turn if g != null else -1; _cheers.clear(); _cheer_turn = -1; _laurels.clear()
	if mode != "pick": map.set_backdrop(null)
	_front = false
	if _morph != null: _morph.kill(); _morph = null
	map.names_from = 1.7; map.flags.shown = mode == "pick"; map.flags.most = 90; map.flags.room = 1.0; map.flags.hot = 0; map.flags.chosen = 0
	map.grid_k = 1.0; map.calm = false; map.centre_off = Vector2.ZERO; map.modulate.a = 1.0           # the title's pose (corner, nothing to pick) ends here
	_wars_seen = {}
	if g != null and g.human_id > 0:                                    # wars already running when the game starts or loads have had their first battle
		for n in range(1, g.N1):
			if n != g.human_id and g.alive[n] != 0 and g.get_rel(g.human_id, n) == TBData.REL_WAR: _wars_seen[_war_key(g.human_id, n)] = true
	K.serif = true; TBTokens.legacy = false; TBFrame.rounded = false; TBFrame.bezel = true; TBLenses.dark_land = true
	if g != null and g.human_id > 0: TBTokens.set_accent(g.color[g.human_id])
	theme = K.theme()

## the title's globe: whole inside its ring, sized so the ring clears the tools row (and fits the width in portrait). Also after the view setting changes on the title,
## which must not blow the globe up past the ring. Wide layout: a smaller globe in the middle, the menu beside it
func _fit_title_globe() -> void:
	var vs: Vector2 = size if size.x > 2.0 else get_viewport_rect().size
	var portrait := vs.y > vs.x
	var short: bool = vs.y < 480.0 and not portrait
	var tools_h: float = float(K.touch())
	map.set_mode(0)
	map._fly = {}
	map.centre_off = Vector2.ZERO; map.calm = true
	var base: float = minf(vs.x, vs.y) * 0.44
	var r_max: float = ((vs.y * 0.5 - tools_h - 10.0) / 1.103) if not portrait else minf((vs.x - 28.0) * 0.5 / 1.103, (vs.y - tools_h * 2.0 - 30.0) * 0.5 / 1.103)
	if short: r_max = maxf(r_max, 120.0)
	map.zoom = clampf(r_max / base, 0.3, 1.0); map._push_view()

const TP_ = preload("res://src/ui/title_parts.gd")
var _title_wide := false
var _sel: TP_.SelFrame
var _title_cur: Control

func _title_layout(vs: Vector2) -> bool:
	return vs.y >= 640.0 and vs.x >= vs.y * 1.3

## the title: layout B "Orrery" (docs/screens/title_mocks): the globe in its instrument ring, the wordmark and menu at the left, your campaign at the right.
## Portrait and short windows keep the old composition (everything inside the ring) with the same parts.
## the wordmark, the ornament and the tagline (both title stages): two lines at the left in the wide layout, one centred line otherwise
func _title_wordmark(v: VBoxContainer, wide: bool, short: bool, portrait: bool, u: float, colw: float, vs: Vector2) -> void:
	var wm: String = T.call("title")
	var wm_font: Font = K.titling(800)
	var wm_avail: float = colw * 1.25 if wide else minf(vs.x - 32.0, maxf(220.0, map.radius_px() * 1.56))
	wm = " ".join(Array(wm.split(" ", false)).map(func(x: String) -> String: return x.substr(0, 1).to_upper() + x.substr(1).to_lower()))
	var lines: PackedStringArray = wm.split(" ", false, 1) if wide else PackedStringArray([wm])
	var wm_max: int = int(74.0 * u) if wide else (30 if short else (54 if not portrait else 40))
	var wm_size: int = wm_max
	for ln in lines:
		while wm_size > 14 and wm_font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, wm_size).x > wm_avail: wm_size -= 1
	var wm_box := VBoxContainer.new(); wm_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ln in ["\n".join(lines)]:                                  # one label for both words, set tight
		var t := K.label(ln, wm_size, TBTokens.c("brass_lt"))
		t.add_theme_font_override("font", wm_font); t.add_theme_font_size_override("font_size", wm_size)           # the name of the game is set at its own size, off the type scale
		t.add_theme_constant_override("outline_size", 4); t.add_theme_color_override("font_outline_color", TBTokens.ca("table", 0.9))
		t.add_theme_constant_override("line_spacing", int(-34.0 * u) if wide else 0)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
		t.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if wide else Control.SIZE_SHRINK_CENTER
		TP_.cast(t); wm_box.add_child(t)
	wm_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if wide else Control.SIZE_SHRINK_CENTER
	v.add_child(wm_box)
	if not short:
		v.add_child(TP_.Flourish.new(wide))
		var tag := K.caps(T.call("tagline"), int(12.5 * u) if wide else 13, TBTokens.c("smoke")); tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER; tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tag.custom_minimum_size.x = 40; tag.add_theme_constant_override("outline_size", 3); tag.add_theme_color_override("font_outline_color", TBTokens.ca("table", 0.9)); v.add_child(tag)

func _title_row(emblem: String, b: TP_.RowBtn) -> TP_.RowBtn:
	b.emblem = emblem; return b

## the menu of either title: one big card (Continue, or New game when there is no save) and the quiet rows; returns them in order
func _title_rows(v: VBoxContainer, am: Dictionary, u: float, colw: float, side: int) -> Array:
	var has_save: bool = not am.is_empty()
	var items: Array = []
	var flash := func(cb: Callable) -> Callable:
		return func():
			if _sel != null: _sel.flash()
			cb.call()
	var unreadable: bool = not has_save and FileAccess.file_exists(TBSave.path_for("auto"))
	var card: Control
	if has_save:
		var yr: int = int(am.get("year", 0))
		var era_id: String = String(am.get("era", ""))
		var sub := "%s · %s %d%s" % [TBI18n.nation(String(am.get("nation", "")), String(am.get("era", ""))), T.call("turn"), int(am.get("turn", 0)), (" · " + TBI18n.year(yr)) if yr != 0 else ""]
		var flag_tex: Texture2D = null
		if am.has("code"): flag_tex = TBFlags.medal(String(am["code"]), era_id) if TBFlags.medal(String(am["code"]), era_id) != null else TBFlags.texture(String(am["code"]), int(am.get("color", 0x808080)), era_id)
		card = TP_.CardBtn.new(T.call("continue"), sub, flag_tex, "globe", u, flash.call(_title_continue))
	else:
		card = TP_.CardBtn.new(T.call("new_game"), T.call("title_new_sub"), null, "globe", u, flash.call(func(): _open_era_picker()))
	items.append(card)
	v.add_child(card)
	var cg := Control.new(); cg.custom_minimum_size = Vector2(0, 14.0 * u); v.add_child(cg)
	var saves := 0
	for sl in ["auto", "1", "2", "3", "4", "5"]:
		if not TBSave.meta(sl).is_empty(): saves += 1
	var rows: Array = []
	if has_save: rows.append(_title_row("nations", TP_.RowBtn.new(T.call("new_game"), u, flash.call(func(): _open_era_picker()))))
	elif unreadable: rows.append(_title_row("warning", TP_.RowBtn.new(T.call("continue"), u, Callable(), T.call("autosave_unreadable"))))
	var ld := _title_row("load", TP_.RowBtn.new(T.call("load"), u, flash.call(func(): _open_menu_hub("saves")), T.call("no_saves_yet") if saves == 0 else ""))
	if saves > 0: ld.tooltip_text = T.call("n_saves", {"n": saves})
	rows.append(ld)
	rows.append(_title_row("people", TP_.RowBtn.new(T.call("multiplayer"), u, flash.call(_multiplayer_entry), "", "" if TBRelease.multiplayer else T.call("coming_soon"))))
	for r in rows: items.append(r); v.add_child(r)
	for it in items:
		it.size_flags_horizontal = side
		(it as Control).custom_minimum_size.x = colw
	return items

## the one selection bracket over the menu, on the first entry that can be pressed
func _title_bracket(items: Array, u: float) -> void:
	_sel = TP_.SelFrame.new(u); _overlay.add_child(_sel)
	for it in items: it.chosen.connect(func(b: Control): _title_cur = b; _sel.go_to(Rect2(b.global_position, b.size)))
	_title_cur = null
	for it in items:
		if not (it as Button).disabled: _title_cur = it; break

## the title. A window lying on its side gets the living globe (show_front); an upright or very low one keeps everything inside the ring.
func show_menu() -> void:
	_leave_game()
	var vs: Vector2 = size if size.x > 2.0 else get_viewport_rect().size
	if _title_layout(vs): show_front(); return
	mode = "menu"; _front = false; map.visible = true; _spin = true; _spin_rate = 0.12; map.modulate.a = 1.0; _pick_flow = null; K.serif = true; TBTokens.legacy = false; TBFrame.rounded = false; TBFrame.bezel = true; theme = K.theme()
	TBFx.apply(cfg)
	map.outline_nation(-1)
	_title_backdrop()
	map.set_mode(0)                                           # the title is always the globe inside its ring, whatever view the game uses
	if not TBLenses.dark_land:
		TBLenses.dark_land = true
		if map.lenses != null: map.lenses.refresh_nations(); map.repaint_all()
	var portrait := vs.y > vs.x
	var short: bool = vs.y < 480.0 and not portrait
	_title_wide = false
	var u: float = clampf(minf(vs.y / 800.0, (vs.x - 40.0) / 300.0), 0.7, 1.4)
	map.grid_k = 1.0
	_fit_title_globe()
	hud.visible = false; panel.visible = false; _clear_overlay();
	var am := TBSave.meta("auto")
	var has_save: bool = not am.is_empty()
	var orr := TP_.Orrery.new()
	orr.map = map; orr.wide = false
	_overlay.add_child(orr)
	_bezel = orr
	# layout: [ scrolling column (wordmark + menu) ] over [ tools row ]; the column scrolls instead of covering anything
	var frame := VBoxContainer.new(); frame.set_anchors_preset(Control.PRESET_FULL_RECT); frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_constant_override("separation", 0)
	frame.offset_left = 12; frame.offset_right = -12; frame.offset_top = 6; frame.offset_bottom = -6
	_overlay.add_child(frame)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.follow_focus = true; sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(sc)
	var holder := CenterContainer.new(); holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc.resized.connect(_sync_title_holder.bind(sc, holder))      # centre vertically while it fits, scroll when it does not
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(holder)
	var colw: float = 270.0 * u
	var v := K.vbox(int(2 * u) if short else int(8 * u))
	holder.add_child(v); _title_col = v
	_title_wordmark(v, false, short, portrait, u, colw, vs)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, 14.0 * u); v.add_child(gap)
	var items: Array = _title_rows(v, am, u, colw, Control.SIZE_SHRINK_CENTER)
	_title_bracket(items, u)
	_title_sel_start.call_deferred()
	_title_intro.call_deferred()
	# tools row: Honours n/19, Settings, How to play, EN | RU | UZ (small text buttons, wraps in portrait)
	var tools := HFlowContainer.new(); tools.alignment = FlowContainer.ALIGNMENT_CENTER; tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tools.add_theme_constant_override("h_separation", 6); tools.add_theme_constant_override("v_separation", 0)
	tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(MP_.ToolChip.new("trophy", "%s %d/%d" % [T.call("honours"), TBHonours.count(cfg), TBHonours.LIST.size()], func(): _open_menu_hub("honours")))
	tools.add_child(MP_.ToolChip.new("gear", T.call("settings"), func(): _open_menu_hub("settings")))
	tools.add_child(MP_.ToolChip.new("book", T.call("tut_help"), func(): _open_menu_hub("howto")))
	var ls := MP_.lang_switch(String(cfg["lang"]), func(code: String): cfg["lang"] = code; _save_cfg(); TBI18n.load_lang(code); show_menu())
	tools.add_child(ls)
	frame.add_child(tools)
	var vtxt := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges().trim_prefix("v")
	var ver := K.label("v" + (vtxt if vtxt != "" else "dev"), 12, TBTokens.c("smoke"))
	ver.set_anchors_preset(Control.PRESET_TOP_RIGHT); ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -10; ver.offset_top = 6; ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ver.add_theme_constant_override("outline_size", 3); ver.add_theme_color_override("font_outline_color", TBTokens.ca("table", 0.9))
	_overlay.add_child(ver)
	if TBPanel.wants_focus() and _title_cur != null:         # keyboard / gamepad cold start: the first enabled entry has focus (Up / Down / Enter / Space)
		_title_cur.grab_focus.call_deferred()

# ================================================================================================================================ the title
var _front := false                               # the title with the living globe is up
var _morph: Tween
var ages: TBAges
var _age_id := ""                                 # the age that stands on the title's globe
var _age_want := ""                               # asked for, not built yet

## where the title's globe and its ring stand: large in the corner beside the menu, whole in the middle of the thirteen ages, alone for the nation pick
func _pose(kind: String) -> Dictionary:
	var vs: Vector2 = size if size.x > 2.0 else get_viewport_rect().size
	var base: float = minf(vs.x, vs.y) * 0.44
	match kind:
		"front":
			var c := Vector2(vs.x * 0.955, vs.y * 1.028); var r: float = minf(vs.y * 0.958, (c.x - vs.y * 0.5) / 1.2)
			return {"zoom": r / base, "off": c - vs * 0.5, "lat": 0.21, "ring": 1.115, "head": -2.3, "ends": 0.0, "rate": SPIN_STAGE1, "grid": 0.38, "open": 0.0}
		"ages":
			var u: float = vs.y / 720.0; var x0: float = 480.0 * u; var r2: float = minf(vs.y * 0.335, (vs.x - x0) * 0.5 / 1.42)
			return {"zoom": r2 / base, "off": Vector2((x0 + vs.x) * 0.5 - vs.x * 0.5, vs.y * 0.022), "lat": deg_to_rad(float(TBEraRing.VIEW[_age_id][1])), "lon": deg_to_rad(float(TBEraRing.VIEW[_age_id][0])), "ring": 1.16, "head": -PI * 0.5, "ends": 1.0, "rate": 0.0, "grid": 0.38, "open": 0.0}
	return {"zoom": 1.02, "off": Vector2(0.0, -vs.y * 0.035) if map.mode == 0 else Vector2.ZERO, "lat": map.lat0, "ring": 1.16, "head": -PI * 0.5, "ends": 0.0, "rate": 0.0, "grid": 1.0, "open": 1.0}

func _pose_now(orr: TP_.Orrery) -> Dictionary:
	return {"lon": map.lon0, "zoom": map.zoom, "off": map.centre_off, "lat": map.lat0, "ring": orr.ring_k, "head": orr.head, "ends": orr.ends, "rate": _spin_rate, "grid": map.grid_k, "open": orr.open}

func _pose_set(a: Dictionary, b: Dictionary, e: float, orr: TP_.Orrery) -> void:
	if map._fly.is_empty(): map.zoom = float(a["zoom"]) * pow(float(b["zoom"]) / float(a["zoom"]), e)                   # a flight to a country carries its own height
	map.centre_off = (a["off"] as Vector2).lerp(b["off"], e); map.grid_k = lerpf(a["grid"], b["grid"], e); _spin_rate = lerpf(a["rate"], b["rate"], e)
	if map._fly.is_empty():
		map.lat0 = lerpf(a["lat"], b["lat"], e)
		if b.has("lon"): map.lon0 = wrapf(float(a["lon"]) + wrapf(float(b["lon"]) - float(a["lon"]), -PI, PI) * e, -PI, PI)
	if is_instance_valid(orr):
		orr.ring_k = lerpf(a["ring"], b["ring"], e); orr.head = lerpf(a["head"], b["head"], e); orr.ends = lerpf(a["ends"], b["ends"], e); orr.open = lerpf(a["open"], b["open"], e); orr.queue_redraw()
	map._push_view()

## ONE globe, ONE ring: they travel from where they stand to another place of the title on a single curve; nothing is swapped or blended
func _pose_go(kind: String, secs: float, done: Callable = Callable()) -> void:
	var orr: TP_.Orrery = _bezel as TP_.Orrery
	var b := _pose(kind)
	if _morph != null: _morph.kill(); _morph = null
	if not TBFx.on(TBFx.LIGHT) or orr == null or not is_instance_valid(orr) or secs <= 0.0:
		_pose_set(b, b, 1.0, orr)
		if done.is_valid(): done.call()
		return
	var a := _pose_now(orr)
	_morph = create_tween()
	var ring: WeakRef = weakref(orr)                                                   # the ring may be cleared away on the road; the globe still goes to its place
	_morph.tween_method(func(t: float): _pose_set(a, b, TBFx.smooth(t), ring.get_ref()), 0.0, 1.0, secs)
	_morph.tween_callback(func():
		_morph = null
		if done.is_valid(): done.call())

## the way in: the globe fades up and spins fast, then slows to its quiet turn (nothing when effects are off)
func _front_intro() -> void:
	if not TBFx.on(TBFx.LIGHT) or not is_inside_tree() or _no_intro: return
	_spin_rate = SPIN_STAGE1 + 1.1
	var tw := create_tween().set_parallel(true)
	if not TBAges.booted:
		map.modulate.a = 0.0; tw.tween_property(map, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_spin_rate", SPIN_STAGE1, 2.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## The title: the whole menu at the left, and the world itself at the right, large in the corner inside its ring, living through the thirteen ages one after another with the borders,
## names and arms of each. New game draws the globe back into the middle of the ring (TBEraRing), where every age and every country can be taken.
func show_front(reuse: TP_.Orrery = null) -> void:
	var vs: Vector2 = size if size.x > 2.0 else get_viewport_rect().size
	if not _title_layout(vs): show_menu(); return
	_leave_game()
	if _morph != null and reuse == null: _morph.kill(); _morph = null
	mode = "menu"; _front = true; _title_wide = true; _spin = true; _spin_rate = SPIN_STAGE1; _pick_flow = null; K.serif = true; TBTokens.legacy = false; TBFrame.rounded = false; TBFrame.bezel = true; theme = K.theme()
	TBFx.apply(cfg)
	map.outline_nation(-1); map.clear_highlight(); map.visible = true; map.modulate.a = 1.0
	if not TBLenses.dark_land:
		TBLenses.dark_land = true
		if map.lenses != null: map.lenses.refresh_nations(); map.repaint_all()
	hud.visible = false; panel.visible = false; _clear_overlay()
	var u: float = vs.y / 720.0
	_title_backdrop()
	map.set_mode(0); map._fly = {}; map.calm = true
	var am := TBSave.meta("auto")
	var orr: TP_.Orrery = reuse if reuse != null else TP_.Orrery.new()               # coming back from the ages the ring and the globe are the ones that stood there
	orr.map = map; orr.wide = true; orr.era_a = 1.0; orr.interactive = false; orr.mouse_filter = Control.MOUSE_FILTER_IGNORE; orr.dim = 1.0
	if orr.eras.is_empty():
		for id in TBAges.order(): orr.eras.append([id, TBI18n.year(int(TBNewGame.ERA_YEAR[id]), true), T.call("era_" + id), int(TBNewGame.ERA_YEAR[id])])
	_overlay.add_child(orr)
	_bezel = orr
	_age_begin(am); map.names_from = 99.0
	orr.set_era(_age_id, false); orr.note = _age_note()
	var tag := TBEraRing.LandTag.new(); _overlay.add_child(tag); _land_tag = weakref(tag)
	if not map.calm_hovered.is_connected(_title_land): map.calm_hovered.connect(_title_land)
	if reuse == null:
		var ps := _pose("front"); _pose_set(ps, ps, 1.0, orr)
		_front_intro()
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.follow_focus = true; sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(sc)
	var colw: float = 270.0 * u; var left: float = 52.0 * u
	var pad := MarginContainer.new(); pad.mouse_filter = Control.MOUSE_FILTER_IGNORE; sc.add_child(pad)                                     # room for the bracket and the frame of the card, which stand a little outside it
	for m in ["margin_left", "margin_right", "margin_bottom"]: pad.add_theme_constant_override(m, int(12.0 * u))
	pad.add_theme_constant_override("margin_top", int((50.0 if K.text_scale < 1.5 else 18.0) * u))
	var v := K.vbox(int(8 * u)); v.custom_minimum_size.x = colw; v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pad.add_child(v); _title_col = v
	_title_wordmark(v, true, false, false, u, colw, vs)
	var gap := Control.new(); gap.custom_minimum_size = Vector2(0, (20.0 if K.text_scale < 1.5 else 8.0) * u); v.add_child(gap)
	var items: Array = _title_rows(v, am, u, colw, Control.SIZE_SHRINK_BEGIN)
	var deed := TBHall.today(cfg)
	if not deed.is_empty() and K.text_scale < 1.4:
		var dg := Control.new(); dg.custom_minimum_size = Vector2(0, 8.0 * u); v.add_child(dg)
		v.add_child(TBHall.invite(deed, colw, u, func(): _open_menu_hub("honours")))
	_title_bracket(items, u)
	_title_sel_start.call_deferred()
	_title_intro.call_deferred()
	# the tools along the foot of the screen: Honours, Settings, How to play, the language
	var tools := HFlowContainer.new(); tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tools.add_theme_constant_override("h_separation", int(4.0 * u)); tools.add_theme_constant_override("v_separation", 0)
	tools.add_child(MP_.ToolChip.new("trophy", "%s %d/%d" % [T.call("honours"), TBHonours.count(cfg), TBHonours.LIST.size()], func(): _open_menu_hub("honours")))
	tools.add_child(MP_.ToolChip.new("gear", T.call("settings"), func(): _open_menu_hub("settings")))
	tools.add_child(MP_.ToolChip.new("book", T.call("tut_help"), func(): _open_menu_hub("howto")))
	var ls := MP_.lang_switch(String(cfg["lang"]), func(code: String): cfg["lang"] = code; _save_cfg(); TBI18n.load_lang(code); show_front()); ls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tools.add_child(ls)
	_overlay.add_child(tools)
	var pf := _pose("front"); var ring_x: float = vs.x * 0.5 + (pf["off"] as Vector2).x - float(pf["zoom"]) * minf(vs.x, vs.y) * 0.44 * float(pf["ring"])           # the tools stay clear of the ring
	var fit := func():
		if not is_instance_valid(tools) or not is_instance_valid(sc): return
		var tw: float = 0.0
		for c in tools.get_children(): tw += (c as Control).get_combined_minimum_size().x + 4.0 * u
		tools.size = Vector2(minf(tw + 4.0, ring_x - left - 6.0 * u), 0.0); tools.size.y = tools.get_combined_minimum_size().y
		tools.position = Vector2(left - 6.0 * u, vs.y - 14.0 * u - tools.size.y)
		sc.position = Vector2(left - 12.0 * u, 0.0); sc.size = Vector2(colw + 34.0 * u, tools.position.y - 2.0 * u)
	fit.call(); _refit.call_deferred(fit, sc)
	var vtxt := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges().trim_prefix("v")
	var ver := K.label("v" + (vtxt if vtxt != "" else "dev"), 12, TBTokens.c("smoke"))
	ver.set_anchors_preset(Control.PRESET_TOP_RIGHT); ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -10; ver.offset_top = 6; ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(ver)
	if TBPanel.wants_focus() and _title_cur != null: _title_cur.grab_focus.call_deferred()

# ---------------------------------------------------------------- the ages on the globe
## the age the title opens with: the one of your campaign, the one last chosen, or for a first visit the oldest
func _age_begin(am: Dictionary) -> void:
	ages.set_opts(String(cfg["difficulty"]), int(cfg.get("aggression", 1)))
	if _age_id != TBAges.HOME or g == null or g.era_id != _age_id or g.human_id != 0 or g.turn > 1:            # back from a game or another age: that map stands until today's world has been made, which then comes over it
		_age_id = TBAges.HOME
		if g == null or g.human_id != 0 or g.era_id != _age_id or g.turn > 1: _age_want = _age_id; ages.ask(_age_id, true)
	map.flags.shown = g != null and g.human_id == 0; map.flags.most = 46; map.flags.room = 1.35
	if g != null and g.human_id == 0: TBFlags.cur_era = g.era_id
	ages.ask(TBAges.next_of(_age_id, -1))

## lays a column out once more when its words have their size, unless the title has gone by then
func _refit(fit: Callable, col: Control) -> void:
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(col) or col.is_queued_for_deletion(): return
		fit.call()

## the country under the pointer on the title's globe is named and outlined
var _land_tag: WeakRef
func _title_land(p: int) -> void:
	var tag: Variant = _land_tag.get_ref() if _land_tag != null else null
	if tag == null: return
	var ok: bool = _front and p >= 0 and g != null and g.human_id == 0 and not map.labels.hold and _morph == null and g.owner[p] != g.rebel and not TBPanel.any_open(_overlay)
	tag.name_land(map, g.owner[p] if ok else 0); _land_held = 0.0
## the globe waits while one of its countries is named; after a tap it goes on by itself
var _land_held := 0.0
func _land_named(delta: float) -> bool:
	var tag: Variant = _land_tag.get_ref() if _land_tag != null else null
	if tag == null or not (tag as Control).visible: return false
	_land_held += delta
	if _land_held > 6.0 or not _front or _morph != null: tag.name_land(map, 0); return false
	return true

## how many countries share the world of this age: under its name on the title
func _age_note() -> String: return T.call("n_nations", {"n": map.flags.nations().size()}) if map.flags != null and g != null and g.human_id == 0 else ""

func _age_built(id: String) -> void:
	if mode == "menu" and id == _age_want: _age_show(id)

## another age comes over the globe; `at` is where it starts from (lon, lat)
func _age_show(id: String, at: Vector2 = Vector2.INF, secs: float = -1.0) -> void:
	var ng := ages.peek(id)
	if ng == null: _age_want = id; ages.ask(id, true); return
	_age_want = ""; _age_id = id
	if ng == g: return
	g = ng; TBFlags.cur_era = id
	if at == Vector2.INF: at = Vector2(rad_to_deg(map.lon0) - 30.0, 46.0)
	var turn: float = (secs if secs >= 0.0 else (2.4 if TBFx.on(TBFx.FULL) else 1.4)) if TBFx.on(TBFx.LIGHT) and K.motion_ok() else 0.0
	map.labels.visible = true; map.flags.shown = true
	map.turn_age(g, at.x, at.y, turn)
	if is_instance_valid(_bezel) and _bezel is TP_.Orrery:
		var orr: TP_.Orrery = _bezel; orr.set_era(id, turn > 0.0, turn * 0.8); orr.note = _age_note()

## the way into a title stage: the wordmark, the ornament, the tagline and every row come up one after another (0.45 s each, 70 ms apart); nothing when effects are off
func _title_intro() -> void:
	if _no_intro or not TBFx.on(TBFx.LIGHT) or _title_col == null or not is_instance_valid(_title_col): return
	var i := 0; var there := TBAges.booted; TBAges.booted = false                   # the loading screen has the wordmark standing already
	for c in _title_col.get_children():
		if there and i == 0: i += 1; continue
		if not (c is Control) or (c as Control).custom_minimum_size.y < 4.0 and not (c is Button): i += 1; continue
		TBFx.tween(c, {"modulate:a": 1.0}, 0.45, TBFx.LIGHT, {"modulate:a": 0.0}, 0.08 + 0.07 * float(i))
		i += 1

## the title runs at full frame rate while it moves (the project sleeps between frames to save the battery: a title that only redraws when asked would stand still)
func _title_power() -> void:
	var moving: bool = mode == "menu" and ((K.motion_ok() and _spin) or _morph != null or _dive != null)
	if OS.low_processor_usage_mode == moving: OS.low_processor_usage_mode = not moving

func _sel_restart() -> void: _title_sel_start.call_deferred()

## the bracket takes its place once the menu has been laid out (no glide on the first placement)
func _title_sel_start() -> void:
	await get_tree().process_frame
	if mode == "menu" and _title_cur != null and is_instance_valid(_title_cur) and is_instance_valid(_sel):
		_sel.go_to(Rect2(_title_cur.global_position, _title_cur.size))

## Continue: the autosave opens. With effects on the title dissolves, its ring opens and the globe dives to your capital before the game takes over (any key or click skips);
## with Effects Off it is a plain load.
var _dive: Tween
var _dive_ng: TBGame
var _dive_thread: Thread
var _dive_block: Control

## One continuous move: the menu dissolves while the camera already turns; the ring opens; near the end the game is built underneath a still of the globe, which keeps zooming
## with the camera while it dissolves and the interface fades in. The save is read on a thread meanwhile. The end framing is the game's own (capital at 2.2, or the matching globe zoom).
func _title_continue() -> void:
	var am := TBSave.meta("auto")
	if not TBFx.on(TBFx.LIGHT) or mode != "menu" or _dive != null or not am.has("cap"): _load_slot("auto"); return
	var cap: int = int(am["cap"])
	if cap < 0 or cap >= world.P: _load_slot("auto"); return
	_spin = false
	_dive_thread = Thread.new(); _dive_thread.start(func() -> TBGame: return TBSave.load_game(world, "auto"))
	_dive_block = Control.new(); _dive_block.set_anchors_preset(Control.PRESET_FULL_RECT); _dive_block.mouse_filter = Control.MOUSE_FILTER_STOP; _dive_block.focus_mode = Control.FOCUS_ALL
	_dive_block.gui_input.connect(func(e: InputEvent): if (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed): _dive_skip())
	_overlay.add_child(_dive_block); _dive_block.grab_focus()
	var full: bool = TBFx.on(TBFx.FULL)
	var lon_t: float = deg_to_rad(world.vlon[cap]); var lat_t: float = clampf(deg_to_rad(world.vlat[cap]), -1.45, 1.45)
	var lon_0: float = map.lon0; var lat_0: float = map.lat0; var z_0: float = map.zoom; var gk_0: float = map.grid_k; var off_0: Vector2 = map.centre_off
	ages.rest(); map.flags.shown = false                                    # nothing else may be built while the save is read
	# the globe zoom whose scale at the capital equals the flat game's (Mercator stretches by 1/cos(lat))
	var flat_z := 2.2
	var z_end: float = 2.2
	if cfg["view"] != "globe":
		z_end = (map.size.x / TAU * flat_z / maxf(cos(lat_t), 0.3)) / (0.44 * minf(map.size.x, map.size.y))
	map.calm = false                                       # the dive closes in on the capital: the province lines show as it gets near (the click block above keeps every pointer off the map)
	var fade_nodes: Array = []
	for c in _overlay.get_children():
		if c != _bezel and c != _dive_block: fade_nodes.append(c)
	var T_SWAP: float = 0.72 if full else 0.55            # fraction of the move at which the game takes over underneath the still
	var st := {"swapped": false, "still": null, "z_s": 1.0, "full": full}
	var zoom_at := func(t: float) -> float:
		var e: float = TBFx.smooth((t - 0.04) / 0.96)
		return z_0 * pow(z_end / z_0, e)
	var secs: float = 1.9 if full else 0.8
	_dive = TBFx.run(self, secs, func(t: float):
		var a: float = 1.0 - TBFx.smooth(t / (0.26 if full else 0.6))
		for n in fade_nodes: if is_instance_valid(n): (n as CanvasItem).modulate.a = a
		if is_instance_valid(_bezel):
			(_bezel as TP_.Orrery).open = TBFx.smooth((t - 0.04) / (0.5 if full else 0.7)); _bezel.queue_redraw()
		var z: float = zoom_at.call(t) if full else 1.0
		if not st["swapped"]:
			if full:
				var e: float = TBFx.smooth((t - 0.04) / 0.96)
				map.lon0 = lon_0 + wrapf(lon_t - lon_0, -PI, PI) * e
				map.lat0 = lerpf(lat_0, lat_t, e)
				map.zoom = z; map.centre_off = off_0 * (1.0 - TBFx.smooth(t / 0.62))
				map.grid_k = lerpf(gk_0, 1.0, e)
				map._push_view()
			if t >= T_SWAP: st["z_s"] = z; _dive_swap(st)
		else:
			var still: TextureRect = st["still"]
			var k: float = z / float(st["z_s"])
			if is_instance_valid(still):
				still.pivot_offset = still.size * 0.5; still.scale = Vector2(k, k)
				still.modulate.a = 1.0 - TBFx.smooth((t - T_SWAP) / (1.0 - T_SWAP))
			if full:
				if cfg["view"] == "globe": map.zoom = z; map._push_view()
				else: map.jump_to(world.vlon[cap], world.vlat[cap], flat_z * z / z_end)
			if hud != null: hud.modulate.a = TBFx.smooth((t - T_SWAP - 0.08) / (1.0 - T_SWAP - 0.08)),
		_dive_end.bind(st), TBFx.LIGHT)

func _dive_skip() -> void:
	if _dive == null: return
	_dive.kill(); _dive = null
	_dive_end({"swapped": false})

## the game is built under a still of the title's last frame
func _dive_swap(st: Dictionary) -> void:
	st["swapped"] = true
	var ng: TBGame = _dive_thread.wait_to_finish() if _dive_thread != null else null
	_dive_thread = null
	if ng == null: ng = TBSave.load_game(world, "auto")
	if ng == null: return
	_dive_ng = ng
	var img := get_viewport().get_texture().get_image()
	var tr := TextureRect.new(); tr.texture = ImageTexture.create_from_image(img); tr.set_anchors_preset(Control.PRESET_FULL_RECT); tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_SCALE; tr.z_index = 50
	var cam := Vector3(map.lon0, map.lat0, map.zoom)
	_enter_loaded(ng, false)
	if st.get("full", false):
		if cfg["view"] == "globe": map.lon0 = cam.x; map.lat0 = cam.y; map.zoom = cam.z; map._push_view()
	else: _fly_to_capital(ng)
	add_child(tr); st["still"] = tr
	if hud != null: hud.modulate.a = 0.0

## the move is over (or skipped): make sure the game is up, the camera final and nothing is left over
func _dive_end(st: Dictionary) -> void:
	_dive = null
	if _dive_ng == null:
		var ng: TBGame = _dive_thread.wait_to_finish() if _dive_thread != null else null
		_dive_thread = null
		if ng == null: ng = TBSave.load_game(world, "auto")
		if ng == null: return
		_enter_loaded(ng, true)
	else:
		_fly_to_capital(_dive_ng)
	_dive_ng = null
	for c in get_children():
		if c is TextureRect and c.z_index == 50: c.queue_free()
	if hud != null: hud.modulate.a = 1.0
	if map.grid_k != 1.0: map.grid_k = 1.0; map._push_view()

func _fly_to_capital(ng: TBGame) -> void:
	var cap: int = ng.capital_of[ng.human_id]
	if cap >= 0: map.fly_to(world.vlon[cap], world.vlat[cap], 2.2)

func _sync_title_holder(sc: Control, holder: Control) -> void:
	if is_instance_valid(holder) and is_instance_valid(sc): holder.custom_minimum_size = Vector2(0, sc.size.y)

## a panel over the title: the globe stops, the ring dims; both come back when the last panel closes
func _title_panel_opened(h: TBPanel.Handle) -> void:
	if mode != "menu" or h == null: return
	_spin = false
	if is_instance_valid(_bezel): _bezel.dim = 0.35; _bezel.queue_redraw()
	h.root.tree_exited.connect(func(): _title_restore.call_deferred())

func _title_backdrop(id: String = "title") -> void:
	var pic := TBScenes.backdrop(id)
	map.set_backdrop(pic, 1.0, float(pic.get_meta("y", 0.5)) if pic != null else 0.5)

func _title_restore() -> void:
	if mode != "menu" or TBPanel.any_open(_overlay): return
	_spin = true; _title_backdrop()
	if is_instance_valid(_bezel): _bezel.dim = 1.0

# ================================================================================================================================
# UI ENTRY POINTS (modals): the HUD dock, ribbon chips and shortcuts call these. Everything below this marker up to the
# "end of UI entry points" marker belongs to the modal system; keep HUD wiring to one-line calls.
# ================================================================================================================================
var _nations_filter := ""                  # what the Nations window was last opened to show ("war" from the Wars chip)
func _open_nations(select: int = -1, filter: String = "", tab: String = "") -> void:
	if g == null: return
	_nations_filter = filter
	var o := {"on_cmd": _on_command, "on_goto": _goto_nation, "on_fly": _fly_to_nation, "on_hover": _hover_nation}
	if select > 0: o["select"] = select
	if filter != "": o["filter"] = filter
	if tab != "": o["tab"] = tab
	TBModals.nations_screen(_overlay, g, o)

func _open_nation(n: int) -> void:
	_open_nations(n)
	_fly_to_nation(n)

## the brass border that stays (the selected district's owner, the country a name was pressed for) and the one that shows only while a list row is under the pointer
var _pinned_outline := -1
func _pin_outline(n: int) -> void:
	_pinned_outline = n
	map.outline_nation(n)

## a window's list lights a province on the map while one of its rows is hovered
func _light_province(p: int) -> void:
	if g != null and mode == "game" and map != null: map.light_province(p)

func _hover_nation(n: int) -> void:
	if g == null or mode != "game" or map == null: return
	map.outline_nation(n if n > 0 else _pinned_outline)

## a country's name was pressed (a list, a card, a notice): the map turns to it and lights its border, without picking a district
func _fly_to_nation(n: int) -> void:
	if g == null or n <= 0 or n >= g.N1 or mode != "game": return
	var cp: int = g.capital_of[n]
	if cp < 0: return
	_pin_outline(n)
	map.fly_to(world.vlon[cp], world.vlat[cp])

func _open_council(tab: String = "") -> void:
	if tab == "goals": _open_goals()
	elif g != null: TBModals.council(_overlay, g, _goto_province, tab, _open_screen)

func _open_goals(tab: String = "now", deed: String = "") -> void:
	if g != null and g.human_id > 0: TBGoals.open(_overlay, g, {"tab": tab, "deed": deed, "cfg": cfg, "screen": _open_screen, "wonder": _open_wonder, "cmd": func(c: Dictionary): _on_command(c)})

## the council's buttons open the other screens by name
func _open_screen(k: String) -> void:
	match k:
		"nations": _open_nations()
		"budget": _open_budget()
		"decrees": _open_decisions()
		"realm": _open_realm_page()

## the page of a wonder; "Show on the map" closes what is open and brings it close
func _open_wonder(i: int) -> void:
	if g == null or i < 0 or i >= TBWonders.count(): return
	TBWonderView.open(_overlay, g, i, func():
		_clear_overlay()
		if map.lenses != null and not TBMapWonders.SHOWS.has(map.lenses.mode): map.set_lens("political"); hud.set_lens_legend("political")
		map.fly_to(float(TBWonders.LIST[i][1]), float(TBWonders.LIST[i][2]), 11.0 if map.mode == 0 else 19.0))

func _open_dossier(p: int) -> void:
	if g != null: TBDossier.open(_overlay, g, p, func(c: Dictionary): _on_command(c, false))

## the crest: your own country's page (standing, treasury, court, treaties)
func _open_realm_page() -> void:
	if g != null: TBRealmScreen.open(_overlay, g, {"on_nation": _open_nation, "on_command": func(c: Dictionary): _on_command(c, false), "on_light": _light_provinces, "on_frame": _frame_realm_provinces})

func _open_budget() -> void:
	if g != null: TBModals.budget(_overlay, g, func(): hud.refresh())

func _open_decisions() -> void:
	if g != null: TBModals.decisions(_overlay, g, _on_command)

func _open_annals() -> void:
	TBAudio.cue("page")
	if g != null: TBModals.chronicle(_overlay, g, _goto_province, hud.feed_lines(8))

## the campaign replay: the interface steps aside, the map shows a copy of the game with the borders of the turn in view, and everything comes back when it closes.
## It counts as an open modal (End Turn, shortcuts and the province card stay out of reach) but lets the pointer through to the map.
func open_replay(on_close: Callable = Callable()) -> void:
	if g == null or mode != "game" or _busy or mp.in_game or not TBReplay.available(g): return
	var rp := TBReplay.new(g, map)
	if not rp.ok(): rp.free(); return
	_select(-1); _dismiss_map_info()
	var cam := [map.lon0, map.lat0, map.zoom]; var lens: String = map.lenses.mode
	mode = "replay"; hud.visible = false; panel.visible = false
	var h := TBPanel.Handle.new()
	h.kind = TBPanel.Kind.DIALOG; h.form = "replay"; h.modal = true; h.root = rp
	var keep: Callable = map.keepout_fn
	map.keepout_fn = func() -> Array: return [rp._plate.get_global_rect()] if is_instance_valid(rp) and rp._plate != null else []      # the names only have to clear the player's plate now
	rp.set_meta("tb_handle", h); rp.set_meta("tb_modal", true); rp.z_index = TBTokens.Z_MODAL
	var back := func() -> void:
		h.close()
		if mode != "replay": return
		mode = "game"; hud.visible = true
		map.labels.quiet = false; map.keepout_fn = keep
		var idx: PackedInt32Array = map.lenses._dk_idx.duplicate()
		map.setup(g); map.lenses._dk_idx = idx
		map.set_lens(lens)
		map.jump_to(rad_to_deg(cam[0]), rad_to_deg(cam[1]), cam[2])
		hud.refresh()
		if on_close.is_valid(): on_close.call()
	h.on_dismiss = back; rp.closed_by_player.connect(back)
	_overlay.add_child(rp)
	TBAudio.cue("page")

## Saves / Settings / How to play / Honours in one panel; tab = "saves" | "settings" | "howto" | "honours"
## the note sits under the menu column; when the column (Continue card + four rows) reaches it, the note moves to the free corner at the right, under the campaign card
## the title's Multiplayer row: the lobby when online play is on, else a plain note that it is coming
func _multiplayer_entry() -> void:
	if TBRelease.multiplayer: mp.open_menu(); return
	var h := TBPanel.open(_overlay, TBPanel.Kind.DIALOG, T.call("mp_soon_title"), "nations", {"eyebrow": T.call("mp_soon_eyebrow")})
	h.lead(T.call("mp_soon_lead"))
	h.fact("check", T.call("mp_soon_ready_h"), T.call("mp_soon_ready"))
	h.fact("clock", T.call("mp_soon_next_h"), T.call("mp_soon_next"))
	var play := K.button(T.call("mp_soon_play"), func(): h.close(); _open_era_picker(), true)
	var close := K.button(T.call("close"), func(): h.close())
	h.actions(close, play)
	h.focus_target = play

func _open_menu_hub(tab: String = "") -> void:
	var ctx := {"cfg": cfg, "in_game": mode == "game", "g": g if mode == "game" else null, "on_change": _on_setting_changed, "on_save": _save_slot, "on_load": _load_slot,
		"on_menu": show_menu, "on_diag": _copy_diagnostics, "on_tutorial": func(): TBModals.tutorial(_overlay, func(): pass), "on_open": _title_panel_opened, "world": world, "on_deed": _play_deed}
	if tab != "": ctx["tab"] = tab
	TBModals.menu_hub(_overlay, ctx)


var _game_menu: TBGameMenu
## the gear: the demo's popover (resume / save / load / settings / main menu / interface size); the full screens open from it
func _open_game_menu() -> void:
	if is_instance_valid(_game_menu):
		_game_menu.queue_free(); _game_menu = null; return
	var ver := str(ProjectSettings.get_setting("application/config/version", "")).strip_edges().trim_prefix("v")
	var vs := get_viewport_rect().size
	_game_menu = TBGameMenu.new()
	_overlay.add_child(_game_menu)
	_game_menu.setup(String(cfg.get("ui", "normal")), "build %s · %s %d×%d" % [ver if ver != "" else "10", "phone" if K.is_phone(self) else "desktop", int(vs.x), int(vs.y)])
	_game_menu.picked.connect(_on_game_menu_pick)
	_game_menu.size_picked.connect(func(k: String):
		cfg["ui"] = k; _save_cfg(); _on_setting_changed("ui")
		if is_instance_valid(_game_menu): _game_menu.queue_free(); _game_menu = null
		_open_game_menu.call_deferred())

func _on_game_menu_pick(id: String) -> void:
	if is_instance_valid(_game_menu): _game_menu.queue_free()
	_game_menu = null
	if id == "undo": _undo_last(); return
	if id == "save" or id == "load": _open_menu_hub("saves")
	elif id == "settings": _open_menu_hub("settings")
	elif id == "main": show_menu()

## kit setting (off | risky | all) -> HUD / card wording (never | smart | always)
func _confirm_mode() -> String:
	return {"off": "never", "risky": "smart", "all": "always"}.get(K.confirm, "smart")

## apply the accessibility settings to the kit (text size, fonts, contrast, motion, targets) and refresh the theme
func _apply_a11y() -> void:
	TBFx.apply(cfg)
	theme = K.apply_settings(cfg)         # sets K.text_scale / reduce_motion / touch / hc / cvd / tts / confirm, rebuilds the theme, emits K.settings_changed
	TBAudio.apply_volumes(cfg)
	if hud != null:
		hud.set_text_scale(K.text_scale)
		hud.tips_on = bool(cfg.get("tips", true))
		hud.confirm_mode = _confirm_mode()
	TBNavPad.setting = String(cfg.get("navpad", "auto"))
	if map != null: map.apply_a11y(cfg)                     # colour-vision palette + high-contrast map

func _on_setting_changed(key: String) -> void:
	_save_cfg()
	match key:
		"lang":
			TBI18n.load_lang(cfg["lang"]); _rebuild_screens()
		"quality", "view", "theme", "map_look", "ui":
			_apply_quality(); _update_ui_scale()
			if mode == "menu": _fit_title_globe()                      # the title is always the globe in its ring: the view setting only counts in a game
			else: map.set_mode(0 if cfg["view"] == "globe" else 1)
		"sound": sfx.enabled = cfg.get("sound", true); music.enabled = cfg.get("sound", true); _apply_a11y()
		"vol_master", "vol_music", "vol_sfx", "vol_ui": TBAudio.apply_volumes(cfg)
		"fx": TBFx.apply(cfg)
		"alert_mute": TBAlertPrefs.sync(cfg); if mode == "game": hud.refresh()
		"text_scale", "readable", "touch_large", "hc", "contrast", "reduce_motion", "cvd", "icons", "tts", "confirm", "mirror", "vis_alerts", "navpad", "tips", "turn_check":
			_apply_a11y(); _rebuild_screens()
		"reset_access":
			sfx.enabled = cfg.get("sound", true); music.enabled = cfg.get("sound", true); _apply_a11y(); _rebuild_screens()

## re-create the already-built screens after a language / text / contrast change (the open hub rebuilds itself)
func _rebuild_screens() -> void:
	if mode == "game":
		hud.build(); hud.refresh()
		if selected >= 0: panel.rebuild()
	elif mode == "menu":
		var keep := TBPanel.top(_overlay)
		if keep == null: show_menu()
		else:
			# title behind an open panel: rebuild the title parts only, keep the panel
			var panels: Array = []
			for c in _overlay.get_children():
				if c.has_meta("tb_handle"): panels.append(c)
			for c in panels: _overlay.remove_child(c)
			show_menu()
			for c in panels: _overlay.add_child(c)
			_spin = false
			if is_instance_valid(_bezel): _bezel.dim = 0.35

# ---------------------------------------------------------------- end of UI entry points

## everything needed to judge performance on a device, copied to the clipboard (and saved to user://diagnostics.txt)
func _copy_diagnostics() -> void:
	var lines := PackedStringArray()
	lines.append("Terra Bellum diagnostics")
	lines.append("os=%s %s model=%s" % [OS.get_name(), OS.get_version(), OS.get_model_name()])
	lines.append("cpu=%s x%d  ram_static=%d MB" % [OS.get_processor_name(), OS.get_processor_count(), OS.get_static_memory_usage() / 1048576])
	lines.append("gpu=%s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	lines.append("screen=%s window=%s scale=%.2f touch=%s" % [DisplayServer.screen_get_size(), DisplayServer.window_get_size(), DisplayServer.screen_get_scale(), DisplayServer.is_touchscreen_available()])
	lines.append("fps=%d frame_ms=%.1f quality=%s tier=%d render_scale=%.2f map_scale=%.2f map_buffer=%s last_turn_ms=%d" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, cfg.get("quality", "auto"), map.quality, map.render_scale, map._rs(), str(map._vp.size), _turn_ms])
	if g != null:
		lines.append("game: era=%s turn=%d seed=%d provinces=%d nations_alive=%d" % [g.era_id, g.turn, g.seed_value, g.P, _alive_count()])
	lines.append("lang=%s view=%s theme=%s ui=%s fx=%s reduce_motion=%s" % [cfg.get("lang", ""), cfg.get("view", ""), cfg.get("theme", ""), cfg.get("ui", ""), cfg.get("fx", ""), cfg.get("reduce_motion", false)])
	_store_diagnostics(lines)
	if mode == "game" and map != null and map.is_visible_in_tree(): _diag_bench(lines)       # a few seconds later the same text is copied again with the measurements

func _store_diagnostics(lines: PackedStringArray) -> void:
	var text := "\n".join(lines)
	DisplayServer.clipboard_set(text)
	var f := FileAccess.open("user://diagnostics.txt", FileAccess.WRITE)
	if f != null: f.store_string(text); f.close()

## what this machine does with the map: the time of a frame that redraws nothing new, of one that redraws the whole map, and of one that redraws a hover-sized part of it
func _diag_bench(lines: PackedStringArray) -> void:
	lines.append("bench: measuring (about 3 seconds, the map flickers once)")
	_store_diagnostics(lines)
	lines.remove_at(lines.size() - 1)
	await get_tree().process_frame
	var base: Array = []; var full: Array = []; var part: Array = []
	for round_i in 3:
		for kind in 3:
			for i in 8:
				if kind == 1:
					map._rend_sig = []; map._push_view()
				elif kind == 2:
					map._pend_full = false
					map._partial_redraw(Rect2(map.size * 0.4, map.size * 0.2))
				else:
					queue_redraw()
				var t0 := Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				RenderingServer.force_sync()
				var ms := float(Time.get_ticks_usec() - t0) / 1000.0
				if i >= 2: [base, full, part][kind].append(ms)
	for a in [base, full, part]: (a as Array).sort()
	lines.append("bench (ms, median of %d): frame with no map change %.1f | whole map redrawn %.1f | a hover-sized part redrawn %.1f | map redraws so far: %d whole, %d partial" % [base.size(), base[base.size() / 2], full[full.size() / 2], part[part.size() / 2], map.full_redraws, map.partial_redraws])
	map._rend_sig = []; map._push_view()
	_store_diagnostics(lines)

func _alive_count() -> int:
	var c := 0
	for n in range(1, g.N1):
		if g.alive[n] != 0 and n != g.rebel: c += 1
	return c

func _open_era_picker() -> void:
	var vs: Vector2 = size if size.x > 2.0 else get_viewport_rect().size
	var ring: bool = _title_layout(vs) and String(cfg.get("era_ui", "ring")) == "ring" and K.text_scale < 1.5            # the title's ring is the era picker
	var era := String(cfg.get("era", "modern"))
	if mode == "pick" and ring and map.mode == 0:                         # back from the nation pick: the ring closes round the globe that stands there
		era = g.era_id; ages.put(era, g); map.flags.chosen = 0
		var back := TP_.Orrery.new(); back.ring_k = 1.16; back.head = -PI * 0.5; back.ends = 1.0; back.open = 1.0
		show_front(back)
	elif mode != "menu": show_menu()
	elif _front and ring: era = _age_id                                   # the ring opens at the age that stands on the globe
	var on_next := func(id: String, diff: String, players: int, code: String = ""):
		cfg["era"] = id; cfg["players"] = players; _hot_n = players if players > 1 else 0; _hot_list = PackedInt32Array()
		_begin_pick(id, diff, code)
	if ring and _title_wide and _bezel is TP_.Orrery:
		var hide: Array = []
		for c in _overlay.get_children():
			if c != _bezel and not c.is_queued_for_deletion(): hide.append(c)
		_spin = false; _front = false; map.flags.most = 60; map.flags.room = 1.1
		if not TBNewGame.ERA_YEAR.has(era): era = "modern"
		_age_id = era; _pose_go("ages", 1.0)
		var h := TBEraRing.open({"overlay": _overlay, "orrery": _bezel, "map": map, "world": world, "era": era, "difficulty": cfg["difficulty"], "players": int(cfg.get("players", 1)),
			"on_next": on_next, "on_back": _ages_back, "hide": hide, "on_age": _ring_age, "on_rules": func(d: String): cfg["difficulty"] = d; ages.set_opts(d, int(cfg.get("aggression", 1)))})
		h.root.tree_exited.connect(func(): if mode == "menu" and not TBPanel.any_open(_overlay): _title_restore())
		return
	TBModals.new_game(_overlay, {"world": world, "era": cfg.get("era", "modern"), "difficulty": cfg["difficulty"], "players": int(cfg.get("players", 1)),
		"on_next": on_next, "on_back": show_menu})
	_title_panel_opened(TBPanel.top(_overlay))

## the ring of ages: this age comes over the globe, starting from the part of the world it is remembered for, and the globe turns there
func _ring_age(id: String) -> void:
	_age_id = id; var v: Array = TBEraRing.VIEW[id]
	if _morph != null: _pose_go("ages", 0.9)
	else: map.fly_to(float(v[0]), float(v[1]), float(_pose("ages")["zoom"]))
	_age_show(id, Vector2(v[0], v[1]), 1.3 if TBFx.on(TBFx.FULL) else 0.8)
	ages.ask(TBAges.next_of(id)); ages.ask(TBAges.next_of(id, -1))

## the globe goes home to its corner
func _ages_back() -> void:
	var orr: TP_.Orrery = _bezel as TP_.Orrery
	if orr == null or not is_instance_valid(orr): show_menu(); return
	_overlay.remove_child(orr); show_front(orr); _pose_go("front", 1.0)

func _begin_pick(era_id: String, difficulty: String, code: String = "") -> void:
	_leave_game()
	cfg["difficulty"] = difficulty; _save_cfg()
	var orr: TP_.Orrery = _bezel as TP_.Orrery if mode == "menu" and _title_wide and is_instance_valid(_bezel) else null
	if orr != null and (orr.ends < 0.5 or cfg["view"] != "globe"): orr = null                 # only the ring of ages opens into the pick
	_age_want = ""
	var ng := ages.game(era_id, difficulty, int(cfg.get("aggression", 1)))
	TBFlags.cur_era = era_id; TBLenses.dark_land = true
	var same: bool = ng == map.g; g = ng
	if not same: map.setup(g)
	var ps := _pose_now(orr) if orr != null else {}
	mode = "pick"; _spin = false; _enter_game_visuals(); _title_backdrop(era_id)
	TBLenses.dark_land = true
	map.set_mode(0 if cfg["view"] == "globe" else 1)
	if orr != null: orr.get_parent().remove_child(orr)
	_show_pick()
	if orr != null:                                                       # the ring opens and lets the globe out: it grows into the middle of the screen
		_overlay.add_child(orr); _overlay.move_child(orr, 0); _bezel = orr
		_pose_set(ps, ps, 1.0, orr); var gone: WeakRef = weakref(orr); _pose_go("pick", 0.9, func(): if gone.get_ref() != null: gone.get_ref().queue_free())
	if code != "":
		var n := g.nat_code.find(code)
		if n > 0 and g.alive[n] != 0: _pick_nation_from_list(n)

## from a deed in the Hall straight into its age, with the first of its nations that is there laid out to be confirmed
func _play_deed(era: String, tags: Array) -> void:
	_hot_n = 0; _hot_list = PackedInt32Array(); cfg["era"] = era; cfg["players"] = 1
	_begin_pick(era, String(cfg["difficulty"]))
	for t in tags:
		var n := g.nat_code.find(String(t))
		if n > 0 and g.alive[n] != 0: _pick_nation_from_list(n); return

var _pick_flow: TBPickFlow

## the nation-pick overlay (back, instruction slip, shortlist rail, confirm card); rebuilt after every hot-seat pick
func _show_pick() -> void:
	_clear_overlay()
	_pick_flow = TBPickFlow.new().setup(g, map, _hot_n, _hot_list)
	_pick_flow.play.connect(_confirm_pick)
	_pick_flow.aggression_changed.connect(func(l: int): cfg["aggression"] = l; _save_cfg())
	_pick_flow.back_requested.connect(_open_era_picker)
	_pick_flow.list_requested.connect(_open_pick_list)
	_overlay.add_child(_pick_flow)

func _open_pick_list() -> void:
	var seats := {}
	for i in _hot_list.size(): seats[_hot_list[i]] = "P%d" % (i + 1)
	TBModals.nations_screen(_overlay, g, {"pick": true, "taken": Array(_hot_list), "seats": seats, "on_play": _confirm_pick, "on_goto": _pick_nation_from_list})

## hot-seat: every player picks in turn, then the game starts
func _confirm_pick(n: int) -> void:
	if _hot_n <= 1: _start_game(n); return
	_hot_list.append(n)
	if _hot_list.size() >= _hot_n: _start_game(n); return
	_show_pick()

func _pick_nation_from_list(n: int) -> void:
	if _pick_flow != null and is_instance_valid(_pick_flow): _pick_flow.select_nation(n, true)

const HOT_COLORS := [0xC63A4A, 0x3A7AC6, 0x3AA66A, 0xC6A23A]

static func g_era(game: TBGame) -> String: return game.era_id if game != null else ""

func _start_game(n: int) -> void:
	_undo.clear()
	hud.seat_tag = ""
	if _hot_n > 1:
		g.set_human(_hot_list[0])
		for k in range(1, _hot_list.size()): g.add_human(_hot_list[k])
		for k in _hot_list.size(): g.color[_hot_list[k]] = HOT_COLORS[k]
		n = _hot_list[0]
		_hot_n = 0
	else:
		g.set_human(n); g.color[n] = 0xC63A4A
	var dive: bool = TBFx.on(TBFx.LIGHT)                              # A5b: the begin-game move (Off / Reduce motion: the game appears at once, as before)
	mode = "game"; _enter_game_visuals(); _log_idx = g.log.size()
	if dive: _dissolve_overlay()
	else: _clear_overlay()
	TBLenses.dark_land = true
	map.set_mode(0 if cfg["view"] == "globe" else 1)
	map.lenses.refresh_nations(); map.repaint_all()
	var cap := g.capital_of[n]
	if cap >= 0: map.fly_to(world.vlon[cap], world.vlat[cap], 2.2 if map.mode == 0 else maxf(map.zoom, 3.0), 1.3 if TBFx.on(TBFx.FULL) else 0.0)
	hud.g = g; hud.visible = true; hud.build(); hud.refresh()
	hud.set_seal_pulse(not cfg.get("seal_seen", false))
	_select(-1)
	_autosave()
	var first_run: bool = not cfg.get("tutorial", false)
	if first_run: cfg["tutorial"] = true; _save_cfg()
	if not dive:
		TBModals.first_turn(_overlay, g, first_run, hud.tutorial_targets)                  # tutorial (first game) + briefing; Skip on the tutorial skips both in one tap
		return
	# the interface fades in as the camera arrives, then the briefing opens (anything that clears the screen meanwhile cancels the briefing)
	var fly_s: float = float(map._fly.get("dur", 0.4)) if not map._fly.is_empty() else 0.0
	hud.modulate.a = 0.0
	TBFx.tween(hud, {"modulate:a": 1.0}, 0.6, TBFx.LIGHT, {}, fly_s * 0.5)
	var gen: int = _ft_gen
	var gg: TBGame = g
	get_tree().create_timer(fly_s + 0.15).timeout.connect(func():
		if gen == _ft_gen and mode == "game" and g == gg: TBModals.first_turn(_overlay, g, first_run, hud.tutorial_targets))

# ---------------------------------------------------------------- input
func _on_pick(p: int, secondary: bool) -> void:
	if mode == "mp_lobby":
		mp.pick_province(p); return
	if mode == "pick":
		if _pick_flow != null and is_instance_valid(_pick_flow): _pick_flow.on_map_pick(p)
		return
	if mode != "game" or _busy: return
	if _peace_flip.is_valid():                                               # the peace table owns the map: a tap asks for the province (or nothing), it never selects it
		if p >= 0 and not secondary: _peace_flip.call(p)
		return
	flow.g = g
	if p >= 0 and not secondary and flow.mode == TBOrderFlow.Mode.IDLE and _nations_window() != null and g.owner[p] > 0:   # the Nations window is open: a country on the map shows its card
		_open_nations(g.owner[p]); return
	if p < 0:
		if flow.mode == TBOrderFlow.Mode.PREVIEW: flow.cancel()
		else: _select(-1)
		return
	if flow.pick(p, secondary, map.last_pick_touch): return
	if not secondary and _country_grade() and g.owner[p] > 0 and g.human_id != 0:                 # country level: the land is a country, its plate opens, the district waits until you close in
		_open_country_plate(g.owner[p]); return
	_close_country_plate()
	if not secondary: sfx.play("select"); _select(p)

## zoomed out to country level (the province lines are not drawn yet): rules 4 gives the country a plate instead of a district card
func _country_grade() -> bool:
	return g != null and map != null and not map.prov_lines_shown() and flow.mode == TBOrderFlow.Mode.IDLE

var _country_plate: TBCountryPlate
func _close_country_plate() -> void:
	if _country_plate != null and is_instance_valid(_country_plate): _country_plate.queue_free()
	_country_plate = null

func _open_country_plate(n: int) -> void:
	_close_country_plate()
	_select(-1)
	var cp: int = g.capital_of[n]
	if cp < 0: return
	var pt: Vector3 = map.project(g.world.vlon[cp], g.world.vlat[cp])
	var anchor := Vector2(pt.x, pt.y) + map.get_global_rect().position
	_country_plate = TBCountryPlate.new()
	add_child(_country_plate)
	_country_plate.setup(g, n, anchor, {"bounds": get_global_rect(), "keep": screen_parts(), "reach": map.labels.half_height_px(n)})
	map.outline_nation(n)
	_country_plate.act.connect(_on_country_act)
	_country_plate.closed.connect(func(): _country_plate = null; map.outline_nation(-1))

func _on_country_act(what: String, n: int) -> void:
	match what:
		"nation", "diplo", "trade": _open_nation(n)
		"realm": _open_realm_page()
		"budget": _open_budget()
		"decrees": _open_decisions()

## the peace table: the land is chosen on the map. While it is open a tap on a province goes to the window (the province keeps no selection, no ring), each province you hold shows its price
var _peace_flip := Callable()
func _open_terms(e: int) -> void:
	_select(-1)
	if flow != null: flow.cancel()
	var marks := func(list: Array, sel: Array) -> void:
		map.labels.set_marks(list)
		map.set_targets(PackedInt32Array(sel))
	var reg := func(c: Callable) -> void: _peace_flip = c
	var h: TBPanel.Handle = TBPeaceTable.open(_overlay, g, e, {"on_cmd": func(c: Dictionary): _on_command(c, false), "marks": marks, "register": reg})
	if g.human[e] == 0 and h != null and not h.modal: _frame_land(h, e)

## bring the provinces on the peace table into the part of the map the window leaves free: centre them there and zoom out until they all fit
func _frame_land(h: TBPanel.Handle, e: int) -> void:
	var ps: Array = []
	for o in TBPeace.offers(g, g.human_id, e): ps.append(int(o["p"]))
	await _frame_provinces(h, ps, true)

## the open window with this key (a page of the Realm, the Outliner), or null
func _window(key: String) -> TBPanel.Handle:
	for c in _overlay.get_children():
		if c.is_queued_for_deletion() or not c.has_meta("tb_handle"): continue
		var h: TBPanel.Handle = c.get_meta("tb_handle")
		if h.mem_key == key and h.is_open(): return h
	return null

## a window's list lights provinces on the map (a formable name's land) as if they were move targets; an empty list puts them out. Nothing is lit while an order is being given.
func _light_provinces(ps: Array) -> void:
	if g == null or mode != "game" or map == null: return
	if flow != null and flow.mode != TBOrderFlow.Mode.IDLE: return
	map.set_targets(PackedInt32Array(ps))

## the Realm window asks to see some provinces: the map turns to them in the part the window leaves free
func _frame_realm_provinces(ps: Array) -> void:
	var h := _window("realm")
	if h != null and not ps.is_empty(): _frame_provinces(h, ps)

## pills: zoom in until a province can carry a price pill (the peace table); a formable's land is shown as wide as it is
func _frame_provinces(h: TBPanel.Handle, ps: Array, pills: bool = false) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if g == null or map == null or h == null or not is_instance_valid(h.card): return
	if ps.is_empty(): return
	var win: Rect2 = h.card.get_global_rect()
	var mr: Rect2 = map.get_global_rect()
	var left_free: float = win.position.x - mr.position.x
	var right_free: float = mr.end.x - win.end.x
	var free: Rect2 = Rect2(win.end.x - mr.position.x, 0.0, right_free, mr.size.y) if right_free >= left_free else Rect2(0.0, 0.0, left_free, mr.size.y)
	free = free.grow_individual(-30.0, -150.0, -30.0, -110.0)               # clear of the HUD at the top and the lens bar at the bottom
	var lon := 0.0; var lat := 0.0
	for p in ps:
		lon += g.world.vlon[p]; lat += g.world.vlat[p]
	lon /= ps.size(); lat /= ps.size()
	map.jump_to(lon, lat, maxf(map.zoom, 4.0))
	for i in 5:
		var bb := Rect2()
		var first := true
		for p in ps:
			var pt := map.project(g.world.vlon[p], g.world.vlat[p])
			if first: bb = Rect2(Vector2(pt.x, pt.y), Vector2.ZERO); first = false
			else: bb = bb.expand(Vector2(pt.x, pt.y))
		var k: float = minf(free.size.x / maxf(1.0, bb.size.x + 60.0), free.size.y / maxf(1.0, bb.size.y + 60.0))
		if k < 1.0: map.zoom_by(maxf(0.5, k))
		else: break
	var bb2 := Rect2()
	var first2 := true
	for p in ps:
		var pt2 := map.project(g.world.vlon[p], g.world.vlat[p])
		if first2: bb2 = Rect2(Vector2(pt2.x, pt2.y), Vector2.ZERO); first2 = false
		else: bb2 = bb2.expand(Vector2(pt2.x, pt2.y))
	var guard := 0
	while pills and map.labels != null and not map.labels.pills_fit() and map.zoom < 13.0 and guard < 12:       # the prices show like army counters: close enough for a province to carry one
		map.zoom_by(1.25); guard += 1
	bb2 = Rect2(); first2 = true
	for p in ps:
		var pt3 := map.project(g.world.vlon[p], g.world.vlat[p])
		if first2: bb2 = Rect2(Vector2(pt3.x, pt3.y), Vector2.ZERO); first2 = false
		else: bb2 = bb2.expand(Vector2(pt3.x, pt3.y))
	map.drag_by(free.get_center() - bb2.get_center())

## touch long-press: the same tooltip content as the desktop hover, shown above the finger, released with it
func _on_peek(p: int) -> void:
	if _peace_flip.is_valid(): return
	if mode != "game" or g == null or p < 0:
		if tip != null: tip.visible = false
		return
	flow.g = g
	if p == selected and flow.mode == TBOrderFlow.Mode.IDLE:                         # the province card already shows this: no second box over the map
		if tip != null: tip.visible = false
		return
	if tip != null: tip.visible = false                                              # no floating card over the map: the province card and the order bar carry the information

## desktop-only hover card (dark plate): flag + place, owner and relation, army and terrain, and in an armed state the attack outcome
func _on_hover(p: int) -> void:
	if _peace_flip.is_valid():
		if tip != null: tip.visible = false
		return
	if mode == "pick" and _pick_flow != null and is_instance_valid(_pick_flow):
		_pick_flow.on_map_hover(p); return                                  # A4: the nation under the pointer is outlined and its small card shown
	if mode != "game" or p < 0 or OS.has_feature("mobile") or g == null:
		if tip != null: tip.visible = false
		if flow != null: flow.hover(-1)
		return
	flow.g = g
	flow.hover(p)
	if tip != null: tip.visible = false

func _place_tip() -> void:
	if tip == null or not tip.visible: return
	tip.position = (get_local_mouse_position() + Vector2(18, 20)).clamp(Vector2.ZERO, size - tip.size)

## one thing at a time: whatever a clicked district showed (selection, card, inspector, tip, and the army armed by selecting it) goes when anything else is called.
func _dismiss_map_info() -> void:
	if tip != null: tip.visible = false
	if mode != "game" or g == null or flow == null: return
	if selected >= 0 or (card != null and card.visible): _select(-1)

func _select(p: int) -> void:
	_close_country_plate()
	_clear_attack_marks()
	_close_amount()
	selected = p
	map.select(p)
	_pin_outline(g.owner[p] if (p >= 0 and g != null and g.human_id != 0 and g.owner[p] != 0) else -1)       # AoC: the owner's border lights up in brass
	flow.g = g
	flow.on_select(p)
	if p >= 0 and hud.exclusive_panels() and not hud.sheet_mode(): TBPanel.close_drawers(_overlay)       # 700-1099 px: the drawer and the inspector never share the width
	panel.show_province(g, p) if p >= 0 else panel.show_province(g, -1)
	card.g = g; card.set_selection(p)

## Recruit / Hire ask "how many?" first (docs/WAR_DESIGN.md section 2): a chip beside the province with the troop picker and the live price
var _amount_card: TBRecruitCard
func _open_amount(kind: String, p: int) -> void:
	if g == null or p < 0: return
	if _amount_card == null or not is_instance_valid(_amount_card):
		_amount_card = TBRecruitCard.new()
		_amount_card.confirmed.connect(func(n: int):
			var kd := _amount_card.kind; var pp := _amount_card.p
			_close_amount()
			_on_command({"cmd": kd, "p": pp, "amount": n}, true))
		_amount_card.cancelled.connect(_close_amount)
		add_child(_amount_card)
		map.view_changed.connect(func(): if _amount_card != null and is_instance_valid(_amount_card): _amount_card.place(map, self))
	_amount_card.open(g, p, kind)
	_amount_card.place(map, self)
	_amount_card.place.call_deferred(map, self)

func _close_amount() -> void:
	if _amount_card != null and is_instance_valid(_amount_card): _amount_card.visible = false

## the Move verb / M: arm the selected army (own armies become targets too)
func _on_move_requested(p: int) -> void:
	flow.g = g
	flow.arm(p)

## kept for older callers: forget any armed / previewed order
func _set_move_from(p: int) -> void:
	move_from = p
	if p < 0:
		if flow != null: flow.clear()
		hud.hide_preview(); _pv_to = -1

func _goto_province(p: int) -> void:
	map.fly_to(world.vlon[p], world.vlat[p])
	_select(p)

func _goto_nation(n: int) -> void:
	var cp := g.capital_of[n]
	if cp >= 0:
		map.fly_to(world.vlon[cp], world.vlat[cp])
		_select(cp)

# ---------------------------------------------------------------- commands
var _undo := TBUndo.new()
## an order of the human player: a snapshot first (Undo), dropped again when the order is refused or when something random happened
func _human_apply(cmd: Dictionary) -> Dictionary:
	if _is_hotseat(): return g.apply(cmd)
	var rng0: int = g.rng.s
	_undo.push(g)
	var res := g.apply(cmd)
	if not res["ok"]: _undo.drop_last()
	elif g.rng.s != rng0: _undo.clear()
	return res

func _undo_last() -> void:
	if mode != "game" or _busy or mp.in_game or not _undo.can():
		if mode == "game" and hud != null: hud.toast(T.call("undo_none"), true)
		return
	_undo.undo(g)
	flow.clear(); _clear_attack_marks()
	map.lenses.refresh_nations(); map.repaint_all()
	TBNationsScreen.refresh_live(); show_events(); hud.refresh()
	if selected >= 0: _select(selected)
	sfx.play("tap")
	hud.toast(T.call("undo_done", {"k": _undo.size()}), false, "back")

var _ident_seen := 0
## names, flags and colours are read again after a nation takes a new identity (the player's own proclamation, or an AI's during the turn)
func _identity_changed() -> void:
	_ident_seen = g.ident_rev
	if map != null:
		map.lenses.refresh_nations(); map.repaint_all()
		if map.labels != null: map.labels.refresh_names()
	if hud != null: hud.refresh()

func _on_command(c: Dictionary, from_card: bool = false) -> void:
	_clear_attack_marks()
	if mp.in_game:
		mp.send_command(TBAsks.wrap(g, c)); return
	var cmd := TBAsks.wrap(g, c.duplicate()); cmd["n"] = g.human_id
	var res := _human_apply(cmd)
	if not res["ok"]:
		if from_card and panel.visible: panel.reject(String(res["err"]))      # the card's reason line replaces the toast
		else:
			var key := "err_" + String(res["err"])
			sfx.play("deny")
			hud.toast(T.call(key) if TBI18n.has_key(key) else String(res["err"]), true)
	elif bool(res.get("pending", false)):                                         # another player has been asked: nothing has happened yet
		sfx.play("offer")
		hud.toast(T.call("mp_proposal_sent"), false, "envoys")
	elif String(cmd.get("cmd", "")) == "form":                                    # a new name: refresh the map's names and colours, then the ceremony
		sfx.play("win")
		_identity_changed()
		var lg: Dictionary = g.log[g.log.size() - 1]
		_toggle_window("realm")
		TBLineageView.ceremony(_overlay, g, g.human_id, String(lg.get("name", "")), int(lg.get("k", 0)))
	elif String(cmd.get("cmd", "")) == "ambition": sfx.play("decree")
	elif String(cmd.get("cmd", "")) == "bless":                                                # a golden age: the window gives way to the picture of it
		sfx.play("win"); _toggle_window("goals")
		_cheer_h = TBLaurels.card(_overlay, g, {"kind": "golden", "id": String(cmd["id"])}, func(): show_events())
	elif String(cmd.get("cmd", "")) in ["hire", "recruit", "raise"]:                          # the men stand in the district where they were raised: say which, ready to be marched where you need them
		sfx.play("recruit")
		var rp: int = int(cmd.get("p", -1))
		if rp >= 0 and rp < g.P:
			hud.toast(T.call("recruit_done", {"k": int(cmd.get("amount", 15)), "p": TBI18n.place(g.pname(rp))}), false, "recruit")
			map.labels.add_fx("cap", rp, rp, TBTokens.c("pos_bar")); map.fx.play("recruit", rp, -1, g.human_id)
	elif String(cmd.get("cmd", "")) == "spread":
		sfx.play("march")
		hud.toast(T.call("spread_done", {"m": TBKit.fmt(float(res.get("sent", 0))), "k": int(res.get("k", 0))}), false, "spread")
	elif String(cmd.get("cmd", "")) == "muster":
		sfx.play("recruit")
		hud.toast(T.call("muster_done", {"m": TBKit.fmt(float(res.get("men", 0))), "k": int(res.get("k", 0)), "g": TBKit.fmt(float(res.get("gold", 0)))}), false, "muster")
	elif String(cmd.get("cmd", "")) == "settle":
		sfx.play("build")
		hud.toast(T.call("settle_done", {"p": TBI18n.place(g.pname(int(cmd["p"]))), "n": TBKit.fmt(float(res.get("k", 0)) * float(g.scale))}), false, "settle")
	elif String(cmd.get("cmd", "")) == "release":
		sfx.play("decree"); hud.toast(T.call("release_done", {"a": g.dname(int(cmd["t"]))}), false, "release")
	elif String(cmd.get("cmd", "")) == "embassy":
		sfx.play("coin")
		hud.toast(T.call("embassy_done", {"a": g.dname(int(cmd["t"])), "k": TBMissions.EMBASSY_GRUDGE}), false, "envoys")
	elif String(cmd.get("cmd", "")) in ["build", "develop", "demolish", "works"]:
		sfx.play("build")
	elif String(cmd.get("cmd", "")) in ["decide", "path"]:
		sfx.play("decree")
	elif String(cmd.get("cmd", "")) == "trade":
		sfx.play("coin")
	elif String(cmd.get("cmd", "")) in ["embrace", "court"]:
		sfx.play("research" if String(cmd["cmd"]) == "embrace" else "coin"); _refresh_realm()
	elif String(cmd.get("cmd", "")) == "regime":
		sfx.play("win"); _identity_changed(); _refresh_realm()
	elif String(cmd.get("cmd", "")) == "ask":
		hud.toast(T.call("ask_sent", {"a": g.dname(int(cmd["t"]))}), false, "envoys")
	elif String(cmd.get("cmd", "")) == "callAlly":
		var who: String = g.dname(int(cmd["t"]))
		var rr: String = String(res.get("result", ""))
		hud.toast(T.call("call_joined" if rr == "joined" else ("call_stays" if rr == "refused" else "call_asked"), {"a": who}), rr == "refused", "wars")
		if rr == "joined": sfx.play("alert")
	elif String(cmd.get("cmd", "")) == "peaceDeal":
		sfx.play("bell")
		hud.toast(T.call("deal_done", {"a": g.dname(int(cmd["t"]))}), false, "trade")
	elif res.has("success"):
		hud.toast(T.call("spy_ok") if res["success"] else T.call("spy_fail"), not res["success"], "spy")
	if res["ok"] and String(cmd.get("cmd", "")) == "declareWar" and mode == "game": _call_sheet_soon(int(cmd["t"]))
	_after_change()

## rules 4: after you declare war, the sheet to call your allies in (after the "War" moment when it plays)
func _call_sheet_soon(enemy: int) -> void:
	if TBCallSheet.callable_allies(g, g.human_id, enemy).is_empty(): return
	var wait: float = (2.5 if TBFx.on(TBFx.FULL) else 1.4) if TBFx.on(TBFx.LIGHT) else 0.0
	if wait > 0.0: await get_tree().create_timer(wait).timeout
	if g == null or mode != "game" or not is_instance_valid(_overlay) or g.get_rel(g.human_id, enemy) != TBData.REL_WAR: return
	TBCallSheet.open(_overlay, g, enemy, func(c: Dictionary): _on_command(c, false))

var _pv_to := -1
## how many men a move sends from `from`, following the 25/50/75/100 % choice on the command card
func _troops_for(from: int) -> int:
	return flow.troops_for(from)



func _do_move(from: int, to: int) -> void:
	var tr := _troops_for(from)
	var order := {"cmd": "move", "from": from, "to": to, "troops": tr}
	if flow.way != TBTactics.STEADY: order["plan"] = flow.way                          # a storm or a raid, chosen on the attack bar
	flow.clear()
	if mp.in_game:
		mp.send_command(order); _select(to); return
	var a0: int = g.army[from]; var d0: int = g.army[to]; var foe_n: int = g.controller(to)
	order["n"] = g.human_id
	var res := _human_apply(order)
	if not res["ok"]:
		panel.reject(String(res["err"]))
		if g.controller(from) == g.human_id: _select(from)
	else:
		var rs: String = res.get("result", "")
		var at: int = int(res.get("at", -1))
		if rs == "march":                                                     # a long march: the army has taken its first stride, the rest is a standing order
			var step_to: int = at if at >= 0 else to
			map.labels.add_fx("march", from, step_to, TBTokens.c("brass_lt"))
			sfx.play("march")
			map.fx.play("march", step_to, from)
			map.labels.add_glide(from, step_to, g.human_id, maxi(tr, 1) if tr != 0 else maxi(a0 - 1, 1))
			_select(step_to)
			_after_change(false)
			return
		if rs == "move":
			map.labels.add_fx("march", from, to, TBTokens.c("brass_lt"))
			sfx.play("march")
			map.fx.play("march", to, from)
			map.labels.add_glide(from, to, g.human_id, maxi(tr, 1) if tr != 0 else maxi(a0 - 1, 1))
		elif rs == "raid":                                                       # in and out again: seen on the map, told in one line, no window
			_raid_fx(from, to)
			map.labels.add_clash(to, false, "−%s" % K.fmt(float(maxi(0, d0 - g.army[to]))))
			TBAudio.cue(TBAudio.clash_of(g.year))
			hud.toast(T.call("raid_done", {"p": TBI18n.place(g.pname(to)), "a": K.fmt(float(maxi(0, a0 - g.army[from]))), "d": K.fmt(float(maxi(0, d0 - g.army[to])))}), false, "torch")
			_select(from)
			_after_change(false)
			return
		else:
			var win: bool = rs == "win"
			if win and d0 <= 0:                                                               # nobody stood there: a march and a flag, not a battle
				map.labels.add_fx("march", from, to, TBTokens.c("brass_lt"))
				map.labels.add_glide(from, to, g.human_id, maxi(1, g.army[to]))
				sfx.play("march"); map.fx.play("march", to, from); map.fx.play("banner", to, -1, g.human_id, 0.7)
				hud.toast(T.call("walked_in", {"p": TBI18n.place(g.pname(to))}), false, "flag")
				_select(to); _after_change(false)
				return
			map.labels.add_fx("atk", from, to, TBTokens.c("pos_bar") if win else TBTokens.c("neg_bar"))
			map.labels.add_fx("cap", from, to, TBTokens.c("pos_bar") if win else TBTokens.c("neg_bar"), 450)
			_battle_fx(from, to, win, g.human_id, foe_n)
			var send: int = maxi(1, mini(tr if tr != 0 else a0 - 1, a0 - 1))
			var rep := {"win": win, "name": TBI18n.place(g.pname(to)), "claimed": win and g.owner[to] == g.human_id,
				"my_loss": maxi(0, send - g.army[to]) if win else (a0 - g.army[from]), "foe_loss": d0 if win else d0 - g.army[to], "left": g.army[to],
				"my0": send, "foe0": d0, "me_n": g.human_id, "foe_n": foe_n, "g": g, "caught": _caught_at(to)}
			TBAudio.cue(TBAudio.clash_of(g.year))
			map.labels.add_clash(to, win, "−%s" % K.fmt(float(rep["my_loss"] + rep["foe_loss"])))             # C3: the clash is seen on the map first (0.7 s on Full), then the report
			if TBFx.on(TBFx.FULL):                                                            # nothing stands over the fight: the ring of the taken place opens with the report
				_select(-1)
				var gg := g
				get_tree().create_timer(1.1).timeout.connect(func():
					if mode != "game" or g != gg or _busy: return
					if selected < 0: _select(to)
					TBModals.battle_report(_overlay, rep))
				_after_change(false)
				return
			TBModals.battle_report(_overlay, rep)
		_select(to)
	_after_change(false)

## a raid on the map: out, a short clash, and home again
func _raid_fx(from: int, to: int) -> void:
	map.labels.add_fx("atk", from, to, TBTokens.c("brass_lt"))
	map.fx.play("battle", to, from, g.human_id)

## how many men of the army just beaten at `to` laid down their arms because they were surrounded (0 = they got away as usual)
func _caught_at(to: int) -> int:
	for i in range(g.log.size() - 1, maxi(-1, g.log.size() - 6), -1):
		var e: Dictionary = g.log[i]
		if String(e["kind"]) == "surrender" and int(e["turn"]) == g.turn and int(e["p"]) == to: return int(e["k"])
	return 0

## a battle seen on the map: the fight, and the banner of who took the place; the fall of a capital burns longer
func _battle_fx(from: int, to: int, taken: bool, who: int, foe: int, wait: float = 0.0) -> void:
	var great: bool = taken and (g.capital[to] != 0 or g.capital_of[foe] == to) if foe > 0 and foe < g.N1 else false
	map.fx.play("siege" if great else "battle", to, from, who, wait)
	if taken: map.fx.play("banner", to, -1, who, wait + (1.9 if great else 1.2))

var _shown_events := {}
var _hot_n := 0                          # hot-seat: players to pick (0 = not setting one up)
var _hot_list := PackedInt32Array()

func _is_hotseat() -> bool: return g != null and not mp.in_game and g.humans().size() > 1

## prompt the human for any pending event choice addressed to them (SP and MP share this)
var _event_dlg := {}                     # uid -> the open prompt (so one whose event was settled another way, by a notice chip or the end of the turn, is closed and never left standing)

var _asked_event := -1                     # news the player has opened himself
func show_events() -> void:
	if g == null or g.human_id == 0: return
	var live := {}
	for e in g.pending: live[int(e["uid"])] = true
	for uid in _event_dlg.keys():
		if not live.has(uid):
			var oh: TBPanel.Handle = _event_dlg[uid]
			if oh != null and oh.is_open(): oh.close()
			_event_dlg.erase(uid)
	if _cheer(): return                                                 # first what was achieved, then what is asked
	for e in g.pending:
		if int(e["n"]) != g.human_id or _shown_events.has(e["uid"]) or (TBEvents.is_news(e) and _asked_event != int(e["uid"])): continue
		_shown_events[e["uid"]] = true
		if e["kind"] == "prop" and (e["id"] == "call" or bool(e.get("soft", false))): sfx.play("offer"); continue               # an ally's call to arms is answered in the notice strip (flag, ✕ / ✓), no dialog
		sfx.play("event")
		var uid: int = e["uid"]
		_event_dlg[uid] = TBModals.event_prompt(_overlay, e, func(i: int): _on_command({"cmd": "eventChoice", "uid": uid, "i": i}), g, func(): _defer_event(uid))
		return                      # one at a time; the next shows after this one is answered

## "Decide later": the prompt closes, the event stays pending and waits as an Event chip in the ticker (HUD API defer_event); without it, a toast and a re-prompt after End Turn
func _defer_event(uid: int) -> void:
	if hud.has_method("defer_event"): hud.call("defer_event", uid)
	else:
		hud.toast(T.call("decide_later_toast"), false, "clock")
		hud.end_turn_pressed.connect(func(): _shown_events.erase(uid), CONNECT_ONE_SHOT)
	hud.refresh()
	show_events()

func _clear_attack_marks() -> void:
	if map != null and map.labels != null: map.labels.clear_alerts()

func _after_change(rebuild_card: bool = true) -> void:
	TBPathView.refresh_live()
	TBGoals.refresh_live()
	TBNationsScreen.refresh_live()                                    # an open Nations window follows the state (a pact answered, a turn gone by)
	show_events()
	map.repaint(g.take_dirty())
	hud.refresh()
	if selected >= 0 and rebuild_card: flow.refresh(); panel.rebuild()                 # (a command that has just selected its target has built the card already)

# ---------------------------------------------------------------- end turn (worker thread so the UI never freezes)
## rules 5: before the turn ends, the loose ends in one card (once a turn; Settings > Comfort switches it off; never in hot-seat or online)
var _loose_turn := -1
var _loose_told := {}                    # loose end -> the turn it was last named: a player who leaves it lying has decided, and is not asked again each turn
const LOOSE_AGAIN := 12
func _loose_check() -> bool:
	if g == null or mode != "game" or _busy or mp.in_game or _is_hotseat(): return false
	if not bool(cfg.get("turn_check", true)) or _loose_turn == g.turn: return false
	if _loose_told.values().any(func(t): return int(t) > g.turn): _loose_told.clear()                                   # another game, or an earlier save
	var items := TBLoose.scan(g, g.human_id)
	for id in _loose_told.keys(): if not items.any(func(it): return String(it["id"]) == id): _loose_told.erase(id)          # dealt with: said again when it comes back
	items = items.filter(func(it): return g.turn - int(_loose_told.get(String(it["id"]), -999)) >= LOOSE_AGAIN)
	if items.is_empty(): return false
	for it in items: _loose_told[String(it["id"])] = g.turn
	_loose_turn = g.turn
	TBLooseCard.open(_overlay, items, func(it: Dictionary):
		if TBLoose.target(it) == "province": _goto_province(int(it["p"]))
		elif not _toggle_window("host"): TBHostPanel.open(_overlay, g, _goto_province, func(c: Dictionary): _on_command(c, false), func(pp: int): _open_amount("disband", pp)),
		func(): hud.force_end_turn())
	return true

func end_turn() -> void:
	if mp.in_game:
		mp.end_turn(); return
	if _busy or mode != "game": return
	_clear_attack_marks()
	if _is_hotseat():
		var hs := g.humans()
		var nxt := _next_human(hs)
		if nxt != 0:
			_set_move_from(-1)
			_hot_switch(nxt, false); return
	_undo.clear()                                                       # the turn is over: what was ordered stands
	_busy = true; hud.set_busy(true); _set_move_from(-1); hud.hide_preview(); _pv_to = -1
	if tip != null: tip.visible = false
	_turn_t0 = Time.get_ticks_msec()
	_turn_thread = Thread.new()
	_turn_rev = _auto_rev
	_turn_thread.start(_turn_worker.bind(g))

## the next living human after the current one in this round (0 = everybody has moved)
func _next_human(hs: PackedInt32Array) -> int:
	var i := hs.find(g.human_id)
	for k in range(i + 1, hs.size()):
		if g.alive[hs[k]] != 0: return hs[k]
	return 0

## hand the device to player n: state changes behind an opaque curtain, revealed on tap
func _hot_switch(n: int, new_round: bool) -> void:
	g.human_id = n
	hud.seat_tag = "P%d" % (g.humans().find(n) + 1)
	_select(-1); _set_move_from(-1); _clear_attack_marks(); _undo.clear(); _clear_overlay(); hud.forget()       # no window, order or notice of the last player is left for the next
	map.lenses.refresh_nations(); map.repaint_all()
	var cap := g.capital_of[n]
	if cap >= 0: map.fly_to(world.vlon[cap], world.vlat[cap], 2.2 if map.mode == 0 else maxf(map.zoom, 3.0))
	hud.refresh()
	TBModals.pass_device(_overlay, g, n, func():
		if not new_round: _seat_news(n)
		show_events())

## the first player at the screen hears the turn's news as it ends; the others hear theirs when they sit down: what the turn brought them, and what was done to them since it ended
var _round_idx := 0
func _seat_news(me: int) -> void:
	for i in range(clampi(_round_idx, 0, g.log.size()), g.log.size()):
		var e: Dictionary = g.log[i]
		if not TBChron.involves(e, me) or not TBChron.toast_worthy(g, e, me) or (String(e["kind"]) == "war" and int(e.get("a", 0)) == me): continue
		var tx := TBChron.text(g, e)
		if tx != "": hud.report_line(tx, TBChron.is_bad(e, me), TBChron.category(e))
	hud.report_flush()

func _turn_worker(gg: TBGame) -> void:
	var dirty := gg.end_turn()
	_turn_done.call_deferred(dirty, gg)

func _turn_done(dirty: PackedInt32Array, gg: TBGame) -> void:
	_turn_thread.wait_to_finish()
	_busy = false; hud.set_busy(false)
	if g != gg or mode != "game":                                       # the player has gone elsewhere meanwhile: his turn is kept for Continue, and touches nothing on screen
		if mode != "game" and not gg.over and _auto_rev == _turn_rev: TBSave.save(gg, "auto")
		return
	_turn_ms = Time.get_ticks_msec() - _turn_t0
	var lens := map.lenses.mode
	map.repaint(dirty, lens != "political")
	var hot := _is_hotseat()
	if hot:
		g.human_id = g.humans()[0]
		for h in g.humans():
			if g.alive[h] != 0: g.human_id = h; break
	var told: int = g.log.size() - _log_idx
	_flush_log()
	_round_idx = g.log.size() - told                                                     # (counted from the end: a long log has just lost its oldest lines)
	if g.ident_rev != _ident_seen: _identity_changed()
	_replay_battles()
	hud.refresh()
	TBNationsScreen.refresh_live(); TBGoals.refresh_live()
	if selected >= 0: flow.refresh(); panel.rebuild()
	if hot and not g.over: _hot_switch(g.human_id, true)
	else: show_events()
	if g.over:
		if AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")): sfx.play("win" if g.winner == g.human_id else "defeat")          # the music is off: the cue stands in for the piece
		else: _music_tick()
	if g.over: TBModals.game_over(_overlay, g, show_menu)
	else: _autosave_soon()

func _war_key(a: int, b: int) -> String: return "%d:%d" % [mini(a, b), maxi(a, b)]

## replay this turn's battles that involved the player, so AI attacks on (or defences by) the realm are visible
func _replay_battles() -> void:
	var me := g.human_id
	var i := 0
	var focus := -1
	var focus_war := ""
	var alerts: Array = []
	for b in g.battle_fx:
		if int(b[3]) == me: continue                      # own attacks already play when ordered
		var on_me: bool = int(b[4]) == me
		var held: bool = int(b[2]) == 0
		var col: Color = TBTokens.c("pos_bar") if held else TBTokens.c("neg_bar")
		if focus < 0 or (on_me and not (alerts.size() > 0 and int(alerts[0][2]) == 1)): focus = int(b[1]); focus_war = _war_key(int(b[3]), int(b[4]))      # the camera goes to the first attack on you, else the first one seen
		if alerts.size() < 8: alerts.append([int(b[0]), int(b[1]), 1 if on_me else 0])
		_battle_fx(int(b[0]), int(b[1]), int(b[2]) != 0, int(b[3]), int(b[4]), 0.35 + 0.45 * i)
		map.labels.add_fx("cap", int(b[0]), int(b[1]), col, i * 220 + 250)                      # the outcome shows where it ended
		i += 1
		if i >= 8: break
	map.labels.set_alerts(alerts)                          # the red arrows stay until the player's next action
	if focus >= 0 and g.world != null:
		if not _wars_seen.has(focus_war):                              # the first battle of a war: the camera draws out to show it
			_wars_seen[focus_war] = true
			map.fly_to(g.world.vlon[focus], g.world.vlat[focus], 2.4 if map.mode == 0 else maxf(map.zoom, 3.0), 1.0 if TBFx.on(TBFx.FULL) else 0.0)
		else:                                                          # later battles: the zoom stays; the camera only pans when the fight is out of view
			var fp: Vector3 = map.project(g.world.vlon[focus], g.world.vlat[focus])
			var inside: bool = fp.z > 0.25 and fp.x > 60.0 and fp.y > 60.0 and fp.x < map.size.x - 60.0 and fp.y < map.size.y - 60.0
			if not inside: map.fly_to(g.world.vlon[focus], g.world.vlat[focus], -1.0, 0.6 if TBFx.on(TBFx.FULL) else 0.0)
	g.battle_fx.clear()
	# the strides of your own standing march orders: a march arrow for each, and the fight where one reached an enemy
	var si := 0
	for m in g.march_fx:
		if int(m[3]) != me or si >= 10: continue
		var rs2: String = m[2]
		if rs2 == "march" or rs2 == "move":
			map.labels.add_fx("march", int(m[0]), int(m[1]), TBTokens.c("brass_lt"), si * 120); map.fx.play("march", int(m[1]), int(m[0]), 0, si * 0.12)
		elif not rs2.begins_with("!"):
			var won: bool = rs2 == "win"
			_battle_fx(int(m[0]), int(m[1]), won, me, 0, si * 0.45)
			map.labels.add_fx("atk", int(m[0]), int(m[1]), TBTokens.c("pos_bar") if won else TBTokens.c("neg_bar"), si * 220)
			map.labels.add_fx("cap", int(m[0]), int(m[1]), TBTokens.c("pos_bar") if won else TBTokens.c("neg_bar"), si * 220 + 250)
		si += 1
	g.march_fx.clear()
	# the marches of other nations that are in sight (fog of war): a faint arrow for each, so you see an army coming before it arrives
	var k := 0
	TBVision.sync(g)
	for m in g.move_fx:
		if int(m[2]) == me or k >= 14: continue
		if not (TBVision.sees_fast(g, int(m[0])) or TBVision.sees_fast(g, int(m[1]))): continue
		var c := Color.hex((g.color[int(m[2])] << 8) | 0xFF).lightened(0.25)
		map.labels.add_fx("march", int(m[0]), int(m[1]), c, k * 90)
		k += 1
	g.move_fx.clear()


## the goal plate gives way to a window that lies over its corner
func _goal_cover() -> void:
	if hud == null or hud.goal == null: return
	_laurels.hold(TBPanel.any_open(_overlay))
	for c in _overlay.get_children():
		if not c.is_queued_for_deletion() and c.has_meta("tb_handle") and (c.get_meta("tb_handle") as TBPanel.Handle).form in ["panel", "drawer", "page", "sheet"]: hud.goal.cover(true); return
	hud.goal.cover(false)

var _cheers := {}                         # nation -> what its player has achieved and not yet been shown (TBLaurels): [log entry, ...]
var _cheer_h: TBPanel.Handle
var _laurels: TBLaurels.Notes
var _counted_turn := -1

## a log entry worth a ceremony waits for its player
func _hail(e: Dictionary) -> void:
	var a := int(e.get("a", 0)); var k := String(e["kind"])
	if a <= 0 or a >= g.N1 or g.human[a] == 0 or not (k == "deed" or k == "wonder" or (k == "amb" and int(e.get("ok", 0)) == 1) or (k == "golden" and mp.in_game)): return
	if not _cheers.has(a): _cheers[a] = []
	_cheers[a].append(e.duplicate())

func _medal_notes(ids: PackedStringArray) -> void:
	for id in ids:
		var sp := TBHonours.spec(id)
		_laurels.add(String(sp[1]), int(sp[2]), T.call("gl_medal"), T.call("honour_" + id), T.call("honour_" + id + "_d", {"k": TBWonders.count()}))

static func _weight(e: Dictionary) -> int: return int(e.get("r", 0)) + (200 if String(e["kind"]) == "wonder" else 0) + (20 if String(e["kind"]) == "deed" else (100 if String(e["kind"]) == "golden" else 0))
func _cheer_rest(q: Array) -> void:
	q.sort_custom(func(a, b): return _weight(a) > _weight(b))
	for i in range(q.size() - 1, -1 if _cheer_turn == g.turn else 0, -1):
		var e: Dictionary = q[i]; q.remove_at(i)
		if String(e["kind"]) == "deed": var d := TBDeeds.deed(String(e["id"])); _laurels.add(String(d["i"]), int(d["g"]), T.call("gl_deed"), TBGoalText.deed_name(d), "")
		elif String(e["kind"]) == "wonder": _laurels.add("trophy", int(e["k"]), T.call("wonders"), T.call("wd_step_%d" % int(e["k"])), "")
		elif String(e["kind"]) == "amb": _laurels.add("goals", int((e["amb"] as Dictionary)["g"]), T.call("gl_won"), TBGoalText.title(g, e["amb"]), "")
var _cheer_turn := -1

## shows the next achievement of the player at the screen; false = there is none (or the game is over: the last page tells it)
func _cheer() -> bool:
	if _cheer_h != null and _cheer_h.is_open(): return true
	var q: Array = _cheers.get(g.human_id, [])
	if q.is_empty() or g.over or mode != "game": return false
	if q.size() > 1 or (q.size() == 1 and _cheer_turn == g.turn): _cheer_rest(q)                       # one card a turn, for the greatest; the others are struck as medals at the edge
	if q.is_empty(): return false
	var e: Dictionary = q.pop_front(); _cheer_turn = g.turn
	var offers: bool = String(e["kind"]) == "amb" and q.is_empty() and not (TBGlory.of(g, g.human_id).get("offers", []) as Array).is_empty()
	var big: bool = String(e["kind"]) in ["deed", "wonder"] or int((e.get("amb", {}) as Dictionary).get("g", 1)) >= 3
	sfx.play("win" if big else "stamp")
	_cheer_h = TBLaurels.card(_overlay, g, e, func(): show_events(), (func(): _open_goals()) if offers else Callable())
	return true

func _flush_log() -> void:
	var me := g.human_id
	var earned := PackedStringArray()
	var heard := ""                                                               # one sound for what the turn brought: the gravest thing in it, not all of them at once
	var news := 0
	while _log_idx < g.log.size():
		var e: Dictionary = g.log[_log_idx]; _log_idx += 1
		earned.append_array(TBHonours.on_log(g, e, cfg))
		_hail(e)
		if news < 6 and mode == "game" and map.fx.news(e, 0.3 + 0.35 * news): news += 1            # wars, pacts, risings and finished works are seen where they happen
		if not TBChron.toast_worthy(g, e, me): continue
		if String(e["kind"]) == "war" and int(e.get("a", 0)) == me: heard = "war"; continue          # you gave the order yourself: no notice tells you so
		if String(e["kind"]) == "event" and g.pending.any(func(q): return int(q["n"]) == me and String(q["kind"]) == "sched" and q["id"] == e["id"]): continue          # it is told by its own window or its own notice
		var tx := TBChron.text(g, e)
		if tx != "":
			hud.report_line(tx, TBChron.is_bad(e, me), TBChron.category(e))
			var k: String = String(e["kind"])
			var mine: bool = TBChron.involves(e, me)
			if k == "war" and mine: heard = "war"
			elif heard != "war" and mine and k in ["peace", "ally", "marriage", "white"]: heard = "bell"
			elif heard == "" and k in ["event", "ruler"]: heard = "event"
	if heard != "": sfx.play(heard)
	if not _is_hotseat() and me > 0 and g.human[me] != 0:                                  # the book belongs to one player: around one screen nobody's is written
		var rank0: int = TBHonours.rank(cfg)[0]
		if g.turn > _counted_turn: _counted_turn = g.turn; TBHonours.turn_played(g, cfg)
		for c in _cheers.get(me, []): if String(c["kind"]) == "deed": c["fresh"] = TBHonours.record_deed(g, cfg, String(c["id"]))
		earned.append_array(TBHonours.on_state(g, cfg))
		_medal_notes(TBHonours.record(g, cfg, earned))
		var rk: int = TBHonours.rank(cfg)[0]
		if rk > rank0: _laurels.add("crown", 3, T.call("gl_rank"), T.call("rank_%d" % rk), T.call("gl_rank_up", {"n": T.call("rank_%d" % rk)}))
		_save_cfg()
	hud.report_flush(g.battle_fx.size())            # one Turn report chip instead of a toast per line; crises are alert chips (state-based)
	if g.trim_log(): _log_idx = g.log.size()

# ---------------------------------------------------------------- persistence
func _save_slot(slot: String) -> void:
	if TBSave.save(g, slot): hud.toast(T.call("saved"), false, "save")

## the autosave (serialising the whole game and writing the file) waits a few frames so the new turn appears first; skipped when another turn already started
func _autosave_soon() -> void:
	var t := g.turn
	get_tree().create_timer(0.35).timeout.connect(func(): if g != null and not _busy and mode == "game" and g.turn == t: _autosave())

var _auto_rev := 0             # how often the autosave was written; _turn_rev = when the running turn began
var _turn_rev := 0
## the game on screen is being left (the title, a new game): what was ordered since the turn began goes with the autosave, and an online game is taken leave of
func _leave_game() -> void:
	if mode == "game" and g != null and not mp.in_game and not _busy and not g.over and g.human_id > 0: _autosave()
	mp.part()

func _autosave() -> void:
	_auto_rev += 1
	TBSave.save(g, "auto")

func _load_slot(slot: String) -> void:
	ages.rest()
	var ng := TBSave.load_game(world, slot)
	if ng == null: return
	_enter_loaded(ng, true)

## put a loaded game on screen (the title's Continue dive passes fly = false and steers the camera itself)
func _enter_loaded(ng: TBGame, fly: bool) -> void:
	if _dive_block != null and is_instance_valid(_dive_block): _dive_block.queue_free()
	_dive_block = null
	mp.part()
	TBFlags.cur_era = g_era(ng)
	g = ng; mode = "game"; _enter_game_visuals(); _spin = false; _clear_overlay(); _log_idx = g.log.size()
	TBLenses.dark_land = true
	map.set_mode(0 if cfg["view"] == "globe" else 1)
	TBLenses.dark_land = true
	map.setup(g); map.repaint_all()
	hud.seat_tag = ""
	hud.g = g; hud.visible = true; hud.build(); hud.refresh()
	if fly: _fly_to_capital(g)
	_select(-1)
	if _is_hotseat(): _hot_switch(g.human_id, false)

## phones kill backgrounded apps: save when paused / losing focus
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if mode == "game" and g != null and not _busy and not mp.in_game:
			_autosave()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: _on_back()

var _exit_armed := false

## Android Back / Esc / X share one stack (P-20): tooltip, order, the top panel or dialog, selection, then the menu; the title asks twice before quitting.
## An unanswered event, game over or pass-device curtain swallows Back. HUD / order code may define `_cancel_order_back() -> bool` to take step 2.
func _on_back() -> void:
	var res := TBPanel.pop(_overlay)
	if res == "locked":
		if hud != null and hud.visible: hud.toast(T.call("choose_option"), true)
		return
	if res != "none": return
	var legacy: Node = null                                  # multiplayer dialogs still use the old container
	for c in _overlay.get_children():
		if c is ColorRect and c.has_meta("tb_modal") and not c.is_queued_for_deletion(): legacy = c
	if legacy != null: legacy.queue_free(); return
	if has_method("_cancel_order_back") and bool(call("_cancel_order_back")): return
	match mode:
		"menu":
			if _exit_armed: get_tree().quit(); return
			_exit_armed = true
			_title_toast(T.call("press_back_again"))
			get_tree().create_timer(2.0).timeout.connect(func(): _exit_armed = false)
		"pick":
			if _pick_flow != null and is_instance_valid(_pick_flow) and _pick_flow.pop(): return
			_open_era_picker()
		"mp_lobby": show_menu()
		"game":
			if panel.visible: panel.back()
			else: _open_game_menu()

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_Z and (e.ctrl_pressed or e.meta_pressed) and mode == "game":
		_undo_last(); get_viewport().set_input_as_handled(); return
	if e.is_action_pressed("ui_cancel") and not e.is_echo():
		_on_back(); get_viewport().set_input_as_handled()

## a short slip over the title (the HUD toast is not available there)
func _title_toast(text: String) -> void:
	var pc := TBAlertTicker.InfoRow.new(); pc.mouse_filter = Control.MOUSE_FILTER_IGNORE; pc.focus_mode = Control.FOCUS_NONE; pc.closable = false
	pc.set_msg(text, "report", "", "info")
	var w: float = pc.own_w(minf(420.0, _overlay.size.x - 32.0)); var h: float = pc.measure(w)
	pc.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pc.offset_left = -roundf(w * 0.5); pc.offset_right = pc.offset_left + w; pc.offset_bottom = -90.0; pc.offset_top = -90.0 - h
	_overlay.add_child(pc)
	pc.arrive(); TBFx.tween(pc, {"modulate:a": 1.0}, 0.2, TBFx.LIGHT, {"modulate:a": 0.0})
	get_tree().create_timer(2.4).timeout.connect(pc.queue_free)

func _update_perf(delta: float) -> void:
	if not cfg.get("perf", false):
		if _perf_label != null: _perf_label.visible = false
		return
	if _perf_label == null:
		_perf_label = K.label("", 9, K.GOLD2); _perf_label.add_theme_font_override("font", K.mono())
		_perf_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); _perf_label.offset_left = 6; _perf_label.offset_right = 306; _perf_label.offset_top = -13; _perf_label.offset_bottom = -1
		_perf_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT; _perf_label.z_index = 100; _perf_label.modulate.a = 0.7; _perf_label.mouse_filter = Control.MOUSE_FILTER_IGNORE      # a thin line in the bottom-left corner, under the minimap
		add_child(_perf_label)
	_perf_label.visible = true
	_perf_t += delta
	if _perf_t < 0.5: return
	_perf_t = 0.0
	var ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_perf_label.text = "%d fps · %.0f ms" % [Engine.get_frames_per_second(), ms] + (" · turn %d ms" % _turn_ms if _turn_ms > 0 else "")        # (map tier, scale and memory are for a debug build: --verbose)

func _process(delta: float) -> void:
	_update_perf(delta)
	_title_power()
	_music_t += delta
	if _music_t >= 1.0: _music_t = 0.0; _music_tick()
	_place_tip()
	if map.labels != null:
		var named: bool = mode != "menu" or (g != null and g.human_id == 0 and _title_wide)            # the title names the countries of its ages, never the armies of a game that was left
		if map.labels.visible != named: map.labels.visible = named
	if mode == "menu" and not _land_named(delta) and _spin and K.spin_ok():           # Reduce motion: the title globe stays still
		map.lon0 += delta * _spin_rate
		map._push_view()
		if is_instance_valid(_bezel): _bezel.queue_redraw()

var music: TBMusic
var _music_t := 0.0

## once a second: the score follows the game. Title: its theme; pick screen: the age that is being chosen; a running game: the age of its year, peace, or war while the human is at war; the game over: victory
## or defeat, played once. The sea bed plays in a game only.
func _music_tick() -> void:
	if music == null: return
	var m := "title"; var sea := false; var yr := 1914
	if g != null and (mode == "game" or mode == "pick" or mode == "replay"):
		yr = g.year; m = "peace"
		if mode == "game":
			sea = not g.over
			if g.over: m = "victory" if g.winner == g.human_id else "defeat"
			elif g.human_id > 0 and g.at_war(g.human_id): m = "war"
	music.set_mood(m, yr); music.set_sea(sea); music.tick()

# ---------------------------------------------------------------- multiplayer hooks (called by TBMpController)
func enter_mp_game(game: TBGame, nation: int) -> void:
	ages.rest()
	TBFlags.cur_era = g_era(game)
	g = game; mode = "game"; _enter_game_visuals(); _spin = false; _clear_overlay(); _log_idx = g.log.size()
	TBLenses.dark_land = true
	map.set_mode(0 if cfg["view"] == "globe" else 1)
	g.human_id = nation
	TBLenses.dark_land = true
	map.setup(g); map.repaint_all()
	var cap := g.capital_of[nation]
	if cap >= 0: map.fly_to(world.vlon[cap], world.vlat[cap], 2.2)
	hud.g = g; hud.visible = true; hud.build(); hud.refresh(); _select(-1)

## the line was down and the server has sent the world anew: everything that looked at the old one is closed
func mp_world(game: TBGame) -> void:
	g = game; _clear_overlay(); _clear_attack_marks(); _set_move_from(-1); _log_idx = g.log.size()
	map.setup(g); map.repaint_all()
	_shown_events.clear()
	hud.g = g; hud.refresh(); _select(-1); show_events()

func leave_mp() -> void:
	mp.leave()
