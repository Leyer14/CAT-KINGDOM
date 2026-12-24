# CAT KINGDOM — Decisions

## Accepted decisions

### D-001 — Separate desktop branch
Windows development stays on `windows-stardew`. Android `main` is preserved and is not part of this desktop redesign.

### D-002 — Vertical slice before world expansion
Polish one connected village, its farm, a small forest route and a two-floor mine before expanding to additional large regions.

### D-003 — Pixel grid
Logical viewport 640×360, default window 1280×720, integer scaling, nearest filtering and pixel snapping. World tile 32×32. Characters are 32×48 with feet pivots.

### D-004 — Character identity
The playable cast consists of upright anthropomorphic cat people with human body proportions and clothing. Existing quadruped/animal-like player artwork is legacy and is not the final character direction.

### D-005 — Context-first interaction
E is the universal interact/confirm action. Object-specific options belong to that object's context menu. Remove isolated T/H/B/U/N/Q/C/V/G actions; retain only movement, sprint, dodge, interact, attack, hotbar, inventory, journal, map and pause.

### D-006 — Preserve save compatibility
The current ConfigFile save is treated as legacy version 0. New save data must be versioned and migrated; do not silently discard existing player progress.

### D-007 — One visual source of truth
All new artwork follows ART_BIBLE.md. Existing imported assets may remain during migration, but no new mismatched packs are added to the active scene.

### D-008 — Honest verification
A green headless CI build proves parsing, smoke tests and export, not that a developer physically tested the game on a Windows desktop. Reports must distinguish those facts.

## Open decisions
- Final Cyrillic pixel font and its redistribution terms.
- Whether to keep the Kenney town sheet or replace the village tiles with fully original tiles.
- Final weather simulation scale and save format after the P0 save migration.


### D-009 — Data-driven, reusable room interiors
The first enterable buildings are the player home, village tavern and smithy. Room dimensions, door positions, furniture, collision footprints and spawn/exit points live in `data/interiors.json`; all rooms use the original 32×32 `assets/village/interior_tiles.svg` atlas and the reusable `KingdomInteriorRoom` component. Exterior collision is disabled while inside and restored when exiting. Saves made indoors record the exterior return position to avoid loading into a hidden scene.

### D-010 — A functional village needs distinct public and private spaces
The authored town slice includes a central market and separate resident cottages for Mira and Bruno. Their exterior facades, door openings and walkable approach paths are part of the village layout; NPC home/work schedule targets must point to the matching authored doorstep rather than arbitrary nearby coordinates.
