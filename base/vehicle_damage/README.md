# Vehicle Damage

Vehicles take damage from bullets, blasts, and blows:

- **Tyres** shot enough go flat. A flat tyre stays on, its corner sits low, it drags, and it doesn't drive any more. Shot again, or driven on for `rimMeters`, it's down to the rim, which throws sparks, and keeps throwing a few while it rolls on hard ground faster than a walk. A flat tyre flaps as it turns, as fast as the wheel goes round, and a rim grinds. Each player's game makes those sounds from what it already knows, so they cost nothing on the network.
- **Crashes** are heard by how hard they were: a knock, or a crash for a hard hit, louder the harder it was. A vehicle whose surface has an impact sound of its own (from the surface sounds) gets that instead.
- **Spike strips** (in the spawn menu, under Props) let down every tyre that rolls over them.
- **Parts** shot enough come off, like a kart's nose or engine. The piece falls away and fades after a few seconds. A part named `engine` loses power as it's hit, down to 30% just before it comes off, and without it the vehicle won't go.
- **The whole vehicle** has health too. Below half of it the engine smokes, and below a quarter the smoke turns black. Below a tenth it catches fire, which burns the rest of its health away in 10 seconds, time enough to get out. When it runs out, every part still on is blown off, the wheels go flat, and it blows up, hurting whoever is in it and near it. What's left is a burnt wreck nobody can get in, which fades after a minute.

The tool gun's **Repair** tool (under Building) fixes them. Click where a missing part goes, or on a flat wheel, to fix that. Right click fixes the whole vehicle, a wreck too.

## For modders

- Parts that come off are a vehicle model's own `parts` in its models.toml that have a `"none"` choice, and a point with the same name in `points`, marking where the part is. A hit within `partReach` of the point is a hit on that part.
- A model named after the vehicle and the part, in the vehicle's mod, is the piece that falls: the kart's `nose` falls as `kart_nose`. Make it from the part's meshes, with its origin on the part's point. Without one, the part just goes.
- Wheels need nothing: every vehicle's wheels can go flat.
- Smoke and fire come from the model's `engine` point, or from the middle of its roof when it has none.
- models.toml's `health` is the whole vehicle's health. Without it, the vehicle's health is what its parts and wheels add up to. A hit on a part or wheel takes health off both it and the whole vehicle. Explosions and hits elsewhere take it off the whole vehicle only.
- Say what each part and wheel takes from a server script of your vehicle's mod, with `vehicle_damage:define`. Give your mod an optional dependency on `vehicle_damage`, so it loads after this one hears it:

```lua
Messages.post("vehicle_damage:define", {
    model = "my_cars:buggy",
    parts = { door_l = 40, door_r = 40, hood = 60 },
    wheels = 30,
})
```

```toml
[dependencies]
vehicle_damage = { version = "0.1", optional = true }
```

- Parts and wheels left out take `partHealth` and `wheelHealth`.
- Change the numbers from a server script of your own with `vehicle_damage:setup`. Any you leave out stay as they were. A value that doesn't fit is ignored, and one line in the log says which.

| Setting | Range | Default | What it does |
| --- | --- | --- | --- |
| `wheelHealth`, `partHealth` | 1 to 10000 | 40, 50 | Health of each wheel and part, unless its vehicle's mod says otherwise. |
| `partReach` | 0.1 to 3 m | 0.6 | How close to a part's point a hit lands on that part. |
| `repairReach` | 0.1 to 3 m | 1 | How close to where Repair aims a missing part or flat wheel is fixed. |
| `crashShare` | 0 to 1 | 0 | How much of a crash's damage the vehicle takes. A crash counts like any loose object's, by its energy, which is a lot for something as heavy as a car. |
| `knockSpeed` | 0 to 30 m/s | 4 | How fast a part flies off. |
| `pieceSeconds` | 0 to 600 | 6 | How long pieces lie before they fade. |
| `wreckSeconds` | 0 to 600 | 60 | How long a wreck stays before it fades. 0 keeps wrecks. |
| `fire` | true or false | true | Whether a vehicle below a tenth of its health catches fire and burns down. With `false`, it only smokes. |
| `fireSeconds` | 1 to 120 | 10 | How long the fire takes to burn that last tenth away. |
| `rimMeters` | 1 to 10000 | 200 | How far a flat tyre can be driven before it's down to the rim. |
| `explode` | true or false | true | Whether a vehicle that runs out of health blows up. Without the blast, it's still a wreck. |

```lua
Messages.post("vehicle_damage:setup", { wreckSeconds = 0, crashShare = 0.05 })
```

- A vehicle that burns down is blown up by whoever hurt it last.
- When a vehicle is wrecked, it posts `vehicle_damage:wrecked` on the server, with `vehicle` (its id) and `model` (its full id), for a game mode that counts them.
- Each vehicle has the entity value `vehicle_health`, how much health it has left from 0 to 1, to a whole percent, which everyone can read. The vehicles mod's driver readout shows it as a bar.
- A fire blackens the vehicle as it burns (its `scorch`), and a wreck and the pieces blown off it are fully scorched. A wreck sits on its rims, and has the entity value `vehicle_damage_wrecked` set to `true` and no seats. Repair's right click takes all of that away, and gives the engine its full power back.
- Sandbox turns it on with `includes = ["vehicle_damage"]`.
- Don't edit the files in this folder (they're replaced when the game updates). To make your own, make a mod that does it its own way, and a game mode that includes yours instead of this one.

## Files

- `shared/repair.luau`: the Repair tool, for the tool gun's list.
- `client/repair.luau`: loads the tool on players' games.
- `server/vehicle_damage.luau`: health, flat wheels, parts coming off, wrecks, smoke and fire, and repairing.
- `server/spike_strip.luau` and `shared/spike_strip.luau`: the spike strip, and its place in the spawn menu.
- `source/make_spike_strip.py`: builds the spike strip's model, `assets/models/spike_strip.glb`.
- `client/tyre_sounds.luau`: a flat tyre's flap and a rim's grind, on each player's game.
- `assets/sounds/`: the tyre loops, made by `source/make_tyre_sounds.py`, and the knock and the crash, made by `source/make_crash_sounds.py`, all with no recording.
- `assets/effects/`: the engine's smoke, black smoke, fire, a rim's sparks as it goes, and the few it throws as it rolls. The smoke puffs are drawn by `base/drones/source/make_smoke_puffs.py`, and the flame by `base/true/source/make_barrel_fire.py`.
