# Emergency Lights

Light bars and sirens for police cars, ambulances and fire trucks. The driver steps through stages: the first just flashes the lights, and a later one sounds the siren too. The engine flashes the lights on every screen, and every flash keeps time with the game's clock, so two cars' light bars flash in step.

## Playing

- **U** goes to the next stage, and from the last back to off.
- **I** changes the siren's tone: wail, yelp, phaser and hi-lo.
- **O**, held, winds up the manual siren. Its note rises as it spins up, and it winds down when you let go.
- **P**, held, sounds the air horn.

Only the driver's keys work. Every key can be changed in the key settings, under Vehicles. The lights and the siren stay on when you get out, the way a parked police car's do, and a wreck's go dark.

## Giving your vehicle a light bar

The easy way: give the vehicle two lights named `emergency_a` and `emergency_b` in its models.toml (see [the mod format](https://truedocs.studioblack.dev/start/mod-format/)), say red and blue. It then has our two stages: a slow swap, then a quick double flash with the siren.

For your own patterns, your vehicle's mod defines its stages, in order:

```lua
Messages.post("emergency_lights:define", {
    model = "police_pack:cruiser",
    stages = {
        { lights = { bar_red = { 0.5, 0.5 }, bar_blue = { times = { 0.5, 0.5 }, phase = 0.5 } } },
        { lights = { bar_red = { 0.1, 0.1 }, bar_blue = { times = { 0.1, 0.1 }, phase = 0.1 }, takedown = true }, siren = true },
    },
    tones = { "wail", "yelp" },
})
```

Each light in a stage is `true` (steady), a list of seconds on then off (2 to 16 of them, each 0.02 to 10), or `{ times, phase }`. The phase moves the light along its flash, so shifting one light by half its flash makes two lights take turns. A light any stage uses is off in the stages that leave it out. `siren = true` sounds the siren in that stage. `tones` are the tones the tone key goes through, all four if you leave it out. Give your mod an optional dependency on `emergency_lights`, so it's listening when you post.

## For game modes

Before anyone uses the lights, sirens or air horn, every mod is asked with `Messages.ask("emergency_lights:using", { player, vehicle, what, allowed = true })`. `what` is `"stage"`, `"tone"`, `"manual"` or `"horn"`. Set `allowed = false` to say no, and a `reason` to tell the driver why. That's how a game mode keeps the lights for its police.

Each vehicle's `emergency_lights_stage` value says its stage, from 1, and is left out while they're off. Everyone can see it, and vehicle_hud shows it.

`Messages.post("emergency_lights:setup", { ... })` changes:

- `sirens` (`true`): `false` keeps sirens and air horns quiet. The lights still flash.
- `reach` (50 to 2000, 400): how many meters a siren carries.
- `volume` (0 to 1, 1): how loud sirens and the air horn are.

## Files

- `shared/emergency_lights.luau`: the messages the keys send, and the siren tones.
- `server/emergency_lights.luau`: stages, lights, sirens, the manual siren, the air horn, and asking first.
- `client/emergency_lights.luau`: the keys, and showing why a mod said no.
- `source/make_sirens.py`: makes every sound in `assets/sounds`, with no recording.
