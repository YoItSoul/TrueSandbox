# Vehicle Fuel

Vehicles burn fuel while they're driven. An idling engine burns a little, and pressing on burns more, most of all in low gear (run held). When the tank runs dry the engine stops and the vehicle rolls to a halt. A **jerrycan** (Base's prop, under Props) fills it up again: stand by the vehicle and press **Use** on the can. One can holds half a tank.

It's off unless something turns it on, so a sandbox never runs dry by surprise. Sandbox includes it, switched off.

## Turning it on

The server's host turns it on in `vehicle_fuel.toml`, in the [server folder](https://truedocs.studioblack.dev/host/admins/#the-server-folder). The game writes the file the first time, with every line commented out:

```toml
on = true
tankSeconds = 900
```

A game mode turns it on from its own server script:

```lua
Messages.post("vehicle_fuel:setup", { on = true, tankSeconds = 300 })
```

| Setting | Range | Default | What it does |
| --- | --- | --- | --- |
| `on` | true or false | false | Whether vehicles burn fuel at all. |
| `tankSeconds` | 10 to 36000 | 600 | How long a full tank lasts at full throttle, in seconds. |
| `idleShare` | 0 to 1 | 0.1 | How much an idling engine burns, as a share of full throttle. |
| `canShare` | 0.05 to 1 | 0.5 | How much of a tank one jerrycan holds. |

Any you leave out stay as they were. A value that doesn't fit is ignored, and one line in the log says which.

## For modders

- Each vehicle's fuel is its `vehicle_fuel` value, from 0 (empty) to 1 (full), to a whole percent, which every player's game can read. A HUD can show it.
- A vehicle saved with fuel in it keeps that much when it's loaded.
- An empty tank sets [`vehicle.engineOn`](https://truedocs.studioblack.dev/api/vehicles/) to `false`, and fuel sets it back to `true`, but only when it was the empty tank that stopped it. A vehicle whose engine was shot off (Base's vehicle_damage) stays stopped.
- It burns only while someone is in a driver's seat and the engine is on. A player at the wheel burns by how far they press forward or back. A character driving for a mod burns half throttle while it moves.
- Don't edit the files in this folder (they're replaced when the game updates). To make your own, make a mod that does it its own way, and a game mode that includes yours instead of this one.

## Files

- `server/vehicle_fuel.luau`: the settings, each vehicle's tank, burning fuel, and jerrycans.
