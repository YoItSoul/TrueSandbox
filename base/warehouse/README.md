# Warehouse

A map: two halls joined by a doorway with a door, four lamps and a spotlight, crates, team spawns at each end, and a zone in the middle.

## For modders

- It has twelve weapon and twelve ammo spots for modes like Traitor.
- It's made in [TrenchBroom](https://trenchbroom.github.io/). Open `assets/maps/warehouse.map` in TrenchBroom with the True Sandbox game setup (`modding/tools/trenchbroom`) to edit it.
- Its props come in through Base (`map_props`).
- See the [Make a map in TrenchBroom](https://truedocs.studioblack.dev/start/maps-trenchbroom/) guide.

## Files

- `assets/maps/warehouse.map`: the TrenchBroom file.
- `assets/models.toml`: lists it as one model.
- `server/layout.luau`: places it, and turns its spawn points, zones, and doors into the game with [`Maps.points`](https://truedocs.studioblack.dev/api/maps/points/).
