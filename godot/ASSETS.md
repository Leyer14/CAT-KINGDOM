# CAT KINGDOM — Active asset register

## Original project assets
- `assets/catkingdom_ground.svg` — original 16×16 ground atlas authored for this project; used at 2× to create 32×32 world tiles.
- `assets/village/interior_tiles.svg` — original 32×32 interior atlas: timber and stone floors, walls, windows, doors, bed, tables, chairs, storage, plants, counter, forge and work furniture.
- `assets/humanoid_cat.svg` — original 32×48 upright cat-person sprite sheet; four cardinal directions, walk and attack frame groups.
- `assets/humanoid_cat_tall_bushy.svg`, `assets/humanoid_cat_round_short.svg`, `assets/humanoid_cat_tuft_ringed.svg` — original alternate ears/tail silhouettes used by the four character feature presets.
- `assets/app_icon.svg` — original CAT KINGDOM application icon.
- `assets/vendor/original/cat-kingdom-atlas.svg` — original project prop/enemy atlas from the legacy project source; use is transitional pending a complete art pass.

## Third-party assets currently referenced by the project
- Kenney Roguelike/RPG Pack — https://kenney.nl/assets/roguelike-rpg-pack — CC0 1.0. Used for legacy forest/interior tile layers. Original license notice is retained with the vendor asset files.
- Kenney RPG Audio / Impact Sounds — https://kenney.nl/assets/rpg-audio and https://kenney.nl/assets/impact-sounds — CC0 1.0. Used for current SFX.
- Gray Cat Asset Pack by skristi — https://opengameart.org/content/gray-cat-asset-pack — CC BY 4.0. Legacy source files remain in the repository; the active hero and NPCs use the original CAT KINGDOM humanoid sheet. Keep attribution in credits while any pack content remains shipped.
- The previous `ASSET_SOURCES.md` tracks additional candidates and caveats. Candidates are not approved merely because they are free; read the exact archive license before integration.

## Data-driven gameplay catalogues
- `data/interiors.json` — five exterior doors and five room definitions, including floor/wall tiles, furniture and solid furniture collision data.
- `assets/village/interior_tiles.svg` — original 32×32 interior furniture, wall, floor and decor atlas.

## Data-driven gameplay catalogues
- `data/character_options.json` — coat colours, patterns, ear/tail silhouettes, outfit palettes and eye colours.
- `data/interiors.json` — building entrance positions, room layouts, floor/wall tiles, furniture placement, collision footprints and spawn/exit positions.
- `data/crops.json` — eight crop growth, pricing, palette and starting-seed definitions.
- `data/npcs.json` — four village resident profiles with home, work and social destinations.
- `data/weather.json` — weighted sunny/cloudy/rainy day definitions.
- `data/quests.json` — the story outline and four side-quest requirement/reward definitions.
- `data/recipes.json` — 15 crafting/cooking recipes, required station, ingredient cost and output.

## Integration rules
1. Keep the source archive, LICENSE/README and attribution beside imported third-party assets.
2. Prefer original CAT KINGDOM artwork for all new player-facing characters and props.
3. Do not mix 16×16 and 32×32 pixel grids without explicit nearest-neighbour resampling and palette review.
4. Preserve nearest filtering, transparency, frame geometry and a consistent feet pivot.
5. Every new asset is recorded here before it is shipped.
6. If a third-party license or source version cannot be verified, do not ship the asset.
