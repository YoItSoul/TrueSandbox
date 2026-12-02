# Drill House

A one-floor house of 4 by 4 meter rooms, built from a seed: 2 to 4 rooms across, 2 to 3 deep, where the front door is, and which inner walls have doors. Every room can always be reached, a few extra doors give more than one way around, and the same seed always builds the same house.

## For modders

- When the map loads, it builds the house for seed 1.
- **`drill:build` { seed }**: any mod can ask for a different house, like `Messages.post("drill:build", { seed = 7 })` on the server. The map clears the old one, builds the new one, and answers with **`drill:house`**: `start` is where players begin, and `spots` lists where people may stand. `seed` says which house it built. A game mode could use this for a fresh house every round.
- **`drill:setup` { door }**: the kind of door in every doorway, like `"my_doors:door"`, about 1 meter wide and 2 tall with its middle 1 meter up. Usually Base's `doors:door`. The house is built again with it. A kind that can't be spawned is named in the log, and Base's door is used.
- **Don't edit or copy this folder**: it's replaced when the game updates, and a mod of yours doesn't need to touch it for a different house.
- **Houses drawn another way**: make a map of your own. Press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**), add `kind = "map"` to its `mod.toml` with `building_blocks` and `doors` in its `[dependencies]`, and start from `server/house.luau` and `server/modules/plan.luau`. Change how the plan is drawn, or use a fixed plan. Only one map plays at a time, so yours can keep answering `drill:build` with `drill:house`, and game modes made for this map work on yours. Your map has its own id, so it shows next to Drill House in the main menu's map list. See [Mod format](https://truedocs.studioblack.dev/start/mod-format/).

## Files

- `server/modules/plan.luau`: draws the plan from a seed.
- `server/house.luau`: builds it from `building_blocks` pieces and doors (`doors:door` unless `drill:setup` says otherwise), works out the walkable ground again, and says where players start and where people may stand.
