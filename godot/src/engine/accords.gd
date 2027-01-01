## Agreements between players. What one human ruler asks of another (a pact, an alliance, a marriage, a trade route, passage, a peace and its terms) is never done to him: it is laid before
## him as a prompt, and only his answer carries it out. The same rule for hot-seat, online play and an AI court that asks a human; TBCommands.apply sends every such command here.
## A proposal is an entry of g.pending: {uid, n: who is asked, from: who asks, kind: "prop", id, deal: the command it stands for, until: the last turn it waits, count: 2}.
## It outlives one end of turn, so a player who sits later in the round, or is slower online, still gets to answer. Nothing is paid before the answer.
class_name TBAccords
extends RefCounted

static var CMDS: Array = ["ally", "nap", "marry", "trade", "access", "peace", "peaceDeal"]
static var MUTUAL: Array = ["ally", "nap", "marry", "trade", "peace"]      # both sides get the same: two offers that cross in the post are an agreement
const MAX_OPEN := 4                                                        # proposals one nation may have waiting for answers
const WAIT := 1                                                            # turns a proposal waits beyond the one it was made in

static func needs(g: TBGame, c: Dictionary) -> bool:
	var t: int = int(c.get("t", 0))
	return String(c.get("cmd", "")) in CMDS and t > 0 and t < g.N1 and g.human[t] != 0 and not bool(c.get("_force", false))

static func _id(c: Dictionary) -> String: return "deal" if String(c["cmd"]) == "peaceDeal" else String(c["cmd"])

## the command as it will be carried out: the older peace kinds become the exact list of what they ask for, and an empty deal is a white peace
static func _exact(g: TBGame, c: Dictionary) -> Dictionary:
	var out := c.duplicate(true)
	out.erase("_force"); out.erase("_ult")
	var n: int = int(c["n"]); var t: int = int(c["t"])
	if String(c["cmd"]) == "peace":
		var kind: String = String(c.get("kind", "white"))
		if kind == "vassal": out = {"cmd": "peaceDeal", "n": n, "t": t, "provs": [], "gold": 0, "vassal": 1, "disarm": 0}
		elif kind == "cede": out = {"cmd": "peaceDeal", "n": n, "t": t, "provs": TBPeace.auto_deal(g, n, t, TBPeace.budget(g, n, t))["provs"], "gold": 0, "vassal": 0, "disarm": 0}
		else: out["kind"] = "white"
	elif String(c["cmd"]) == "peaceDeal":
		if (c.get("provs", []) as Array).is_empty() and int(c.get("gold", 0)) == 0 and int(c.get("vassal", 0)) == 0 and int(c.get("disarm", 0)) == 0:
			return {"cmd": "peace", "n": n, "t": t, "kind": "white"}
		out["provs"] = c.get("provs", [])
		for f in ["gold", "vassal", "disarm"]: out[f] = int(c.get(f, 0))
	return out

## the proposal of `id` from n that waits for t's answer ({} = none)
static func find(g: TBGame, n: int, t: int, id: String = "") -> Dictionary:
	for e in g.pending:
		if e["kind"] == "prop" and int(e["n"]) == t and int(e.get("from", 0)) == n and e.has("deal") and (id == "" or String(e["id"]) == id): return e
	return {}

## why n may not put c before t now ("" = it may): an offer of that kind already waits, or too many do. Used by can() and by propose()
static func why(g: TBGame, c: Dictionary) -> String:
	var n: int = int(c.get("n", g.human_id)); var id: String = _id(c)
	var mine := 0
	for e in g.pending:
		if e["kind"] != "prop" or int(e.get("from", 0)) != n: continue
		mine += 1
		if int(e["n"]) == int(c["t"]) and (String(e["id"]) == id or (String(e["id"]) in ["peace", "deal"] and id in ["peace", "deal"])): return "asked"
	return "asked" if mine >= MAX_OPEN else ""

static func propose(g: TBGame, c: Dictionary) -> Dictionary:
	var n: int = int(c["n"]); var t: int = int(c["t"])
	var ch: Dictionary = g.can(c)
	if not bool(ch["ok"]): return {"ok": false, "err": String(ch["reason"])}
	var deal := _exact(g, c)
	var id := _id(deal)
	if id in MUTUAL:                                                          # he has asked the same of you: that is a yes
		for e in g.pending:
			if e["kind"] == "prop" and int(e["n"]) == n and int(e.get("from", 0)) == t and String(e["id"]) == id:
				var uid: int = int(e["uid"])
				return TBEvents.resolve_choice(g, n, uid, 0)
	var e2 := {"uid": 0, "n": t, "kind": "prop", "id": id, "from": n, "icon": "", "cat": "", "count": 2, "deal": deal, "until": g.turn + WAIT}
	if id == "deal": e2["gold"] = int(TBPeace.price(g, n, t, {"provs": deal["provs"], "gold": int(deal["gold"]), "vassal": int(deal["vassal"]) != 0, "disarm": int(deal["disarm"]) != 0})["gold"])
	g.ev_uid += 1
	e2["uid"] = g.ev_uid
	g.pending.append(e2)
	return {"ok": true, "pending": true}

## the answer. A yes carries the command out with the rules of that moment: terms the war no longer bears, or a price the asker can no longer pay, fall through and both are told
static func settle(g: TBGame, e: Dictionary, yes: bool) -> void:
	var n: int = int(e["from"]); var t: int = int(e["n"])
	var how := "no"
	if yes:
		var c: Dictionary = (e["deal"] as Dictionary).duplicate(true)
		c["_force"] = true
		how = "yes" if bool(g.apply(c).get("ok", false)) else "void"
	g.log.append({"turn": g.turn, "kind": "offer_" + how, "a": n, "b": t, "id": e["id"]})
