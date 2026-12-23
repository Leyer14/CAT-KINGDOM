# CAT KINGDOM — native Godot rebuild

This is the parallel native rebuild of CAT KINGDOM. The legacy Android WebView game remains untouched on the main branch; this project is developed on the godot-rebuild branch.

## Current playable foundation

- Godot 4.4.1, mobile GL Compatibility renderer, landscape Android layout.
- Kenney Roguelike/RPG 16×16 atlas (CC0) and a converted 100×100 Tiled sample map.
- A generated forest canopy and flower scatter layered over the imported tilemap.
- Two additional explorable sub-biomes inside the forest map: the Frost Grove with rare crystals and wraith patrols, and the Ember Marsh with medicinal herbs and tougher wildlife.
- Eight-direction 64×64 cat walk animations and eight-direction attack animations from skristi's Gray Cat Asset Pack (CC BY 4.0).
- Original CAT KINGDOM SVG atlas used for slimes, wolves, boars, wraiths, the forest guardian boss, trees, herbs and campfire art.
- Kenney CC0 audio: footsteps, sword swing, chopping, impacts, metal and coin sounds.
- Touch joystick, five mobile action buttons (including dodge), keyboard controls, forest/dungeon minimap and pause/save/exit menu.
- Combat, dodge invulnerability, enemy pursuit/respawn and hit flashes, forest guardian boss, resource gathering/regeneration, berry healing, village trader, campfire building/healing, weapon upgrades, hunt/gathering quests, a short story finale, day/night tint, sound toggle and persistent saves.
- In-game credits dialog and asset/license ledger at assets/ASSET_SOURCES.md.

## Open in Godot

Open this directory in Godot 4.4.1 or newer. Main scene: scenes/main.tscn.

## Automated checks

The Godot workflow imports the project, parses all scripts, runs gameplay smoke tests (map, atlas, animations, audio, gathering, combat, trader, crafting, quests and save/load), then launches the scene headlessly.

The separate Android workflow exports an ARM64 debug APK. It uses a temporary CI debug keystore; this is not a Play Store release signature.

## Current limitations — not release-ready yet

- Current world has a forest village and one small indoor ruin chamber. More hand-authored regions, biomes and dungeon rooms remain to be built.
- Basic collisions block the lake, major village buildings and dungeon room boundaries; fine-grained collision for every tree, fence, prop and tile still needs work.
- Frost Grove and Ember Marsh currently use hand-shaped tinted ground regions over the forest tilemap; their terrain tiles and bespoke structures still need a dedicated art pass.
- Enemy AI and boss attack patterns need expansion; NPC dialogue and the current story arc are intentionally short and need more content.
- No physical Android device compatibility/performance test has been completed.
- The Android debug build must not be presented as a store-ready release; a private release keystore and final app identity/signing are still required.
