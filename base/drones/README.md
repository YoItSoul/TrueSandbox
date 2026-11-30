# Drones

Hostile military drones for Sandbox. Spawn one from the spawn menu under **NPCs** and it goes after every player and every character that isn't military, itself included in that.

## For modders

- **Parts**: each drone is four objects: an armored body, two ducted fans, and a minigun turret hanging under it. The fans have their own health; the turret is armored like the body, and hits on it count against the body.
  - **Shoot a fan off** and it blows and falls away, taking the body's armor with it. The drone limps on its last fan: slower, sinking, spinning, tipped toward the missing side, and its aim gets worse.
  - **Shoot both fans off** and the body drops out of the sky and blows up when it lands.
  - **Wreck the body** and it blows up, and both fans go with it. While both fans are on, the body's armor stops three quarters of the damage, so going for the fans first pays.
- **Aiming and firing**: the drone turns to face its target and the minigun does the fine aiming, swinging up to 30° each way on its mount (it banks and tilts with the drone, so it never leaves the mount), and points ahead again when it loses sight of them. It spins up when the drone has someone in sight and only fires once the barrels are turning fast enough and the gun points at the target; rounds go where the barrels point. It fires in bursts, every round with a tracer, and keeps the barrels turning for a moment after the last one.
- **Five kinds**, one per spawn menu entry:
  - Circler: orbits its target at about 14 m, swapping direction every few seconds.
  - Stalker: hovers far off at a perch and fires long bursts, then moves to a new perch when it's shot or loses sight.
  - Diver: climbs high, dives at its target in a strafing run, pulls up past it, and comes round again.
  - Warden: Drone 02: bigger, heavier armor and tougher fans, slow. Hunts like the Stalker.
  - Raptor: Drone 03: fast and lightly built, dives like the Diver. Its "fans" are its two wing engines. It also fires missiles.
- **The Raptor's missiles**: six at once, three from under each wing engine, then it waits seven to nine seconds. They kick out sideways and drop, burning bright, so the salvo opens like a pair of angel wings, then each one lights its motor and flies at up to 60 m/s to where the drone last saw its target. They don't follow anyone, so keep moving. Each bursts like a grenade where it lands.
- **Add a kind** in `shared/drones.luau`.
- **Each kind is a kind of entity**: `drones:circler`, `drones:stalker`, `drones:diver`, `drones:warden`, and `drones:raptor`. Spawn one from code with `Entities.spawn("drones:circler", position)`. The body's and each fan's health are values, so a drone saved and restored comes back as hurt as it was, with its fans and gun.
- **The models** come from the licensed `scifi_drones` pack, an optional dependency, which ships with the game but isn't part of the open repository. `shared/drones.luau` checks each body with `Models.get` first, so a game without the pack leaves the drones out of the spawn menu instead of failing.
- **Tag**: drones carry the `drone_body` tag.
- **Spinning parts**: the fan blades and minigun barrels spin on players' screens on their own: the models mark them with the `spin` custom property, and the server sets the `fan_spin` and `gun_spin` values (see Parts that spin in [Mod format](https://truedocs.studioblack.dev/start/mod-format/)).
- **Impacts**: the minigun's muzzle flash and bullet puffs come from Base's impacts mod, and are left out when a server doesn't run it.

## Files

- `shared/drones.luau`: lists the kinds: models, where the fans sit, health, armor, speed, and hunting style, and puts them in the spawn menu once each side has defined them.
- `client/spawnlist.luau`: defines each kind on players' games too, so their spawn menu lists it.
- `server/drones.luau`: defines each kind with `Entities.define`, flies each drone in its `onStep`, and sends hits on any part to the right drone (`onHit` for the body, `Events.EntityHit` for the fans and gun).
- `server/modules/drone.luau`: builds a new drone around its body, finds the parts of one back from a save, and carries the fans along with it.
- `server/modules/hunting.luau`: picks targets and checks line of sight.
- `server/modules/flight.luau`: decides where each style wants to be and steers there.
- `server/modules/turret.luau`: aims the gun on its mount.
- `server/modules/minigun.luau`: spins the barrels, fires, and draws tracers.
- `server/modules/wrecking.luau`: the damage: armor, fans blowing off, falling, exploding.
- `server/modules/missiles.luau`: the Raptor's salvo: projectiles with a `target`, `steerAfterSeconds`, and a smoke `trail` (see Projectiles in the [Weapons API](https://truedocs.studioblack.dev/api/weapons/)).
- `client/hints.luau`: the card the first time a drone comes near you in a game: shoot the fans first. It finds drones by their `drone_body` tag, and leaves itself out with hints off in the game's settings.
- `assets/effects/missile_trail.effect.json`: the smoke and motor glow. `source/make_smoke_puffs.py` draws the smoke puffs and `source/make_missile.py` builds the missile model.
- `assets/sounds/minigun_fire.sound.json`: the minigun's shots, layered close and far.

## Credits

The minigun's shots are real CC0 recordings, cut into single rounds by `source/cut_minigun_shots.py` and layered close and far in `assets/sounds/minigun_fire.sound.json`. The drone models come from the licensed `scifi_drones` mod. See [CREDITS.md](CREDITS.md).
