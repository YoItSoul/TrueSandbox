# True Content

The materials and props every map and mod can use. It ships with the game and loads in every game mode, so a map never has to carry its own copy of a concrete wall or a barrel, and nobody downloads the same thing twice.

## For modders

Nothing in it has writing on it, so it fits any map in any language.

**Using it in a map**

- **Materials**: paint a TrenchBroom face with `true/<name>`, or name a material in Blender `true/<name>`, and the game uses the shared picture (with its bumps and shine) instead of one inside your map. Any mod's textures work the same way: `<mod>/<name>` is `assets/textures/<name>` in that mod.
- **Props**: place a `prop` in TrenchBroom and pick one from its list (TrenchBroom shows it in 3D). Base puts it in on every map. After adding props here, run `tools/trenchbroom/list_shared_props.py` to update the list.
- **In scripts**: `Entities.spawn("true:oil_drum", position)`.
- See [Make a map in TrenchBroom](https://truedocs.studioblack.dev/start/maps-trenchbroom/) and [Make a map in Blender](https://truedocs.studioblack.dev/start/maps-blender/).

**Materials (123)**

`asphalt_01`, `asphalt_02`, `asphalt_03`, `bark_brown_02`, `beach_sand_brown`, `beige_wall_001`, `blue_metal_plate`, `box_profile_metal_sheet`, `brick_wall_001`, `brown_leather`, `brown_mud_leaves_01`, `brown_planks_05`, `carpet_beige`, `ceiling_interior`, `ceiling_tiles`, `checkered_pavement_tiles`, `clay_roof_tiles_02`, `coast_sand_03`, `coastal_sand`, `cobblestone_floor_04`, `cobblestone_large_01`, `concrete`, `concrete_block_wall`, `concrete_block_wall_02`, `concrete_floor_02`, `concrete_floor_painted`, `concrete_floor_worn_001`, `concrete_wall_003`, `container_side`, `corrugated_iron`, `corrugated_iron_02`, `cracked_concrete_wall`, `dark_wood`, `desert_earth`, `diamond_plate`, `dirt`, `dirt_crumbly`, `dirt_debris`, `dirt_gravel_dry`, `dirt_packed`, `dirty_concrete`, `dirty_tiles`, `dunes`, `earth_old`, `eroded_ground`, `fabric_pattern_07`, `factory_brick`, `factory_wall`, `forest_earth`, `forest_leaves_02`, `forest_path`, `forest_rocky`, `forest_stones`, `forrest_ground_01`, `granite_tile_03`, `grass`, `grassy_cobblestone`, `gravel_concrete_03`, `gravel_floor_02`, `gravel_road`, `gravel_sand_large`, `gravel_sand_small`, `green_metal_rust`, `grey_plaster`, `grey_plaster_02`, `ground_leaves`, `ground_plain`, `ground_rocky`, `hangar_concrete_floor`, `hessian_230`, `interior_tiles`, `laminate_floor_02`, `marble_01`, `marble_tiles`, `medieval_red_brick`, `metal_grate`, `metal_grate_rusty`, `metal_plate`, `metal_plate_02`, `metal_walkway`, `mossy_cobblestone`, `mossy_rock`, `mossy_stones`, `mud_cracked_dry_03`, `mud_dry`, `oak_veneer_01`, `old_linoleum_flooring_01`, `painted_concrete`, `painted_metal_shutter`, `painted_plaster`, `painted_tiles`, `paving_stones`, `plastered_wall`, `plastered_wall_04`, `plywood`, `precast_concrete_wall`, `raw_plank_wall`, `red_brick`, `red_brick_03`, `rock_boulder_dry`, `rock_face_03`, `rocks_ground_02`, `rocky_path`, `roof_slates_03`, `rubber_floor`, `rubble_bricks`, `rubble_grey`, `rusty_metal_02`, `rusty_metal_sheet`, `sand_01`, `snow_02`, `soil`, `stone_brick_wall_001`, `stone_wall`, `terracotta_floor_tiles`, `terrazzo_tiles`, `thatch_roof_angled`, `weathered_brown_planks`, `white_plaster_02`, `wood_floor`, `wood_planks`, `wood_siding`, `worn_asphalt`

Each is `assets/textures/<name>.webp` (2K), with `<name>_normal` for bumps and `<name>_arm` for ambient occlusion, roughness, and metalness. These have a `<name>_height` picture too, so they look sunken in when seen across: `bark_brown_02`, `beach_sand_brown`, `brick_wall_001`, `brown_mud_leaves_01`, `checkered_pavement_tiles`, `clay_roof_tiles_02`, `coast_sand_03`, `coastal_sand`, `cobblestone_floor_04`, `cobblestone_large_01`, `cracked_concrete_wall`, `desert_earth`, `diamond_plate`, `dirt`, `dirt_crumbly`, `dirt_debris`, `dirt_gravel_dry`, `dirt_packed`, `dunes`, `earth_old`, `eroded_ground`, `factory_brick`, `forest_earth`, `forest_leaves_02`, `forest_path`, `forest_rocky`, `forest_stones`, `forrest_ground_01`, `grass`, `grassy_cobblestone`, `gravel_concrete_03`, `gravel_floor_02`, `gravel_road`, `gravel_sand_large`, `gravel_sand_small`, `ground_leaves`, `ground_plain`, `ground_rocky`, `medieval_red_brick`, `metal_grate_rusty`, `mossy_cobblestone`, `mossy_rock`, `mossy_stones`, `mud_cracked_dry_03`, `mud_dry`, `paving_stones`, `raw_plank_wall`, `red_brick`, `red_brick_03`, `rock_boulder_dry`, `rock_face_03`, `rocks_ground_02`, `rocky_path`, `roof_slates_03`, `rubble_bricks`, `rubble_grey`, `sand_01`, `snow_02`, `soil`, `stone_brick_wall_001`, `stone_wall`, `terracotta_floor_tiles`, `thatch_roof_angled`, `weathered_brown_planks`, `wood_planks`, `wood_siding`.

`clip`, `nodraw`, and `trigger` are striped pictures for TrenchBroom only: the game doesn't draw those faces.

**Props (48)**

`oil_drum`, `plastic_chair`, `round_table`, `cardboard_box`, `wooden_bucket`, `plastic_crate`, `pipe_lamp`, `potted_plant`, `old_tyre`, `road_barrier`, `armchair_classic`, `barrel_red`, `shelf_tall`, `bar_stool`, `barrel_stove`, `road_barrier_worn`, `covered_car`, `desk_lamp`, `drawer_cabinet`, `aircon_units`, `hand_truck`, `hanging_lamp`, `storage_cart`, `ladder`, `jerrycan`, `office_desk`, `trash_cans`, `armchair_modern`, `ceiling_lamp`, `nightstand`, `milk_crate`, `welding_cart`, `potted_plant_tall`, `potted_plant_leafy`, `security_light`, `wooden_chest`, `wine_bottle_clear`, `wine_bottle_green`, `wine_bottle_orange`, `wine_bottle_yellow`, `blue_vase`, `white_vase`, `round_vase`, `flower_jug`, `clay_pot`, `wooden_stool`, `wooden_box`, `monkey_head`

Sizes, weights, and collision are in `assets/models.toml`. Origins are at each model's center.

The `ladder` is climbable: `true:ladder` is a kind of entity (`server/modules/ladder.luau`) that carries a ladder zone, so walking forward or back on it climbs, and jump lets go. It's climbed wherever it stands, leant on a wall or not. A map's own ladder can be a `ladder` brush instead (Base's map_props addon).

These break when shot, blown up, or dropped hard (with Base's breakables addon): the wine bottles, vases, jug, clay pot, monkey head, ceiling lamp, potted plant, cardboard box, wooden bucket, plastic and milk crates, wooden chest, box, and stool, bar stool, nightstand, plastic chair, and round table. Their pieces are in `<model>_pieces.glb`, made by `tools/blender/break_into_pieces.py`; the bottles by `tools/blender/make_wine_bottles.py`. The monkey head is Blender's own test monkey, made by `source/make_monkey_head.py` (`blender --background --python source/make_monkey_head.py -- assets/models/monkey_head.glb`) and cut with `break_into_pieces.py ... base/true monkey_head:6:health=1000000`: it has a million health, so breaking it is an achievement.

**Adding more**

Props come in with the Poly Haven importer (`tools/polyhaven/`), which cuts pictures to 1K WebP. Check a model has no writing on it, front and back, before adding it, and look at its color picture and its normal map too: print can be small, and letters pressed into a surface often show only in the normal map. The cardboard box's print and the wooden chest's stencils were painted out by hand; `tools/polyhaven/replace_picture.py` puts a cleaned picture back into a model. The rest is listed in `source/painted_out.json`: the jerrycan's "20L", the air conditioners' rating labels, the tyre's sidewall lettering, the white vase's barcode, and the hand truck's warning label. `tools/polyhaven/paint_out.py base/true` paints each over with a nearby piece of the same picture, in the color, normal, and packed maps alike; run it again after importing one of those props again. The HD textures pack paints Poly Haven's larger pictures from the same list.

## Credits

See [CREDITS.md](CREDITS.md).

- Everything here is from [Poly Haven](https://polyhaven.com) and [ambientCG](https://ambientcg.com) (both CC0), but for the monkey head, which we made in Blender; `CREDITS.md` names the authors.
