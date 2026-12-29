# Design system: the chart and its instrument

**The world is the only thing in colour, and the paintings of it. The interface is the instrument you read it with: black, bone, one brass, one red.** They are the materials of the End Turn dial, which was there first and does not change.

Everything below follows from that sentence. A new screen that needs a rule not written here needs the rule first.

## 1. Tokens (`godot/src/ui/ui_tokens.gd`)

Three tiers. Code uses a lower tier only when no higher one fits; a raw `Color(...)` in `src/ui` fails the lint (`tests/ui_lint_tokens.gd`).

**Tier 1, the materials** (`P_*`): the only place a colour of the interface is written.

| token | hex | what it is |
|---|---|---|
| `P_NIGHT` | 0C0B09 | behind everything; wells; ink on brass |
| `P_GROUND` | 161411 | the sheet: margins of the screen, windows |
| `P_RAISED` | 221F1A | a button at rest |
| `P_HOVER` | 312D26 | under the pointer; the chosen cell |
| `P_LINE` | 3A352B | a hairline between things |
| `P_EDGE` | 625A47 | the edge of something that can be pressed; ticks |
| `P_OFF` | 8B8372 | switched off, still legible |
| `P_DIM` | B3AB9A | captions, headings, second lines |
| `P_BONE` | EDE6D6 | what is read: titles, figures, names, icons |
| `P_BRASS` (`_HI`, `_LO`) | C9A24B | where you are; the one thing to press |
| `P_RED` (`_HI`, `_LO`) | D2603F | war, loss, danger |
| `P_GAIN` | A9BE97 | a figure that is a gain, never a surface |
| `P_SLATE` | A8B6C4 | a pact or a neutral state, in text only |

**Tier 2, roles**: `BZ_*`, `MAP_*`, and the theme names read with `TBTokens.c("ink_0")`. They point at tier 1.
**Tier 3, `ENAMEL`**: what a notice or a slider is made of: `ink` (news), `gold` (yours to answer), `war` (harm). There are three on purpose.

High contrast (light and dark) swaps the theme names and draws outlines; it is a second skin of the same roles, not a second design.

## 2. Colour has a job or it is not there

* **Brass** says one of two things: *you are here* (the pointer on a scale, the chosen row, the open screen) or *press this* (one button in a window). It never decorates: no frames, no headings, no icons at rest.
* **Red** is war, loss and what cannot be undone. Not "important".
* **A field of the game has no colour.** Money, war, people and diplomacy are told apart by their sign and their word.
* **Gain and loss** colour a signed figure and nothing around it.
* **Flags, paintings and portraits** keep their own colours: they belong to the world.

## 3. The signature: the graduated limb

`TBBz.limb()` draws a hairline with ticks and one brass pointer: the scale on the edge of a map sheet, of a sextant, of the dial. It stands where a surface ends:

* the lower edge of the top margin (the pointer under the date is the part of the year that has passed),
* the upper edge of the bottom margin (the pointer hangs over the map mode that is on),
* the arc the screens' names stand on (the pointer marks the open screen),
* under the title of every window, on the title screen's ring, round the minimap, under a slider.

One limb per surface. It is never used as an ornament between paragraphs; there a hairline is enough.

## 4. Hierarchy

1. **The world.** It fills the screen between two margins and is the brightest and only coloured thing.
2. **The margins** (`HeroPlate`): realm and figures above, map modes below. The realm, the calendar and the map modes stand out of the band by a step of 9. An emblem, a figure, its name.
3. **A window**: a leather sheet in a bronze frame, its painting at the head. Title large in bone, one dim line under it, the limb, then the content. One brass button at most.
4. **A decision**: the painting leads, the window is named after what happened ("Battle of Vienna", not "Battle report"), then what it means, then the choices.

Squint test: in any screenshot three things may stand out, in this order: the world, the title, the brass button.

## 5. Shape and depth

Everything is made of three materials: dark leather (`TBBz.grain`), bronze, and paint. The light comes from the upper left, always.

| form | made by | what it is for |
|---|---|---|
| hollow corner | `TBBz.scoop` | the outline of every sheet, button, tray, picture and portrait. Square only in high contrast |
| moulding with rivets | `TBBz.moulding` (`draw_plate`, corner 10 and more) | a window, a card that lies on the map |
| plaque | `TBBz.draw_notch`, `Track`, the chosen tab, the chosen map mode | what can be pressed, and what is chosen: raised, lit at the top, and it sinks when pressed |
| tray | `TBBz.draw_well` | a place where things lie: a figure, a card, a group. Sunk, in the shade at the top |
| coin | `TBBz.coin`, `icon_medal` from 30 | what an emblem stands on. One bronze for all, never a colour for each |
| card | `TBPic.Card`, `TBInfoRow`, `TBProvinceCard` | a choice, a goal, a place: its sign, its name, one line, its button |
| picture | the head of a window, `TBPic.Head`, `Face`; `TBPic.side` on a card; a branch of the history tree | what the thing is about, or whose land it is. A painting always comes out of the dark (`TBScenes.fade_x`); nothing has a picture pasted on it |

* **A painting marks what shapes the realm, and only that.** A window without one is flat; ten small ones in a grid are noise. A window opens with a painting; the few great choices in it (forms of government, doctrines, ministers, the branches of history) have one that fades into the card, with the words on the dark; everything that is only a line in a list (decrees, works, estates, goals) is a plain card.
* **A painting may tell something**: in the history tree it comes to light from left to right as the branch is walked, and a finished branch shows it whole.
* Small pictures come from `TBScenes.cards`: the light copies (`data/art/s`, 384 wide).
* Relief is for things that are things. No gloss, no glow, no rays, no ornament that carries nothing, and no second metal.
* **Trays are not nested.** An edge in brass, green or red only when it says something (chosen, in force, harmful).
* Without pictures (high contrast, text from 140 %) every card folds to its emblem and its words.

## 6. Weight, and where ornament stops
The balance the owner asked for: not thin lines on black, and not metal on everything.
* **One crafted piece to a window, at most.** The crafted pieces are pictures made by `tools/forge/forge.py` (`godot/assets/forge/`): the laurel and its frame on the last screen. Nothing else gets relief, gloss, beads or a moulded frame of its own.
* **Everything else is solid and matt** (`TBForge`): one fill, one thin edge. It weighs by size, contrast and room, never by shine.
* **Buttons** (`TBForge.plate`): brass for the one thing to press, warm grey for the rest, wine for what cannot be taken back. 40 units high, 50 on a screen that ends in two buttons, lettered in the title face. The sign on a button stands bare, without a seat.
* **Bars** (`TBIns.tube`): a dark groove, a solid colour, corners of 3 units. No round glass, no glowing end.
* **The budget** (`TBIns.River`): two bars on one scale, in brass and out red; the pale part that fills the gap is what is kept. At a loss the gap is in the upper bar and is red.
* **You against them** (`TBIns.Duel`, `TBBattleParts.Bars`): flags at the outer ends, bars from the middle, the stronger figure bright and the weaker one dim.
* **Figures** stand larger than their captions; a sign never stands larger than its figure.
* High contrast has its own flat drawing for all of these and never asks for a picture.
* A font whose capitals do not stand in the middle of its line is corrected by `tools/fonts/centre.py`, run after `tools/fonts/build.py`.

## 7. Type

Alegreya for names and titles, Alegreya Sans for everything that is read or compared. Three levels in a window:

| level | set in | for |
|---|---|---|
| title | Alegreya 800, 25, bone | the window, the thing |
| text | Alegreya Sans 15 to 17, bone | names, figures, choices |
| caption | Alegreya Sans 12 to 14, dim | headings of sections, units, second lines |

Italic is a voice (a ruler, a minister, a line of flavour), never emphasis. Nothing is smaller than 12.
A section heading is dim, small, and followed by a hairline: place and air make it a heading, not colour.

## 8. Controls

| control | at rest | under the pointer | chosen or on | off |
|---|---|---|---|---|
| button | raised, thin edge | lighter, edge brightens | | `P_OFF` text, no fill |
| main button | brass, dark words | lighter brass | | as above |
| harmful button | red edge on dark | fills with red | | as above |
| segmented choice, tabs, map modes | dim word in a tray | bone word | a raised bronze plaque that slides there | dim |
| slider | a rule with its scale | the index brightens | brass index; the part that harms is hatched red | grey |
| switch | dark groove, grey key | edge warms | brass key | grey |
| list row | bare | faint light | faint light and a brass bar at the left | dim |

Every change goes through `TBLife.follow` / `TBFx`; Effects Off is a plain cut; a screen at rest draws no frames.

## 9. The map

* **What you tapped is a card beside it** (`TBProvinceCard` for a province, `TBCountryPlate` for a country): a solid slab, a line to a mark on the place, the name, three facts, the orders as equal buttons, the first one brass. It never covers the place, and no name of the map runs under its pointer (`map.stem_fn`). Nothing is arranged in a circle.
* Nations take one of seven printer's inks (`TBLenses.PAL`): sage, ochre, slate, madder, plum, olive, sand. One lightness, little chroma. Your own land is a deeper blue nobody else has.
* The sea is ink, a little lighter where it is shallow. No glow at the coast.
* Your frontier is a thin line of brass; everyone else's is dark; a front burns red.
* Capitals carry one star. The five-star standing of a country shows in the Diplomatic view.
* Town pictures show near the ground and in the Buildings view only; a country the size of France on the screen has none.
* A map mode that shows a quantity shows it as light: dark ground for little, bone for much, one lean of hue (ochre for wealth, slate for people). Nothing on a data map is brighter than the data; land without an owner is the darkest.
* A ruler is a cameo (`TBPortrait`): bone on black in the same ring as a flag. What the head wears follows the land and the year (`dress`).
* Pictures are real: paintings, prints and photographs in the public domain, graded by one hand when they are built (`tools/art/`). Never a drawn stand-in, never a picture without its maker's name.
* A picture stands in one of four places: behind the globe on the title and the ages, as the head of a window, as the scene of an event or a battle, as the portrait of a ruler. Never behind text one has to read; it ends in the ground colour before the text begins.

## 10. Before it ships

1. Can anything be deleted without losing an order, a number or a boundary? Delete it.
2. Is there more than one brass button? Is brass anywhere that is neither a pointer nor that button?
3. Does the window's title say what it is about?
4. Squint: world, title, button?
5. English, Russian, Uzbek; 1280 x 720; a phone; 200 % text; both high-contrast skins.
