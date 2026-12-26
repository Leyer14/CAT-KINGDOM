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

All five have 14 states × 8 distinct views × 8 frames, 4,480 runtime frames
in total. Four new three-quarter views (down_left, down_right, up_left,
up_right) have independent head/cheek, shoulder/accessory and foot depth;
diagonals no longer select a cardinal view or rotate the whole sprite.
Each 512×7168 atlas contains 64×64 cells; the foot anchor is (32,52).
Actual silhouettes are approximately 46 pixels tall. Binary alpha,
nearest-neighbour sampling, no runtime vector/shape stand-in.

State row order: idle, walk, dodge, interact, harvest, chop, mine, hurt,
death, sword, axe, bow, staff, run. Each state occupies eight rows: down,
left, right, up, down_left, down_right, up_left, up_right. Idle/walk/run loop;
one-shot states hold their last frame. Attack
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
pixel-art animations**, not a claim of 4,480 individually hand-drawn frames.
The new diagonal bases
project individual pixel clusters from the same original paintings, not
new AI sources or runtime transforms. Four cardinal views and their 2,080
original action/idle/walk frames remain byte-identical to the base branch.
The independent eight-pose run cycle has ground contact, compression,
push-off and flight, with counter-swinging arms, tucked boots and a forward
lean. It is not walk played at a higher rate.
The prop sheet contains original hatchet, pickaxe, herbs and map artwork.

Rebuild with Python + Pillow 13.0.0, from `godot/`:

```
python hero/tools/hero_art.py
python hero/tools/validate_art.py
```

The manifest records source hash, directions, timing and layout.
`source/cardinal_sha256.json` freezes the decoded RGBA of all original
cardinal frames at d9ed122; the art validator reconstructs the legacy atlas
order and compares those digests as a permanent visual regression check.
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

The existing external `ArsenalVisuals` renderer, campaign menus and unlock
rules are untouched. Timed attacks, tools, hurt/death and dodge retain
priority over sprint locomotion.

## Desktop movement

WASD/arrows walk at the existing 190 px/s. **Hold Shift** while moving to
run at 285 px/s; release Shift to walk immediately, or release movement
to stop while retaining the last of eight directions. Shift is not a toggle
and can be held before movement begins. Diagonal speed is normalized.
Running has no additional stamina price; combat, dodge and gathering keep
their existing costs. Dodge remains Space, 460 px/s for 0.2 seconds.

`KingdomPlayer` installs a `sprint` action with physical Shift only if the
project has not already defined that action, so a configured/rebound action
is honored and extra player instances cannot accumulate bindings. This
keeps the feature within `hero/**` and `scripts/player.gd`, without changing
project.godot or the shared desktop HUD. `is_sprinting` is transient, never
saved, and clears on checkpoint visual reset and death.

Damage starts hurt/collapse. A zero-health hero holds the death pose and
cannot move/attack/gather. The current campaign can respawn immediately;
the full 0.8-second cosmetic collapse is retained before control returns.
`reset_visual_state()` cancels transient cosmetics after a save/checkpoint
restore; it does not own the campaign's combat reset.

Compatibility animation aliases `idle`, `walk_1..8`, `attack_1..8` remain
for existing game/test consumers. New code uses explicit names such as
`idle_up_left`, `chop_down_right`, `bow_right`, `run_down_left`.
Legacy octant aliases now resolve to the actual matching diagonal frames.

## Validation / proof

```
godot --headless --path godot --audio-driver Dummy --script hero/hero_test.gd
godot --headless --path godot --audio-driver Dummy --script hero/motion_test.gd
xvfb-run -a godot --path godot --audio-driver Dummy \
  --rendering-method gl_compatibility --script hero/motion_walkthrough.gd \
  -- /tmp/motion-proof
```

Use a fresh isolated HOME for tests (the existing campaign owns saves).
The motion walkthrough uses real mapped WASD/Shift/F/Space keyboard events
for all five looks and eight directions. It checks hold/release behavior
against the production player and captures the real campaign/HUD/weapon
renderer; short routes reset the position to avoid cumulative collisions. Appearance
selection and contextual/death captures are explicit integration fixtures;
they do not pretend to test a menu or story unlock that this branch does
not own. Screenshots are real GL viewport captures.

Native Windows/DPI/mouse behavior and coordinator-owned menu/save/unlock
integration still require validation on the combined branch. A passing
Linux GL test is not evidence that the whole game is finished.
