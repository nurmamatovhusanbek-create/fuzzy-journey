## Server-side room: an authoritative TBGame plus lobby/turn bookkeeping.
class_name TBRoom
extends RefCounted

var code := ""
var host_peer := 0
var g: TBGame
var era_id := "modern"
var difficulty := "normal"
var state := "lobby"            # lobby | playing | over
var turn_secs := 120
var deadline_ms := 0
var players := {}               # peer_id -> {name, nation, token, connected}
var ready := {}                 # nation -> true
var sent := {}                  # peer -> what that player has been sent last, field by field (TBNetProto.delta)
var created_ms := 0
var touched_ms := 0             # when a player last did anything (an order, the end of a turn, a word)
var turn_from_ms := 0           # not before this is the next turn worked out: a turn costs the server about a second of its one thread, and the others are waiting for theirs
var empty_ms := 0               # since when nobody is connected (0 = somebody is)

func nation_taken(n: int) -> bool:
	for pid in players:
		if players[pid]["nation"] == n: return true
	return false

func peer_of_nation(n: int) -> int:
	for pid in players:
		if players[pid]["nation"] == n and players[pid]["connected"]: return pid
	return 0

## lobby: who left it without a word keeps his seat (and the country he chose) for a while, in case his line comes back; true = somebody was let go
func drop_gone(now: int, hold: int) -> bool:
	var any := false
	for pid in players.keys():
		var p: Dictionary = players[pid]
		if not p["connected"] and now - int(p.get("gone_ms", 0)) >= hold: players.erase(pid); any = true
	return any

func connected_count() -> int:
	var c := 0
	for pid in players:
		if players[pid]["connected"]: c += 1
	return c

func all_ready() -> bool:
	var living := 0; var done := 0; var watching := 0; var watched := 0
	for pid in players:
		var p: Dictionary = players[pid]
		if not p["connected"] or p["nation"] == 0: continue
		var r: int = 1 if ready.has(p["nation"]) else 0
		if g.alive[p["nation"]] != 0: living += 1; done += r
		else: watching += 1; watched += r                       # a player whose country has fallen looks on: he holds nobody up
	return done == living if living > 0 else (watching > 0 and watched == watching)

func info() -> Dictionary:
	var pl := []
	for pid in players:
		var p: Dictionary = players[pid]
		pl.append({"peer": pid, "name": p["name"], "nation": p["nation"], "connected": p["connected"], "ready": ready.has(p["nation"]) and p["nation"] != 0, "host": pid == host_peer})
	return {"code": code, "state": state, "era": era_id, "difficulty": difficulty, "turn_secs": turn_secs, "players": pl, "host": host_peer,
		"deadline_left": maxi(0, deadline_ms - Time.get_ticks_msec()) if state == "playing" else 0}
