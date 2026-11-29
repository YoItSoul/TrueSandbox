# Toys

Things to play with. The rubber ball is a real soft body: air inside, a squash when it lands, and a rubber bounce, and each one spawns in its own color.

## For modders

- The rubber ball is `toys:rubber_ball`, in the spawn menu's Toys category (`Spawnlist.add`, see [Spawnlist](https://truedocs.studioblack.dev/api/spawnlist/)).
- However a ball arrives (the spawn menu, a tool, another mod), it gets a random bright color, unless whoever spawned it already gave it one: set `color` when you spawn it to pick your own.
- It's soft in `assets/models.toml`: `soft = true`, `pressure = 12.0` (kilopascals above the air outside), `stiffness = 1.0`, and `shrinking = 0.1` (its skin is made 10% small so the air blows it up to its real size), with `mass = 0.4` and `surface = "rubber"`.
- The model is a smooth sphere 22 cm across, built by `source/make_rubber_ball.py`: `blender --background --python make_rubber_ball.py -- <output.glb>`.

## Files

- `shared/spawnlist.luau`: the Toys category, added on both sides.
- `server/toys.luau`: gives each ball its color.
- `source/make_rubber_ball.py`: builds the ball.
