# Splashes

Things and people that drop into water throw up a splash where they broke
the surface, with a splash sound, bigger the heavier and faster they came
down. Part of Base, so every game mode has it.

It listens for `Events.WaterEntered` and plays the `splash` effect
(`assets/effects/splash.effect.json`) with `splash_small` or `splash_big`.
Send `splashes:setup` from your mod to turn it off (`{ enabled = false }`)
or use your own sounds (`{ small = "my_mod:plop", big = "my_mod:sploosh" }`).

The sounds are rubberduck's "40 CC0 water / splash / slime SFX" (CC0, from
OpenGameArt), made by `tools/sounds/import_splash_sounds.py`.
