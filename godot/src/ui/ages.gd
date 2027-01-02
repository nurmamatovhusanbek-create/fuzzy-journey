## The thirteen worlds behind the title. An age is a whole game as it stands on its first day (TBGame), built on a worker thread while the globe turns, with the arms of its nations
## read from disk on the same thread: when the globe passes from one age into the next nothing is left to work out. The nation pick takes the very game that stood on the globe.
## Only one is built at a time, and only the last few are kept (about 5 MB each).
class_name TBAges
extends Node

const KEEP := 5
signal built(id: String)
var world: TBWorld
var _have: Dictionary = {}                 # id -> TBGame, oldest first
var _queue: Array = []
var _task := -1
var _out: Array = []                       # what the worker leaves: [id, TBGame, Image: the sheet of arms]
var _opts: Dictionary = {}                 # the opening a new game would get: {"difficulty", "aggression"}

static var world0: TBWorld                 # what the loading screen has read for the title (src/boot/boot.gd)
static var booted := false                # the title comes up under the loading screen: the wordmark and the painting are already there
static var first: TBGame                   # the age the loading screen made before the title was there

## the age the title opens with: your campaign's, the last one chosen, and for a first visit the oldest: the story runs from there
const HOME := "modern"                                   # the world on the title: today's, with every country of it

static func order() -> Array:
	var o: Array = TBNewGame.ERAS.duplicate()
	o.sort_custom(func(a: String, b: String) -> bool: return TBNewGame.ERA_YEAR[a] < TBNewGame.ERA_YEAR[b])
	return o
static func next_of(id: String, step: int = 1) -> String:
	var o := order(); return o[posmod(o.find(id) + step, o.size())]

static func seed_now() -> int:
	var env := OS.get_environment("TB_SEED")
	return int(env) if env != "" else (int(Time.get_unix_time_from_system()) & 0x7fffffff | 1)
static func make(w: TBWorld, id: String, opts: Dictionary) -> TBGame:
	var era := TBWorld.load_era("res://data", id) if id != "modern" else {}
	return TBGame.new(w, era, {"seed": opts.get("seed", seed_now()), "difficulty": opts.get("difficulty", "normal"), "aggression": opts.get("aggression", 1)})

## the rules a game would be opened with now: an age built under others is not handed out as a game
func set_opts(difficulty: String, aggression: int) -> void: _opts = {"difficulty": difficulty, "aggression": aggression}

func put(id: String, g: TBGame) -> void:
	_have.erase(id); _have[id] = g
	while _have.size() > KEEP: _have.erase(_have.keys()[0])
func has(id: String) -> bool: return _have.has(id)
func peek(id: String) -> TBGame:
	if not _have.has(id): return null
	var g: TBGame = _have[id]; _have.erase(id); _have[id] = g; return g

## ask for an age; `now` puts it before whatever else waits. `built` tells when it is there (at once if it already is)
func ask(id: String, now: bool = false) -> void:
	if _have.has(id): built.emit.call_deferred(id); return
	_queue.erase(id)
	if now: _queue.push_front(id)
	else: _queue.append(id)
	_next()

func _next() -> void:
	if _task >= 0 or _queue.is_empty() or world == null: return
	var id: String = _queue.pop_front(); var w := world; var o := _opts.duplicate(); var out := _out
	_task = WorkerThreadPool.add_task(func() -> void:
		out.append([id, make(w, id, o), TBGlobeFlags.read(id), TBFlagLand.read(id)]), false, "an age for the title")

func _process(_dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): _take()
func _take() -> void:
	WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	for r in _out:
		put(r[0], r[1]); TBGlobeFlags.give(r[0], r[2]); TBFlagLand.give(r[0], r[3]); built.emit.call_deferred(r[0])
	_out.clear(); _next()

## nothing may be built while the game itself reads or makes a world: wait for the one in hand and drop the rest
func rest() -> void:
	_queue.clear()
	if _task >= 0: _take()

## the age as a game to play: the one that stands on the globe if it was made under the same rules, else a fresh one
func game(id: String, difficulty: String, aggression: int) -> TBGame:
	rest()
	var g := peek(id)
	if g != null and g.difficulty == difficulty and g.aggr_level == aggression and g.turn <= 1 and OS.get_environment("TB_SEED") == "": _have.erase(id); return g
	return make(world, id, {"difficulty": difficulty, "aggression": aggression})

func forget() -> void: rest(); _have.clear()
func _exit_tree() -> void: rest()
