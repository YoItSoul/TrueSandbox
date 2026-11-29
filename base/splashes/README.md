# Splashes

Things and people that drop into water throw up a splash where they broke the surface, with a splash sound, bigger the heavier and faster they came down. Part of Base, so every game mode has it.

## For modders

- It listens for `Events.WaterEntered` (see [Events](https://truedocs.studioblack.dev/api/events/)) and plays the `splash` effect (`assets/effects/splash.effect.json`) with `splash_small` or `splash_big`.
- Send `splashes:setup` from your mod to turn it off (`{ enabled = false }`) or use your own sounds (`{ small = "my_mod:plop", big = "my_mod:sploosh" }`).
- A mod that loads before this one hears `splashes:ready` when it's time to send `splashes:setup`.

## Files

- `server/splashes.luau`: the whole mod.

## Credits

- The sounds are rubberduck's "40 CC0 water / splash / slime SFX" (CC0, from OpenGameArt), made by `tools/sounds/import_splash_sounds.py`.
