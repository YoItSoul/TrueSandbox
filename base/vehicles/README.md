# Vehicles

Get in and drive. Look at a vehicle and press **Use** (E) to get in, in the free seat nearest you; press it again to get out, beside your seat. **1** to **9** move you to another seat. Forward and back are the throttle, left and right steer, jump brakes, and holding run drops a gear for more pull. Only the driver's seat drives. The camera circles the vehicle with your mouse; crouch (Ctrl) switches to your own eyes in the seat and back. While you ride, a card at the bottom of the screen lists these keys, as you've set them or as your controller's buttons.

It's a content mod, so it plays in every game. Any model with `kind = "vehicle"` in its `models.toml` works with it.

## Learning from it

It's a teaching mod: each file is in sections that say what they do and why, in plain words.

- `server/vehicles.luau` is who sits where and the driving. Getting in picks the free seat nearest you (`player:sit`), the number keys ask the server for a seat, and every physics step the driver's keys (`player.moveInput`) become `vehicle:drive`. It asks every other mod before anyone takes a seat (`Messages.ask`), ends a ride, braking, when something else stands the rider up, and takes on a ride another mod starts with `player:sit`, so that rider drives and gets out the same way.
- `client/vehicles.luau` sends the number keys, shows why a seat said no on a small card, says what your keys do while you ride (the keys the player picked, or the controller's buttons; none with hints off), and is the camera: a `Cameras.rig` that follows the vehicle and turns with your look.
- `shared/vehicles.luau` is the two network messages: asking for a seat, and the server's reason when the answer is no.
- `assets/sounds/engine.wav` is a stand-in engine loop any vehicle can use with `engine_sound = "vehicles:engine"` in its `models.toml`. It's built from tones by `tools/vehicles/make_engine_tone.py` in the game's source, until there's a recorded engine. The game plays it on everyone's screen while someone drives, and raises its pitch as the engine revs.

## Changing it

Don't edit the files in this folder (they're replaced when the game updates), and don't copy the mod: a copy is a second set of keys driving the same car. Change it from a mod of your own instead, with messages on the server:

```lua
-- Everyone stays in the seat they got into.
Messages.post("vehicles:setup", { seatSwitching = false })

-- Quicker steering, and more pull in low gear.
Messages.post("vehicles:setup", { steerSpeed = 5, lowGear = 2 })

-- Only the Police team drives; anyone can ride.
Messages.listen("vehicles:taking_seat", function(data)
    local asked = data :: { player: string, driver: boolean, allowed: boolean, reason: string? }
    local player = Players.get(asked.player)
    if asked.driver and not (player and player:getValue("team") == "Police") then
        asked.allowed = false
        asked.reason = "Only the police drive."
    end
end)
```

- `vehicles:setup` takes `seatSwitching` (on to start with), `steerSpeed` (0.1 to 20, default 3), `lowGear` (0 to 2, default 1.6), and `stepOut` (0 to 5 meters, default 1.6: how far beside your seat you land getting out). Any you leave out stay as they were. A value that doesn't fit is ignored, and one line in the log says which and why.
- `vehicles:taking_seat` is asked before anyone gets in or changes seats, with `player` (match id), `vehicle` (its id), `seat`, `from` (left out when getting in), `driver`, and `allowed`. Set `allowed = false` and give a `reason`: the player sees it on screen. Getting in tries each free seat, nearest first, and takes the first one allowed, so someone kept from the wheel gets in beside it. A listener that errors says no.

To drive vehicles a whole different way, make a mod of your own with its own id, and a game mode with `content = "included"` that lists yours in `includes` and leaves `vehicles` out, since two mods driving one car would fight. See the Change a Mod page on the modding website.
