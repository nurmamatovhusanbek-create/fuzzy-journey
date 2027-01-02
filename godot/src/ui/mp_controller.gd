## Multiplayer UI flow: connect -> create/join -> lobby (pick nation) -> in-game command routing.
## Owns the TBNet node; talks to the app root (main.gd) through a small callback surface.
class_name TBMpController
extends Node

const K = preload("res://src/ui/ui_kit.gd")
static var T: Callable = TBI18n.T

var main: Control
var net: TBNet
var active := false
var in_game := false
var url := "wss://terra-bellum-godot-server.onrender.com"
var player_name := "Player"
var _pending := {}            # seq -> cmd
var _lobby: Control
var _deadline_at := 0
var _timer_label: Label
var _extras: Array = []       # the clock and the line for talking, which live on the heads-up display while the online game lasts
var _last_turn := 0
var turn_secs := 0            # A11Y-TIM-002: host option. 0 = Off (the accessible default), else 120 / 240 / 360; the server enforces it
var _room_secs := 0           # what the room reports; 0 hides the clock
const TIMER_CHOICES := [0, 120, 240, 360]

func setup(app: Control) -> void:
	main = app
	var f := TBCfgGuard.read_file()
	if f.has_section("mp"):
		url = String(TBCfgGuard.accept("mp_url", f.get_value("mp", "url", url), url)); player_name = TBNet._clean(String(TBCfgGuard.accept("mp_name", f.get_value("mp", "name", player_name), player_name)))
		turn_secs = TBCfgGuard.accept("mp_timer", f.get_value("mp", "timer", 0), 0)
		if not turn_secs in TIMER_CHOICES: turn_secs = 0

func _save() -> void:
	TBCfgGuard.write_section("mp", {"url": url, "name": player_name, "timer": turn_secs})

# ---------------------------------------------------------------- entry dialog
func open_menu() -> void:
	var m := K.modal(main._overlay, T.call("mp_title"), 460)
	var v: VBoxContainer = m[1]
	var nm := LineEdit.new(); nm.text = player_name; nm.placeholder_text = T.call("mp_name"); nm.custom_minimum_size = Vector2(0, K.MIN_TOUCH)
	var srv := LineEdit.new(); srv.text = url; srv.placeholder_text = "wss://…"; srv.custom_minimum_size = Vector2(0, K.MIN_TOUCH)
	var code := LineEdit.new(); code.placeholder_text = T.call("mp_code"); code.custom_minimum_size = Vector2(0, K.MIN_TOUCH); code.max_length = 5
	v.add_child(K.label(T.call("mp_name"), 13, K.DIM)); v.add_child(nm)
	v.add_child(K.label(T.call("mp_server"), 13, K.DIM)); v.add_child(srv)
	var status := K.label("", 13, K.DIM)
	var tm_items: Array = []
	for t in TIMER_CHOICES: tm_items.append([str(t), T.call("mp_timer_off") if t == 0 else T.call("mp_timer_s", {"s": t})])
	var tm_hint := K.label(T.call("mp_timer_hint"), 13, K.DIM); tm_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var create := K.button(T.call("mp_create"), func():
		player_name = nm.text; url = srv.text; _save(); m[0].queue_free()
		TBModals.era_picker(main._overlay, main.cfg["difficulty"], func(era, diff): _connect(func(): net.create_room(player_name, era, diff, turn_secs)), func(): open_menu()), true)
	v.add_child(K.section(T.call("mp_timer")))
	v.add_child(K.segmented(tm_items, str(turn_secs), func(id: String): turn_secs = int(id), true))
	v.add_child(tm_hint)
	v.add_child(create)
	v.add_child(K.label(T.call("mp_code"), 13, K.DIM)); v.add_child(code)
	v.add_child(K.button(T.call("mp_join"), func():
		player_name = nm.text; url = srv.text; _save()
		status.text = T.call("mp_connecting")
		_connect(func(): net.join_room(code.text, player_name))))
	v.add_child(status)
	v.add_child(K.button(T.call("back"), func(): m[0].queue_free()))

func _connect(then: Callable) -> void:
	_drop_net(); _trip += 1; _pending.clear(); _reconnects = 0; _reconnecting = false
	net = TBNet.new(); net.name = "Net"
	get_tree().root.add_child(net)       # RPC node paths must match the server: /root/Net
	await get_tree().process_frame
	net.connected.connect(then, CONNECT_ONE_SHOT)
	net.disconnected.connect(_on_disconnected)
	net.error_received.connect(_on_error)
	net.room_updated.connect(_on_room)
	net.snapshot_ready.connect(_on_snapshot)
	net.delta_applied.connect(_on_delta)
	net.command_result.connect(_on_result)
	net.chat_received.connect(_on_chat)
	if not net.connect_to(main.world, url): _lobby_toast(T.call("mp_failed"))

## what the server says, in the player's language where the game knows the words
func _on_error(msg: String) -> void:
	var key := "mp_e_" + msg.replace(" ", "_")
	var text: String = T.call(key) if TBI18n.has_key(key) else msg
	if in_game and msg in ["room not found", "room closed"]: _ended(text); return          # the world we were in is no more (the server started anew, or closed it): there is nothing to play on
	if main.hud.visible: main.hud.toast(text, true)
	else: _lobby_toast(text)

## the online game is over for us without our wish: back to the title, and the reason in words
func _ended(text: String) -> void:
	part(); main.show_menu(); _lobby_toast(text)

func _lobby_toast(msg: String) -> void:
	var l := K.label(msg, 15, K.RED); l.position = Vector2(12, 60); main._overlay.add_child(l)
	get_tree().create_timer(4.0).timeout.connect(l.queue_free)

var _reconnects := 0

## remove the old net node synchronously: a queue_free()d sibling would force the new node to be renamed (@Net@2) and break RPC paths
func _drop_net() -> void:
	if net == null or not is_instance_valid(net): return
	net.close()
	if net.get_parent() != null: net.get_parent().remove_child(net)
	net.queue_free()
	net = null

var _reconnecting := false
var _trip := 0                # which journey to a server this is: what was waiting for an earlier one does nothing
var retry_s := 3.0

func _on_disconnected() -> void:
	if _reconnecting: return                      # a flaky link can emit this twice
	if in_game and _reconnects < 8:
		_reconnecting = true
		main.hud.set_busy(true)
		main.hud.toast(T.call("mp_lost"), true)
		_reconnects += 1
		var trip := _trip
		await get_tree().create_timer(retry_s).timeout
		if trip != _trip: return                                                  # the player has left meanwhile: nobody is taken back into a game he walked out of
		await _reconnect()
		return
	if in_game or active: _ended(T.call("mp_lost"))

## rejoin the same room with the stored token (server restores our nation)
func _reconnect() -> void:
	var code := net.my_room
	var token := net.my_token
	_drop_net(); _pending.clear()
	net = TBNet.new(); net.name = "Net"
	get_tree().root.add_child(net)
	var trip := _trip
	await get_tree().process_frame
	if trip != _trip: return
	net.my_room = code; net.my_token = token
	net.connected.connect(func():
		_reconnects = 0; _reconnecting = false
		net.join_room(code, player_name), CONNECT_ONE_SHOT)
	net.disconnected.connect(func(): _reconnecting = false; _on_disconnected())
	net.error_received.connect(_on_error)
	net.room_updated.connect(_on_room); net.snapshot_ready.connect(_on_snapshot); net.delta_applied.connect(_on_delta)
	net.command_result.connect(_on_result); net.chat_received.connect(_on_chat)
	if not net.connect_to(main.world, url):
		_reconnecting = false; _on_disconnected()

# ---------------------------------------------------------------- server events
func _on_snapshot(g: TBGame) -> void:
	if in_game: main.mp_world(g); _last_turn = g.turn; return
	main.g = g
	main.map.setup(g)

func _on_room(info: Dictionary) -> void:
	if net == null or net.game == null or (info["state"] != "lobby" and net.my_nation == 0): return      # the world comes first
	active = true
	if info["state"] == "lobby":
		main.mode = "mp_lobby"
		_show_lobby(info)
	elif info["state"] in ["playing", "over"] and not in_game:
		in_game = true
		main.enter_mp_game(net.game, net.my_nation)
		_last_turn = net.game.turn
		_make_timer()
	if in_game:
		_deadline_at = Time.get_ticks_msec() + int(info.get("deadline_left", 0))
		_room_secs = int(info.get("turn_secs", 0))
		if is_instance_valid(_timer_label): _timer_label.visible = _room_secs > 0
		var me_ready := false
		for p in info["players"]:
			if p["peer"] == multiplayer.get_unique_id() and p["ready"]: me_ready = true
		main.hud.set_busy(me_ready)

func _on_delta(dirty: PackedInt32Array) -> void:
	var g := net.game
	if not in_game: return
	main.map.repaint(dirty, main.map.lenses.mode != "political")
	main._flush_log()
	if g.ident_rev != main._ident_seen: main._identity_changed()
	main.hud.refresh(); TBGoals.refresh_live()
	if main.selected >= 0: main.panel.rebuild()
	main.show_events()
	if g.turn != _last_turn:
		_last_turn = g.turn
		if g.trim_log(): main._log_idx = g.log.size()
		main.hud.set_busy(false)
		if g.over:
			TBModals.game_over(main._overlay, g, main.leave_mp)

func _on_result(seq: int, res: Dictionary) -> void:
	var cmd: Dictionary = _pending.get(seq, {})
	_pending.erase(seq)
	if not res.get("ok", false):
		var key := "err_" + String(res.get("err", ""))
		main.hud.toast(T.call(key) if TBI18n.has_key(key) else String(res.get("err", "?")), true)
	elif cmd.get("cmd", "") == "move" and res.get("result", "") == "raid":
		main._raid_fx(int(cmd["from"]), int(cmd["to"]))
	elif cmd.get("cmd", "") == "move":
		var win: bool = res.get("result", "") == "win"
		main.map.labels.add_fx("atk", cmd["from"], cmd["to"], TBTokens.c("pos_bar") if win else TBTokens.c("neg_bar"))
		if win: main.map.labels.add_fx("cap", cmd["from"], cmd["to"], TBTokens.c("pos_bar"))
		main._battle_fx(int(cmd["from"]), int(cmd["to"]), win, main.g.human_id, 0)
	elif res.get("pending", false):
		main.hud.toast(T.call("mp_proposal_sent"))

func _on_chat(from: String, text: String) -> void:
	main.hud.toast("%s: %s" % [from, text])

# ---------------------------------------------------------------- lobby
func _show_lobby(info: Dictionary) -> void:
	if is_instance_valid(_lobby): _lobby.queue_free()
	for c in main._overlay.get_children():
		if c != _lobby: c.queue_free()      # drop the menu card / dialogs behind the lobby
	main.hud.visible = false; main.panel.visible = false
	_lobby = PanelContainer.new()
	_lobby.position = Vector2(12, 12)
	var v := K.vbox(6); _lobby.add_child(v)
	v.add_child(K.label("%s  %s" % [T.call("mp_room"), info["code"]], 20, K.GOLD2))
	v.add_child(K.label(T.call("era_" + String(info["era"])) + " · " + T.call(String(info["difficulty"])), 13, K.DIM))
	v.add_child(K.label(T.call("mp_pick_hint"), 13, K.DIM))
	var me := multiplayer.get_unique_id()
	var all_picked := true
	for p in info["players"]:
		var nat := "—"
		if p["nation"] != 0: nat = net.game.dname(p["nation"])
		else: all_picked = false
		v.add_child(K.label("%s%s  →  %s" % ["[%s] " % T.call("mp_host") if p["host"] else "", p["name"], nat], 15, K.TEXT if p["connected"] else K.DIM))
	if info["host"] == me:
		var go := K.button(T.call("mp_start"), func(): net.start_game(), true); go.disabled = not all_picked; v.add_child(go)
	v.add_child(K.button(T.call("back"), func(): leave()))
	main._overlay.add_child(_lobby)

func pick_province(p: int) -> void:
	if p < 0 or net.game.owner[p] == 0: return
	net.pick_nation(net.game.owner[p])
	main.map.select(p)

# ---------------------------------------------------------------- in-game routing
func send_command(c: Dictionary) -> void:
	if not _online(): main.hud.toast(T.call("mp_lost"), true); return
	var cmd := c.duplicate()
	var seq := net.send_command(cmd)
	_pending[seq] = cmd

func _online() -> bool: return net != null and net.is_up()

func end_turn() -> void:
	if not _online(): main.hud.toast(T.call("mp_lost"), true); return
	main.hud.set_busy(true)
	net.end_turn()

func _make_timer() -> void:
	_timer_label = K.num("", 18, K.GOLD2)
	_timer_label.set_anchors_preset(Control.PRESET_CENTER_TOP); _timer_label.position = Vector2(-30, main.hud.ribbon_height() + 8)
	main.hud.add_child(_timer_label); _extras.append(_timer_label)
	var chat := LineEdit.new(); chat.placeholder_text = T.call("mp_chat"); chat.custom_minimum_size = Vector2(240, 36)
	chat.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chat.position = Vector2(76, -50) if main.size.x >= main.size.y else Vector2(10, -130)
	chat.text_submitted.connect(func(t: String): if t.strip_edges() != "" and _online(): net.chat(t); chat.clear())
	main.hud.add_child(chat); _extras.append(chat)

func _process(_d: float) -> void:
	if in_game and is_instance_valid(_timer_label) and _room_secs > 0:
		var left := maxi(0, _deadline_at - Time.get_ticks_msec()) / 1000
		_timer_label.text = "%d:%02d" % [left / 60, left % 60]

func leave() -> void:
	part(); main.show_menu()

## out of the online game, whichever door it is left by (the title, a saved game, a new one): the server is told, and nothing of it reaches the next game
func part() -> void:
	if not in_game and not active: return
	active = false; in_game = false; _trip += 1; _reconnects = 0; _reconnecting = false; _pending.clear(); _room_secs = 0
	if net != null and is_instance_valid(net):
		if net.is_up(): net.leave()
		_drop_net()
	if is_instance_valid(_lobby): _lobby.queue_free()
	for x in _extras: if is_instance_valid(x): x.queue_free()
	_extras.clear()
