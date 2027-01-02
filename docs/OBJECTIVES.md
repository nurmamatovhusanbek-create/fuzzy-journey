# What a player plays for

Owner (round 16): "App has no real achievement feeling. Work on objectives, the logic behind them, achievements, and make the game more interactive so it keeps the player in. Make real life based ones as well."

## What was wrong
The Goals window listed the ways to win, each a hundred turns away, and nothing else. Nineteen honours appeared as a line of text and were forgotten. Between "end turn" and "victory" nothing was ever finished.

## What the research said, and what was made of it
| finding | rule here |
|---|---|
| Fixed mission trees are read as rails: same order every game, and players wait for the reward | Ambitions are drawn from how things stand now, and the player **chooses one of three** |
| Era goals that everyone must do feel like homework; missing one should not punish | An ambition has a date; missing it costs **nothing but the chance** |
| "One more turn" comes from overlapping horizons: something due soon, something later, something far | Ambition 20 to 44 turns, golden age, deed of history, way to win; the plate on the map always shows two of them with their progress |
| A reward must be known before the choice, and the choices must differ in risk | steady / bold / glorious, each with its reward on the card |
| Good achievements tell a story or teach a way to play; counters alone are forgotten | 312 deeds are real events with the date and what happened; counters are the small part |
| The moment itself matters: it must be seen and heard | the award card: painting, medal struck on, sound; then the next choice |
| Endless streaks and daily pressure tire people out | no streaks, no timers outside the game, nothing is lost by staying away |

## The four layers (engine: `src/engine/glory.gd`, `src/engine/deeds.gd`)
* **Ambition** (`TBGlory.pick / drop`). Three offers, one of each weight, on different roads where possible (war, wealth, court, mind, people). 18 kinds. Not offered: other people's dependencies, goals already met, what was done lately.
  Renown 10 / 18 / 30 and a boon (gold, moves, stability or research), in 20 / 32 / 44 turns. Dropped: 5 turns of silence. Missed: 2.
* **Renown**. From ambitions, deeds (15 / 25 / 40), and what the chronicle would note anyway: a region united, a new name, a step in the history tree, land won at a peace table.
* **Golden age** (`TBGlory.bless`). At 40 renown, each later one 15 dearer. Ten turns of one blessing: arms (levy +15 %, battle +5 %), trade (income +10 %), learning (research +20 %), order (stability +6).
* **Deed of history** (`TBDeeds`, `data/deeds.json`, built by `tools/deeds/build.py` from `deeds_*.txt` and `places.txt`). 312 in 13 ages, for the nation that did it or might have, and some for anyone. None counts in the first 4 turns.

Only players have a record. Everything is decided at the end of a turn, so Undo cannot earn twice. Online the server decides, and each player is sent his own record only.

## The book over all games (`src/ui/honours.gd`, in the settings file)
62 medals in 8 cabinets, 9 ranks (points: medals 10 / 25 / 50, deeds 10 / 20 / 40), records, and the list of deeds done. With several players round one screen nothing is written: the book is one person's. It gives no advantage in play.

## Found by chance (the wonders)
A task nobody is told about (`src/engine/wonders.gd`). A wonder counts when its province is yours or your vassal's and no enemy army holds it.
* Three steps: 3, 7, every wonder that stands that year. They give 20, 40, 120 renown. One step a turn at most.
* Silent until the first step, and that needs more wonders than you began with: Rome starts with ten and would otherwise be told on turn one. The only clue is one line on the page of a wonder you hold.
* From then on the Goals window has a section with all of them, yours lit.
* Four medals (`TBHonours.HIDDEN`): one for each step and one for having held each of the 36 at least once over all games. They are in no list and no count until the first is earned; then the Hall opens a cabinet, "Found by chance".
* In the save: `glory[n].w0` (held at the start) and `wk` (steps done). An old save begins with what it holds on loading.

## On the screen
| what | where |
|---|---|
| the plate on the map, two rows | `goal_tracker.gd`; lies under windows, gives way to one |
| Goals: Ambition / History / Victory | `goals.gd`, parts in `goal_parts.gd`, words in `goal_text.gd` |
| award card, medal notes | `laurels.gd`; shown before the turn's events; notes wait while a window is open |
| which painting belongs to a deed | `deed_pics.gd` (226 by hand, the rest by kind, age and land) |
| the Hall: rank, medals, deeds by age, records | `hall.gd`; from the title a deed leads straight into its age and nation ("Play this") |
| a deed for today on the title, deeds on the nation card, medals on the last page | `hall.gd`, `pick_flow.gd`, `finale.gd` |

## Choosing the deeds: the rules kept
Dates and figures were checked against sources. A conquest is told with what it cost. The side that resisted has deeds of its own. There are none for the conquests of Nazi Germany or imperial Japan, and none that take a side in a border question of today.

## Measured pace
A seat played by the game's own AI, which does not look at its goals at all, 120 turns: first medal within 11 turns, 10 to 13 medals, 1 to 3 ambitions, 1 or 2 golden ages, 0 to 2 deeds. A player who aims at them gets more.

## Tests
`objectives` (every age), `honours`, `net_state`, `save_fuzz`, `fuzz_commands`; on the screen `ui_goals` and the pages in `ui_overflow`; `tools/deeds/build.py --check`.
