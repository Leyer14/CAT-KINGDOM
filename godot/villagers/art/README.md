# Village residents

`borey.png` (blacksmith), `leya.png` (herbalist), `sova.png` (tower keeper).

* Atlas 512×256: 8 columns × 4 rows of 64×64. Rows: down, left, right, up.
* Column 0 idle; 1–4 walk loop (7 fps); 5–7 profession work (4 fps).
* Foot anchor (32,56): the lowest sprite pixel is on row 55. Scale 0.85, nearest.
* In a centred `Sprite2D`, use `offset = Vector2(0, -24)` to put the feet on the node origin.
* `*_portrait.png`: opaque 128×128 dialogue portraits.
* `props.png`: 8 cells of 32×32: hammer, anvil, herb bundle, satchel, mortar,
  lantern, telescope, star chart.

Palettes, source hashes and provenance are in `manifest.json`. `source/` holds the
original AI-generated art and is hidden from Godot's import.

Rebuild from `godot/` with Pillow 13.0.0:

```
python villagers/art/tools/villager_art.py
python villagers/art/tools/villager_art.py --check
```
