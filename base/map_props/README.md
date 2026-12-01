# Map Props

Puts in the props a mapper placed, on every map in every game mode, because Base includes this addon. It also fills a map's `water` brushes with water, makes its `ladder` brushes into ladders people climb, and takes both away when the map goes.

## For modders

- In TrenchBroom, add a `prop` marker and set its model, like `true:oil_drum`; set Frozen to keep it in place. See [Maps from TrenchBroom](https://truedocs.studioblack.dev/start/maps-trenchbroom/).
- The props turn and move with the map, so a map placed somewhere else or turned still has its props where the mapper put them. A prop from a mod the game didn't load is left out.
- A `ladder` brush (or a Blender empty with `kind` = `ladder`, sized by its scale) is the space a climber is in, not the ladder you see: make it a little wider than the rungs, reaching out from the wall, and a little above the top so they step off onto the ledge. It becomes a zone with `ladder = true`.
- It listens for no messages: it reads the `prop` markers, `water` brushes, and `ladder` brushes of every entity tagged `map` (`Maps.points`, in `server/map_props.luau`), so a map decides what it gets by what it places.
- Don't edit this folder (it's replaced when the game updates), and don't copy it. To bring props in a different way, make an addon of your own and a game mode that uses it instead. Press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**) for each: the addon (`kind = "addon"`, taking what you need from `server/map_props.luau`), and the game mode, built on the one you play, that leaves this one out and includes yours. See [Change a mod](https://truedocs.studioblack.dev/start/change-a-mod/).

```toml
kind = "game_mode"
derives_from = "sandbox"
excludes = ["map_props"]
includes = ["my_map_props"]
```

- With `excludes = ["map_props"]` and nothing in its place, a game mode's maps come without their props and water.
