# Breakables

Props with health break into pieces. Bullets, explosions, melee hits, and hard crashes (a crate dropped from high up, a bottle thrown at a wall) all count, and joints that snap make a sound and a puff of dust.

## For modders

- **Breaking**: when a prop runs out of health, its pieces fly off from where it was and its material's breaking sound plays. Pieces stay for 15 seconds, then fade away over 2. Past 200 pieces in the world, the oldest go early.
- **Making your own props breakable**: in your `models.toml`, give the model `health` and the `pieces` it breaks into:

  ```toml
  [[model]]
  name = "vase"
  surface = "ceramic"
  file = "models/vase.glb"
  health = 8
  pieces = ["vase_piece_1", "vase_piece_2", "vase_piece_3"]
  ```

  Each piece is its own model, made where it sits in the whole prop, so pieces spawned at the prop's place line up with it. `tools/blender/break_into_pieces.py` cuts any model into pieces and writes all of this for you:

  ```
  blender --background --factory-startup --python tools/blender/break_into_pieces.py -- base/my_mod vase:6:health=8
  ```

- **Sounds**: the breaking sound is the surface's `breaking` sound (see [`Sounds.setSurfaceSounds`](https://truedocs.studioblack.dev/api/sound/set-surface-sounds/)). A surface without one plays its heavy impact instead.
- **Joints snapping**: welds, ropes, hinges, and pistons with a `strength` snap when they're pulled too hard or caught in a blast (see Joints that break on the [Physics](https://truedocs.studioblack.dev/api/physics/) page). When one does, this mod plays the snap where it was: the breaking sound of the lighter object's surface (or its heavy hit, if it has no breaking sound; a rope sounds like fabric) and a small puff of dust, `breakables:joint_snap`. A joint taken away on purpose, by the tool gun's Unjoin or a script, makes no sound.
- **Keeping something whole**: `entity:setValue("breakables:unbreakable", true)` keeps one thing from breaking; set it back to `nil` and it breaks again. Doors have their own switch, `door:setValue("unbreakable", true)`, which looks after their panels too.
- **`breakables:setup`** for game modes: `Messages.post("breakables:setup", { enabled = false })` means nothing breaks and no snaps; `Messages.post("breakables:setup", { pieceSeconds = 30, mostPieces = 300 })` makes pieces stay longer.
- **`breakables:broken`** is posted for every break, with the broken `entity` (its id, already gone), the `model`, the `position`, and the hit's `kind` and `direction` (`position` and `direction` as `{ x, y, z }`). See [How the base mods talk](https://truedocs.studioblack.dev/start/base-mod-contracts/).

## Files

- `server/breakables.luau`: breaking props, the pieces, joint snaps, and `breakables:setup`.
