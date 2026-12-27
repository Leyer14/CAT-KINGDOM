# CAT KINGDOM — native Godot rebuild

This is the parallel native rebuild of CAT KINGDOM. The legacy Android WebView game remains untouched on `main`; the active Windows x64 development line is `feat/village-life`.

## Current playable foundation

- Godot 4.4.1, GL Compatibility renderer, landscape desktop layout (Windows 10/11 x64 target).
- Original 16×16 starting-world atlas: a 100×100 village and Wildwood map with hand-laid streets, homes, market, fields, river crossings, ledges, shrines and forest clearings.
- Separate trunk/prop collision and overhead canopy layers. The legacy sample village/forest is no longer instantiated.
- Two additional explorable sub-biomes inside the forest map: the Frost Grove with rare crystals and wraith patrols, and the Ember Marsh with medicinal herbs and tougher wildlife.
- Five original 64×64 rigged pixel-art hero outfits with four authored cardinal views and eight-way movement; royal form is earned by retrieving the ruins relic. Original merchant Mars has his own sprite, not a copy of the hero.
- Original CAT KINGDOM SVG atlas used for slimes, wolves, boars, wraiths, the forest guardian boss, trees, herbs and campfire art.
- Kenney CC0 audio: footsteps, sword swing, chopping, impacts, metal and coin sounds.
- Desktop keyboard and mouse controls, six-room dungeon minimap and pause/save/exit menu. Current target: Windows 10/11 x64 only. Legacy touch scripts are retained but are not part of current acceptance.
- Combat, dodge invulnerability, enemy pursuit/respawn and hit flashes, forest guardian boss, resource gathering/regeneration, berry healing, village trader, campfire building/healing, weapon upgrades, hunt/gathering quests, farming, three original villagers with daily schedules, personal stories, daily commissions and services, a resident journal, day/night tint, sound toggle and persistent saves.
- The overworld minimap shows the live positions of Borey, Leya and Sova using the same identity colors as their in-world name tags; the dungeon minimap remains focused on room navigation.
- In-game credits dialog and asset/license ledger at assets/ASSET_SOURCES.md.

## Open in Godot

Open this directory in Godot 4.4.1 stable. Main scene: scenes/main.tscn.

## Automated checks

The Godot workflow imports the project, parses all scripts, runs gameplay smoke tests (map, atlas, animations, audio, gathering, combat, trader, crafting, quests and save/load), then launches the scene headlessly.

Windows x64 export, prerequisites, verification commands and packaging are documented in [WINDOWS_BUILD.md](WINDOWS_BUILD.md). Android is no longer a delivery target; legacy workflows are unchanged in this stage.

## Current limitations — not release-ready yet

- Current world has a forest village, two biomes and the six-room Ancient Ruins dungeon. The rest of the full game campaign is not complete.
- Village and biome obstacles share collision and walkability data. Enemy pursuit slides along terrain, respects harvestable solid nodes and cannot enter the village sanctuary; it does not yet perform long-range pathfinding.
- Frost Grove and Ember Marsh use original 16px tilesets, animated waterways and bridges. The shrines and arches are landmarks, not quest encounters yet.
- Enemy AI and boss attack patterns need expansion. The three villagers have working schedules, pathfinding, dialogue, daily tasks and persistent progression, but their night-time home destinations are still outdoor points: enterable house interiors and longer story arcs remain future work.
- Windows 10/11 x64 is the current target. Automated Linux GL checks do not establish native Windows hardware compatibility. Android/APK delivery is out of scope.

## Biome maintenance

The art and layouts under `assets/biomes` are original CAT KINGDOM work. Edit `tools/biome_art.py` and `tools/generate_biomes.py`, then run `python3 tools/generate_biomes.py` with Pillow and NumPy installed. Use `--check` to compare the committed maps and decoded pixels. No Python is needed at runtime.

From this folder run `godot --headless --import`, then `godot --headless --script res://tests/world_test.gd` and `godot --headless --script res://tests/smoke_test.gd`. Each test uses a separate save. The world suite checks routes on the static grid, physics clearance, movement across bridges, water barriers and migration from older terrain.
### Starting-world maintenance and input proof

The integrated starting world comes from `feat/wildwood-art` at `d15f314`. Edit `tools/wildwood_art.py` and `tools/generate_wildwood.py`, then run `python3 tools/generate_wildwood.py --check` to verify committed pixels and layout. `tests/wildwood_test.gd` verifies art, routes, collision and movement; `tests/world_integration_test.gd` additionally guards main-scene wiring, sanctuary migration, dynamic resource collision and the minimap.

`godot --path godot --audio-driver Dummy --fixed-fps 60 --script res://tools/world_walkthrough.gd -- /absolute/proof/directory` starts at the normal spawn and uses mapped WASD/E key events to visit 14 destinations, speak to the trader, cross both biomes, return through the village and enter/leave the ruins. It records genuine rendered frames when given an output directory (use a GL display, or `xvfb-run -a` on Linux). Enemies are disabled in this navigation-only run; combat is covered separately by the smoke, arsenal, AV and ruins suites. Without an output directory it can also run headlessly. No location is reached by teleporting in this walkthrough.

### Kingdom Trails integration

`feat/kingdom-trails` combines inventory/campaign `9fb3a10` with starting-world `31a6bb0`. The normal clock now drives Wildwood's authored lamps and fireflies. Sanctuary entry cancels pending enemy impacts as well as pursuit; the central damage guard protects only outdoor sanctuary positions. Daytime village music uses that same boundary and nearby bosses cannot hijack sanctuary music. Boss priority, telegraphed damage, dodge and dungeon hazards remain active outside it. `tests/trails_integration_test.gd` verifies the boundary crossing, fresh attacks after leaving safety, full lighting cycle and boss/music priority. The smoke dodge fixture explicitly lands an impact outside the sanctuary, avoiding a false pass from village protection.

Pause-menu exit and the desktop window close request now dispose the running scene and allow asynchronous audio playback releases to drain before ending the engine. The Windows build runs `tools/launch_check.gd` against both actual exit paths rather than abruptly killing a live music stream with `--quit-after`. Runtime error detection remains enabled; authoring/tests/tools are still excluded from exported content.


## Ancient Ruins (original pixel art)

Enter the eastern forest portal with **E** (or right-click nearby). Six persistent rooms:

1. **Overgrown Vestibule** — safe ancestral fire, healing supplies, inscribed guidance and a cracked masonry secret.
2. **Spike Gallery** — staggered chasms with stone bridges, amber-warning spike traps, a sentinel and a locked bronze door.
3. **Moon Archive** — bookshelves, a readable Russian clue, ordered rune puzzle and sealed bronze-key coffer.
4. **Flooded Forge** — animated water, cross-shaped bridges, two sentinels, rare ore, supplies and a sealed lever.
5. **Guardian Sanctuary** — two-phase ancient guardian with visible wind-up, dodgeable area slams and the Heart of the Forest relic.
6. **Root Cache** — optional irregular annex with one-time treasure, rare crystal and moon moss.

Progression: archive runes → bronze key → gallery lock → forge sentinels/lever → guardian → relic → trader finale. Defeated dungeon enemies, consumed keys, opened chests, collected rare nodes, discovered secrets, rune progress, seals and current room survive saves. Forest enemies/resources retain their original regeneration. Older saves retain inventory/story progress and migrate to valid dungeon positions.

Desktop controls: **WASD / arrows** move, **F / left mouse** attack (mouse aims), **E / right mouse** interact, **Space** dodge, **R** eat berry, **Esc** pause, **F5** quick-save, **F9** quick-load. **B/U/Q** retain campfire/weapon/quest shortcuts. A nearby-object prompt explains each interaction.

Original art is baked with `python3 tools/generate_ruins.py` (Pillow required for authoring only). `--check` compares decoded RGBA pixels. Runtime uses 16px TileMapLayers with matching physical collision/walkability, original 48×64 pixel props, carved mosaic inlays and small torch-light VFX; no external source art is used for these dungeon sheets.

Run `godot --headless --script res://tests/ruins_test.gd` in addition to the two existing suites. It checks all six room routes, 2,552 open and 1,048 blocked physics cells, real movement/bridge/water/dodge behavior, full lock/puzzle/combat/relic progression, death recovery, scene-recreated saves and legacy migration. Test positions are fixtures; the separate recorded keyboard walkthrough is stronger end-to-end input evidence. A passing suite or export does not make the entire game release-ready.


### Reproducible input evidence

`tests/input_test.gd` sends real mouse-button and R-key events through Godot's input dispatcher. It guards against an invisible full-screen UI layer intercepting desktop clicks. Run it alongside the other suites.

`godot --path godot --audio-driver Dummy --script res://tools/keyboard_walkthrough.gd -- /absolute/proof/directory` runs a fresh, fully active six-room playthrough via ordinary keyboard events and movement inputs, including all five fights, the secret annex, rune puzzle, F5/F9 save/load and return to the forest. Use a real GL display (or `xvfb-run -a` on Linux), **not** `--headless`. Only the initial position outside the forest portal is a fixture; subsequent motion, interactions, combat, healing and dodge use controls. It captures genuine game frames and a final JSON state; it does not alter health, enemy HP, inventory or progress flags to pass. This is not a substitute for native Windows playtesting.


## Интеграция звука и существ (feat/kingdom-av)

База руин сохранена: c932b2e. Ассеты перенесены **только по ассетным путям**
из feat/creature-art (0a06a27) и feat/kingdom-music (11c2382), без merge
и без замены gameplay-кода из старых оснований этих веток.

- `scripts/creature_art.gd` читает JSON каждой из пяти существующих пород:
  размер ячейки, ground-anchor, масштаб 2, FPS, цикличность и hit_frame.
  Idle/move/attack/hurt/death показываются без прежнего sine-bob и tint.
  Разворот отражает всю систему координат относительно опоры.
- Обычные враги предупреждают замахом и янтарной дугой. Урон приходит один
  раз на объявленном кадре, не при касании. От удара можно отойти или
  уклониться. Круг Стража радиусом 116 px рисуется над спрайтом; длинный
  замах синхронизирован с ударной позой. Здоровье Стража вынесено в отдельный
  нижний HUD, чтобы высокий силуэт и верхняя панель его не закрывали.
- `scripts/music.gd`: два потоковых Ogg-плеера, отдельная шина Music,
  перекрёстное затухание 1.6 s. Приоритет: живой близкий босс → руины →
  ночная улица → деревня / лес. Повторный выбор не перезапускает петлю,
  быстрый разворот перехода сохраняет курсоры. Пауза останавливает курсоры
  и переход, сохранённый переключатель звука управляет также музыкой.
- При загрузке сохраняется мир/прогресс, но сбрасываются временные позы
  и замахи: сохранённый удар не может нанести «старый» урон.

Дополнительная регрессия: `godot --headless --path godot --script
res://tests/av_test.gd` из корня репозитория. Она проверяет реальные границы
Ogg-петель, переходы/паузу/mute/load, все анимационные состояния и моменты
урона. `tools/keyboard_walkthrough.gd` проходит руины через InputEventKey
(WASD/E/F/Space/R/F5/F9), без телепортов или выдачи предметов после
начального fixture у портала; сохраняет игровые кадры и JSON результата.
Это автоматизированные клавиатурные события в настоящем Godot-процессе,
не ручная приёмка на физическом Windows-ПК. Linux/Xvfb, headless и
успешная сборка не заменяют нативную Windows-проверку или финальную приёмку игры.

### Homestead integration

`feat/homestead` starts at verified Kingdom Trails `ade04fe`, then integrates
Traveller `55ac7b7` and Village Farm `8061d24`.
**C** opens the five-outfit wardrobe. Four looks are available immediately;
royal requires the real Ancient Guardian defeat and collected Heart of the Forest
(dungeon achievement, not a cosmetic save flag or legacy `boss_defeated`).
Selection survives F5/F9 and process restart. Cosmetics never change stats.
**H** near the southern village fields opens farming; **E** plants, waters and
harvests there before normal resource interaction. Crops grow while adventuring
and stop in menus; farming remains optional and does not gate the ruins.
Fractional active growth is flushed before saves and discarded on successful load.

`tests/homestead_test.gd` covers production wiring, mouse/C outfit selection,
save/load and recreated-scene persistence, locked/invalid save choices, earned
royal access, contextual tools, weapon suppression and fractional crop growth.
`tests/farm_campaign_test.gd` uses the actual connected farm; a missing map fails
instead of silently skipping. Windows build discovery includes `hero/hero_test.gd`
as well as every `tests/*_test.gd`, and parses all GDScript modules.

Game evidence uses real Linux GL viewports and mapped inputs. Explicit position,
economy or accelerated-growth fixtures are labelled in their test source.
Native Windows execution, DPI, GPU drivers and physical mouse play remain unverified;
this tested development snapshot is not a completed campaign or release.
