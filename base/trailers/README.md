# Trailers

A small open trailer to spawn (Vehicles in the spawn menu), and **Hitch** and **Unhitch** in the interaction menu (G) and the context menu (C) on a vehicle.

- Back a vehicle up so its back is near the trailer's tongue, look at either one, and pick **Hitch**. The trailer is pulled the last bit onto the hitch, and the coupler clanks.
- Any vehicle tows a trailer, or another vehicle: where a vehicle has no hitch of its own, it tows from just behind its back wheels, and is towed from just in front of its front wheels.
- A towed vehicle swings and tips on the hitch up to a jackknife, but no further, and the two don't bump into each other.
- A vehicle more than three times heavier than what tows it can't be hitched to it: "That's too heavy to tow with this."
- A hard crash snaps the hitch, like any joint.
- A trailer nothing tows keeps its brake on, so it stays where it's left.
- A towed vehicle with nobody at its wheel has surge brakes: it brakes, and pulls its handbrake, with whatever tows it.
- **Unhitch** on either one separates them.
- A saved situation or a duplicated build brings a hitched pair back hitched.
- You need to be allowed to change both (they're yours, shared with you, or nobody's).
- Sandbox turns it on with `includes = ["trailers"]`.

## For modders

- Give a vehicle model a point named `hitch` (where it tows from) or `tongue` (where it's towed by) under `points` in [models.toml](https://truedocs.studioblack.dev/start/mod-format/#modelstoml), and it's used instead of the spot past its wheels. The trailer's `tongue` is the middle of its coupler.
- A hitch is a ball joint between two vehicles ([Physics.ball](https://truedocs.studioblack.dev/api/physics/ball/)) with a no-collide joint beside it, so one made with the tool gun's Ball joint unhitches here too.
- Don't edit the files in this folder (they're replaced when the game updates). To make your own, make a mod that joins vehicles the same way, and a game mode that includes it instead of this one.

## Files

- `server/trailers.luau`: Hitch and Unhitch, where vehicles meet, the trailer's brake, and surge brakes.
- `shared/spawnlist.luau`: the trailer in the spawn menu, required by `server/` and `client/spawnlist.luau`.
- `assets/models.toml`: the trailer, a vehicle with two free wheels and no seat.
- `assets/models/`: made by `source/make_trailer.py`. `assets/sounds/hitch.wav`: made by `source/make_hitch_sound.py`.
