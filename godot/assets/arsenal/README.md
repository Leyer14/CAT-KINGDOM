# CAT KINGDOM — original hero arsenal

Original pixel art authored specifically for CAT KINGDOM. No third-party weapon
assets, templates or borrowed game silhouettes. Reproducible with Pillow:
`python godot/tools/generate_arsenal.py`.

Short hue-shifted material ramps, one-pixel outlines and nearest-neighbour sampling.

* `icons.png`: four 32×32 cells, sword / axe / bow / staff.
* `weapon_frames.png`: eight 32×32 frames per row, same order. Bow string is
  progressively drawn and released; staff crystal pulses. Sword/axe are posed
  by the renderer with distinct light sweep / raised-head heavy chop timing.
* `effects.png`: eight 64×64 frames per row: dawn ribbon / root cleave /
  wind feathers / lunar rune burst.
* `projectiles.png`: four 32×16 frames per row, arrow / lunar bolt.

All sheets have a transparent background. Icons and weapon identity remain
recognisable without relying on colour alone: straight blade, crescent axe,
recurve bow, forked crystal staff. Weapon animations are world-space sprites;
damage, critical results and collision are resolved by `combat.gd`.
