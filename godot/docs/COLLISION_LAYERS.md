# Collision Layers — Windows vertical slice

| Layer | Bit | Meaning |
|---|---:|---|
| World solid | 1 | House bases, rocks, wall segments and blocking environmental geometry |
| Player | 1 | Player body; collides with world solid |
| Interactables | 2 | Reserved for future triggers and interaction sensors |
| Enemies | 4 | Reserved for enemy body separation and attack sensors |
| Projectiles | 8 | Reserved for future ranged combat |

Current prototype implementation uses collision layer 1 for the player and StaticBody2D world blockers. World StaticBody2D nodes set layer 1 and mask 0; player uses layer 1 and mask 1.

## Authoring rules
- Every blocking shape must be visible or correspond to a visible wall/base.
- Do not use a single large rectangle for a house. Use separate wall segments and keep doors clear.
- Shore polygons follow the visible water bank; the water itself must not overlap a walkable bridge or dock.
- Decorative canopy, flowers, signs and roof overhangs are non-blocking unless a specific visible trunk/support blocks movement.
- Door triggers are sensors, not solid bodies.
- Every route around the village, each door, every shoreline approach and every interior exit must be included in smoke tests.
- F3 toggles the existing collision-debug overlay; retain it during migration.


## Interior rules
- Interior rooms use 32×32 cells and visible wall perimeter tiles.
- The south doorway remains open in both the room TileMap and wall collision.
- Furniture collision is authored in `data/interiors.json` next to its tile coordinate.
- The outdoor world collision tree is disabled while the player is in a room; it is restored on exit.
- Every room must have a tested spawn point, an unblocked exit and a return point outside its own door.
