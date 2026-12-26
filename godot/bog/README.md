# Святилище трясины / Ember Marsh shrine

Godot **4.4.1**, GL Compatibility, Windows 10/11 x64. Original side-dungeon;
not a replacement for Ancient Ruins and not an automatic main-scene attachment.

## Content

- Four authored rooms with one collision/walkability grid: coal landing,
  two-channel sluice hall, guardian arena, optional root garden.
- Both valves are required for arena entry. The inscription gives the secret clue.
- Bog Guardian has three health-based phases. Ring centre/outside are safe,
  seed positions lock at warning start, cross-root diagonals are safe.
- Carapace takes 45% damage until an impact exposes it. Recovery windows:
  1.85 / 1.45 / 1.15 seconds; warnings: 1.25 / 1.05 / 0.88 seconds.
- Unique **Угольный оберег** returns six stamina once per real dodge, including
  outside the shrine. It is not the royal appearance or ancient-ruins relic.

## Integration seam

The exact tested wiring diff is supplied separately to the integration owner.
Only `godot/bog/**` belongs to this branch.

1. World adds `KingdomBogShrine`, routes its `contains`/`is_walkable` and
   `safe_position`, and skips the shared creature renderer for `enemy.bog`.
2. Main calls `bog.interact(game)` before normal gather routing and calls
   `bog.tick(game, delta)` every frame, **also outside the dungeon** for the charm.
   Skip normal enemy AI for `enemy.bog` and while the shrine is active.
3. Combat context is `100 + current_room` while active; normal weapon attacks
   use `damage_multiplier(enemy)`. Defeat routes to `bog.enemy_defeated(enemy)`.
4. Save `bog.save_state()` in its own `bog_shrine/state` section. Restore it
   before enemy reconciliation and call `ensure_enemies`. Clamp active state
   against `player.in_dungeon`; use shrine bounds/repair/checkpoint if active.
5. Russian HUD consumes `TITLES`, `objective`, `hint`, `phase`, `boss_caption`.
   The minimap delegates to `draw_minimap`. Music uses boss/ruins contexts.

The boss is created lazily on first arena visit, UID `ember_bog_guardian`,
room `102`, `bog=true`, `ruins=true`. Stable flags, chests, valves, secret and
reward save independently of the existing ruins. Leaving, dying or loading
cancels warnings and transient attacks; standard combat projectiles reset at
room transitions. Common combat still owns XP/coins and ordinary enemy loot.

## Reproducible verification

After applying the supplied wiring:

```sh
G=/path/to/Godot_v4.4.1-stable_linux.x86_64
cd godot
HOME="$(mktemp -d)" "$G" --headless --import
HOME="$(mktemp -d)" "$G" --headless --script bog/tests/bog_shrine_test.gd
HOME="$(mktemp -d)" xvfb-run -a "$G" --audio-driver Dummy \
  --script bog/tests/bog_keyboard_proof.gd -- /tmp/bog-proof
```

Acceptance test: 50 checks, including all 2,400 cells checked against real
physics, WASD/dodge, partial progress reload, normal weapon attacks, each
warning/damage/safe region, unique reward, replay protection and old ruins.

Keyboard proof has one disclosed starting-position fixture at the existing
marsh gate. After that it uses parsed WASD/E/F/Space/R events only: secret,
both valves, full three-phase battle, altar, fresh scene from actual auto-save,
duplicate claim attempt, and exit to the overworld. No health, boss, inventory
or progression modifications are used in this proof.

The Windows executable is a **development integration proof**, not a release.
Linux software-GL play and embedded-resource verification do not replace a
native Windows mouse/DPI/audio/relaunch check.
