# Doors

Doors that swing open, lock, and break, plus a roll-up door. The Drill House, Warehouse, Foundry, and Route 9 Motel maps use them, and in Sandbox you can spawn one from the spawn list (Building, Door).

## For modders

- **What's a door**: a `doors:door`, which is a kind of entity (`Entities.define`), or any frozen entity tagged `door`. It turns around its left edge. Its hinge, how it stands shut, and how far it's open are values on it, so a door saved half open comes back half open, with its own fragments. `doors:rollup_door` is a kind too.
- **Locking**: `door:setValue("locked", true)` from your server code, or spawn it locked with `Entities.spawn("doors:door", spot, { values = { locked = true } })`. Only the server knows, so players find out by trying the handle.
- **`doors:setup`**: keep a door whole with `door:setValue("unbreakable", true)`, or every door with `Messages.post("doors:setup", { breakable = false })`. `doors:setup` also takes `repairSeconds`, how long a broken map door waits to come back, and how doors swing: `openAngle` (how far, 10 to 180 degrees, 95 to start with) and `swingSpeed` (how fast by hand, 10 to 1000 degrees a second, 160 to start with), like `{ openAngle = 70, swingSpeed = 60 }` for slow, creaky doors. A value that doesn't fit is ignored, and one line in the log says which and why. A door already open stays where it is until it next moves.
- **Breaking messages**: `doors:broken` { door } says a door came off its hinges, `doors:lock_broken` { door } that its lock was shot out, and `doors:restored` { door, previous } that a map's door was rebuilt, under a new id. `doors:reset` rebuilds every broken door at once and shuts the open ones, a few each physics step, for a new round.
- **Characters open doors on their own**: a character walking with `character:moveTo` opens a closed, unlocked door it reaches, away from itself, and `doors:opened` says so with `player = ""`. A door it may not open (locked, or any door for a character whose body is tagged `doors:stays_out`) stops it on its own side, and `doors:blocked` { door, character } (entity ids) says so, for your script to decide what then.
- **`doors:open`**: open a door for your own characters with `Messages.post("doors:open", { door = id, x, y, z, player? })`, giving where the opener stands. Locked doors stay shut.
- **`doors:opened`, `doors:closed`, `doors:picked`**: listen with `Messages.listen`. Each carries `door` (the door's entity id) and `player` (the user id).
- **`doors:sounds`** { open, close, burst, locked, shutterRoll, shutterStop } swaps any of the sounds for another mod's. A door sounds as it starts to open, again as it shuts, and with a bang when its lock is shot out and it flies open.
- **Navigation**: a closed door doesn't block navigation routes (see [Navigation](https://truedocs.studioblack.dev/api/navigation/)), so your characters' scripts decide what to do at one. A door that has swung open is tagged `open`, with its fragments, and routes go round it where it stands until it starts to close.
- **Don't edit or copy it**: the files here are replaced when the game updates, and a copy would swing the same doors twice. The numbers at the top of `server/doors.luau` say how doors behave; the ones a game mode may want to change come through `doors:setup`.
- **Using doors**: **Use** (E, unless you changed it) tries the handle. It opens a closed door, closes an open one, or says "It's locked". Keep holding it on a locked door for 4 seconds to pick the lock: slow and quiet. A card under the crosshair says "It's locked", shows a bar filling while you pick, and says "You picked the lock" when the lock gives. Let go or look away and you start over. Doors open away from you, like you pushed them. To close an open door, look at its doorway and press use. To get through a locked door fast, shoot out its lock or blow the door in.
- **Breaking doors**: a door hangs on three hinges as about ninety fragments of wood, each its own prop. A shot breaks the fragment it hits (a bit of panel takes one rifle bullet, a bit of the frame two) and a blast breaks the ones around it, so you make ragged holes right where you hit, and can shoot and see through them. Broken fragments burst into splinters that fade away (Base's breakables does the breaking). The door stays up as long as its pieces are joined to a hinge. Cut a piece off from all three hinges and it falls; shoot all three hinges out and the whole door falls off as one, and tips over. Blow out the lock (the latch by the handle) and the door unlocks and swings open, the way the hit pushed it.
- **Map doors come back**: doors that came with the map (no owner) come back 10 minutes after one breaks, once nobody is standing in its doorway: a fresh door stands where it first stood, shut and locked again if it was. Doors players spawned don't come back.
- **Roll-up door**: `rollup_door`, 4 by 3.5 m: use it (E) and it rolls up, or back down. Made by `tools/blender/make_rollup_door.py`.
- **The door model** (its hinges, fragments, and splinters) is made by `tools/blender/make_doors.py`: a panel door with a lever handle on a round rose on each face and three butt hinges on its left edge, each a knuckle with its pin caps and a leaf let into the edge with three screws. The wood is the shared `true/oak_veneer_01`; the handles and hinges are a plain satin steel.

## Files

- `server/doors.luau`: defines the door kind, swings doors, and handles use and lock picking.
- `shared/spawnlist.luau`: the Door in the spawn list, required once the kind is defined.
- `server/modules/door_list.luau`: the doors in the world. `door_fragments.luau`: the fragments each door hangs as, and what falls when one goes. `door_locks.luau`: doors whose lock is shot out swing open. `door_repairs.luau` and `door_rebuilds.luau`: which broken map doors come back, and when.
- `shared/door_layout.luau`: where each fragment sits, what it touches, and which hold the hinges and the lock. Written by `tools/blender/make_doors.py`.
- `shared/doors.luau`: the two messages the server sends your game: the handle you tried is locked, and picking ended.
- `client/doors.luau`: the lock card under the crosshair. It's painted with `UI.canvas` in the game's theme (`UI.getTheme`), low enough to stay clear of the use prompt's corners and of what you aim at. The first locked handle brings a toast naming the key to hold (`Toasts.show`). It follows high contrast (a solid card), and says each state in words and by the lock's shape, not by color alone. Opening goes through the game's [Use](https://truedocs.studioblack.dev/api/use/): every door is `usable`, and the server listens to `Events.PlayerUsed`.
- `server/rollup_doors.luau`: runs the roll-up door.

## Credits

- Sounds: Kenney's "RPG sounds" (public domain, CC0, kenney.nl), made into the mod's clips by `tools/sounds/import_kenney_door_sounds.py`.
- Roll-up door texture: Poly Haven's CC0 painted_metal_shutter texture.
