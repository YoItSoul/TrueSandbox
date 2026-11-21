# Warehouse

A map made in [TrenchBroom](https://trenchbroom.github.io/): two halls joined by a doorway with a door, four lamps and a spotlight, crates, team spawns at each end, a zone in the middle, and twelve weapon and twelve ammo spots for modes like Traitor.

- `assets/maps/warehouse.map` is the TrenchBroom file. Open it in TrenchBroom with the True Sandbox game setup (`modding/tools/trenchbroom`) to edit it.
- `assets/models.toml` lists it as one model.
- `server/layout.luau` places it, and turns its spawn points, zones, and doors into the game with `Maps.points`. Its props come in through Base (`map_props`).

See the "Make a map in TrenchBroom" guide on the modding site.
