# Stun Grenade

A thrown grenade that goes off after a second and a half with a blinding flash and a bang. It hurts nobody, blinds whoever sees it, and stuns people nearby.

## For modders

- **Players** with a clear line to it get a white-out that fades. Closer is worse, and looking right at it is worse than having your back to it. Walls protect you.
- **People** (from the people mod) within 8 meters with a clear line flinch and can't act for 3 seconds, lose morale, and give up more easily if you yell while they're stunned. How long they stay stunned is the people mod's (they hear `stun_grenade:bang`, below).
- It sits in the `utility` slot. In Sandbox it's in the spawn list under Equipment, and a game mode can hand one to every player.
- Don't edit the files in this folder (they're replaced when the game updates), and don't copy the mod. Change it from a server script of your own instead:

  ```lua
  -- A longer fuse, a harder throw, and a flash that blinds for longer.
  Messages.post("stun_grenade:setup", { fuseSeconds = 3, throwSpeed = 18, blindSeconds = 8 })
  ```

- `stun_grenade:setup` takes `fuseSeconds` (0.1 to 10, 1.5 to start with: how long after the throw it goes off), `throwSpeed` (1 to 50 meters a second, 12), `blindRange` (1 to 100 meters, 12: farther than this, the flash doesn't blind), and `blindSeconds` (0.5 to 30, 5: the longest white-out, for someone right beside it and looking at it; weaker hits fade sooner, down to a fifth of it). Any you leave out stay as they were. A number out of range is ignored, and one line in the log says which and why.
- The bang posts `stun_grenade:bang` with `{ x, y, z, player }`.
- The flash on screen is `Looks.flash`, which any client mod can use (see [Looks](https://truedocs.studioblack.dev/api/looks/)).
- The model is the basic grenade from `basic_weapons`; the effect and sound are in `assets/`, made by `tools/sounds/make_stun_sounds.py`.

## Files

- `shared/stun_grenade.luau`: the grenade (`Weapons.define`) and the one network message: how hard the flash hit you, and how long it takes to fade.
- `server/stun_grenade.luau`: the numbers and `stun_grenade:setup`, who saw the flash (`Physics.raycast` for walls in the way, and which way they looked), and the bang.
- `client/stun_grenade.luau`: the white-out, with `Looks.flash`.
