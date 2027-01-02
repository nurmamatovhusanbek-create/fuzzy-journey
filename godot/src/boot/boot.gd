## The loading screen, and the first thing that is ever drawn. It is the title before the world is in it: the same painting, the same wordmark, the same great ring in the same place,
## so that when everything has been read the globe comes up inside the ring and the menu beside it without a cut. Along the ring runs history from 218 BC to 2024: the part that is
## done is bright, and the year at the ring's index runs with it.
## It must be on screen at once, so it refers to nothing but the colours (TBTokens), the words (TBI18n) and the font files; the game itself is read on other threads meanwhile:
## first its scripts, then the world and the age the title opens with (TBAges.first, TBAges.world0). Nothing here waits for show.
extends Control

const MAIN := "res://src/ui/main.tscn"
const AGES := [["ancient", -218], ["roman", 117], ["medieval", 1096], ["mongol", 1300], ["timurid", 1400], ["discovery", 1492], ["gunpowder", 1700], ["napoleonic", 1804], ["victorian", 1850], ["ww1", 1914], ["ww2", 1939], ["coldwar", 1947], ["modern", 2024]]
## the painting, lit as the title lights it (globe.gdshader, space())
const PAINT := "shader_type canvas_item; render_mode unshaded;
uniform vec2 box = vec2(1280.0, 720.0); uniform vec3 globe = vec3(1222.0, 740.0, 690.0); uniform float y = 0.5;
void fragment() {
	vec2 ts = 1.0 / TEXTURE_PIXEL_SIZE; float k = max(box.x / ts.x, box.y / ts.y); vec2 s = box / (ts * k); vec2 f = UV;
	vec3 b = texture(TEXTURE, vec2(0.5, y) * (1.0 - s) + f * s).rgb; float r = length(f * box - globe.xy) / globe.z;
	float lit = mix(0.30, 0.74, smoothstep(0.02, 0.46, f.x)) * mix(0.62, 1.0, smoothstep(1.02, 0.62, f.y));
	COLOR = vec4(b * lit * mix(0.58, 1.0, smoothstep(1.0, 1.55, r)), COLOR.a);
}"

var _cfg := ConfigFile.new()
var _paint: TextureRect
var _word: Label
var _caps: FontFile
var _body: FontFile
var _ital: FontFile
var _tip := ""
var _p := 0.0                       # how far it shows, 0..1
var _goal := 0.0
var _t := 0.0
var _est := 2.5                     # seconds the scripts took the last time on this machine
var _stage := 0                     # 0 scripts, 1 the world, 2 the title is being put up, 3 done
var _task := -1
var _out: Array = []
var _splash: Texture2D              # the engine's own start picture, which gives way to the painting
var _calm := false
var _words := 1.0                   # the year, the ages and the advice: they leave before the menu comes up in their place

## a setting of the kind and range it should have, or the one the game comes with: this is the first screen, and a spoilt file must not keep it dark
func _opt(k: String, by: Variant) -> Variant: return TBCfgGuard.accept(k, _cfg.get_value("tb", k, by), by)

func _ready() -> void:
	_cfg = TBCfgGuard.read_file()
	TBI18n.load_lang(_opt("lang", "en"))
	_calm = _opt("reduce_motion", false) or _opt("fx", "full") == "off"
	var hc: bool = _opt("hc", "off") != "off"
	var mem := ConfigFile.new(); mem.load("user://boot.cfg"); _est = clampf(float(TBCfgGuard.accept("scripts", mem.get_value("boot", "scripts", 2.5), 2.5)), 0.2, 30.0)
	_caps = _face("caps-latin-700-normal", ["caps-cyrillic-700-normal", "title-latin-ext-800-normal"])
	_body = _face("title-latin-700-normal", ["title-latin-ext-700-normal", "title-cyrillic-700-normal"])
	_ital = _face("title-latin-500-italic", ["title-latin-ext-500-italic", "title-cyrillic-500-italic"])
	if _opt("tips", true):                                                # one line of the Advisor's (the switch in Settings turns them off)
		var lines: Array = (TBI18n._dicts["en"] as Dictionary).keys().filter(func(k: String) -> bool: return k.begins_with("advice_"))
		_tip = TBI18n.T(lines[int(Time.get_unix_time_from_system()) % lines.size()])
	_splash = load("res://assets/icons/splash_384.png")
	if not hc:
		var im := Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://data/art/an_carthage2.0.pic")) == OK:
			_paint = TextureRect.new(); _paint.texture = ImageTexture.create_from_image(im); _paint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _paint.set_anchors_preset(Control.PRESET_FULL_RECT)
			var sh := Shader.new(); sh.code = PAINT; var mt := ShaderMaterial.new(); mt.shader = sh; mt.set_shader_parameter("y", 0.6); _paint.material = mt
			_paint.show_behind_parent = true; add_child(_paint)
	_word = Label.new(); _word.add_theme_font_override("font", _caps); _word.add_theme_color_override("font_color", TBTokens.c("cream")); _word.add_theme_constant_override("outline_size", 4)
	_word.add_theme_color_override("font_outline_color", TBTokens.ca("table", 0.9)); add_child(_word)
	resized.connect(_layout); _layout()
	if ResourceLoader.load_threaded_request(MAIN) != OK: _stage = -1                             # no threads here: read it in place once this screen has been seen
	set_process(true)

static func _face(file: String, more: Array) -> FontFile:
	var f: FontFile = (load("res://assets/fonts/%s.woff2" % file) as FontFile).duplicate(); f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	for m in more:
		var g: FontFile = (load("res://assets/fonts/%s.woff2" % m) as FontFile).duplicate(); g.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED; f.fallbacks.append(g)
	return f

## the same test and the same numbers as the title's (main.gd _title_layout, _pose "front")
func _wide() -> bool: return size.y / size.x < 0.77 and size.y > 300.0
func _ring() -> Vector3:
	var c := Vector2(size.x * 0.955, size.y * 1.028); return Vector3(c.x, c.y, minf(size.y * 0.958, (c.x - size.y * 0.5) / 1.2))

func _layout() -> void:
	if _word == null or size.x < 2.0: return
	var u: float = size.y / 720.0; var wide := _wide(); var r := _ring()
	if _paint != null:
		var mt: ShaderMaterial = _paint.material; mt.set_shader_parameter("box", size); mt.set_shader_parameter("globe", r if wide else Vector3(size.x * 0.5, size.y * 0.5, size.y * 0.3))
	var lines: Array = ["Terra", "Bellum"]; var z: int = int(74.0 * u) if wide else int(minf(size.x / 9.0, 64.0 * u))
	if wide:
		for l in lines:
			while z > 14 and _caps.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x > 270.0 * u * 1.25: z -= 1
	_word.add_theme_font_size_override("font_size", z); _word.add_theme_constant_override("line_spacing", int(-34.0 * u) if wide else 0)
	_word.text = "\n".join(lines) if wide else " ".join(lines); _word.reset_size()
	_word.position = Vector2(52.0 * u, 50.0 * u) if wide else ((size - _word.size) * Vector2(0.5, 0.36)).round()
	queue_redraw()

func _process(dt: float) -> void:
	_t += minf(dt, 0.1)
	match _stage:
		-1:
			if _t > 0.15: _stage = 0; _begin_world(load(MAIN))
		0:
			_goal = 0.64 * (1.0 - exp(-_t / _est * 1.9))
			var st := ResourceLoader.load_threaded_get_status(MAIN)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				var mem := ConfigFile.new(); mem.set_value("boot", "scripts", _t); mem.save("user://boot.cfg")
				_begin_world(ResourceLoader.load_threaded_get(MAIN))
			elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS: _begin_world(load(MAIN))
		1:
			_goal = minf(0.90, _goal + dt * 0.5)
			if WorkerThreadPool.is_task_completed(_task): WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _stage = 2; _goal = 0.94
		2:
			if _p > 0.90 or _t > 0.3: _put_up()
	_p = lerpf(_p, _goal, 1.0 - exp(-dt * 9.0))
	queue_redraw()

var _scene: PackedScene
func _begin_world(sc: PackedScene) -> void:
	_scene = sc; _stage = 1; _t = 0.0
	if sc == null: push_error("the game could not be read"); _stage = 4; return
	var out := _out; var opts := {"difficulty": _opt("difficulty", "normal"), "aggression": _opt("aggression", 1)}
	var mine := {"era": _opt("era", "modern"), "tutorial": _opt("tutorial", false)}
	_task = WorkerThreadPool.add_task(func() -> void:
		var ages: GDScript = load("res://src/ui/ages.gd"); var deeds: GDScript = load("res://src/engine/deeds.gd")          # by path: naming the classes here would read the whole game before this screen is drawn
		var w = load("res://src/engine/world.gd").load_from("res://data"); deeds.ensure(); deeds.continent(w, 0)
		var id: String = ages.HOME; opts["seed"] = ages.seed_now()
		out.append_array([w, ages.make(w, id, opts), id, load("res://src/render/globe_flags.gd").read(id), load("res://src/render/flag_land.gd").read(id)]), true, "the first world")

func _put_up() -> void:
	_stage = 3
	var ages: GDScript = load("res://src/ui/ages.gd")
	ages.world0 = _out[0]; ages.first = _out[1]; ages.booted = true; load("res://src/render/globe_flags.gd").give(_out[2], _out[3]); load("res://src/render/flag_land.gd").give(_out[2], _out[4]); _out.clear()
	var main: Control = _scene.instantiate(); var root := get_tree().root
	root.add_child(main); root.move_child(main, get_index()); get_tree().current_scene = main
	_goal = 1.0
	await get_tree().process_frame
	await get_tree().process_frame                                                   # the title has been drawn once under this screen
	if _calm: queue_free(); return
	var tw := create_tween(); tw.tween_property(self, "_words", 0.0, 0.22); tw.tween_property(self, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT); tw.tween_callback(queue_free)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## the year at a share of the way through history: the ages stand at equal steps
func _year_at(k: float) -> int:
	var f: float = clampf(k, 0.0, 1.0) * float(AGES.size() - 1); var i: int = mini(int(f), AGES.size() - 2); var y: int = roundi(lerpf(AGES[i][1], AGES[i + 1][1], f - float(i))); return y if y != 0 else 1

func _say(f: Font, at: Vector2, t: String, z: int, col: Color, right: bool = false) -> void:
	var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x; var p := Vector2(at.x - (w if right else 0.0), at.y).round()
	draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 6, TBTokens.with_a(TBTokens.P_NIGHT, 0.55 * col.a)); draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, z, col)

func _draw() -> void:
	if _paint == null: draw_rect(Rect2(Vector2.ZERO, size), TBTokens.P_NIGHT)
	var u: float = size.y / 720.0; var bone := TBTokens.P_BONE; var n := AGES.size()
	if _wide():
		var r := _ring(); var c := Vector2(r.x, r.y); var rr: float = r.z * 1.115
		var a0: float = PI + asin((c.y - size.y) / rr); var a1: float = PI + asin(clampf((c.y - 44.0 * u) / rr, 0.0, 1.0))                       # from the foot of the screen to near where the ring leaves it at the top
		var now: float = lerpf(a0, a1, _p)
		draw_arc(c, rr, 0.0, TAU, 220, TBTokens.with_a(bone, 0.36), 1.2, true)
		draw_arc(c, rr, a0, now, 160, TBTokens.with_a(bone, 0.85), 1.6, true)
		for i in 180:                                                                # the ring's own scale: a tick every 2 degrees
			var ang: float = PI + float(i) * TAU / 180.0
			if ang > a1 + 0.5: break
			var d := Vector2.from_angle(ang); var long: bool = i % 5 == 0
			draw_line(c + d * rr, c + d * (rr + r.z * (0.034 if long else 0.016)), TBTokens.with_a(bone, 0.9 if ang <= now else 0.4), 1.2, true)
		var zs: int = maxi(12, int(12.0 * u))
		for i in n:                                                                  # the thirteen ages along it, lit one after another
			var ang: float = lerpf(a0, a1, (float(i) + 0.5) / float(n)); var d := Vector2.from_angle(ang); var on: float = clampf((_p * float(n) - float(i) - 0.5) * 3.0 + 1.0, 0.0, 1.0)
			var at := c + d * rr; var s: float = 4.0 * u; var t := d.orthogonal()
			draw_colored_polygon(PackedVector2Array([at - d * s, at + t * s, at + d * s, at - t * s]), TBTokens.with_a(TBTokens.P_EDGE.lerp(TBTokens.P_BRASS_HI, on), 1.0))
			var y: String = TBI18n.year(AGES[i][1], true); _say(_body, c + d * (rr + r.z * 0.055) + Vector2(0.0, 4.0 * u), y, zs, TBTokens.with_a(bone, lerpf(0.62, 1.0, on) * _words), true)
		var hd := Vector2.from_angle(now); var hp := c + hd * rr; var ht := hd.orthogonal()
		draw_colored_polygon(PackedVector2Array([hp + hd * 20.0 * u + ht * 7.0 * u, hp + hd * 4.0 * u, hp + hd * 20.0 * u - ht * 7.0 * u]), TBTokens.P_BRASS_HI)
		_say(_caps, Vector2(52.0 * u, 300.0 * u), TBI18n.year(_year_at(_p)), int(50.0 * u), TBTokens.with_a(bone, _words))
		_tip_at(Vector2(52.0 * u, size.y - 40.0 * u), 330.0 * u, maxi(15, int(17.0 * u)))
	else:
		var w: float = minf(size.x * 0.8, 520.0 * u); var x0: float = (size.x - w) * 0.5; var y0: float = _word.position.y + _word.size.y + 30.0 * u
		draw_line(Vector2(x0, y0), Vector2(x0 + w, y0), TBTokens.with_a(bone, 0.25), 1.2, true); draw_line(Vector2(x0, y0), Vector2(x0 + w * _p, y0), bone, 1.6, true)
		for i in n: draw_line(Vector2(x0 + w * i / float(n - 1), y0), Vector2(x0 + w * i / float(n - 1), y0 - 8.0 * u), TBTokens.with_a(bone, 0.9 if _p * float(n - 1) >= float(i) else 0.25), 1.2, true)
		var ys: String = TBI18n.year(_year_at(_p)); var z: int = maxi(18, int(26.0 * u)); _say(_caps, Vector2((size.x - _caps.get_string_size(ys, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x) * 0.5, y0 + 40.0 * u), ys, z, TBTokens.with_a(bone, _words))
		_tip_at(Vector2(x0, size.y - 24.0 * u), w, maxi(14, int(15.0 * u)))
	var sp: float = 1.0 - clampf(float(Time.get_ticks_msec() - _born) / 350.0, 0.0, 1.0) if not _calm else 0.0                # the engine's start picture goes down over the painting
	if sp > 0.0 and _splash != null:
		var px: float = size.x / maxf(1.0, float(get_window().size.x)); var s2 := _splash.get_size() * px
		draw_rect(Rect2(Vector2.ZERO, size), TBTokens.with_a(TBTokens.P_NIGHT, sp)); draw_texture_rect(_splash, Rect2((size - s2) * 0.5, s2), false, TBTokens.with_a(bone.lerp(TBTokens.BZ_IVORY, 1.0), sp))
	if _word != null: _word.modulate.a = 1.0 - sp
var _born := Time.get_ticks_msec()

## a piece of advice at the foot, its last line on `at`
func _tip_at(at: Vector2, w: float, z: int) -> void:
	if _tip == "": return
	var h: float = _ital.get_multiline_string_size(_tip, HORIZONTAL_ALIGNMENT_LEFT, w, z).y; var p := Vector2(at.x, at.y - h + _ital.get_ascent(z)).round()
	draw_multiline_string_outline(_ital, p, _tip, HORIZONTAL_ALIGNMENT_LEFT, w, z, -1, 6, TBTokens.with_a(TBTokens.P_NIGHT, 0.55 * _words)); draw_multiline_string(_ital, p, _tip, HORIZONTAL_ALIGNMENT_LEFT, w, z, -1, TBTokens.with_a(TBTokens.P_BONE, _words))
