# Terra Bellum: security and foolproofing

What a player (or someone who is not a player) can try, what stops it, and what is left on purpose. Every row has a test (`godot/tests/security.gd`, `godot/tests/fuzz_commands.gd`, `tools/audit_links.py`).

## Trust model

| Mode | Who decides | Consequence |
|---|---|---|
| Single player | The player's own machine | Memory editors, edited saves and edited settings are the player's own business. The game only has to stay **stable** (never crash or corrupt on bad input). |
| Multiplayer | The server (`TBNet`, one authoritative `TBGame` per room) | A client is untrusted: it may only send *requests*. Nothing a client sends is applied without the server's own checks. |

## One door for every change: `TBCommands`

Every change to a game (the interface, the AI, the court's answers, the server) goes through `TBCommands.apply`. Before any command runs, `TBCommands.normalize` checks it against `TBCommands.SCHEMA`:

* the command is listed; every field is present with the right type (int/float/string), finite, in range (province `0..P-1`, nation `1..N`, quantities capped at 65000, ids at 24 characters);
* unknown keys are **dropped**, so nothing can be smuggled in;
* the engine-only switches `_force` (skip the AI's consent) and `_ult` are kept **only** for trusted callers (the AI, the court's answers, the server's own accepted proposals), and only as booleans;
* the target of a command is another living nation (not oneself; never the rebels for a pact).

The server uses the same function (`TBNet._sanitize`), so the interface and the server cannot disagree about what a command is. `n` (the acting nation) is **always set by the server from the sender's seat**, never read from the client.

`tests/fuzz_commands.gd` throws thousands of random, malformed and hostile commands at a running game and checks, after each batch, the state invariants (array sizes, owners in range, finite money, no gold / move points / manpower created by a command that should cost them). Before the schema it produced over a thousand script errors in 3000 commands; now it produces none.

## Multiplayer server

| Attack | Defence |
|---|---|
| Forcing an alliance, pact, marriage, trade, passage or a **peace with terms** on another player | `TBAccords`: whatever one player asks of another is a prompt the other must accept; nothing is signed or paid before. It is a rule of the engine (`TBCommands.apply`), so it holds online, in hot-seat and for an AI that asks a player. One open offer of a kind per pair, at most 4 per nation. An offer waits one end of turn; terms the war no longer bears when they are signed fall through. Before this, `peaceDeal` carried out cessions, vassalage and disarmament at once. |
| Reading what the interface hides | See *What a client is told* below. |
| Flooding commands, chat, room creation, joins | One token bucket per connection (15 actions/s sustained, burst 30); chat costs 4, joining 3, creating a room 10, picking a nation 2. |
| Guessing room codes | A join costs tokens, a wrong code counts, 8 wrong codes drop the connection. Codes are 5 of 32 letters/digits. |
| Hijacking a seat | Rejoining needs the 12-byte random token handed out at join; the old socket of the same seat is closed. A peer that was replaced or removed is nobody (`_room_of`), so a stale connection can no longer reach a room (it could crash the server before). |
| Many rooms | One room per connection, 50 rooms in all, idle rooms purged. |
| Keeping the server busy with nobody there | A game everybody has left stands still, and is closed after an hour; an empty lobby after five minutes. Leaving and joining again does not refill the allowance or reset the idle clock. |
| Idle or half-open sockets | Handshake must finish in 5 s; a connection that never creates or joins a room is dropped after 60 s; at most 200 connections; the server only accepts 64 KB per inbound message. |
| Holding the others up | A player whose country has fallen is not waited for. With the turn clock on the server ends the turn. With it off, a player silent for 10 minutes counts as ready. A player who disconnects is replaced by the AI and gets the seat back with the token. |
| Text tricks in names and chat | Control characters, zero-width characters, bidi overrides and `[` `]` (rich-text markup) are removed; names 24 characters, chat 200; empty names become "Player". The client cleans again on receipt. |
| Bad data from the server (or a fake server) | Snapshots and updates are decoded with a hard 96 MB limit (a decompression bomb is refused), objects are never decoded, and a snapshot or update with the wrong shape or an index out of range is refused as a whole (nothing half applied). Only `ws://` and `wss://` addresses are accepted. |

### What a client is told

`TBNetProto` sends each player his own snapshot and his own updates:

* the dice (`rng`) and the seed are replaced by dummies, so nobody can foretell a battle;
* armies out of his sight (`TBVision`) are not placed: he gets that country's total, spread evenly over its unseen land, so national figures still add up;
* prompts, questions sent to courts and marching orders of others are left out; a spy operation is in the victim's log only when the agents were caught or traced.

Updates are made from the same field list a save uses, compared with what that player was sent last, so no rule can change something the clients never hear of (war counts, sieges, estates, institutions and more used to drift). `tests/net_state.gd` compares every field after every order; `tools/test_mp.sh` does it over real sockets. A client and a server of different formats (`NET_V`) say so instead of misreading each other: **both must be updated together**.

Still visible to a modified client: treasuries, relations and buildings of others.

## Save files

* Slot names are reduced to letters, digits, `_` and `-` (no path can be made).
* A save is written to a temporary file, **read back and checked**, and only then swapped in; the previous good save is kept as `.bak`. A power cut or full disk can no longer destroy the only save, and a damaged main file falls back to the backup.
* Files over 48 MB are not read; objects are never decoded.
* A checksum (SHA-256 of the contents) detects damage and casual edits. It is not a secret and does not stop a determined editor; single-player saves are the player's own. Saves from before the checksum still load.
* What loads can be played: `TBSaveCheck.repair` checks every value inside the fields (an index past its table, an entry without its parts, a country that does not exist), drops or resets what is wrong, takes event choices from the game's own tables and counts derived numbers again. `tests/save_fuzz.gd` spoils one thing at random in a real save and plays two turns.
* On load every field is checked: wrong types or sizes, an unknown era or difficulty, owners (or occupiers, or capitals) that do not exist or are negative, or broken neighbour tables refuse the whole save (the player sees "unreadable", not a crash later); money that is not a number or absurdly large is repaired. A field in `TBSave.FIELDS_OPTIONAL` (added by a later version, today only `access`, the passages granted) may be absent in an older save and then stays at its empty start value; any other missing field still refuses the save.

## Settings file

`user://settings.cfg` can be edited by hand. A value is taken only when it has the type of the default, sits inside its allowed set or range (volumes 0-100, text size 0.8-2.5, languages en/ru/uz, quality, view, effects...), and strings are at most 32 characters. Anything else falls back to the default. The saved multiplayer name is cleaned like any name. A window's remembered place is a free-form dictionary (so a player can have as many open windows as they like); its x/y/w/h are used only when each is a finite number (`TBPanel._num`), never an Array, Dictionary or infinity, which would otherwise throw when read back.

## Holes in the rules

Found by `tests/deep_play.gd` (random players give every kind of order in every era; the whole state is audited after each) and by hand; each is held shut by `tests/rule_holes.gd`:

| Hole | Now |
|---|---|
| Tribute from a vassal with an empty purse made gold out of nothing | It pays what it has. |
| War on an ally or pact partner was cheaper than breaking the pact first | The broken oath counts, and the button says so. |
| Land of a third country could be pocketed from a common enemy without a war | It is freed and given back; the men go home. |
| Occupations, wars and bonds outlived a peace or a fallen country | Cleared whichever way the war ends. |
| Moving the capital was free and unchecked | Own, unoccupied land; gold and two moves. |
| Hired companies were paid for even when the province was full | Only the men who find room. |
| Men won in an event vanished the next turn; men spent on settlers came back | Both go through the levy pools. |
| Courting an estate or changing government was free for a country without an income | A floor price. |
| Nobody defended an attacked vassal | Its overlord joins the war; a player is asked, and staying out loosens his hold. AI rulers weigh it, the war dialog says it. |
| A peace could name at most 64 provinces | 512. |

## Content links

`tools/audit_links.py` (run by `tools/test_all.sh`) checks that every `res://` path exists, every translation key used in code exists in English, English / Russian / Uzbek have the same keys and the same `{placeholders}`, and no text is empty. It found the missing Uzbek ruler names (`rn_*`), now added.

## Not defended, on purpose

* Memory editing or a modded client in single player.
* A server operator reading or changing a room (they run the server).
* Denial of service at network level (a reverse proxy or the host's firewall is the right place; the server only limits what the game itself can be made to do).
