# Changelog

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
