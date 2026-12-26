# Enemy sprites

Original CAT KINGDOM artwork, no third-party material. One sheet and one JSON per enemy kind used in `world.gd`:
`slime` (Слизень), `wolf` (Волк), `boar` (Кабан), `wraith` (Призрак), `boss` (Лесной страж).

Rebuild with `python3 tools/generate_enemies.py` from `godot/` (needs Pillow and numpy). `--check` verifies that the
committed files match the source. Edit the poses and palettes in `generate_enemies.py`; the renderer is `enemy_art.py`.
Do not paint over the PNG: the next rebuild replaces it.

## Metadata
- All boxes, cells and anchors are in sheet pixels. Draw at `scale` 2 with nearest filtering, like the biome tiles.
- `cell`: frame size. Region = `(frame * cell.x, row * cell.y, cell.x, cell.y)`.
- `anchor`: ground point between the feet inside the cell. Destination origin = `position - anchor * scale`.
- Art faces right. When mirrored, use `cell.x - anchor.x` as the anchor and mirror `body` and `reach` as well.
- `animations`: `row`, `frames`, `fps`, `loop` for `idle`, `move`, `attack`, `hurt`, `death`.
- `attack.hit_frame`: zero-based frame on which damage lands; earlier frames are the visible wind-up.
- `body`, `attack.reach`: suggested hurt and hit boxes `[x, y, w, h]` from the anchor.
- `shadow`: one separate cell. Draw it under the sprite with the same anchor and fade it out during `death`.
- Hop, float, lunge and hit flash are already in the frames; do not add a sine bob or a tint.
