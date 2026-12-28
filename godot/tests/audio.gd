extends SceneTree
## Every cue and every piece of the score is there, sounds, has a sane length and starts at once; the ages cover every year; a tap gives way to what it caused.
var fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1; print("FAIL ", what)
func _init() -> void:
	var a := TBAudio.new(); root.add_child(a)
	await process_frame; await process_frame
	for nm in TBAudio.CUES:
		_check(a._snd.has(nm), "cue '%s' is there" % nm)
		if not a._snd.has(nm): continue
		var s: AudioStreamOggVorbis = a._snd[nm]
		_check(not s.loop and s.get_length() >= 0.3 and s.get_length() < 5.0, "cue '%s' is played once and short (%.2f s)" % [nm, s.get_length()])
		a.play(nm)
	for nm in TBAudio.DUCK: _check(TBAudio.CUES.has(nm), "ducking names a real cue: " + nm)
	for nm in TBHud.ALERT_CUES.values(): _check(TBAudio.CUES.has(nm), "an alert names a real cue: " + String(nm))
	# every sfx.play("x") / cue("x") in the interface names a cue that exists
	var re := RegEx.new(); re.compile("(?:sfx\\.play|cue|cue\\.emit)\\(\"([a-z_]+)\"")
	for f in DirAccess.get_files_at("res://src/ui"):
		if not f.ends_with(".gd"): continue
		for m in re.search_all(FileAccess.get_file_as_string("res://src/ui/" + f)): _check(TBAudio.CUES.has(m.get_string(1)) or m.get_string(1) == "name", "%s plays a real cue: %s" % [f, m.get_string(1)])
	# the score
	for y in [-500, -218, 117, 499, 500, 1096, 1479, 1492, 1804, 1850, 1914, 1945, 1946, 2024, 2400]:
		for md in ["peace", "war"]: _check(ResourceLoader.exists(TBMusic.DIR + TBMusic.track_for(md, y) + ".ogg"), "a piece for %s in %d" % [md, y])
	for tr in ["title", "victory", "defeat"]: _check(ResourceLoader.exists(TBMusic.DIR + tr + ".ogg"), "a piece: " + tr)
	for ag in TBMusic.AGES:
		var pc: AudioStream = TBMusic._stream(TBMusic.DIR + String(ag[0]) + ".ogg")
		_check(pc.get_length() > 50.0 and (pc as AudioStreamOggVorbis).loop, "%s loops (%.0f s)" % [ag[0], pc.get_length()])
	_check(TBAudio.clash_of(1096) == "clash" and TBAudio.clash_of(1804) == "clash_gun" and TBAudio.clash_of(1939) == "clash_mod", "a battle sounds like its time")
	# a tap that causes something is not heard
	a.play("tap"); var tp: AudioStreamPlayer = a._tap_ply; a.play("open")
	_check(not tp.playing, "a tap gives way to the window it opens")
	print("AUDIO ", "OK" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
