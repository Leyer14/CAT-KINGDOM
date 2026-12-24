# CAT KINGDOM — native Godot desktop rebuild

CAT KINGDOM is being rebuilt as an original cozy open-world life-sim action RPG. The design combines a daily farm loop, village economy, crafting and gathering with exploration, combat, quests, equipment progression and dungeon expeditions. It is inspired by the cozy farm-life pacing of Stardew Valley, but uses original CAT KINGDOM characters, world, writing and visual identity.

## Engine and desktop target

- Godot Engine 4.8 Stable, standard GDScript build (no paid engine license or .NET dependency).
- Primary desktop target: Windows 10/11 x86_64.
- Renderer: Godot GL Compatibility for broad hardware support and crisp pixel-art rendering.
- Main scene: `scenes/main.tscn`.
- Windows CI export: `.github/workflows/windows-desktop.yml`.
- Windows export preset: `Windows Desktop`.

Open the `godot` folder in Godot 4.8, let the editor import resources, then press F6/F5 or run the Windows export preset.

## Desktop controls

- WASD / arrow keys or left gamepad stick — move.
- F or left mouse button — attack toward the mouse pointer; gamepad X — attack in the current facing direction.
- E or right mouse button — interact, gather, use portals and work farm plots; gamepad A — interact.
- Harvesting works within 112 world pixels; the nearby node is outlined and its remaining hits are shown above it.
- Resource gathering only spends stamina when a resource is actually harvested (3–6 stamina depending on the node); failed attempts and ordinary interactions are free.
- Gamepad B — dodge; gamepad Start — pause.
- Space — dodge.
- 1 / 2 / 3 — select turnip, carrot or moonberry seeds.
- T — buy the selected seed near Mars the trader.
- G — cast/cancel a fishing line at the lake; E reels in on a bite.
- C — cook fish stew at a built campfire; V — eat a meal.
- I — open the inventory; J — open the quest journal; H — give a gift to a nearby villager.
- Left mouse — attack; right mouse — interact.
- N — sleep at a built campfire and advance one day.
- B — build a campfire.
- U — upgrade the sword.
- Q — claim completed quests.
- Esc — pause; F11 — toggle fullscreen.
- Mouse — activate desktop interface controls.

## Gameplay systems

The native Godot branch preserves the existing CAT KINGDOM exploration/combat foundation and adds a first farm-life progression loop:

- Custom 16×16 pixel-art ground atlas with varied grass, flowers, dirt roads, stone village plaza, farmyard and a visible lake aligned to its collider.
- A starter gathering patch around the village, denser forest resource placement, reachable-node filtering, harvest outlines, hit feedback and durability pips.
- 5×4 farm field near the village with tilling, planting, watering, multi-day growth and harvesting.
- Three crop types with different growth times, seed prices and sale values.
- Seed purchasing and crop sales through the village trader.
- Four-season calendar with 28-day seasons.
- Lake fishing with a timed bite/reel loop; fish can be sold to the village trader.
- Campfire cooking: combine fish and berries into a restorative stew that restores health and stamina.
- Sleeping by a campfire to advance the day, restore health/stamina and progress watered crops.
- Persistent farm plots, seeds, harvest, fish and meals in the save file.
- Compact status panel, bottom quickbar, contextual interaction prompts, mouse-aimed combat and Xbox-style gamepad bindings.
- Camera zoom/smoothing tuned for desktop readability; corrected village collision footprints and an F3 collision-debug overlay.
- Three named village residents with dialogue, daily gifts, friendship levels and milestone rewards.
- Windows x86_64 export and CI smoke tests.

Existing forest, Frost Grove, Ember Marsh, dungeon, gathering, combat, NPC, story quest and equipment systems remain part of the project.

## Automated checks and build

The Windows workflow imports the project, parses all GDScript files, runs the gameplay smoke suite, exports a Windows x86_64 executable and uploads the packaged build as a GitHub Actions artifact.

## Production roadmap

This is an active development branch, not yet a release candidate. Remaining production work includes additional hand-authored biomes and connected world regions, more interior maps and dungeons, richer NPC schedules/relationships/dialogue, deeper crop/season content, fishing/cooking, more enemy families and boss patterns, accessibility/options, controller support, balance, performance profiling and an end-to-end Windows playtest.
