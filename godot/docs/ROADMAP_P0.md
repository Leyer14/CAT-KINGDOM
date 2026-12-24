# P0 Vertical Slice Roadmap

## Audit snapshot
The Windows branch already contains a playable technical foundation: movement, one animated cat placeholder, a forest map, resource nodes, farming, seed purchases, fishing, cooking, campfires, combat, a boss, quests, a trader, three villagers, friendship gifts, a minimap and a single-room dungeon. CI already covers much of this loop.

The current state is not yet a P0 vertical slice:
- `main.gd` is a large coordinator (over 1,100 lines); world, UI, save and gameplay concerns are tightly coupled.
- The active scene uses a mixed Kenney tile sheet, skristi cat animation source and original CAT KINGDOM atlas.
- The player sprite is animal-like rather than an upright, clothed cat person.
- The project uses a 1280×720 logical canvas and canvas-item stretch, not a crisp 640×360 integer-scaled pixel canvas.
- Context is inconsistent: several actions are hidden behind T/H/B/U/N/Q/C/V/G; other actions are always-visible buttons.
- Only three crops and three villagers exist (plus Mars the trader); NPC schedules and enterable interiors are absent.
- The current dungeon is one room, not two connected floors.
- The save is one unversioned ConfigFile; only one slot exists.
- Weather, full character creator, several building interiors, 15 recipes, six buildables and a polished onboarding sequence are not present.
- Collisions are mostly hand-authored rectangles/polygons; the debug overlay exists, but all house, shore and interior routes still need a systematic audit.

## Staged P0 implementation
1. **Foundation / this step:** write the art bible and decisions, lock a pixel grid, make the hero and cast read as upright cat people, remove legacy action hotkeys and introduce context actions.
2. **Character and UI:** first-run character creator (coat colours, patterns, ears/tail, eyes and outfit presets), saved appearance data, themed 9-slice UI, responsive HUD, RU/EN string catalog and settings.
3. **Village:** author a coherent 100×70 tile village with player home, market, tavern, smithy and NPC homes; implement doors, interiors, roof hiding and exit-safe scene routing.
4. **People and story:** four villagers plus Mars (five named residents) with simple day schedules, role-specific conversations and five quests.
5. **Core loop:** crop set is now eight data-driven entries; next add tool tiers, 15 data-driven recipes, six buildables with placement preview/collision validation, timed fishing and better combat feedback.
6. **Persistence:** move the existing ConfigFile to the separate three-slot SaveManager, verify migration from the previous single-file save and test independent slot load/save.
7. **Mine:** two connected floors, ore, chests, hazards, a mini-boss and a safe return path.
8. **Verification:** automated save/migration, doors, route, crop, crafting, quest, combat and 30-minute play-loop checks; Windows x64 export.

## Exit criteria
No milestone is marked complete from documentation alone. Each code milestone must pass GDScript parsing, headless gameplay tests and Windows export. Actual Windows playtest is a separate manual verification item.
