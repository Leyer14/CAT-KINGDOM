# Desktop HUD — CAT KINGDOM

Windows 10/11 x64, Godot 4.4.1 GL. This is a development-stage UI,
not a claim that the campaign or native Windows qualification is complete.

## Structure and direction

Repeated-use game surface: the world, player and enemy tells have priority.
The operating order is survival → current goal → optional details.

- Upper left: one 256 × 110 logical-pixel cluster for health, stamina, level,
  XP, coins and equipped weapon. Numbers remain readable without identifying
  colors; health/stamina labels sit on a dark ground, not on changing fills.
- Upper right: 154 × 108 minimap; existing overworld/ruins information remains.
- Lower left: location/time and one contextual objective, then three 30px-high
  controls: inventory, journal and pause. No always-open quest checklist.
- Boss encounter: thin bottom health strip and an explicit Space dodge cue.
  Player vitals remain visible inside ruins.
- Journal: full quest progress, resources, reward claim. Opens with J or mouse,
  freezes the world, closes with J/Esc. Rewards still use campaign transactions.
- Pause: Continue, save, audio, healing, campfire, weapon upgrade, controls,
  credits and exit. Esc works while main is paused; Enter activates Continue.

Mood: quiet, adventurous, pixel-world-first. Considered parchment ledger,
ornamental fantasy frame and reduced midnight instrument cluster; selected the
last because long-lived chrome should not compete with colorful village tiles.

## References and extracted attributes

1. Existing `pack/pack_workshop.gd`: cool dark material against warm cream
   text, real pixel inventory/weapon sprites, explicit input hints. Borrow its
   material family and sprite vocabulary, not its full-screen density.
2. Existing `scripts/arsenal_status.gd`: one icon, level/XP, live equipped rank.
   Preserve the API and information hierarchy, but consolidate survival stats.
3. Existing ruins minimap: discovered rooms and current-player marker. Retain
   the data model at a smaller footprint.

Deliberate deviation: a single current goal replaces the original checklist;
details become a paused, keyboard-accessible journal rather than disappearing.

## Tokens

- Ground `#142a30f2`, bar ground `#081c24`; no gradients or rounded chrome.
- Text `#f0e5c8`, secondary `#b8cbc3`, warm signal/focus `#e8cc8d`.
- Health `#dc786d`, stamina `#79bdaf`, XP `#dfc581`.
- Type sizes: 11/12/13/14/15/24 logical px; the existing system Cyrillic font.
- Edge inset 14px; 3/6/8/10/12px internal spacing; square surfaces.
- Interactive normal `#243f43`, hover/pressed `#3b5b58`; 2px gold focus outline.
- Real weapon atlas retained, nearest-neighbor filtering. No replacement art.

## Input and integration contract

`desktop_hud.gd` owns construction, modal focus and contextual presentation.
`main.gd` only delegates its HUD build/update/pause hooks. Inventory, progression,
quest transactions, save state, combat and player input remain in their owners.
Legacy label properties remain off-screen for existing campaign compatibility.
`HUD/ArsenalStatus` and `HUD/MiniMap` retain their paths and public contracts.
I/G remain untouched; H and C remain free for farm/appearance integrations.
J is the only new key. Informational regions ignore mouse input. Modal
backdrops block world clicks; background HUD buttons leave Tab order.

## Verification

```sh
cd godot
godot --headless --import
xvfb-run -a godot --audio-driver Dummy --script tests/desktop_hud_test.gd
xvfb-run -a godot --audio-driver Dummy --script tests/input_test.gd
```

The HUD suite injects viewport mouse/key events for pause/resume, J/Esc,
Enter/Tab, reward idempotence, inventory interlock, healing, upgrades,
campfire and saving; it also checks live progression, dungeon objectives,
boss cues and click-through informational regions. Existing suites cover
combat, equipment/save compatibility and broader gameplay.

Two visual iterations inspected actual GL village, journal, pause, ruins and
inventory captures. Corrected the two weakest dimensions: readability
(removed text-on-changing-fill health labels) and density (forced boss bar
back to 6px after Godot's default minimum-size update). The first input pass
also exposed paused-main Esc handling; the always-active HUD now owns closing
its modals. Captures use a fresh save, noon and dungeon room placement;
the boss cue is triggered by the real guardian wind-up routine.

Linux GL/input checks and a PE x64 cross-export do **not** establish native
Windows mouse/DPI/driver behavior. Windows 100/150/200% scaling, hardware
rendering/audio and cold-launch save reload remain native acceptance items.
