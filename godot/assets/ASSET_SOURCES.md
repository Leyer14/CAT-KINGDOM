# CAT KINGDOM — external game assets

The sources and license claims below were checked against their author pages. The ZIP files have **not** yet been committed: the itch.io download flow in this environment redirected to sign-in instead of returning the binary. A source page is not represented as an already integrated asset.

## Voxel Forest Ruins — Cole Foster
- Source: https://colefoster.itch.io/voxel-forest-ruins-pack
- License: CC0 1.0 Universal; the author explicitly allows commercial use, modification and redistribution.
- Full v1.1 archive: 11 MB; separate 16x16 edition: 1.9 MB.
- Contents: 283 32x32 tiles, 24 animated creatures (12 models × 2 palettes), 6 props, forest ruins, bog, animated water/lava, Godot 4 TileSet and Tiled sample map.
- Planned use: ruins/bog TileSet, animated enemies and dungeon areas.
- Checked: 2026-12-24.

## Mini Meadow — myobln
- Source: https://myobln.itch.io/game-assets
- License: CC0-1.0.
- Archive: mini_meadow_upload_bundle.zip, 64 kB.
- Contents: 75 16x16 tiles, grass/dirt/sand/stone, four water and shore frames, 10 nature props, sample map and manifest.json.
- Planned use: starting forest, river, shore and vegetation.

## Pixel Crawler — Anokolisa
- Source: https://anokolisa.itch.io/free-pixel-art-asset-pack-topdown-tileset-rpg-16x16-sprites
- Author describes it as permanently free and lists 500+ sprites, 3 heroes, 8 enemies, 50 weapons, forest and dungeon environments.
- License caution: free price is not itself a CC0 grant. Preserve and review the exact license/terms in the downloaded archive before release.
- Planned use: additional top-down characters, weapons and environments after palette/style review.

## Import policy
1. Keep original ZIP and README/LICENSE in godot/assets/licenses/.
2. Do not mix grids without explicit resampling: Mini Meadow 16x16; Voxel Forest full 32x32 (a separate 16x16 build is available).
3. Use nearest-neighbour filtering and integer scaling for pixel art.
4. Verify transparency, frame dimensions, pivots and animation metadata for every imported PNG.
5. Produce THIRD_PARTY_ASSETS.md with exact versions and license notices before release.

## Kenney Roguelike/RPG Pack
- Official page: https://kenney.nl/assets/roguelike-rpg-pack
- Direct archive: https://kenney.nl/media/pages/assets/roguelike-rpg-pack/12c03cd78b-1677697420/kenney_roguelike-rpg-pack.zip
- License: Creative Commons CC0 (confirmed on Kenney's official asset page).
- Contents: 1700 assets on a 16x16 grid, including RPG terrain, town/buildings, interiors, furniture, items, UI panels and buttons.
- CI fetch: the Godot validation workflow downloads the archive and exposes it as a short-retention artifact for inspection before deciding which pieces fit the game's art direction.
- Compatibility note: this pack has a 3/4/isometric-like perspective in the catalog; use only matching elements after visual inspection, not as a blind replacement for the top-down world.

## Orange Tabby — vinish.dev
- Source: https://vinish.dev/free-2d-game-assets/top-down-animals
- Direct sprite sheet: https://vinish-sprites.pages.dev/p/top-down-animals/orange-tabby.png
- License: CC BY 4.0; commercial use and modification allowed with attribution.
- Contents: top-down 3/4 cat with 8 directions, idle and walk animations; PNG sprite sheet. The author also provides a frame map and Godot SpriteFrames file on the asset page.
- Required credit in game: "Orange Tabby" by vinish.dev (https://vinish.dev/free-2d-game-assets), CC BY 4.0.
- CI downloads the transparent PNG and stores the attribution notice beside it.

## Gray Cat Asset Pack — skristi
- OpenGameArt source: https://opengameart.org/content/gray-cat-asset-pack
- Direct archive: https://opengameart.org/sites/default/files/catgray_0.zip
- License: CC BY 4.0; commercial use, editing and redistribution allowed with attribution.
- Contents described by author: 32×32 and 64×64 cat animation sets (idle, walk, run, jump, attack) plus top-down walk and attack.
- Required credit: Gray cat asset pack by skristi (https://opengameart.org/content/gray-cat-asset-pack), CC BY 4.0.
- CI downloads the archive and keeps the attribution notice beside the unpacked files.

## Kenney RPG Audio and Impact Sounds
- Official sources: https://kenney.nl/assets/rpg-audio and https://kenney.nl/assets/impact-sounds
- License: CC0 1.0; no attribution required.
- Selected clips: chop, knifeSlice, handleCoins, metalClick, grass footsteps, wood impact, metal impact and punch impact.
- Files are downloaded from the public mirror https://github.com/GeorgeQLe/assets-sfx-combat; original Kenney license notices are copied beside the audio files.
- Planned use: movement, harvesting, combat, crafting and trading feedback.

## Original CAT KINGDOM sprite atlas
- Source: existing project asset app/src/main/assets/sprites.svg.
- Ownership: original project artwork already maintained in this repository; not a third-party pack.
- Contents: hero, villager variants, slime, wolf, boar, wraith, boss, chest, crystal, herb, tree, rock, flowers, mushroom, log, lantern, crate, sign and campfire.
- Use in Godot: enemy and world-object atlas regions, complementing the imported CC0 environment and skristi player animations.


## Ancient Ruins — original CAT KINGDOM art

`assets/ruins/ancient_tiles.png`, `ancient_props.png`, `ancient_mosaics.png` and `torch_glow.png` are original pixel art/effects authored for CAT KINGDOM. Source: deterministic pixel painters in `tools/generate_ruins.py`; no third-party images, sampled game assets, external fonts or generated image service are used. Tiles are 16×16 pixels; props are 48×64 cells. The dungeon room layouts, lunar inscription/puzzle and encounter progression are original. Existing Kenney/skristi attribution above remains unchanged.


## Original creature animation and music integration
- Original five-creature sprite sheets, JSON timing/anchor metadata and
  reproducible generators: `assets/enemies/README.md`, `tools/generate_enemies.py`.
  Source branch feat/creature-art at 0a06a27; no third-party artwork.
- Original synthesized score, looping Oggs, FLAC masters, MIDI/JSON scores,
  generator and technical verification: `assets/audio/music/README.md`.
  Source branch feat/kingdom-music at 11c2382; no third-party melodies or samples.

## Starting village and Wildwood — original CAT KINGDOM art

`assets/biomes/wildwood.png` and `wildwood.json` are original pixel art and level design: terrain, buildings, trees, props and animation frames are drawn by the deterministic painters in `tools/wildwood_art.py` and laid out by `tools/generate_wildwood.py`. No third-party images, sampled game assets, fonts or generated image service are used.

## Inventory and workshop interface

`pack/assets/items.png`, `portrait.png` and `workshop_floor.png` are original CAT KINGDOM pixel art authored by `pack/tools/generate_pack_art.py`.

The Cyrillic UI font `pack/assets/Tiny5-Regular.ttf` is Tiny5 by The Tiny5 Project Authors (https://github.com/Gissio/font_tiny5), under SIL Open Font License 1.1. Full notice: `pack/assets/Tiny5-OFL.txt`; Windows ZIP distributions additionally include it at `LICENSES/pack/Tiny5-OFL.txt`.


## Original Homestead characters and crops
- Five hero outfits and props: original CAT KINGDOM generated source artwork and
  nearest-neighbour cutout rig; provenance and limitations in `hero/README.md`.
- Mars: original hand-authored indexed-pixel cat merchant in `hero/mars.png`,
  burgundy cap, blue-grey fur, pale moustache, indigo vest and gold apron/belt.
  Editable raster source is the pixel matrix in `hero/tools/mars_art.py`.
  No player frames, third-party packs or other games are used for Mars.
- Farm crops/soil/watering can: original pixel atlas, source and provenance in
  `farm/README.md`. All are textured sprites, not runtime polygon stand-ins.
