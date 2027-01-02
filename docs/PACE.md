# The pace: how often the game may stop the player

A turn is the player's. Something that opens by itself must be worth stopping for, and only one such thing at a time.

## Three ranks
| Rank | What belongs there | How it appears |
|---|---|---|
| A window | a decision that binds: an event with a choice, an alliance or a marriage offered by a friend, terms of peace, an ultimatum, an award | opens by itself, one at a time |
| A notice at the edge | a small question or a piece of news: a pact of peace, a trade route, a call to arms, news of the world without a choice | a line with a flag; a press opens or accepts it, the cross puts it away, silence declines it; End Turn does not ask about it |
| The turn report | everything else | one chip |

## The rules (engine)
* `TBDiplo.ASK_AGAIN` 24 turns: a court does not put the same question again after an answer. Silence counts as an answer.
* `TBDiplo.OFFER_GAP` 4 turns: no two courts write within that time.
* `TBDiplo.PEACE_AGAIN` 8 turns: an enemy whose peace was refused waits.
* Terms of an enemy who is winning (`docs/WAR_DESIGN.md` section 15): at most one window in `TBDiplo.TERMS_GAP` 8 turns from all enemies together, and the last word is said in advance. Measured with a player who does nothing at all for 80 turns, two seeds: China 0 and 0 windows, France 0 and 2, Prussia 0 and 1, Germany 2 and 3, Poland 6 and 6, the Ottomans 8 and 9 (14 to 16 before the limit).
* A far-off court offers trade only, unless it is a great power (four stars).
* `TBDiplo.has_window`: when this turn has a question already, a random event, a peace offer or a great proposal waits for another turn. History's own events and ultimatums do not wait.
* `TBEvents.is_news`: a worldwide event with nothing to choose.
* The end of a pact or a truce is announced for neighbours and for strong courts nearby only.

All of it is read from `g.log` and `g.pending`; there is no new saved state, so old saves and the server need nothing.

## The rules (screen)
* Loose ends before End Turn are named once, then not for `LOOSE_AGAIN` 12 turns unless dealt with and back again.
* One award card a turn, for the greatest thing achieved; the others are struck as medals at the edge.
* The badge on Council counts what is critical, not every notice.

## Measured
120 turns in each of eight seats, played by the computer, the same seeds before and after. Windows that open by themselves, per turn:

| Seat | Before | After |
|---|---|---|
| Parthia | 0.24 | 0.12 |
| Rome | 0.33 | 0.25 |
| Korea | 0.42 | 0.28 |
| Uzbekistan | 0.85 | 0.35 |
| France | 0.50 | 0.23 |
| Prussia | 0.48 | 0.17 |
| Ottomans | 0.46 | 0.26 |
| Timurids | 0.36 | 0.20 |

Before, up to three opened in one turn; now at most two, and two in 13 of 960 turns. The games take different courses once the offers differ, so read the table as a size, not to the last digit. Not counted: the loose-ends window, which needs a person at the screen.

`tests/pace.gd` holds the engine to these limits, `tests/ui_pace.gd` the screen: it ends real turns and counts what opens.
