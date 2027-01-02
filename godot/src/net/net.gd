## Multiplayer node (identical script + path "/root/Net" on server and clients so RPCs match).
## Server: authoritative TBGame per room; clients send commands, receive result + compact deltas.
class_name TBNet
extends Node

signal connected
signal disconnected
signal room_updated(info: Dictionary)
signal snapshot_ready(game: TBGame)
signal delta_applied(dirty: PackedInt32Array)
signal command_result(seq: int, res: Dictionary)
signal chat_received(from: String, text: String)
signal error_received(msg: String)

const MAX_ROOMS := 50
const ROOM_TTL_MS := 24 * 3600 * 1000
const MAX_PEERS := 200
const IDLE_PEER_MS := 60000          # a connection that never creates or joins a room is dropped
const EMPTY_LOBBY_MS := 300000       # a lobby nobody is in
const EMPTY_GAME_MS := 3600 * 1000   # a game everybody has left waits this long for them, its clock stopped
const PURGE_MS := 30000
const LOBBY_MS := 1800 * 1000         # a lobby where nobody does anything: it gives its place back
const SILENT_MS := 6 * 3600 * 1000    # a game where nobody has given an order for this long
const SILENT_CLOCK_MS := 2400 * 1000  # ...and one whose turn clock goes on without them, a second of the server every turn
const HOLD_MS := 60000                # the seat of a player whose line dropped in the lobby
const PICK_MS := 90000                # a player who has not chosen a country by now does not hold up the start
const OUT_BUFFER := 8 * 1024 * 1024   # a whole world is sent in one piece: a hundred to three hundred kilobytes in a long game, more than the 64 KB a socket queues by itself
const IN_BUFFER := 4 * 1024 * 1024    # a player's own socket: the largest world there is fits many times over
const SLOW_BYTES := 2 * 1024 * 1024   # unread by a player who still asks for more: his line is cut (he can come back), the server does not store it for him
const AFK_MS := 600000               # with the turn clock off, a player silent this long is counted ready so the others are not held for ever
const JOIN_FAILS_MAX := 8
const ERAS := ["modern", "ancient", "roman", "medieval", "mongol", "timurid", "discovery", "gunpowder", "napoleonic", "victorian", "ww1", "ww2", "coldwar"]

var world: TBWorld
var is_server_mode := false
# ---- server state
var rooms := {}                 # code -> TBRoom
var peer_room := {}             # peer -> code
var _seen_ms := {}              # peer -> when the connection opened
var _join_fails := {}           # peer -> wrong room codes tried
# ---- client state
var game: TBGame
var room_info := {}
var my_token := ""
var my_room := ""
var my_nation := 0
var hold_ms := HOLD_MS
var pick_ms := PICK_MS
var _seq := 0
var _peer: WebSocketMultiplayerPeer

# ================================================================= bootstrap
func start_server(w: TBWorld, port: int) -> bool:
	world = w; is_server_mode = true
	_peer = WebSocketMultiplayerPeer.new()
	_peer.handshake_timeout = 5.0                                              # a socket that does not finish the handshake is dropped
	_peer.outbound_buffer_size = OUT_BUFFER
	_peer.inbound_buffer_size = 1 << 16                                        # clients only ever send small commands
	_peer.max_queued_packets = 1024
	var err := _peer.create_server(port)
	if err != OK:
		push_error("server listen failed: %s" % err); return false
	(multiplayer as SceneMultiplayer).server_relay = false                       # players speak to the server only: they neither see nor reach each other's connections
	multiplayer.multiplayer_peer = _peer
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.peer_connected.connect(_on_peer_in)
	print("[server] listening on :%d" % port)
	return true

func connect_to(w: TBWorld, url: String) -> bool:
	if url.length() > 200 or not (url.begins_with("wss://") or url.begins_with("ws://")): return false      # only a WebSocket address
	world = w; is_server_mode = false
	_peer = WebSocketMultiplayerPeer.new()
	_peer.inbound_buffer_size = IN_BUFFER
	(multiplayer as SceneMultiplayer).server_relay = false
	var err := _peer.create_client(url)
	if err != OK: return false
	multiplayer.multiplayer_peer = _peer
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(func(): error_received.emit("connection failed"); disconnected.emit())
		multiplayer.server_disconnected.connect(func(): disconnected.emit())
	return true

func is_up() -> bool: return _peer != null and multiplayer.multiplayer_peer == _peer and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func close() -> void:
	if _peer: _peer.close()
	multiplayer.multiplayer_peer = null

func _on_connected() -> void: connected.emit()

# ================================================================= client -> server API (call these from UI)
func create_room(player_name: String, era: String, difficulty: String, turn_secs: int) -> void:
	c_create_room.rpc_id(1, player_name, era, difficulty, turn_secs)
func join_room(code: String, player_name: String) -> void:
	c_join_room.rpc_id(1, code.to_upper(), player_name, my_token)
func pick_nation(n: int) -> void: c_pick_nation.rpc_id(1, n)
func start_game() -> void: c_start.rpc_id(1)
func send_command(cmd: Dictionary) -> int:
	_seq += 1; c_cmd.rpc_id(1, _seq, cmd); return _seq
func end_turn() -> void: c_end_turn.rpc_id(1)
func chat(text: String) -> void: c_chat.rpc_id(1, text)
func leave() -> void: c_leave.rpc_id(1)

# ================================================================= RPCs: client -> server
## the arguments carry no types on purpose: an argument of the wrong type would be refused by the engine with a line in the log for every packet. They are looked at here, and whoever sends
## what the game never sends is shown out
@rpc("any_peer", "call_remote", "reliable")
func c_create_room(player_name, era, difficulty, turn_secs) -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	if not (player_name is String and era is String and difficulty is String and turn_secs is int): _hostile(peer); return
	if not _allow(peer, 10.0): s_error.rpc_id(peer, "slow down"); return
	if _room_of(peer) != null: s_error.rpc_id(peer, "already in a room"); return
	_purge_old()
	if rooms.size() >= MAX_ROOMS: s_error.rpc_id(peer, "server full"); return
	if not _world_ok(): s_error.rpc_id(peer, "server busy"); return
	var room := TBRoom.new()
	room.code = _new_code(); room.host_peer = peer; room.created_ms = Time.get_ticks_msec(); room.touched_ms = room.created_ms
	room.era_id = era if era in ERAS else "modern"
	room.difficulty = difficulty if difficulty in ["easy", "normal", "hard"] else "normal"
	room.turn_secs = 0 if turn_secs <= 0 else clampi(turn_secs, 15, 900)      # 0 = Off: no clock, turns resolve when everyone is ready (A11Y-TIM-002)
	var era_pack := TBWorld.load_era("res://data", room.era_id) if room.era_id != "modern" else {}
	room.g = TBGame.new(world, era_pack, {"seed": (_secure32() & 0x7fffffff) | 1, "difficulty": room.difficulty})
	var token := _new_token()
	room.players[peer] = {"name": _clean(player_name), "nation": 0, "token": token, "connected": true, "last_ms": Time.get_ticks_msec(), "since_ms": Time.get_ticks_msec()}
	_seen_ms.erase(peer)
	rooms[room.code] = room; peer_room[peer] = room.code
	s_joined.rpc_id(peer, room.code, token)
	_send_snapshot(room, peer)
	_broadcast_room(room)

@rpc("any_peer", "call_remote", "reliable")
func c_join_room(code, player_name, token) -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	if not (code is String and player_name is String and token is String): _hostile(peer); return
	if not _allow(peer, 10.0): s_error.rpc_id(peer, "slow down"); return
	if code.length() > 8 or token.length() > 64: s_error.rpc_id(peer, "room not found"); return
	var room: TBRoom = rooms.get(code)
	if room == null:
		_join_fails[peer] = int(_join_fails.get(peer, 0)) + 1
		s_error.rpc_id(peer, "room not found")
		if int(_join_fails[peer]) >= JOIN_FAILS_MAX: _peer.disconnect_peer(peer)       # guessing room codes
		return
	if _room_of(peer) != null and _room_of(peer) != room: s_error.rpc_id(peer, "already in a room"); return
	# rejoin with token
	for pid in room.players.keys():
		var p: Dictionary = room.players[pid]
		if token != "" and p["token"] == token:
			if pid != peer:
				room.players.erase(pid); peer_room.erase(pid); _bucket.erase(pid); room.sent.erase(pid)
				if pid in multiplayer.get_peers(): _peer.disconnect_peer(pid)          # the old socket of the same player goes
			room.players[peer] = p; p["connected"] = true; p["last_ms"] = Time.get_ticks_msec()
			if room.host_peer == pid: room.host_peer = peer
			if room.connected_count() == 1 and room.turn_secs > 0: room.deadline_ms = Time.get_ticks_msec() + room.turn_secs * 1000       # back in an empty game: a whole turn to play
			room.empty_ms = 0
			peer_room[peer] = code
			if p["nation"] != 0 and room.state == "playing": room.g.human[p["nation"]] = 1
			s_joined.rpc_id(peer, code, token)
			_send_snapshot(room, peer); _broadcast_room(room); return
	if room.state != "lobby": s_error.rpc_id(peer, "game already started"); return
	room.drop_gone(Time.get_ticks_msec(), hold_ms)
	if room.players.size() >= 8: s_error.rpc_id(peer, "room full"); return
	var tk := _new_token()
	if room.players.has(peer): s_error.rpc_id(peer, "already in this room"); return
	room.players[peer] = {"name": _clean(player_name), "nation": 0, "token": tk, "connected": true, "last_ms": Time.get_ticks_msec(), "since_ms": Time.get_ticks_msec()}
	peer_room[peer] = code
	s_joined.rpc_id(peer, code, tk)
	_send_snapshot(room, peer)
	_broadcast_room(room)

@rpc("any_peer", "call_remote", "reliable")
func c_pick_nation(n) -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	if not (n is int): _hostile(peer); return
	if not _allow(peer, 2.0): return
	var room := _room_of(peer)
	if room == null or room.state != "lobby": return
	if n < 1 or n >= room.g.N1 or n == room.g.rebel or room.g.alive[n] == 0 or room.nation_taken(n): s_error.rpc_id(peer, "nation unavailable"); return
	room.players[peer]["nation"] = n; room.touched_ms = Time.get_ticks_msec()
	_broadcast_room(room)

@rpc("any_peer", "call_remote", "reliable")
func c_start() -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	if not _allow(peer, 2.0): return
	var room := _room_of(peer)
	if room == null or room.state != "lobby" or peer != room.host_peer: return
	var now := Time.get_ticks_msec()
	for pid in room.players.keys():
		var p: Dictionary = room.players[pid]
		if p["nation"] != 0 or pid == peer: continue
		if p["connected"] and now - int(p["since_ms"]) < pick_ms: continue
		room.players.erase(pid)                                                        # came and chose nothing: he keeps nobody waiting
		if p["connected"]: peer_room.erase(pid); _seen_ms[pid] = now; s_error.rpc_id(pid, "room closed")
	for pid in room.players:
		if room.players[pid]["nation"] == 0: s_error.rpc_id(peer, "everyone must pick a nation"); return
	for pid in room.players:
		room.g.add_human(room.players[pid]["nation"])
		if not room.players[pid]["connected"]: room.g.human[room.players[pid]["nation"]] = 0                       # away at the start: the computer plays until he is back
	room.g.human_id = room.players[room.host_peer]["nation"]
	room.state = "playing"; room.touched_ms = now; room.deadline_ms = (Time.get_ticks_msec() + room.turn_secs * 1000) if room.turn_secs > 0 else 0
	for pid in room.players:
		if room.players[pid]["connected"]: _send_snapshot(room, pid)
	_broadcast_room(room)

@rpc("any_peer", "call_remote", "reliable")
func c_cmd(seq, cmd) -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	if not (seq is int and cmd is Dictionary): _hostile(peer); return
	if not _allow(peer): s_result.rpc_id(peer, seq, {"ok": false, "err": "ratelimit"}); return
	var room := _room_of(peer)
	if room == null or room.state != "playing": return
	var n: int = room.players[peer]["nation"]
	room.players[peer]["last_ms"] = Time.get_ticks_msec(); room.touched_ms = Time.get_ticks_msec()
	if n == 0 or room.ready.has(n): s_result.rpc_id(peer, seq, {"ok": false, "err": "notready"}); return
	var c := _sanitize(cmd, room.g)
	if c.is_empty():
		s_result.rpc_id(peer, seq, {"ok": false, "err": "invalid"}); return
	c["n"] = n                       # the nation is the sender's own; the schema already removed every internal flag
	var t0 := Time.get_ticks_usec()
	_fresh_dice(room)
	var res := room.g.apply(TBAsks.wrap(room.g, c))                          # a request to a court goes the way the game's own buttons send it: it is answered next turn, by the chance shown
	s_result.rpc_id(peer, seq, res)
	if bool(res.get("ok", false)): _broadcast_delta(room)
	_charge(peer, float(Time.get_ticks_usec() - t0) / 1000.0 / MS_PER_TOKEN - 1.0)

@rpc("any_peer", "call_remote", "reliable")
func c_end_turn() -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	if not _allow(peer): return
	var room := _room_of(peer)
	if room == null or room.state != "playing": return
	var n: int = room.players[peer]["nation"]
	if n == 0: return
	room.players[peer]["last_ms"] = Time.get_ticks_msec(); room.touched_ms = Time.get_ticks_msec()
	if room.ready.has(n): return
	room.ready[n] = true
	_broadcast_room(room)                                                         # the turn itself is worked out in _process, one room at a time

## kept so that both ends list the same calls: proposals between players are prompts of the game (TBAccords), answered with the command "eventChoice" like any other
@rpc("any_peer", "call_remote", "reliable")
func c_respond(_pid, _accept) -> void:
	if multiplayer.is_server(): _allow(multiplayer.get_remote_sender_id())

@rpc("any_peer", "call_remote", "reliable")
func c_chat(text) -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	if not (text is String): _hostile(peer); return
	if not _allow(peer, 4.0): return
	var room := _room_of(peer)
	if room == null: return
	var line := _clean_text(text, 200)
	if line == "": return
	room.touched_ms = Time.get_ticks_msec()
	var nm: String = room.players[peer]["name"]
	for pid in room.players:
		if room.players[pid]["connected"]: s_chat.rpc_id(pid, nm, line)

@rpc("any_peer", "call_remote", "reliable")
func c_leave() -> void:
	if not multiplayer.is_server(): return
	var peer := multiplayer.get_remote_sender_id()
	if _allow(peer, 2.0): _on_peer_gone(peer, true)

# ================================================================= RPCs: server -> client
@rpc("authority", "call_remote", "reliable")
func s_joined(code: String, token: String) -> void:
	my_room = _clean_text(code, 8); my_token = token.left(64)

@rpc("authority", "call_remote", "reliable")
func s_room(info: Dictionary) -> void:
	info = _room_ok(info)
	if info.is_empty(): return                                             # a malformed room report is ignored
	room_info = info
	for p in info["players"]:
		if p is Dictionary and p.get("peer", 0) == multiplayer.get_unique_id(): my_nation = int(p.get("nation", 0))
	if game != null and my_nation != 0: game.human_id = my_nation
	room_updated.emit(info)

@rpc("authority", "call_remote", "reliable")
func s_snapshot(bytes: PackedByteArray) -> void:
	var fresh := TBNetProto.restore_snapshot(world, bytes)
	if fresh == null: error_received.emit("version" if TBNetProto.other_version(bytes) else "bad snapshot"); return
	game = fresh
	if game != null:
		if my_nation != 0: game.human_id = my_nation
		snapshot_ready.emit(game)

@rpc("authority", "call_remote", "reliable")
func s_delta(bytes: PackedByteArray) -> void:
	if game == null: return
	var dirty := TBNetProto.apply_delta(game, bytes)
	if dirty.size() == 1 and dirty[0] == TBNetProto.BAD: error_received.emit("bad update"); return      # nothing was applied
	delta_applied.emit(dirty)

@rpc("authority", "call_remote", "reliable")
func s_result(seq: int, res: Dictionary) -> void: command_result.emit(seq, res)

@rpc("authority", "call_remote", "reliable")
func s_proposal(_p: Dictionary) -> void: pass                             # see c_respond

@rpc("authority", "call_remote", "reliable")
func s_chat(from: String, text: String) -> void: chat_received.emit(_clean(from), _clean_text(text, 200))

@rpc("authority", "call_remote", "reliable")
func s_error(msg: String) -> void: error_received.emit(_clean_text(msg, 80))

## the address of a server is typed in by hand, so its words are no more to be trusted than a player's: a room report with every field there, of its type, and its texts cleaned, or {}
func _room_ok(d: Dictionary) -> Dictionary:
	if not (d.get("players") is Array) or d["players"].size() > 32 or not (d.get("state") in ["lobby", "playing", "over"]): return {}
	var out := {"state": d["state"], "players": [], "code": _clean_text(str(d.get("code", "")), 8), "era": d["era"] if d.get("era") in ERAS else "modern",
		"difficulty": d["difficulty"] if d.get("difficulty") in ["easy", "normal", "hard"] else "normal"}
	for k in ["turn_secs", "host", "deadline_left"]: out[k] = int(d[k]) if d.get(k) is int else 0
	for p in d["players"]:
		if not (p is Dictionary) or not (p.get("peer") is int) or not (p.get("nation") is int) or not (p.get("name") is String): return {}
		var n: int = p["nation"]
		if n < 0 or n >= (game.N1 if game != null else 4096): return {}
		out["players"].append({"peer": p["peer"], "name": _clean(p["name"]), "nation": n, "connected": bool(p.get("connected") == true), "ready": bool(p.get("ready") == true), "host": bool(p.get("host") == true)})
	return out

# ================================================================= server internals
# --- input validation: a public server must never trust client dictionaries
## a client command through the engine's own schema (TBCommands.normalize): only listed fields, typed and in range, no internal flags. `n` is never taken from the client.
func _sanitize(cmd: Dictionary, g: TBGame) -> Dictionary:
	var c := cmd.duplicate()
	c["n"] = 1                                                           # a stand-in: the server sets the real nation after this
	var out := TBCommands.normalize(g, c, false)
	out.erase("n")
	return out

var _bucket := {}            # peer -> [tokens, last_ms]
const BUCKET_MAX := 30.0
const BUCKET_RATE := 15.0
const DENIED_MAX := 200            # calls refused for haste: a hand on a keyboard never gets there
var _shown_out := {}               # peer -> true: told to go, its last packets may still be in the pipe
func _hostile(peer: int) -> void:
	if _shown_out.has(peer): return
	print("[server] peer shown out")
	_on_peer_gone(peer)                                                       # his seat is empty from now on; the rest of what he sent is not listened to
	_shown_out[peer] = true
	_peer.disconnect_peer(peer)

## 15 actions/s sustained, bursts of 30; chat, lobby changes and room creation cost more
func _allow(peer: int, cost: float = 1.0) -> bool:
	if _shown_out.has(peer): return false
	var now := Time.get_ticks_msec()
	var b: Array = _bucket.get(peer, [BUCKET_MAX, now, 0])
	b[0] = minf(BUCKET_MAX, b[0] + (now - b[1]) / 1000.0 * BUCKET_RATE)
	b[1] = now
	var ok: bool = b[0] >= cost
	if ok: b[0] -= cost; b[2] = maxi(0, int(b[2]) - 1)
	else: b[2] = int(b[2]) + 1
	_bucket[peer] = b
	if int(b[2]) > DENIED_MAX: _hostile(peer)
	return ok

const MS_PER_TOKEN := 7.0                # an order that keeps the server busy longer costs its sender more: nobody gets more than about a tenth of its time
## a new world takes half a second of everybody's server, so all players share one allowance: three at once, then one every WORLD_MS
const WORLD_MS := 5000
var _worlds: Array = [3.0, 0]            # [worlds left, when that was counted]
func _world_ok() -> bool:
	var now := Time.get_ticks_msec()
	_worlds[0] = minf(3.0, _worlds[0] + float(now - int(_worlds[1])) / WORLD_MS); _worlds[1] = now
	if _worlds[0] < 1.0: return false
	_worlds[0] -= 1.0
	return true

func _charge(peer: int, cost: float) -> void:
	if cost > 0.0 and _bucket.has(peer): _bucket[peer][0] = maxf(-BUCKET_MAX, _bucket[peer][0] - cost)

## the dice are thrown anew for every order and every turn: TBRng is a small generator made for replays and saves, and whoever sees enough throws of one can work out the next
var _crypto := Crypto.new()
func _secure32() -> int: return _crypto.generate_random_bytes(4).decode_u32(0)
func _fresh_dice(room: TBRoom) -> void: room.g.rng.s = _secure32()

func _process(_d: float) -> void:
	if not is_server_mode or not multiplayer.has_multiplayer_peer(): return
	var now := Time.get_ticks_msec()
	if now - _purged_ms > PURGE_MS: _purge_old()
	var due: TBRoom = null                                                  # the room that has waited longest for its turn: one turn a frame, and the sockets are read in between
	for code in rooms.keys():
		var room: TBRoom = rooms[code]
		if room.state != "playing" or room.connected_count() == 0: continue         # everybody has left: the game stands still until somebody is back
		if room.turn_secs == 0: _count_afk_ready(room, now)
		if not (room.all_ready() or (room.turn_secs > 0 and now >= room.deadline_ms)) or now < room.turn_from_ms: continue
		if due == null or room.turn_from_ms < due.turn_from_ms: due = room
	if due != null: _resolve_turn(due)
	for peer in _seen_ms.keys():
		if not peer_room.has(peer) and now - int(_seen_ms[peer]) > IDLE_PEER_MS: _seen_ms.erase(peer); _peer.disconnect_peer(peer)       # never joined anything

var _purged_ms := 0

func _on_peer_in(peer: int) -> void:
	if multiplayer.get_peers().size() > MAX_PEERS: _peer.disconnect_peer(peer); return
	_seen_ms[peer] = Time.get_ticks_msec()

## the turn clock is off: a player who has been silent for AFK_MS counts as ready (the others are never held for ever)
func _count_afk_ready(room: TBRoom, now: int) -> void:
	var changed := false
	for pid in room.players:
		var p: Dictionary = room.players[pid]
		if p["connected"] and p["nation"] != 0 and not room.ready.has(p["nation"]) and now - int(p.get("last_ms", now)) > AFK_MS:
			room.ready[p["nation"]] = true; changed = true
	if changed:
		_broadcast_room(room)

## a room gets its next turn when it has left the server free for about as long as its share of the rooms that are playing asks for
const GAP_MAX_MS := 20000
func _gap(took: int) -> int:
	var playing := 0
	for code in rooms: if rooms[code].state == "playing" and rooms[code].connected_count() > 0: playing += 1
	return mini(GAP_MAX_MS, took * maxi(2, playing))

func _resolve_turn(room: TBRoom) -> void:
	var t0 := Time.get_ticks_msec()
	_fresh_dice(room)
	room.g.end_turn()
	room.ready.clear()
	for pid in room.players: room.players[pid]["last_ms"] = Time.get_ticks_msec()
	room.deadline_ms = (Time.get_ticks_msec() + room.turn_secs * 1000) if room.turn_secs > 0 else 0
	if room.g.over: room.state = "over"
	_broadcast_delta(room)
	if room.g.trim_log():
		for pid in room.sent: room.sent[pid]["log"] = room.g.log.size()                  # everybody has just been told everything: only the count starts again
	_broadcast_room(room)
	room.turn_from_ms = Time.get_ticks_msec() + _gap(Time.get_ticks_msec() - t0)

## every player gets his own delta: what changed since the last one he was sent, as far as he may see it
func _broadcast_delta(room: TBRoom) -> void:
	var slow: Array = []
	room.g.take_dirty(); room.g.rel_dirty = PackedInt32Array()
	for pid in room.players:
		if not room.players[pid]["connected"]: continue
		var line := _peer.get_peer(pid)
		if line != null and line.get_current_outbound_buffered_amount() > SLOW_BYTES: slow.append(pid); continue
		if room.sent.has(pid): s_delta.rpc_id(pid, TBNetProto.make_delta(room.g, room.players[pid]["nation"], room.sent[pid]))
	for pid in slow: _on_peer_gone(pid); _peer.disconnect_peer(pid)                       # his seat is kept, and nothing more is stored for him

func _send_snapshot(room: TBRoom, peer: int) -> void:
	room.sent[peer] = {}
	s_snapshot.rpc_id(peer, TBNetProto.snapshot(room.g, room.players[peer]["nation"], room.sent[peer]))
	s_room.rpc_id(peer, room.info())

func _broadcast_room(room: TBRoom) -> void:
	var inf := room.info()
	for pid in room.players:
		if room.players[pid]["connected"]: s_room.rpc_id(pid, inf)

func _on_peer_gone(peer: int, explicit: bool = false) -> void:
	var room := _room_of(peer)
	peer_room.erase(peer)
	if explicit: _seen_ms[peer] = Time.get_ticks_msec()                     # still connected: its allowance stays spent, and it has a minute to join something
	else: _bucket.erase(peer); _seen_ms.erase(peer); _join_fails.erase(peer); _shown_out.erase(peer)
	if room == null or not room.players.has(peer): return
	var p: Dictionary = room.players[peer]
	p["connected"] = false; p["gone_ms"] = Time.get_ticks_msec()
	room.sent.erase(peer)
	if p["nation"] != 0 and room.state == "playing": room.g.human[p["nation"]] = 0     # AI takes over while away
	if room.state == "lobby" and explicit:
		room.players.erase(peer)
		if room.host_peer == peer and not room.players.is_empty(): room.host_peer = room.players.keys()[0]
	if room.connected_count() == 0: room.empty_ms = maxi(1, Time.get_ticks_msec())
	if room.connected_count() == 0 and room.state == "lobby": rooms.erase(room.code); return
	if room.host_peer == peer:
		for pid in room.players:
			if room.players[pid]["connected"]: room.host_peer = pid; break
	_broadcast_room(room)

func _room_of(peer: int) -> TBRoom:
	var code: String = peer_room.get(peer, "")
	var room: TBRoom = rooms.get(code) if code != "" else null
	return room if room != null and room.players.has(peer) else null            # a peer replaced by a rejoin or removed with its room is nobody

func _purge_old() -> void:
	var now := Time.get_ticks_msec()
	_purged_ms = now
	for code in rooms.keys():
		var r: TBRoom = rooms[code]
		if r.state == "lobby" and r.drop_gone(now, hold_ms): _broadcast_room(r)
		var empty: int = now - r.empty_ms if r.empty_ms > 0 and r.connected_count() == 0 else 0
		if empty > (EMPTY_GAME_MS if r.state == "playing" else EMPTY_LOBBY_MS) or now - r.touched_ms > (LOBBY_MS if r.state == "lobby" else (SILENT_CLOCK_MS if r.turn_secs > 0 else SILENT_MS)) or now - r.created_ms > ROOM_TTL_MS:
			for pid in r.players:
				if peer_room.get(pid, "") != code: continue
				peer_room.erase(pid)
				if r.players[pid]["connected"]: _seen_ms[pid] = now; s_error.rpc_id(pid, "room closed")
			rooms.erase(code)

func _new_code() -> String:
	const A := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	while true:
		var s := ""
		for i in 5: s += A[_secure32() % A.length()]
		if not rooms.has(s): return s
	return ""

func _new_token() -> String:
	return _crypto.generate_random_bytes(12).hex_encode()

static func _clean(s: String) -> String:
	var t := _clean_text(s, 24)
	return t if t != "" else "Player"

## printable text only: no control characters (newlines, escapes), no BBCode brackets, bounded
static func _clean_text(s: String, max_len: int) -> String:
	var out := ""
	for i in mini(s.length(), max_len * 2):
		var u := s.unicode_at(i)
		if u < 32 or u == 127 or (u >= 0x80 and u < 0xA0) or u == 0x200B or (u >= 0x202A and u <= 0x202E) or (u >= 0x2066 and u <= 0x2069): continue      # controls, zero-width, bidi overrides
		var ch := s[i]
		if ch == "[" or ch == "]": continue
		out += ch
		if out.length() >= max_len: break
	return out.strip_edges()
