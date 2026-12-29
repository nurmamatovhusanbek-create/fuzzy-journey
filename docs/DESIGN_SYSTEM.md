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
* under the title of every window, on the title screen's ring, round the minimap and the order ring, under a slider.

One limb per surface. It is never used as an ornament between paragraphs; there a hairline is enough.

## 4. Hierarchy

1. **The world.** It fills the screen between two margins and is the brightest and only coloured thing.
2. **The margins** (`HeroPlate`): realm and figures above, map modes below. No frames, no cards; an icon, a figure, its name.
3. **A window**: a flat sheet. Title large in bone, one dim line under it, the limb, then the content. One brass button at most.
4. **A decision**: the painting leads, the window is named after what happened ("Battle of Vienna", not "Battle report"), then what it means, then the choices.

Squint test: in any screenshot three things may stand out, in this order: the world, the title, the brass button.

## 5. Shape and depth

* Square corners. A circle is the dial, the globe, a flag, or a key that stands alone on the map. Nothing else.
* Flat fills. No gradients, gloss, bevels, medallions, coins behind icons, rays or watermarks.
* **No boxes in boxes.** A well (`draw_well`) is a darker field with no outline; it gets an edge only when the edge says something (chosen, armed, harmful).
* Rows are parted by air and a hairline, not by frames.

## 6. Type

Alegreya for names and titles, Alegreya Sans for everything that is read or compared. Three levels in a window:

| level | set in | for |
|---|---|---|
| title | Alegreya 800, 25, bone | the window, the thing |
| text | Alegreya Sans 15 to 17, bone | names, figures, choices |
| caption | Alegreya Sans 12 to 14, dim | headings of sections, units, second lines |

Italic is a voice (a ruler, a minister, a line of flavour), never emphasis. Nothing is smaller than 12.
A section heading is dim, small, and followed by a hairline: place and air make it a heading, not colour.

## 7. Controls

| control | at rest | under the pointer | chosen or on | off |
|---|---|---|---|---|
| button | raised, thin edge | lighter, edge brightens | | `P_OFF` text, no fill |
| main button | brass, dark words | lighter brass | | as above |
| harmful button | red edge on dark | fills with red | | as above |
| segmented choice | dim word in a well | bone word | lit cell, 2 px of brass under it | dim |
| slider | a rule with its scale | the index brightens | brass index; the part that harms is hatched red | grey |
| switch | dark groove, grey key | edge warms | brass key | grey |
| list row | bare | faint light | faint light and a brass bar at the left | dim |

Every change goes through `TBLife.follow` / `TBFx`; Effects Off is a plain cut; a screen at rest draws no frames.

## 8. The map

* Nations take one of seven printer's inks (`TBLenses.PAL`): sage, ochre, slate, madder, plum, olive, sand. One lightness, little chroma. Your own land is a deeper blue nobody else has.
* The sea is ink, a little lighter where it is shallow. No glow at the coast.
* Your frontier is a thin line of brass; everyone else's is dark; a front burns red.
* Capitals carry one star. The five-star standing of a country shows in the Diplomatic view.
* Town pictures show near the ground and in the Buildings view only; a country the size of France on the screen has none.
* A map mode that shows a quantity shows it as light: dark ground for little, bone for much, one lean of hue (ochre for wealth, slate for people). Nothing on a data map is brighter than the data; land without an owner is the darkest.
* A ruler is a cameo (`TBPortrait`): bone on black in the same ring as a flag. What the head wears follows the land and the year (`dress`).
* Pictures are real: paintings, prints and photographs in the public domain, graded by one hand when they are built (`tools/art/`). Never a drawn stand-in, never a picture without its maker's name.
* A picture stands in one of four places: behind the globe on the title and the ages, as the head of a window, as the scene of an event or a battle, as the portrait of a ruler. Never behind text one has to read; it ends in the ground colour before the text begins.

## 9. Before it ships

1. Can anything be deleted without losing an order, a number or a boundary? Delete it.
2. Is there more than one brass button? Is brass anywhere that is neither a pointer nor that button?
3. Does the window's title say what it is about?
4. Squint: world, title, button?
5. English, Russian, Uzbek; 1280 x 720; a phone; 200 % text; both high-contrast skins.
