# Original Traveller hero

Runtime pixel art for CAT KINGDOM / Godot 4.4.1, GL Compatibility. Windows
10/11 x64 is the product target. No Android work is included.

## Art

Five original, visually distinct full outfits (not palette swaps):

* `traveller`: ginger tabby, teal scarf, leather travel satchel.
* `ranger`: silver cat, rust-red hood, bedroll backpack.
* `herbalist`: calico, green sash and herb satchel.
* `explorer`: dark tuxedo, brass goggles, plum cloak.
* `royal`: cream cat, gold crown, crimson ermine cape. **Locked by default.**

All five have 13 states × 4 cardinal views × 8 frames, 2,080 runtime frames
in total. Movement remains eight-way. Diagonals select the dominant cardinal
view; there are **four authored views, not eight unique diagonal drawings**.
Each 512×3328 atlas contains 64×64 cells; the foot anchor is (32,52).
Actual silhouettes are approximately 46 pixels tall. Binary alpha,
nearest-neighbour sampling, no runtime vector/shape stand-in.

State row order: idle, walk, dodge, interact, harvest, chop, mine, hurt,
death, sword, axe, bow, staff. Each state occupies four rows: down, left,
right, up. Idle/walk loop; one-shot states hold their last frame. Attack
playback speed fits the existing authoritative weapon duration exactly;
damage timing, stamina prices, reach and cooldowns remain with combat/arsenal.
Existing weapon sprites, trails, arrows and magic are not duplicated here.

### Provenance / editable source

`source/cats.webp` and `source/props.webp` are original AI-generated artwork
created for this project on 2026-12-26 (GPT Image 2.6). No downloaded character
pack or other game's sprites are used for the new hero. The generator
normalizes, palette-reduces and assembles those source pixels into a cutout
rig: head, torso, side/arm accessories and feet have distinct poses. Rolls
and collapse use pivoted nearest-neighbour transforms. These are **rigged
pixel-art animations**, not a claim of 2,080 individually hand-drawn frames.
The prop sheet contains original hatchet, pickaxe, herbs and map artwork.

Rebuild with Python + Pillow 13.0.0, from `godot/`:

```
python hero/tools/hero_art.py
python hero/tools/validate_art.py
```

The manifest records source hash, directions, timing and layout.
`source/.gdignore` keeps raw generative sources out of Godot's import scan.
`appearances.png` is a review contact sheet, not a game screenshot.

## Integration interface (KingdomPlayer)

```
set_appearance(id: String) -> bool
set_royal_unlocked(value: bool)
available_appearances() -> Array[Dictionary]
appearance_portrait(id: String) -> Texture2D
play_interaction(kind: String = "interact", duration: float = 0.55)
reset_visual_state()
```

Unknown and locked appearance selections fail without touching the current
look. Revoking a royal unlock while wearing royal restores traveller.
`appearance_changed(id)` is emitted on successful selection. Choice
dictionaries have `id`, localized `name`, `locked`, `portrait`, `unlock_hint`.
Cosmetics never alter health, armor, progression, stamina or weapon ranks.

The coordinator owns menu, saves and story unlock wiring. Recommended load
order: restore trusted story progress, derive royal access from it,
`set_royal_unlocked(...)`, select the saved id with traveller fallback,
then `reset_visual_state()`. Do not trust an arbitrary cosmetic save field
as proof of a story unlock.

`gather()` still emits the existing signal and spends the existing 8 stamina.
It starts the generic interaction. After target resolution, callers may
face the target and call `play_interaction(node.kind)` for contextual tools:
tree→chop, rock/crystal→mine, berry/herb→harvest,
talk/chest/campfire→interact. This hook is cosmetic-only: it cannot grant
loot, emit another gather or spend stamina again.

The external `ArsenalVisuals` renderer should suppress held combat weapons
while a timed noncombat interaction/hurt/death visual is active (or health
is zero). This branch intentionally does not edit that renderer or main.gd.
The existing trader setup copies hero frames; main.gd should give the NPC
its own distinct existing sprite rather than cloning the traveller.

Damage starts hurt/collapse. A zero-health hero holds the death pose and
cannot move/attack/gather. The current campaign can respawn immediately;
the full 0.8-second cosmetic collapse is retained before control returns.
`reset_visual_state()` cancels transient cosmetics after a save/checkpoint
restore; it does not own the campaign's combat reset.

Compatibility animation aliases `idle`, `walk_1..8`, `attack_1..8` remain
for existing game/test consumers. New code uses explicit names such as
`idle_up`, `chop_left`, `bow_right`.

## Validation / proof

```
godot --headless --path godot --audio-driver Dummy --script hero/hero_test.gd
xvfb-run -a godot --path godot --audio-driver Dummy \
  --rendering-method gl_compatibility --script hero/hero_walkthrough.gd \
  -- /tmp/traveller-proof
```

Use a fresh isolated HOME for tests (the existing campaign owns saves).
The walkthrough uses real mapped WASD/F/Space/E keyboard events. Appearance
selection and contextual/death captures are explicit integration fixtures;
they do not pretend to test a menu or story unlock that this branch does
not own. Screenshots are real GL viewport captures.

Native Windows/DPI/mouse behavior and coordinator-owned menu/save/unlock
integration still require validation on the combined branch. A passing
Linux GL test is not evidence that the whole game is finished.
