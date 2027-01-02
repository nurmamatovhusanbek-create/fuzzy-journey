# Icons: the engraved plate set (1.6.1)

Every icon of the game is one of 79 emblems: solid silhouettes of period objects (a standard for the host, a sealed letter for envoys, an armillary sphere for nations, a scroll with a wax seal for decrees, an olive branch for peace, an anchor for the port) with the engraving cut into them. Direction A of the mocks, calmer: flat matte, softer cuts, rounded edges, one margin.

**Since V12 an icon of 19 units and more is a thing, not a sign**: a small model (coins, a scroll with its seal, a banner, an anvil) rendered from `tools/forge3d/objects.py`. The flat signs below remain for small sizes, for dark ink on brass, for controls (close, back, plus, menu ...), for high contrast and for the older icon styles.

## The things (`tools/forge3d`)
* `kit3d.py` is the bench: materials, solids, one studio light from the upper left. `objects.py` has one function per emblem name. `icons.py` renders 256 px pictures to `godot/assets/objects/<id>.png`; `chrome.py` renders the metalwork to `godot/assets/objects/ui/`.
* Needs Blender as a Python package: `uv venv -p 3.13 bl && uv pip install -p bl/bin/python bpy numpy pillow scikit-image`, then `bl/bin/python tools/forge3d/icons.py host flag` (no names: all of them). About 4 s a picture on a processor.
* There is no skull (owner's wish). What it stood for has six things of its own: `front` (a shield full of arrows: the Wars map), `broken` (a snapped sword: defeat), `plague` (the plague doctor's mask), `grave` (a helmet on a planted sword: losses, a death), `infamy` (a dagger through a treaty), `torch` (riots, night raids, a grudge). Old saves that name `skull` get `grave`.
* Round forms that flow into each other can be carved with `tools/forge3d/sculpt.py`: `Clay` joins and cuts solids softly, then makes one mesh.
* **Figures on the map**: `bl/bin/python tools/forge3d/soldiers.py render DIR [names]`, then `soldiers.py sheet DIR` writes `godot/data/soldiers.pic` (body and coat apart, so that the game can dye the coat). Tanks are in `tanks.py`.
* **Towns and buildings**: models in `tools/gen_towns.py`, light and output in `tools/forge3d/towns.py [ages]`. `ROWS=0,4 ONLY=7,9 OUT=dir` makes only those styles and columns for a look; several ages can be made side by side with `THREADS=1`.
* `TBForge.thing(ci, id, centre, size, tint)` draws one; `TBEmblem.draw` and `TBBz.icon_medal` choose it by themselves when it exists. A new emblem without a model simply stays flat.
* No two ids share a model, and each must be told apart at 24 px: check on a contact sheet at that size before installing. `icons.py` bakes a thin dark edge round the silhouette, and `TBForge.tex` lifts contrast a little at 56 px and below.
* Cutters in `kit3d.cut()` may be several ("a|b|c"); `group()` turns all of them with the object. Use meshes as cutters, never curves: booleans ignore them.

### The wonders of the world
Every model is built in `tools/forge3d/wonders.py` from the parts in `tools/forge3d/wonder_kit.py`: stone, brick, tile and lead laid in courses with their joints, columns, arches, domes, stairs, trees, a patch of ground that fades out, one sun. `python tools/forge3d/wonders.py render <dir> [names]` draws them (1024 px, with Blender's Python; `SAMPLES=20 SCALE=50` for quick drafts), `python tools/forge3d/wonders.py sheet <dir>` makes the game's pictures: `godot/data/wonders.pic` (40 cells of 256 for the map and the lists) and `godot/data/wonders/<name>.pic` (512 each, loaded when a wonder's page opens; at most two stay in memory). The order of the sheet is `ORDER` there and `TBWonders.LIST` in the game: keep them the same. Second states are cells 36 to 39 (`TBMapWonders.PIC`, `STATES`).

## Colour (the flat signs)
An icon is bone, and brass where you are (the open screen, the step you are on). A dim one is switched off. Red is for harm only. No icon has a coin, a ring or a colour of its own: its shape and the word beside it carry the meaning (`DESIGN_SYSTEM.md`). Settings > Display > Icons chooses between solid and line drawings.

## How it is built
* `tools/emblems/emblems.svg` is the source (symbols on a 48 grid, the cuts in classes `k` / `kf` / `sep`). `tools/emblems/render.cjs` + `post.py` render each symbol to a 256 px white mask whose cuts are transparent: `assets/emblems/<id>.png`.
* `src/ui/emblem.gd` (TBEmblem) loads a mask once, scales it to the nearest bin (24 ... 256 px) with Lanczos, caches the texture, and draws it tinted. `TBGlyph.draw / draw_filled / draw_ic` and `TBBzIcons.draw` ask it first; a name it does not know (diamond, triangles, arrowhead, capital ring, unrest burst) keeps its old drawing.
* `TBEmblem.ALIAS` maps every name the old set used (and the verb ids of the province card) to an emblem; `tests/emblem.gd` checks that every name maps, every mask exists, colours, the modes and a real draw.
* To change an icon: edit its symbol in `emblems.svg`, run the two render steps (needs Node with Playwright and Pillow), commit the PNG.
