## Wire format of the network game: a full snapshot when a player joins, then per player only what changed since he was last written to. Packed typed arrays + gzip.
## Every field a save holds is covered by the same list (TBSave.FIELDS_*), so a rule added to the engine reaches the clients without a line here; the clients only mirror, they never compute.
## What a player must not know does not leave the server: the dice (rng, seed), what others have been asked or have ordered, spies nobody caught, and where the armies he cannot see stand
## (he gets their country's total, spread evenly over the land out of his sight, so every figure of a whole nation still adds up).
class_name TBNetProto
extends RefCounted

const NET_V := 1004                             # the network format; a client of another format is told so (TBNet.s_snapshot) instead of misreading the game
const MAX_UNPACK := 96 * 1024 * 1024          # a snapshot of the largest map is a few MB; this only stops a decompression bomb
const BAD := -1                                 # apply_delta returns [BAD] when it applied nothing
static var STATIC: Array = ["nb_off", "nb", "nb_sea", "terrain"]                  # the map itself never changes
static var SECRET: Array = ["seed_value", "human_id"]                            # the seed stays on the server; who a player is, he knows
static var LISTS: Array = ["log", "stats", "hist"]                               # lists that grow at the end: only the new part travels
static var IDENT: Array = ["nat_name", "nat_code"]                               # a country that takes a new name and crest (TBLineage)
static var PURSE: Array = ["intel", "mp", "dp", "offer_cd", "path_cur", "path_left"]      # one figure a nation: a player is told his own (a fall in another's intel is an operation under way)
static var OWN: Array = ["army", "tired", "gen", "pending", "asks", "marches", "glory", "see_until", "aim_kind", "aim_t", "aim_since"] + PURSE      # fields every player sees in his own way (view)

static func pack(v: Variant) -> PackedByteArray:
	return var_to_bytes(v).compress(FileAccess.COMPRESSION_GZIP)

## the decoded value, or null when the bytes are not a valid, bounded GZIP stream (objects are never decoded)
static func unpack(b: PackedByteArray) -> Variant:
	if b.is_empty() or b.size() > MAX_UNPACK: return null
	var raw := b.decompress_dynamic(MAX_UNPACK, FileAccess.COMPRESSION_GZIP)
	if raw.is_empty(): return null
	return bytes_to_var(raw)

static func fields() -> Array:
	var out: Array = IDENT.duplicate()
	for f in TBSave.FIELDS_PACKED + TBSave.FIELDS_SCALAR:
		if not (f in STATIC or f in SECRET or f in LISTS or f in OWN): out.append(f)
	return out

# ---------------------------------------------------------------- what one player may see
static func _mine(list: Array, n: int, keys: Array) -> Array:
	return list.filter(func(e): return keys.any(func(k): return int(e.get(k, 0)) == n))

static func view(g: TBGame, n: int) -> Dictionary:
	var dark := _dark(g, n) if n > 0 else PackedInt32Array()
	var out := {"army": armies(g, n, dark), "tired": g.tired.duplicate(), "gen": g.gen.duplicate(), "pending": _mine(g.pending, n, ["n", "from"]), "asks": _mine(g.asks, n, ["n"]), "marches": _mine(g.marches, n, ["n"]), "glory": TBGlory.view(g, n)}
	for f in PURSE + ["see_until", "aim_kind", "aim_t", "aim_since"]: out[f] = g.get(f).duplicate()
	if n <= 0: return out
	for p in dark: out["tired"][p] = 0; out["gen"][p] = 0                 # an army out of sight: neither how worn it is nor who leads it
	for f in PURSE:
		var mine = out[f][n]
		out[f].fill(0); out[f][n] = mine
	var su: PackedInt32Array = out["see_until"]                                   # whose reports are on whose table is known to him who reads them: a victim does not learn of a spy nobody caught
	for i in su.size(): if i / g.N1 != n: su[i] = 0
	out["see_until"] = su
	for o in g.N1:                                                                # what a state fights for: known to its enemy, and to whoever has ears enough (nations_screen)
		if o == n or g.aim_t[o] == n or g.intel[n] >= AIM_INTEL: continue
		for f in ["aim_kind", "aim_t", "aim_since"]: out[f][o] = 0
	return out

const AIM_INTEL := 10.0

## the provinces whose army n cannot see
static func _dark(g: TBGame, n: int) -> PackedInt32Array:
	var me: int = g.human_id
	g.human_id = n
	TBVision.sync(g)
	var dark := PackedInt32Array()
	for p in g.P: if not TBVision.sees_fast(g, p): dark.append(p)
	g.human_id = me
	return dark

static func armies(g: TBGame, n: int, dark: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = g.army.duplicate()
	if n <= 0: return out
	var men := {}; var lands := {}
	for p in dark:
		var c: int = g.controller(p)
		men[c] = int(men.get(c, 0)) + g.army[p]; lands[c] = int(lands.get(c, 0)) + 1
	for p in dark:
		var c2: int = g.controller(p)
		var k: int = int(men[c2]) / int(lands[c2])
		out[p] = k; men[c2] = int(men[c2]) - k; lands[c2] = int(lands[c2]) - 1
	return out

## a spy operation is the business of those who ran it, and of its victim only when the agents were caught or traced
static func _log_for(e: Dictionary, n: int) -> bool:
	if String(e.get("kind", "")) in ["ans", "ask_void", "amb"]: return int(e.get("a", 0)) == n            # an answer, and what a player's council wanted, are his own business
	if String(e.get("kind", "")) != "spy": return true
	return int(e.get("a", 0)) == n or (int(e.get("b", 0)) == n and (bool(e.get("caught", false)) or bool(e.get("traced", false))))

static func _tail(g: TBGame, f: String, from: int, n: int) -> Array:
	var l: Array = (g.get(f) as Array).slice(from)
	return l.filter(func(e): return _log_for(e, n)) if f == "log" else l

# ---------------------------------------------------------------- snapshot
## `sent` is the player's own record (TBRoom.sent[peer]): it is filled with what he now has, the base of his deltas
static func snapshot(g: TBGame, n: int = 0, sent: Dictionary = {}) -> PackedByteArray:
	var d := TBSave.to_dict(g)
	d["v"] = NET_V; d["rng"] = 1; d["seed_value"] = 1; d["human_id"] = n; d.erase("meta")
	var v := view(g, n)
	for f in v: d[f] = v[f]
	for f in LISTS: d[f] = _tail(g, f, 0, n)
	_remember(g, v, sent)
	return pack(d)

static func _remember(g: TBGame, v: Dictionary, sent: Dictionary) -> void:
	for f in fields(): sent[f] = _copy(g.get(f))
	for f in v: sent[f] = _copy(v[f])
	for f in LISTS: sent[f] = (g.get(f) as Array).size()

static func _copy(x: Variant) -> Variant:                                       # a packed array is shared, not copied, when it is assigned: the record must be a copy of its own
	if x is Array or x is Dictionary: return x.duplicate(true)
	return x.duplicate() if typeof(x) >= TYPE_PACKED_BYTE_ARRAY else x

## is this a snapshot of a server that speaks another format (a client of another version)?
static func other_version(b: PackedByteArray) -> bool:
	var d = unpack(b)
	return d is Dictionary and int(d.get("v", 0)) != NET_V

static func restore_snapshot(w: TBWorld, b: PackedByteArray) -> TBGame:
	var d = unpack(b)
	if not (d is Dictionary) or not (d.get("v") is int) or int(d["v"]) != NET_V: return null
	d["v"] = TBSave.VERSION
	return TBSave.from_dict(w, d)

# ---------------------------------------------------------------- delta
static func make_delta(g: TBGame, n: int, sent: Dictionary) -> PackedByteArray:
	var d := {}
	for f in fields():
		var cur = g.get(f)
		if sent.has(f) and typeof(sent[f]) == typeof(cur) and sent[f] == cur: continue
		d[f] = cur; sent[f] = _copy(cur)
	var v := view(g, n)
	for f in v:
		if sent.has(f) and sent[f] == v[f]: continue
		d[f] = v[f]; sent[f] = _copy(v[f])
	var more := {}
	for f in LISTS:
		var size: int = (g.get(f) as Array).size(); var had: int = int(sent.get(f, 0))
		if size > had: more[f] = _tail(g, f, had, n)
		elif size < had: d[f] = _tail(g, f, 0, n)                              # cut short on the server: the whole list again
		sent[f] = size
	return pack({"v": NET_V, "set": d, "more": more})

## a delta is applied only when every part has the right name, type and size; otherwise nothing changes
static func _delta_ok(g: TBGame, d: Variant) -> bool:
	if not (d is Dictionary) or not (d.get("v") is int) or int(d["v"]) != NET_V or not (d.get("set") is Dictionary) or not (d.get("more") is Dictionary): return false
	var known := fields() + OWN + LISTS
	for f in d["set"]:
		if not f in known: return false
		var cur = g.get(f); var x = d["set"][f]
		if typeof(x) != typeof(cur): return false
		if (f in TBSave.FIELDS_PACKED or f in IDENT) and x.size() != cur.size(): return false
		if (x is Array or x is Dictionary) and x.size() > TBSave.MAX_ITEMS: return false
		if f in ["owner", "occupier", "overlord", "capital_of"]:
			var top: int = g.P if f == "capital_of" else g.N1
			for i in x.size(): if x[i] < (-1 if f == "capital_of" else 0) or x[i] >= top: return false
	for f in d["more"]:
		if not f in LISTS or not (d["more"][f] is Array) or (d["more"][f] as Array).size() > TBSave.MAX_ITEMS: return false
	for list in [d["set"].get("pending", []), d["set"].get("asks", []), d["set"].get("marches", []), d["more"].get("log", []), d["set"].get("log", [])]:
		for e in list: if not (e is Dictionary): return false
	return true

## returns the provinces whose look changed (for repaint), or [BAD] when the update was malformed and nothing was applied
static func apply_delta(g: TBGame, b: PackedByteArray) -> PackedInt32Array:
	var d = unpack(b)
	if not _delta_ok(g, d): return PackedInt32Array([BAD])
	var flag := PackedByteArray(); flag.resize(g.P)
	for f in d["set"]:
		var x = d["set"][f]; var old = g.get(f)
		if f in TBSave.FIELDS_PACKED and x.size() == g.P:
			for p in g.P: if x[p] != old[p]: flag[p] = 1
		elif f == "b_lv":
			for i in x.size(): if x[i] != old[i]: flag[i / g.NB] = 1
		g.set(f, x)
	for f in d["more"]: (g.get(f) as Array).append_array(d["more"][f])
	for f in IDENT + ["regime", "color"]: if d["set"].has(f): g.ident_rev += 1; break          # names, flags and colours are read again (main._identity_changed)
	g.own_dirty = true; g._lab_turn = -1
	TBInstitutions.refresh(g)
	TBStanding.invalidate()
	var dirty := PackedInt32Array()
	for p in g.P: if flag[p] != 0: dirty.append(p)
	return dirty

## one number for everything player n holds of the game: the test compares the client's with the server's own view for him
static func fingerprint(g: TBGame, n: int, server: bool) -> int:
	var l: Array = []
	for f in fields(): l.append(g.get(f))
	var v: Dictionary = view(g, n) if server else {}
	for f in OWN: l.append(v[f] if server else g.get(f))
	for f in LISTS: l.append(_tail(g, f, 0, n) if server else g.get(f))
	return hash(l)
