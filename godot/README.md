# CAT KINGDOM — Windows vertical slice

CAT KINGDOM is an original cozy 2D 3/4 top-down pixel-art RPG about upright anthropomorphic cat people. The Windows branch is being reshaped into a polished vertical slice before the world is expanded.

## Engine and target

- Godot 4.8 Stable, standard GDScript, GL Compatibility.
- Windows 10/11 x86_64.
- Logical viewport 640×360; default window 1280×720 with integer scaling.
- Nearest-neighbour textures and pixel snapping.
- World grid: 32×32 px; player: 32×48 px with feet pivot.
- Main scene: `scenes/main.tscn`.
- Windows CI: `.github/workflows/windows-desktop.yml`.

## Controls

- WASD / arrow keys — move.
- Shift — run (uses stamina).
- Space — dodge.
- E or right mouse button — interact with the nearest visible contextual target.
- Left mouse button — attack toward the pointer.
- 1–8 — select crop seed in the hotbar.
- I — inventory; J — journal; M — show/hide minimap; Esc — pause.
- F3 — development collision overlay; F11 — fullscreen.
- Gamepad: left stick — move; A — interact; X — attack; B — dodge; Start — pause.

Actions are contextual: enter and leave buildings, talk/give gifts at a villager, trade at Mars, rest/cook/eat/sleep at a campfire, fish at the authored lakeshore, and craft/upgrade from the craft menu. The old one-action keys T/H/B/U/N/Q/C/V/G have been removed from the desktop input flow.

## Existing playable systems

- Forest exploration, resource gathering and respawning, combat, dodge i-frames, enemy respawn, boss encounter and story progression.
- Starter gathering patch near the village with a shared 112-pixel collection radius, target highlight, durability pips and stamina costs only on successful harvesting.
- 5×4 farm field, eight JSON-defined crops, till/plant/water/growth/harvest, eight-slot seed selection, seed purchase and crop sales.
- Four resident NPCs use JSON-defined home/work/social destinations; Mira and Bruno now have distinct enterable homes, and their day schedules point to their real home/work entrances.
- Sunny, cloudy and rainy weather is rolled by day; rain has a pixel overlay and waters crop plots automatically.
- Four data-driven side quests plus the main story; crop harvest progress persists even after selling the produce.
- Fifteen JSON-driven crafting/cooking recipes; grid-snapped buildables validate placement and rebuild their collision bodies on load.
- Connected two-floor mine with ore deposits, an ore guardian miniboss, return passages and a persistent reward chest.
- Fishing with timed bite/reel loop; campfire cooking and restorative meals.
- Campfire building, rest/sleep and weapon upgrade.
- Four named villagers plus trader Mars, dialogue, gifts and friendship progression.
- Eight enterable, data-driven interiors: player home, tavern «Тёплый ус», Bruno's smithy, Mira's herbalist shop, Ellie's bakery, the central market, Mira's cottage and Bruno's cottage. Each has a 32×32 tile floor, authored furniture, doorway and blocking geometry.
- Interior transitions hide the outdoor world and its collision shapes, preserve the return point, and restore the village when the player exits. The market and two new cottage facades use original CAT KINGDOM pixel art and connected footpaths.
- Frost Grove / Ember Marsh resource pockets, minimap, collision-debug overlay and three versioned save slots with migration from the earlier single-file Windows save.

## Art and architecture documents

- `ART_BIBLE.md`: visual scale, palette, pixel rules, humanoid-cat proportions, layering and UI rules.
- `DECISIONS.md`: branch isolation, pixel grid, interaction and save-compatibility decisions.
- `ASSETS.md`: original and third-party asset register with licensing notes.
- `docs/ROADMAP_P0.md`: current audit and staged vertical-slice plan.
- `docs/COLLISION_LAYERS.md`: collision bit assignments and authoring rules.
- `assets/village/interior_tiles.svg`: original 32×32 furniture and interior atlas.
- `scripts/interior_room.gd` + `data/interiors.json`: reusable, data-driven interior room builder and current building catalog.
- Original 32×48 pixel-art humanoid cat sprite sheet with four directions and walk/attack frame groups.
- Pixel 9-slice panel/button theme and a compact 640×360 HUD.
- First-run character creator: 12 coat colours, 6 patterns, 4 ear/tail silhouettes, 8 outfit palettes and 6 eye colours. Appearance persists and can be reopened from pause.

## Development status

This is an active prototype-to-vertical-slice conversion, not a finished release candidate. The eight interiors are a first reusable building slice, not a complete town. Remaining work includes the fully hand-authored 100×70 village layout, replacing transitional environmental tiles, pathfinding-based NPC movement, richer schedules and personal events, a short interactive onboarding sequence, language-keyed RU/EN text, options and key rebinding, tool tiers, more polished combat feedback, full route/interior collision coverage, and a 20–40 minute guided play-loop pass. The active Kenney environment tiles and the legacy CAT KINGDOM prop atlas are transitional and still need area-by-area replacement with the original art direction. See `docs/ROADMAP_P0.md`.

## Validation

The Windows workflow imports resources, parses all GDScript, runs headless gameplay smoke tests, exports a Windows x86_64 executable and uploads a ZIP artifact. Current interior tests cover all eight doors, room tile construction, furniture presence, outdoor layer hiding and restoration on exit; additional assertions cover the three new facades, wall shells and resident schedule destinations. A green CI run does not replace a manual playtest on a real Windows desktop.

## Build locally

Open the `godot/` folder in Godot 4.8, allow imports to complete, then press F6/F5 or export using the `Windows Desktop` preset.
