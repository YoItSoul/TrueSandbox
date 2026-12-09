# Vehicles

Get in and drive: look at a vehicle and press **Use** (E) to get in, in the free seat nearest you, and press it again to get out. You get out at the first place with room for you: your seat's `exits` from `models.toml`, then beside your seat, then the other side, then the roof. With no room anywhere you stay in, and you're told why. Getting out of a moving vehicle, you go on at its speed. It's a content mod, so it plays in every game, and any model with `kind = "vehicle"` in its `models.toml` works with it.

## For modders

**Playing it**

- **Crouch** (Ctrl) and **1** to **9** move you to another seat; the number keys on their own still change weapons. On a controller, hold crouch (B) and press right or left on the D-pad for the next or previous free seat. The driver's weapons are put away while they drive, and passengers keep theirs. Forward and back are the throttle, and back brakes before it reverses. Left and right steer, jump pulls the handbrake, which locks the back wheels for a slide, and holding run drops a gear for more pull. Only the driver's seat drives.
- The camera circles the vehicle with your mouse; tapping crouch (Ctrl) on its own switches to your own eyes in the seat and back.
- The driver holds **J** (the right stick on a controller) to sound the horn. It's an action of its own, so players can move it in their key settings.
- The driver presses **;** (Semicolon, or down on a controller's D-pad) for cruise control, which holds the speed they're going until they brake, pull the handbrake, steer hard, or press it again. Holding forward goes faster as usual, and letting go comes back to the speed that was set. Each step shows as a toast. It's an action of its own too, under Vehicles in the key settings.
- While you drive, a card in the bottom right shows your speed in km/h, and a bar of the vehicle's health when it has a `vehicle_health` value (0 to 1, which Base's vehicle_damage keeps up to date; a damage mod of yours can set it too).
- A vehicle on its side or roof that has nearly stopped can be flipped back over: use it on foot (its prompt says "Flip over"), or hold jump for a second from inside.

**Changing it** (see [Vehicles](https://truedocs.studioblack.dev/api/vehicles/) and [Base mod contracts](https://truedocs.studioblack.dev/start/base-mod-contracts/))

- Don't edit the files in this folder (they're replaced when the game updates), and don't copy the mod: a copy is a second set of keys driving the same car. Change it from a mod of your own instead, with messages on the server.
- `vehicles:setup` takes `seatSwitching` (on to start with), `armedDrivers` (off to start with: `true` lets drivers keep their weapons out), `steerSpeed` (0.1 to 20, default 3), `lowGear` (0 to 2, default 1.6), `stepOut` (0 to 5 meters, default 1.6: how far beside your seat you land getting out), `flipBack` (on to start with: `false` leaves a vehicle on its side or roof as it is), `horn` (on to start with: `false` silences horns), `cruise` (on to start with: `false` turns cruise control off), and `readout` (on to start with: `false` hides the driver's speed card). Any you leave out stay as they were. A value that doesn't fit is ignored, and one line in the log says which and why.
- `vehicles:taking_seat` is asked (`Messages.ask`) before anyone gets in or changes seats, with `player` (match id), `vehicle` (its id), `seat`, `from` (left out when getting in), `driver`, and `allowed`. Set `allowed = false` and give a `reason`: the player sees it as a toast. Getting in tries each free seat, nearest first, and takes the first one allowed, so someone kept from the wheel gets in beside it. A listener that errors says no.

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

- A ride another mod starts with `player:sit` is taken on, so that rider drives and gets out the same way.
- A vehicle model with `pedal_l` and `pedal_r` [points](https://truedocs.studioblack.dev/start/mod-format/#modelstoml) gets its driver's feet put on them ([`Animation.reach`](https://truedocs.studioblack.dev/api/animation/reach/)), on every player's screen, until they get out or move to a passenger's seat. Put each point where the ankle goes, a little behind and above its pedal: `points = { pedal_l = { offset = [0.45, 0.6, 0.37] }, pedal_r = { offset = [0.12, 0.6, 0.37] } }`. Without them, the driver's legs stay as the sitting clip has them.
- A vehicle's own mod can give it its own horn: a sound named `horn` in that mod (`dune_hopper:horn` for `dune_hopper:dune_hopper`), played on a loop while the key is held, so it should loop without a seam. Without one, it gets the stand-in horn here.
- `engine_sound = "vehicles:engine"` in a vehicle's `models.toml` uses the stand-in engine loop. The game plays it on everyone's screen while someone drives, and raises its pitch as the engine revs.
- To drive vehicles a whole different way, make a mod of your own with its own id, and a game mode with `content = "included"` that lists yours in `includes` and leaves `vehicles` out, since two mods driving one car would fight. See [Change a mod](https://truedocs.studioblack.dev/start/change-a-mod/).

## Files

It's a teaching mod: each file is in sections that say what they do and why, in plain words.

- `server/vehicles.luau`: who sits where and the driving. Getting in picks the free seat nearest you (`player:sit`), crouch and a number ask the server for a seat, every physics step the driver's keys (`player.moveInput`) become `vehicle:drive`, and the driver's weapons are put away (`player.weaponsAway`). It asks every other mod before anyone takes a seat (`Messages.ask`), ends a ride, braking, when something else stands the rider up, and takes on a ride another mod starts with `player:sit`.
- `client/vehicles.luau`: sends crouch and a seat's number, is the camera: a `Cameras.rig` that follows the vehicle and turns with your look.
- `shared/vehicles.luau`: the network messages: asking for a seat, the horn, cruise control, and whether the readout shows.
- While cruise control is on, the vehicle's `vehicles_cruise` value is the speed it holds, in km/h, for everyone to see. Base's vehicle_hud shows SET under the speed then.
- `assets/sounds/horn.wav`: the stand-in horn, two notes a third apart, built by `tools/vehicles/make_horn_tone.py` in the game's source.
- `assets/sounds/engine.wav`: a stand-in engine loop any vehicle can use, built from tones by `tools/vehicles/make_engine_tone.py` in the game's source. The game's own build gives its dune buggy a recorded engine instead, from a licensed pack that isn't in this repo.
