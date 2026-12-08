# Vehicle Lights

Switches a vehicle's lights: headlights, blinkers and hazards on the driver's keys, and brake and reverse lights from how it's driven. The engine draws the lights, shines them on what's ahead, and flashes them in step on every screen. This mod only decides which are on.

## Playing

- **L** turns the headlights on and off, and the rear lights with them.
- **,** and **.** switch the left and right blinker on, or off again. Once the vehicle has turned 45 degrees that way and you let go of the steering, the blinker switches itself off, like a real car's.
- **Z** turns the hazards on and off: both blinkers at once, and they don't cancel.
- The brake lights come on while you press against the way you're rolling, or hold the handbrake (jump). The reverse lights come on while you back up.
- Everyone in the vehicle hears the blinker's relay click in step with the light.

Only the driver's keys switch the lights. Every key can be changed in the key settings, under Vehicles. The headlights share L with the weapon light, which is put away while you drive.

## Giving your vehicle lights

Lights come from the vehicle's `lights` in its models.toml (see [the mod format](https://truedocs.studioblack.dev/start/mod-format/)). This mod uses the ones with these names, and a vehicle without one just doesn't have that light:

| Name | On |
| --- | --- |
| `head` | With the headlights key |
| `tail` | With the headlights |
| `brake` | While braking or holding the handbrake |
| `reverse` | While backing up |
| `blink_l`, `blink_r` | Flashing with a blinker or the hazards |

Give a pair, like two headlights, the same name. A light's `lens` is a material on the body that glows while it's on: give each lamp a material of its own in your model so only the lamp lights up.

## Settings

A game mode changes them with `Messages.post("vehicle_lights:setup", { ... })`:

- `blinkSeconds` (0.1 to 2, 0.4): how long a blinker stays lit, and then dark, each flash.
- `cancelDegrees` (0 to 180, 45): how far the vehicle turns before a blinker can cancel. 0 means blinkers never cancel themselves.

## Files

- `shared/vehicle_lights.luau`: the light names, and the message the keys send.
- `server/vehicle_lights.luau`: what's on, the brake and reverse lights, and blinkers that cancel.
- `client/vehicle_lights.luau`: the keys, and the blinker's click.
- `assets/sounds/`: the click as it comes on and goes off, made by `source/make_blinker_clicks.py`.
