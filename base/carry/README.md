# Carry

A plain pair of hands: pick up loose things and drag bodies, nothing more. Traitor hands it out instead of the hand, and it's in Sandbox's spawn menu under Tools.

## For modders

- **How it plays**: with hands empty, left click picks up the loose thing you look at (up to 60 kg, within 2.5 m, to start with), or a body within 3 m. Holding something, left click puts it down, and right click tosses a thing a little way, or lets go of a body. Heavier things keep up with you more slowly. Frozen things, the map, and other players' things (unless they share them) stay put.
- **`carry:setup`**, from a server script of your own, changes it without touching it. For strong arms that lift crates up to 120 kg, and no dragging bodies: `Messages.post("carry:setup", { heaviest = 120, dragBodies = false })`. It takes:
  - `reach`: 0.5 to 10 meters, 2.5 to start with.
  - `bodyReach`: 0.5 to 10 meters, 3 (bodies lie on the floor, so a little further).
  - `heaviest`: 1 to 10000 kilograms, 60. Anything heavier stays put.
  - `tossSpeed`: 0 to 50 meters a second, 5. How hard right click tosses.
  - `dragBodies`: `true` to start with; `false` leaves bodies where they fell.

  Any you leave out stay as they were. A value that doesn't fit is ignored, and one line in the log says which and why. The line under the middle of the screen follows them too.
- **Protection**: `Messages.post("base:protection", { on = false })`, on the server, lets everyone carry anyone's things.
- **Body clips**: others see what you carry: your arms held out in front while you hold a thing, and an overhand throw when you toss it. Base plays them (`base:body_clip`), and `base:body_clips` changes or turns them off (Base's README).
- **Who gets it**: game modes decide. Traitor gives it by name (`Weapons.get("carry")` in `server/round.luau`), and anyone can take it from the spawn menu.
- **Values**: the player values it sets are `carry:holding`, `carry:reach`, and `carry:bodyReach`.
- **How a body is dragged**: bodies are drawn by each player's own game, so the server has nothing solid to hold. Instead, the tool spawns an unseen handle (`carry:carry_handle`) where the body lies, ties the body to it with `player.bodyAnchor = handle`, and picks the handle up. Every game then pulls its copy of the body after the handle by the part nearest to it, so the rest trails along. Letting go sets `bodyAnchor` back to `nil`: the dead player is put where the body was left, and the handle goes.
- **Don't edit or copy it**: the files here are replaced when the game updates, and a copy is a second pair of hands. For hands that work differently, make a tool of your own, next to this one (see [Make a tool](https://truedocs.studioblack.dev/start/tool/)):
  1. Press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**).
  2. Write your tool, learning from this mod's `shared/carry.luau` and `server/carry.luau`. Give the tool a `name` of its own, like `name = "my_carry"`, and its spawn menu item a name of its own. This mod only acts on the tool named `carry`, so the two never fight. Give the player values it sets names of their own too. The body handle can stay this mod's: `server/carry.luau` spawns it by its full id, `carry:carry_handle`.
  3. Save, and try it: it reloads right away.
  4. Hand yours out instead, from a game mode of your own.

## Files

- `shared/carry.luau`: describes the tool (`kind = "tool"`, so it never shoots).
- `server/carry.luau`: everything it does, in sections: numbers to tune (and `carry:setup`, the message that changes them), what each player carries, finding what they look at (`Physics.raycast` for things, a look cone for bodies), picking up and putting down (`player:grab`, `player:release`, `player:throw`, `player.bodyAnchor`), buttons (`Weapons.onAction`), and cleaning up.
- `client/carry.luau`: shows what a click would do, under the middle of the screen, unless hints are off in the game's settings. How far the hands reach comes from the server, in values only you can see (`carry:reach`, `carry:bodyReach`).
- `tools/blender/make_carry_handle.py`: builds the handle, a small box nobody sees.
