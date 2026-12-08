# Vehicle HUD

A small card in the bottom right corner while you drive. It shows, from left to right:

- **Speed** in km/h, with **LOW** under it while you hold run for the vehicles mod's low gear, or **SET** while its cruise control holds the speed.
- **Body** and **Fuel** bars, green while there's plenty and red when it's low. Each shows only when a mod gives the vehicle that value: vehicle_damage gives health, and vehicle_fuel gives fuel.
- **The vehicle from above**, front up, with each wheel where it sits. A whole tyre is a white bar, a flat one is a short red bar, and one down to the rim is a red outline.
- **The blinkers and the headlights**, lit green while they shine, for the lights the vehicle has.
- **The emergency lights' stage**, like E2, while emergency_lights has them on.

Passengers and people on foot don't see it. It takes the place of the vehicles mod's own speed card, which it switches off.

## For other mods

The card reads only what every player's game already knows, so it costs nothing on the network. Give a vehicle these entity values, visible to everyone, and the card shows them:

| Value | What it is |
| --- | --- |
| `vehicle_health` | The vehicle's health, 0 to 1 |
| `vehicle_fuel` | How full its tank is, 0 to 1 |
| `emergency_lights_stage` | The emergency lights' stage, from 1, or none when they're off |

The lights are the vehicle's `blink_l`, `blink_r` and `head` lights from its models.toml, the same names vehicle_lights uses.

A game mode that wants the vehicles mod's old card back sends `Messages.post("vehicles:setup", { readout = true })` and leaves this mod out.

## Files

- `client/vehicle_hud.luau`: the card, painted only when something on it changes.
- `server/vehicle_hud.luau`: switches off the vehicles mod's speed card.
