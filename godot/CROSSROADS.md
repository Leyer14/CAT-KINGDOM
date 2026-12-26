# CAT KINGDOM — Crossroads integration

Development snapshot for **Windows 10/11 x64**, Godot **4.4.1**, GL
Compatibility. This is an integration milestone, not a finished game or release.

## Composition

Base: `feat/homestead` at `d9ed122`. Desktop HUD changes `e24a3ad` and
`0d5e838`, plus shrine content `f3f4698` and `50c71ab`, were transplanted
without a merge. The separate shrine wiring patch was adapted to the actual
Homestead and compact-HUD owners. Independent village-life and traveller-motion
branches are not part of this snapshot.

- Normal main scene connects the original Traveller hero/wardrobe, real
  transactional farm, shared pack/workshop/arsenal and compact desktop HUD.
- Ancient Ruins and Ember Marsh shrine use separate stable room/combat/save
  namespaces. Physics, enemies, minimap, music, camera, checkpoints, rewards and
  world transitions route through the currently active dungeon.
- Royal appearance and the forest story require both the Ancient Guardian's
  defeat and actual Heart of the Forest pickup. The shrine's Coal Charm cannot
  satisfy that achievement.
- Coal Charm returns **six stamina once per successful dodge**, also outside
  the shrine. Normal dodge cost remains eighteen.
- Dungeon titles disappear in the overworld. Claimed relic/charm hints describe
  the completed state immediately, including after F9. Campaign and journal
  objectives use one source of truth.
- Pause-menu exit and window-close now save before retiring the running scene.
  A failed save leaves the scene intact for retry. Atomic save/backup recovery,
  farm growth flushing and transient-combat reset remain in place.
- Windows export regression discovery includes the shrine and new Crossroads
  suites. The ZIP carries hero/farm/bog provenance alongside existing notices.

## Verification

Use a new `HOME`, `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, and `XDG_CACHE_HOME`
for each independent run. Never point tests at a player's actual saves.

```sh
G=/path/to/Godot_v4.4.1-stable_linux.x86_64
"$G" --headless --path godot --import
"$G" --headless --path godot --script tests/crossroads_test.gd
python -m unittest discover -s godot/tools -p test_windows_export.py
python godot/hero/tools/validate_art.py
python godot/farm/tools/generate_farm_art.py --check
python godot/tools/windows_export.py build --godot "$G" --clean
```

The export command parses every GDScript, runs all discovered gameplay suites,
checks both graceful exit controls, and exports a self-contained AMD64 PE with
embedded PCK. Inspect logs for errors even if the engine exits with code zero.

Both full dungeon keyboard proofs run the real unpaused scene with parsed
`InputEventKey` events. Each discloses one initial position fixture at its
overworld portal; neither changes health, enemy state, inventory, progression
or rewards during play:

```sh
xvfb-run -a "$G" --path godot --audio-driver Dummy --fixed-fps 120 \
  --script tools/keyboard_walkthrough.gd -- /tmp/crossroads-ruins
xvfb-run -a "$G" --path godot --audio-driver Dummy --fixed-fps 120 \
  --script bog/tests/bog_keyboard_proof.gd -- /tmp/crossroads-bog
```

Crossroads regression tests deliberately use documented state fixtures for
precise reload, migration, duplicate-transaction and reward-isolation checks.
The exported-pack restart probe also uses seed fixtures; it is distinct from
the keyboard gameplay proofs.

## Limits

Linux software-GL captures and loading the EXE's embedded PCK with Linux Godot
prove rendering/resources/gameplay and save restoration on that host.
They do **not** establish native Windows execution, Windows mouse/DPI/audio,
SmartScreen behavior or device performance. No merge, PR, tag or release is
part of this milestone.
