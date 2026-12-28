# Icons: the engraved plate set (1.6.1)

Every icon of the game is one of 74 emblems: solid silhouettes of period objects (a standard for the host, a sealed letter for envoys, an armillary sphere for nations, a scroll with a wax seal for decrees, an olive branch for peace, an anchor for the port) with the engraving cut into them. Direction A of the mocks, calmer: flat matte, softer cuts, rounded edges, one margin.

## Colour
An icon is bone, and brass where you are (the open screen, the step you are on). A dim one is switched off. Red is for harm only. No icon has a coin, a ring or a colour of its own: its shape and the word beside it carry the meaning (`DESIGN_SYSTEM.md`). Settings > Display > Icons chooses between solid and line drawings.

## How it is built
* `tools/emblems/emblems.svg` is the source (symbols on a 48 grid, the cuts in classes `k` / `kf` / `sep`). `tools/emblems/render.cjs` + `post.py` render each symbol to a 256 px white mask whose cuts are transparent: `assets/emblems/<id>.png`.
* `src/ui/emblem.gd` (TBEmblem) loads a mask once, scales it to the nearest bin (24 ... 256 px) with Lanczos, caches the texture, and draws it tinted. `TBGlyph.draw / draw_filled / draw_ic` and `TBBzIcons.draw` ask it first; a name it does not know (diamond, triangles, arrowhead, capital ring, unrest burst) keeps its old drawing.
* `TBEmblem.ALIAS` maps every name the old set used (and the verb ids of the province ring) to an emblem; `tests/emblem.gd` checks that every name maps, every mask exists, colours, the modes and a real draw.
* To change an icon: edit its symbol in `emblems.svg`, run the two render steps (needs Node with Playwright and Pillow), commit the PNG.
