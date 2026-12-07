# Explosions

What frag grenades, rockets, and bombs look and sound like. Part of Base, so every game mode has them.

## For modders

- The mod has no scripts: [`Damage.explode`](https://truedocs.studioblack.dev/api/damage/) with a `preset` plays its effect and sound for you.

| Preset | Effect | Sound |
| --- | --- | --- |
| `frag` | `explosion_frag`: a short flash, dust, dirt, and sparks | `explosion_frag`: a sharp crack |
| `rocket` | `explosion_rocket`: a fireball with a white-hot core that turns into black smoke | `explosion_rocket`: a heavier bang with more body |
| `bomb` | `explosion_bomb`: a huge rolling fireball and a smoke column | `explosion_bomb`: a deep boom that rolls on for seconds |

- In mid-air, give `effect = "explosion_frag_air"` or `"explosion_rocket_air"`. They're the same blasts with their bottoms faded out, so they have no flat bottom where nothing hides it.
- To change one, give `sound` (or `effect`) to `Damage.explode`, or put your own `explosion_frag.sound.json` in your mod: your mod's own sound plays first for your explosions.
- Each fireball burns white-hot in its middle for its first moments (`core` and `coreSeconds` in the effect file), with yellow pockets deep inside and dark, sooty edges. The fire dies to red embers inside black smoke, which then rises, spreads, and lingers for a few seconds (`riseSpeed`, `swell`, and `slowdown`). See [Effects](https://truedocs.studioblack.dev/api/effects/).
- When many explosions go off at once, the game draws the extra smoke more simply and trims lights and sparks, so a pile of them stays smooth on a weak computer.
- Each sound (`assets/sounds/explosion_<kind>.sound.json`) has a near layer (the crack and body), a far layer (only the low thump, the way a blast sounds across the map), an outdoor tail (the echo rolling away), and an indoor tail (a short, dense ring for blasts under a roof). Far away blasts arrive late, the way sound travels. Captions say "Explosion".
- At most four frag or rocket blasts and three bombs sound at once (`mostAtOnce`), so a big pile of them stays loud without drowning out everything else.
- The sounds are layered into bigger blasts by `tools/sounds/import_explosion_sounds.py`.

## Credits

- The sounds are made from rubberduck's "25 CC0 bang / firework SFX" (CC0, from OpenGameArt): firework bangs and cannon shots recorded outdoors.
