## The sound cues: short pieces rendered offline by tools/audio_cues.py (wood, paper and coin for the interface; drums, horns, bells and steel for the world; everything in the key of the score).
class_name TBAudio
extends Node

## Buses (A11Y-AUD-001): Master (+ limiter, AUD-003) and the Music / SFX / UI children, each with its own 0-100 % slider (default 80).
## Cues: what a hand touches is a UI sound, everything else SFX; Music carries the score (TBMusic).
const BUSES := ["Music", "SFX", "UI"]
const DIR := "res://assets/sfx/"
const CUES := ["tap", "select", "open", "close", "page", "coin", "deny", "build", "recruit", "march", "stamp", "decree", "turn", "event", "alert", "war", "win", "clash", "clash_gun", "clash_mod",
	"gain", "loss", "defeat", "bell", "low", "coalition", "capital", "unrest", "offer", "research"]
const UI_CUES := ["tap", "select", "open", "close", "page", "coin", "deny"]
const DUCK := {"coalition": 2.0, "capital": 1.8, "unrest": 0.8, "offer": 0.2, "turn": 0.6, "event": 0.8, "war": 2.0, "win": 1.4, "stamp": 0.6, "clash": 0.9, "clash_gun": 1.4, "clash_mod": 1.6,
	"gain": 0.6, "loss": 0.8, "defeat": 2.4, "bell": 1.0, "decree": 0.5, "recruit": 0.6}      # cues that pull the music down (seconds held): E4
const GIVES_WAY_MS := 70                      # a tap that opens a window or gives an order is heard as that, not as both
const LEVEL_DB := -8.0
var enabled := true
static var inst: TBAudio                      # the game's one sound player; TBAudio.cue("name") plays a cue from anywhere (nothing when sound is off / there is no player)
var _snd := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _tap_at := -1000
var _tap_ply: AudioStreamPlayer

static func cue(name: String) -> void:
	if inst != null and is_instance_valid(inst): inst.play(name)

## the sound of a battle in its time: steel, a volley and a gun, artillery
static func clash_of(year: int) -> String:
	return "clash" if year < 1520 else ("clash_gun" if year < 1900 else "clash_mod")

func _ready() -> void:
	inst = self
	setup_buses()
	for i in 8:
		var p := AudioStreamPlayer.new(); p.volume_db = LEVEL_DB; add_child(p); _players.append(p)
	_build.call_deferred()

## idempotent: creates the missing buses and the Master limiter
static func setup_buses() -> void:
	for nm in BUSES:
		if AudioServer.get_bus_index(nm) < 0:
			AudioServer.add_bus()
			var i: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nm); AudioServer.set_bus_send(i, "Master")
	var has_lim := false
	for e in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, e) is AudioEffectLimiter: has_lim = true
	if not has_lim: AudioServer.add_bus_effect(0, AudioEffectLimiter.new())

## percent 0-100 -> bus volume (0 = silent); name is Master / Music / SFX / UI
static func set_volume(bus_name: String, percent: float) -> void:
	var i: int = AudioServer.get_bus_index(bus_name)
	if i < 0: return
	var lin: float = clampf(percent / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(i, lin <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(lin, 0.0001)))

## apply cfg vol_master / vol_music / vol_sfx / vol_ui (default 80)
static func apply_volumes(cfg: Dictionary) -> void:
	set_volume("Master", float(cfg.get("vol_master", 80)))
	set_volume("Music", float(cfg.get("vol_music", 80)))
	set_volume("SFX", float(cfg.get("vol_sfx", 80)))
	set_volume("UI", float(cfg.get("vol_ui", 80)))

func _build() -> void:
	for nm in CUES:
		var s: AudioStream = load(DIR + nm + ".ogg") as AudioStream
		if s != null: _snd[nm] = s

func play(name: String) -> void:
	if not enabled or not _snd.has(name) or _players.is_empty(): return
	var now: int = Time.get_ticks_msec()
	if name != "tap" and _tap_ply != null and now - _tap_at < GIVES_WAY_MS: _tap_ply.stop()
	var p := _players[_next]; _next = (_next + 1) % _players.size()
	if name == "tap": _tap_ply = p; _tap_at = now
	elif p == _tap_ply: _tap_ply = null
	p.bus = "UI" if name in UI_CUES else "SFX"
	p.pitch_scale = randf_range(0.96, 1.04) if name in ["tap", "select", "coin", "build", "march", "clash", "clash_gun", "clash_mod"] else 1.0       # the small and the noisy ones are never twice the same; what has a pitch keeps it
	p.stream = _snd[name]; p.play()
	if DUCK.has(name): TBMusic.duck_for(float(DUCK[name]))
