# CAT KINGDOM — Art Bible v1

## Visual identity
A warm, lived-in 2D 3/4 top-down pixel-art adventure about anthropomorphic cat people. Characters are upright and human-proportioned; feline identity comes from ears, muzzle, tail, paws and expressive posture. No chibi proportions, quadruped heroes, glossy gradients or mixed asset-pack aesthetics.

## World scale and camera
- Logical viewport: 640×360 pixels; default desktop window: 1280×720.
- Integer-only scaling, nearest-neighbour filtering and pixel snapping.
- World tile: 32×32 px. Existing 16×16 environmental source tiles are deliberately doubled to this grid while legacy map data is migrated.
- Player and villagers: 32×48 px sprites (48 px tall); feet sit on the world origin, with Y-sort by feet.
- Camera zoom 1.0 at logical resolution. Camera motion must not soften pixels.

## Palette
Use a compact warm woodland palette. These values are the source-of-truth anchors; derived shades should remain within the same hue families.

| Role | Colour |
|---|---|
| Deep outline / text shadow | #26352F |
| Forest shadow | #36583D |
| Main grass | #5E914B |
| Light grass | #83B865 |
| Meadow highlight | #B7C77B |
| Warm earth | #A77C50 |
| Path light | #C49A68 |
| Stone | #7D897A |
| Lake | #397F91 |
| Water highlight | #66B6BB |
| Warm UI gold | #E3C88E |
| UI deep green | #18372F |
| UI cream text | #F3D69A |
| Player teal cloth | #2F7774 |
| Player warm fur | #C9854D |

Biomes may add 4–8 accent colours, but must retain the shared outline, contrast and saturation rules.

## Character rules
- Human silhouette: head 1/5–1/6 of total height; shoulders, torso, arms, hips and two legs are separately readable.
- Ears, muzzle, whiskers, tail and paw-like hands carry the feline identity.
- Clothing must read as clothing, not coloured animal fur.
- 4 cardinal directions are authored first. Diagonals may reuse a cardinal pose until dedicated frames exist.
- Animation target: idle 4–6 frames, walk/run 6–8, tool 4–6, attack 4–6, dodge 4, hurt 2, sit/sleep 2–4.
- Pivot at the feet. Frame dimensions and pivot are identical across each animation.

## Environment and layering
Each gameplay screen uses at least:
1. Ground / autotile terrain and footpaths.
2. Non-blocking decals, flowers, grass, pebbles and particles.
3. Interactable or blocking world objects with explicit collision shapes.
4. Upper canopy / roofs / awnings / lanterns, sorted above actors when appropriate.

Buildings must have readable doors, windows, porches and distinct roof silhouettes. Water shore art and collision must share the same authored footprint. Decor that does not block movement must not create collision.

## UI kit
- Dark forest-green panels, warm gold 1–2 px borders, restrained corner radius and cream text.
- Pixel-nearest 9-slice panel and button textures; consistent hover, pressed, disabled and focus states.
- No unthemed stock Godot controls in player-facing screens.
- Logical 640×360 layout first; anchors and containers must keep HUD out of the playfield.
- Context actions appear only near the relevant object. The HUD is not a wall of key labels.

## Current implementation status
- In use: authored ground atlas and this branch's new humanoid-cat sprite sheet.
- Transitional: Kenney environment tiles and the original CAT KINGDOM object/enemy atlas. They are being reviewed and replaced area-by-area, not blindly mixed.
- Not yet complete: full building/interior atlas, 5 unique NPC outfits, weather VFX, animated shore/water, pixel font with Cyrillic glyphs, full UI icon sheet.
- Never mark an asset final until it passes palette, scale, transparency, pivot, animation and license review.
