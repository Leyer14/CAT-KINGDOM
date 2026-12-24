# P0 Vertical Slice Roadmap

## Current audit snapshot

The Windows branch is a playable Godot foundation with a pixel-grid target and an original upright cat-person hero. It already has:

- Movement, sprint, dodge, directional attack, resource collection and respawning.
- A 640×360 logical canvas, integer scaling, nearest filtering and pixel snapping.
- A first-run appearance creator: 12 coats, 6 patterns, 4 ear/tail silhouettes, 8 outfit palettes and 6 eye colours.
- A warm 9-slice UI theme, context menus and the removal of the old one-action hotkeys T/H/B/U/N/Q/C/V/G.
- Eight JSON-defined crops, 15 JSON-defined craft/cooking recipes, six-plus construction/decor objects and placement collision rebuilding.
- A 5×4 farm, weather (sunny/cloudy/rainy), rain watering, fishing, cooking, trader economy, four side quests plus the story, and three versioned save slots with legacy migration.
- Four resident NPCs plus trader Mars. Their current schedule model uses time/weather-driven target positions and direct movement; it is not yet NavigationAgent2D pathfinding.
- A connected two-floor mine with ore, a guardian miniboss, return passages and a persistent reward chest.
- Eight enterable, data-driven buildings: player home, tavern, smithy, herbalist, bakery, central market and two resident cottages. They use the original 32×32 interior atlas, per-room furniture and collision shapes, contextual entry/exit and safe return positions.
- Headless regression tests and an automated Windows x86_64 export workflow.

The current implementation is still not a finished P0 release. Key gaps and technical debt:

- `main.gd` remains a large coordinator; the interior renderer is extracted, but world state, UI, quests, economy and save orchestration still need smaller components.
- The outdoor village is not yet a cohesive, hand-authored 100×70 location. Several facades/landmarks still come from a transitional Kenney map and legacy prop atlas.
- Eight buildings are enterable, including the central market and two distinct resident homes. The town still needs its final hand-authored 100×70 layout, additional facades for the other existing buildings and unique resident schedules/events.
- NPC movement uses direct `move_toward` targets, not NavigationAgent2D; schedules and interactions need pathfinding and richer role-specific behaviour.
- The onboarding/tutorial loop, language-keyed RU/EN text, settings and input rebinding remain incomplete.
- Tool tiers, skill perks, fuller item/equipment/chest UX and combat telegraphs/hit-stop need additional depth.
- The collision debug overlay and smoke tests exist, but all outdoor routes, every doorway, furniture paths and shoreline routes still need systematic coverage.
- CI is not a substitute for a 30-minute human playtest on Windows. The current build has passed headless tests and export, but has not been manually tested on a physical Windows PC.

## Staged P0 implementation

1. **Foundation — implemented:** art bible, decisions, collision rules, 640×360 pixel grid, original humanoid cat art, themed UI, context-first controls, separate Windows branch.
2. **Character and persistence — foundation implemented:** first-run creator, saved appearance, three slots and migration from the earlier Windows ConfigFile. Still add wardrobe unlocks, fuller settings and key rebinding.
3. **Building interiors — first town slice implemented:** player home, tavern, smithy, herbalist, bakery, central market, Mira home and Bruno home with original room tiles, furniture, door interaction, collision and safe return. Next add roof hiding, interior NPC schedules and business-specific interactions.
4. **Village — in progress:** connect the new market and resident cottages with walkable paths and original facades. Still make the outdoor settlement a unified authored 100×70 map, replace transitional mixed tiles/props, and add garden, signage and route landmarks.
5. **People and story — foundation implemented:** four residents plus trader Mars, simple day/weather schedules, dialogue, gifts, four data-driven side quests and the main story. Next add NavigationAgent2D paths, richer schedules, personal events and a fifth quest if needed.
6. **Core loop — foundation implemented:** eight crops, 15 recipes, construction placement, fishing, cooking, gathering, combat and economy. Next add tool tiers, better tool animations, crafting filters and balance/perk progression.
7. **Mine — foundation implemented:** two floors, ore, reward chest, guardian miniboss and return path. Next add hazards, destructible ore/rock interaction and broader room variety.
8. **Onboarding and finish — not complete:** interactive first 10 minutes, RU/EN localization keys, settings, rebindable controls, sound mix, more combat feedback, accessibility and balance.
9. **Verification:** keep parser + headless smoke + Windows export green after each change. Expand tests for route reachability, building doors, all furniture blockers, save migration, 30-minute loop and player death/recovery. Run a manual Windows playtest before calling P0 complete.

## Exit criteria

No milestone is marked complete from documentation alone. Each code milestone must pass GDScript parsing, headless gameplay tests and Windows export. Actual Windows playtest remains a separate manual verification item.
