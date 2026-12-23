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
