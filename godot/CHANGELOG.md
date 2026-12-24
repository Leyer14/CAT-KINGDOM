# Changelog

## 2026-12-25 — Central market and two resident homes
- Added three new data-driven, enterable rooms: the central market, Mira's cottage and Bruno's cottage.
- Authored three original pixel-art exterior facades for the market and resident homes.
- Added separate wall collision shells with door openings and resource-free building footprints.
- Connected both homes and the market square with walkable village paths.
- Aligned Mira and Bruno's daily home/work destinations to the new doorsteps and the smithy.
- Expanded the doorway regression suite from five to eight rooms, including art, collision and schedule assertions.

## 2026-12-24 — Three enterable village interiors
- Added an original 32×32 pixel-art interior atlas for home, tavern and smithy furniture.
- Added a data-driven interior catalog and reusable TileMapLayer room component.
- Added visible exterior door markers, segmented house-wall colliders with clear openings, contextual entry and a return point.
- Outdoor layers and collision shapes are disabled while indoors and restored on exit.
- Added headless tests for all three entrances, room furniture, exit hints and return to the village.
- Godot 4.8 CI passed: import, GDScript parsing, smoke tests, Windows x64 export and package upload.

## 2026-12-24 — Vertical slice foundation
- Audited the Windows Godot branch and documented the current gaps against the P0 brief.
- Added the CAT KINGDOM Art Bible, implementation decisions, roadmap and collision-layer specification.
- Established a 640×360 logical pixel-art target with integer scaling and pixel snapping.
- Replaced the quadruped-style placeholder player animation source with an original upright cat-person sprite sheet.
- Reworked desktop interactions around contextual object menus and removed legacy one-off action hotkeys.
- Added a fourth villager to bring the village cast to four residents plus the trader.
- Existing farming, resource gathering, quests, trading, fishing, cooking, combat and saves remain in the regression suite.

## 2026-12-24 — Resource collection reliability
- Unified the harvest prompt and collection radius at 112 world pixels.
- Ordinary interactions and failed collection attempts no longer consume stamina.
- Added starter resources to old saves when the nearby patch is missing.
- Added harvest target highlighting, durability pips and hit feedback.
