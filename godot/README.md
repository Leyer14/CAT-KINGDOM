# CAT KINGDOM — Windows vertical slice

CAT KINGDOM is an original cozy 2D 3/4 top-down pixel-art RPG about upright anthropomorphic cat people. The Windows branch is being reshaped into a polished vertical slice before the world is expanded.

## Engine and target

- Godot 4.8 Stable, standard GDScript, GL Compatibility.
- Windows 10/11 x86_64.
- Logical viewport 640×360; default window 1280×720 with integer scaling.
- Nearest-neighbour textures and pixel snapping.
- Main scene: `scenes/main.tscn`.
- Windows CI: `.github/workflows/windows-desktop.yml`.

## Controls

- WASD / arrow keys — move.
- Shift — run (uses stamina).
- Space — dodge.
- E or right mouse button — interact with the nearest visible contextual target.
- Left mouse button — attack toward the pointer.
- 1 / 2 / 3 — select crop seed in the hotbar.
- I — inventory; J — journal; M — show/hide minimap; Esc — pause.
- F3 — development collision overlay; F11 — fullscreen.
- Gamepad: left stick — move; A — interact; X — attack; B — dodge; Start — pause.

Actions are contextual: talk/give gifts at a villager, trade at Mars, rest/cook/eat/sleep at a campfire, fish at the authored lakeshore, and craft/upgrade from the craft menu. The old one-action keys T/H/B/U/N/Q/C/V/G have been removed from the desktop input flow.

## Existing playable systems

- Forest exploration, resource gathering and respawning, combat, dodge i-frames, enemy respawn, boss encounter and story progression.
- Starter gathering patch near the village with a shared 112-pixel collection radius, target highlight, durability pips and stamina costs only on successful harvesting.
- 5×4 farm field, eight JSON-defined crops, till/plant/water/growth/harvest, eight-slot seed selection, seed purchase and crop sales.
- Four resident NPCs use JSON-defined home/work/social destinations; rain sends them home.
- Sunny, cloudy and rainy weather is rolled by day; rain has a pixel overlay and waters crop plots automatically.
- Four data-driven side quests plus the main story; crop harvest progress persists even after selling the produce.
- Fifteen JSON-driven crafting/cooking recipes; grid-snapped decorative/functional buildables validate placement and rebuild their collision bodies on load.
- Connected two-floor mine with a second tilemap area, ore deposits, an ore guardian miniboss, return portals and a persistent reward chest.
- Fishing with timed bite/reel loop; campfire cooking and restorative meal.
- Campfire building, rest/sleep and weapon upgrade.
- Four named villagers plus trader Mars, dialogue, gifts and friendship progression.
- Frost Grove / Ember Marsh resource pockets, a dungeon room, minimap, collision-debug overlay and save/load.

## Current slice foundation (new in this pass)

- `ART_BIBLE.md`: visual scale, palette, pixel rules, humanoid-cat proportions, layering and UI rules.
- `DECISIONS.md`: branch protection, pixel-grid, interaction and save-compatibility decisions.
- `ASSETS.md`: original and third-party asset register with licensing notes.
- `docs/ROADMAP_P0.md`: audit and step-by-step vertical-slice plan.
- `docs/COLLISION_LAYERS.md`: collision bit assignments and authoring rules.
- Original 32×48 pixel-art humanoid cat sprite sheet with four directions and walk/attack frame groups.
- Pixel 9-slice panel/button theme and a compact 640×360 HUD.
- Context menus for craft, traders, villagers and campfires.
- Fifth named resident including trader Mars (four villagers plus one trader).
- First-run character creator: 12 coat colours, 6 patterns, 4 ear/tail silhouettes, 8 outfit palettes, 6 eye colours. Appearance persists in save data and can be reopened from pause.
- Three versioned save slots with migration from the earlier single-file Windows save.
- Shift sprint and logical pixel viewport.

## Development status

This is still an active prototype-to-vertical-slice conversion, not a finished release candidate. Current known gaps: unique NPC schedules, enterable homes and interiors, a fully authored village map, data-driven item/recipe/quest content, expanded crop/building sets, two-floor mine, weather and ambient systems, RU/EN localization, full options/rebinding, and a 20–40 minute guided loop. The staged plan is in `docs/ROADMAP_P0.md`.

## Validation

The Windows workflow imports resources, parses all GDScript, runs headless gameplay smoke tests, exports a Windows x86_64 executable and uploads a ZIP artifact. A green CI run does not replace a manual playtest on a real Windows desktop.

## Build locally

Open the `godot/` folder in Godot 4.8, allow imports to complete, then press F6/F5 or export using the `Windows Desktop` preset.
