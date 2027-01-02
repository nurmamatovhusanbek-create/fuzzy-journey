## Generals: a named commander at the head of one army stack. rules >= 1 only.
## gen[p] packs  skill (bits 0-3, 1..5) | name index (bits 4-10) | victories toward the next star (bits 11-13) | character (bits 14-17, 0 = none: a commander from an old save)
##   | the rest of the name index (bits 18-27). Names below REAL are the single names of old saves (rn_); from REAL on he is a man of history (data/commanders.json, in the order of that file); from TBPeople.MEN on an invented man of his people.
## Rolls derive from a hash of (seed, nation, province, turn), so the main RNG stream is untouched.
class_name TBGenerals
extends RefCounted

const MAX_SKILL := 5
const MIN_ARMY := 12
static func min_army(g: TBGame) -> int: return g.au(float(MIN_ARMY))
const WINS_PER_STAR := 3
const POWER := 0.06            # +6 % combat strength per star

## what a commander is known for: one thing he does better than others (TBTactics reads it). Chosen with him, kept for life
const STORMER := 1                # storms cost him fewer men
const RAIDER := 2                 # his raids kill more
const HILLMAN := 3                # rough ground does not slow his attacks
const ROCK := 4                   # stronger in defence
const ENGINEER := 5               # walls fall a turn sooner
const PROVIDER := 6               # his army never goes hungry in foreign land
const PURSUER := 7                # half as many of the beaten get away
const TIRELESS := 8               # tires half as fast
const TACTICIAN := 9              # makes more of a flank
const TRAITS := 9
static var TRAIT_IDS: Array = ["", "stormer", "raider", "hillman", "rock", "engineer", "provider", "pursuer", "tireless", "tactician"]
const ROCK_MUL := 1.15
const CHOICES := 3                # candidates who present themselves
const CHOICES_TURNS := 8          # ...and wait this many turns before others come

static func trait_of(g: TBGame, p: int) -> int:
	var t: int = (g.gen[p] >> 14) & 15
	return t if t <= TRAITS else 0
static func skill(g: TBGame, p: int) -> int: return g.gen[p] & 15
static func name_idx(g: TBGame, p: int) -> int: return ((g.gen[p] >> 4) & 127) | (((g.gen[p] >> 18) & 1023) << 7)
static func wins(g: TBGame, p: int) -> int: return (g.gen[p] >> 11) & 7
static func pack(sk: int, nm: int, w: int, tr: int = 0) -> int: return (sk & 15) | ((nm & 127) << 4) | ((w & 7) << 11) | ((tr & 15) << 14) | (((nm >> 7) & 1023) << 18)

## the commanders of history: [{nat: [codes], from, to (years), s (stars), t (gift), n: [en, ru, uz]}]
const REAL := 256
static var _men: Array = []
static var _men_lock := Mutex.new()
static func men() -> Array:
	_men_lock.lock()
	if _men.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/commanders.json"))
		if d is Dictionary: _men = (d as Dictionary).get("men", [])
	_men_lock.unlock()
	return _men
static func name_text(idx: int) -> String:
	if idx < REAL: return TBI18n.T("rn_%d" % idx)
	if idx >= TBPeople.MEN: return TBPeople.man_name(idx)
	var l := men()
	if idx - REAL >= l.size(): return TBI18n.T("general")
	return String((l[idx - REAL]["n"] as Array)[maxi(0, ["en", "ru", "uz"].find(TBI18n.lang))])

static func display_name(g: TBGame, p: int) -> String:
	if g.gen[p] == 0: return ""
	return name_text(name_idx(g, p))

## strength multiplier of the general at p (1.0 when none, or on rules 0)
static func mul(g: TBGame, p: int) -> float:
	if g.gen.is_empty() or g.gen[p] == 0: return 1.0
	return 1.0 + POWER * skill(g, p)

## the commanders a nation has: the ones standing where its own armies are (it controls the province). Counting by who owns the land gave a nation the commanders
## of every army marching through it, and a big, much-visited realm ended with three times its cap.
static func count(g: TBGame, n: int) -> int:
	var c := 0
	for p in g.P:
		if g.gen[p] != 0 and g.controller(p) == n: c += 1
	return c

## how many commanders a nation can field: grows with the size of the realm and the ruler's martial skill
static func cap(g: TBGame, n: int) -> int:
	var mil: int = g.r_mil[n] if g.r_name[n] != "" else 3
	return clampi(1 + g.own_count(n) / 8 + (1 if mil >= 4 else 0), 1, 8)

static func cost(g: TBGame, n: int) -> int: return int(ceil(g.gu(n, float(50 + 15 * count(g, n)))))

static func _h(g: TBGame, n: int, p: int, salt: int) -> TBRng:
	var h: int = g.seed_value ^ TBRng.imul(n + 1, 0x9E3779B1) ^ TBRng.imul(p + 5, 0x85EBCA6B) ^ TBRng.imul(g.turn + 11, 0xC2B2AE35) ^ TBRng.imul(salt + 3, 0x27D4EB2F)
	var r := TBRng.new(h)
	r.next()
	return r

## the three who offer themselves to n now: [{skill, name, tr}], different men with different gifts, the same list for a few turns (waiting a turn does not roll new ones).
## Two of them are the great names of that country and those years where history has any; the third is a new man. Nobody who leads an army already, or has fallen, is offered
static func candidates(g: TBGame, n: int) -> Array:
	var used := {}
	for p in g.P: if g.gen[p] != 0 and g.controller(p) == n: used[name_idx(g, p)] = true
	if g.human[n] != 0:                                                          # only a player's fallen are written down
		for e in g.log: if String(e.get("kind", "")) == "general_fell" and int(e.get("a", 0)) == n: used[int(e.get("gn", -1))] = true
	var h: int = g.seed_value ^ TBRng.imul(n + 1, 0x9E3779B1) ^ TBRng.imul(g.turn / CHOICES_TURNS + 11, 0xC2B2AE35) ^ 0x27D4EB2F
	var r := TBRng.new(h)
	r.next()
	var out: Array = []
	var gifts := {}
	var real: Array = []
	var l := men(); var code: String = g.nat_code[n]
	for i in l.size():
		var m: Dictionary = l[i]
		if g.year >= int(m["from"]) and g.year <= int(m["to"]) and not used.has(REAL + i) and (m["nat"] as Array).has(code): real.append(i)
	while out.size() < CHOICES - 1 and not real.is_empty():
		var i: int = real.pop_at(r.randi_n(real.size())); var m: Dictionary = l[i]
		if gifts.has(int(m["t"])): continue
		gifts[int(m["t"])] = true
		out.append({"skill": int(m["s"]), "name": REAL + i, "tr": int(m["t"])})
	var f := TBPeople.of(g, n); var pool := TBPeople.men(f)
	for k in 80:
		if out.size() >= CHOICES: break
		var sk := 1 + r.randi_n(3 if out.is_empty() or int(out[0]["name"]) >= TBPeople.MEN else 2); var nm := TBPeople.man(f, r.randi_n(pool)); var tr := 1 + r.randi_n(TRAITS)
		if g.r_name[n] != "" and g.r_mil[n] >= 4 and sk < MAX_SKILL: sk += 1       # a martial ruler draws better men; a new man does not outshine the marshals beside him
		if gifts.has(tr) or (k < 60 and used.has(nm)): continue                     # a small pool of names may run out: then two men share one
		used[nm] = true; gifts[tr] = true
		out.append({"skill": sk, "name": nm, "tr": tr})
	return out

static func appoint(g: TBGame, n: int, p: int, k: int = 0) -> Dictionary:
	if p < 0 or p >= g.P or g.owner[p] != n or g.controller(p) != n: return {"ok": false, "err": "notyours"}
	if g.gen[p] != 0: return {"ok": false, "err": "has"}
	if g.army[p] < min_army(g): return {"ok": false, "err": "army"}
	if count(g, n) >= cap(g, n): return {"ok": false, "err": "cap"}
	var c := cost(g, n)
	if g.gold[n] < c: return {"ok": false, "err": "gold"}
	var list := candidates(g, n)
	if k < 0 or k >= list.size(): return {"ok": false, "err": "type"}
	g.gold[n] -= c
	var m: Dictionary = list[k]
	g.gen[p] = pack(int(m["skill"]), int(m["name"]), 0, int(m["tr"]))
	g.touch(p)
	return {"ok": true}

## the commander rides with the column when (nearly) the whole stack leaves
static func follows(g: TBGame, from: int, left_behind: int) -> bool:
	return g.gen[from] != 0 and left_behind <= maxi(2, g.army[from] / 4)

static func transfer(g: TBGame, from: int, to: int) -> void:
	if g.gen[to] == 0 or skill(g, from) > skill(g, to): g.gen[to] = g.gen[from]
	g.gen[from] = 0
	g.touch(from); g.touch(to)

## a victory: one step towards the next star
static func win(g: TBGame, p: int, n: int) -> void:
	if g.gen[p] == 0: return
	var w := wins(g, p) + 1
	var sk := skill(g, p)
	if w >= WINS_PER_STAR and sk < MAX_SKILL:
		sk += 1; w = 0
		if g.human[n] != 0: g.log.append({"turn": g.turn, "kind": "general_up", "a": n, "p": p, "gn": name_idx(g, p), "sk": sk})
	elif sk >= MAX_SKILL: w = 0
	g.gen[p] = pack(sk, name_idx(g, p), w, trait_of(g, p))
	g.touch(p)

## a defeat: the commander may fall with his men
static func lose(g: TBGame, p: int, n: int, heavy: bool) -> void:
	if g.gen[p] == 0: return
	if _h(g, n, p, 7).next() < (0.30 if heavy else 0.12):
		if g.human[n] != 0: g.log.append({"turn": g.turn, "kind": "general_fell", "a": n, "p": p, "gn": name_idx(g, p), "sk": skill(g, p)})
		g.gen[p] = 0
		g.touch(p)

## end of turn: a commander without an army, or in a province his nation no longer holds, is gone
static func tick(g: TBGame) -> void:
	var by: Dictionary = {}                                                   # nation -> the provinces where it has a commander
	for p in g.P:
		if g.gen[p] == 0: continue
		var c := g.controller(p)
		if c == 0 or g.army[p] < g.au(3.0) or g.alive[c] == 0:
			g.gen[p] = 0; g.touch(p)
		else:
			if not by.has(c): by[c] = []
			(by[c] as Array).append(p)
	# no nation fields more commanders than its cap: a commander left in a province whose control changed (a lifted occupation, a peace) is not a free extra,
	# and a commander who rides out of his own land must not let a new one be appointed in his place for ever. The least able go.
	for c in by:
		var list: Array = by[c]
		var cp: int = cap(g, int(c))
		if list.size() <= cp: continue
		list.sort_custom(func(a: int, b: int) -> bool:
			if skill(g, a) != skill(g, b): return skill(g, a) > skill(g, b)
			if g.army[a] != g.army[b]: return g.army[a] > g.army[b]
			return a < b)
		for i in range(cp, list.size()):
			g.gen[int(list[i])] = 0; g.touch(int(list[i]))

static func ai_step(g: TBGame, n: int, own: PackedInt32Array) -> void:
	if count(g, n) >= cap(g, n) or g.gold[n] < cost(g, n) + 120: return
	var best := -1; var bs := 0
	for p in own:
		if g.gen[p] == 0 and g.army[p] >= min_army(g) and g.army[p] > bs and g.controller(p) == n:
			bs = g.army[p]; best = p
	if best < 0: return
	var k := 0; var list := candidates(g, n)                                  # the ablest of the three
	for i in list.size(): if int(list[i]["skill"]) > int(list[k]["skill"]): k = i
	appoint(g, n, best, k)
