# Training Yard

A map: a flat 32 by 32 meter floor made of grid plates, with ramps, steps from 25 cm to 1 m, a wall, a 2 m cube, crates, and Poly Haven props to push around. Good for trying out movement, physics, and new mods.

## For modders

- In the open middle stands a pyramid of small crates with three wine bottles on top, and a rubber ball beside it. The four free spawn spots (the ones Sandbox uses) are a small square just south of it, each facing it, so the first thing you see is something to knock over: pull out a crate with the hand and the bottles fall far enough to smash.
- Team spawn spots line the south (Blue) and north (Red) edges, facing the middle.
- It posts its spawn spots on `map:spawns` and the middle zone on `map:zones`.
- It needs the `building_blocks`, `crates`, and `true` mods. They are content mods, so they load in every game. The rubber ball comes from `toys`, and is left out when that mod is off.

## Files

- `server/layout.luau`: builds the floor, the course, the pool, and the pile.
- `server/spawns.luau`: where players start (`map:spawns`) and the middle zone (`map:zones`).
- `server/modules/first_view.luau`: where the pile stands, and which way a spawn spot faces to look at it.
