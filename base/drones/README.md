# Drones

Hostile military drones for Sandbox. Spawn one from the spawn menu under **NPCs** and it goes after every player and every character that isn't military, itself included in that.

## For modders

- **Parts**: each drone is four objects: an armored body, two ducted fans, and a minigun turret hanging under it. The fans have their own health; the turret is armored like the body, and hits on it count against the body.
  - **Shoot a fan off** and it blows and falls away, taking the body's armor with it. The drone limps on its last fan: slower, sinking, spinning, tipped toward the missing side, and its aim gets worse.
  - **Shoot both fans off** and the body drops out of the sky and blows up when it lands.
  - **Wreck the body** and it blows up, and both fans go with it. While both fans are on, the body's armor stops three quarters of the damage, so going for the fans first pays.
- **Aiming and firing**: the drone turns to face its target and the minigun does the fine aiming, swinging up to 30° each way on its mount (it banks and tilts with the drone, so it never leaves the mount), and points ahead again when it loses sight of them. It spins up when the drone has someone in sight and only fires once the barrels are turning fast enough and the gun points at the target; rounds go where the barrels point. It fires in bursts, every round with a tracer: a 3 m streak somewhere along its path, so a burst reads as rounds flying rather than one laser. It keeps the barrels turning for a moment after the last one. While the barrels turn, the gun whines, higher and louder as they spin up (`server/modules/whine.luau`). The mod has no whine of its own: another mod gives one with `drones:sounds` `{ whine = "my_mod:whine" }`, and hears `drones:ready` if it loads first. The licensed build gives a recorded electric motor.
- **Five kinds**, one per spawn menu entry:
  - Circler: orbits its target at about 14 m, swapping direction every few seconds.
  - Stalker: hovers far off at a perch and fires long bursts, then moves to a new perch when it's shot or loses sight.
  - Diver: climbs high, dives at its target in a strafing run, pulls up past it, and comes round again.
  - Warden: Drone 02: bigger, heavier armor and tougher fans, slow. Hunts like the Stalker.
  - Raptor: Drone 03: fast and lightly built, dives like the Diver. Its "fans" are its two wing engines. It also fires missiles.
- **The Raptor's missiles**: six at once, three from under each wing engine, then it waits seven to nine seconds. It only fires once it has kept its target in sight for 2.5 seconds, so you hear the minigun before the missiles come. They kick out sideways and drop, burning bright, so the salvo opens like a pair of angel wings, then each one lights its motor and flies at up to 60 m/s to its own spot 1.5 to 5 m round where the drone last saw its target, so they land in a ring. They don't follow anyone, so keep moving. Each bursts like a small grenade where it lands: 45 damage at the middle, reaching 5 m.
- **Minigun damage** is set for each kind (`gunDamage` in `shared/drones.luau`): 5 a round, and 3 for the Raptor, which dives close and has missiles too.
- **Add a kind** in `shared/drones.luau`.
- **Each kind is a kind of entity**: `drones:circler`, `drones:stalker`, `drones:diver`, `drones:warden`, and `drones:raptor`. Spawn one from code with `Entities.spawn("drones:circler", position)`. The body's and each fan's health are values, so a drone saved and restored comes back as hurt as it was, with its fans and gun.
- **The models** come from the licensed `scifi_drones` pack, an optional dependency, which ships with the game but isn't part of the open repository. `shared/drones.luau` checks each body with `Models.get` first, so a game without the pack leaves the drones out of the spawn menu instead of failing.
- **Tag**: drones carry the `drone_body` tag.
- **Spinning parts**: the fan blades and minigun barrels spin on players' screens on their own: the models mark them with the `spin` custom property, and the server sets the `fan_spin` and `gun_spin` values (see Parts that spin in [Mod format](https://truedocs.studioblack.dev/start/mod-format/)).
- **Impacts**: the minigun's muzzle flash and bullet puffs come from Base's impacts mod, and are left out when a server doesn't run it.

## How dangerous they are

Measured by the host test `drones_measured_against_a_player` (run it with `DRONE_KINDS=circler,stalker,diver,warden,raptor` to measure them all). Each drone starts 14 m from a player with 100 health in the open, for 15 seconds, once while the player stands still and once while they run round a 6 m circle. The table gives the seconds until the first round lands, then the damage from rounds and blasts, and when the player would have died: standing / running.

| Kind | First hit | Damage | Dead after |
| --- | --- | --- | --- |
| Circler | 1.0 to 1.5 s | 105 to 155 / 140 to 365 | 9 to 14 s / 4 to 12 s |
| Stalker | 1.0 s | 125 / 135 | 10.5 s / 9 s |
| Diver | 1.1 to 1.6 s | 110 / 165 | 13.7 s / 8.6 s |
| Warden | 1.1 to 1.4 s | 225 / 250 | 7.4 s / 6.9 s |
| Raptor, before (2026-12-05) | 1.2 s | 405 / 386 | 1.25 s / 2.7 s |
| Raptor, now | 1.1 to 1.2 s | 190 to 220 / 192 | 8.8 to 10.3 s / 8.1 s |

Before, the Raptor fired its first salvo the moment it saw you, all six missiles at the same spot, each a full frag blast (110 damage, 9 m), so a player standing still died in about a second. Now it locks on first, the missiles spread into a ring, each burst is smaller, and its rounds do 3 damage instead of 5. Its salvos now do about 55 damage to a player who stands still, and none to one who keeps running.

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
- `assets/effects/missile_trail.effect.json`: the smoke and motor glow. `source/make_smoke_puffs.py` draws the smoke puffs and `source/make_missile.py` builds the missile model.
- `assets/sounds/minigun_fire.sound.json`: the minigun's shots, layered close and far.

## Credits

The minigun's shots are real CC0 recordings, cut into single rounds by `source/cut_minigun_shots.py` and layered close and far in `assets/sounds/minigun_fire.sound.json`. The drone models come from the licensed `scifi_drones` mod. See [CREDITS.md](CREDITS.md).
