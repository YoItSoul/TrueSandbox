# Inspector

Point at anything and see what it is: type `inspector` in the console and look at an object or a player, and a card on the right tells you about it.

## For modders

- How to use it:
  1. Open the console (the key under **Escape**), type `inspector`, and press **Enter**. Then look at an object or a player.
  2. A card on the right shows what it is in big letters, then:
     - Objects: which mod made it, tags, mass, frozen or not, the surface of the face you look at (like wood or metal), position, turn, speed, distance, and everything it's joined to.
     - Players: health, what they're holding, walk/run/jump numbers, position.
     - The map: the surface you look at, and how far it is.
  3. On the object you'll see its own axes (red X, green Y, blue Z) and a line to each thing it's welded (white), roped (yellow), or hinged (cyan) to.
  4. `inspector_copy` in the console copies the card.
  5. `inspector_mod` opens the game's Mods window at the mod that made it: what it does, where its files are, its guide, and **Make a new mod** for a mod of your own.
  6. `inspector_pin` pins what you look at in a window, as a tree you open and close: what it is, where it is, its body, looks, tags, the values your game can see, and its joints. Pick a joint and its line turns bold; open it (double click, Enter, or the controller's confirm button) and the window pins the thing at its other end. **Copy**, **Its mod**, and **Done** are buttons there, since the window frees the mouse anyway. `inspector_pin` again, or Done, closes it.
  7. `inspector` again turns the card off.
- `inspector` is also an action with no key to start with (**Mod tools** in Settings, Keys): put it on a key you like, and the card names your key. Copying and opening the Mods window stay commands: the game lets a mod copy or open its windows only right after the player presses Enter on that mod's own command or clicks that mod's own widget, never after a key, which every mod hears.
- The card has no buttons on purpose: buttons free the mouse, and you need it to keep looking around. It uses the game's soft look, with the details in the theme's small text so a whole card fits.
- It listens for one message: `Messages.post("inspector:pin", { id = thing.id })` pins a thing, like a tutorial showing what a contraption is made of. It reads only what any mod can (`Physics.raycast`, `entity.mod`, `Physics.jointsOf`, `entity:valueKeys`), so an inspector of your own needs nothing from it.
- How it works, built only from the public API:
  - `Physics.raycast` from `LocalPlayer.eyePosition` along `LocalPlayer.lookDirection` finds what you look at.
  - `entity.mod` names the mod that made it and `entity.owner` the player who spawned it; `Physics.jointsOf` lists its joints.
  - `entity:toWorldDirection` turns its own axes into world directions, drawn with `Lines.draw`.
  - `Console.command` adds the four commands, and `Input.action` makes `inspector` and `inspector_pin` actions with no key.
  - The pinned window is a `UI.window` holding a `UI.tree`, rebuilt twice a second from the thing, keeping the branches you opened (`openChanged`); `itemPressed` on a joint pins its other end.
  - `UI.copy` copies the card, and `UI.openMods(entity.mod)` opens the Mods window at the mod that made it.
- Don't edit this folder (it's replaced when the game updates), and don't copy it. To make one of your own, open the Mods window (from the pause menu, or `inspector_mod` while inspecting), press **Make a new mod**, and start from `client/inspector.luau`. A script you save reloads right away.
- This is a content mod, so it loads in every game and yours runs next to it. Give yours its own command and action names, like `my_inspector`: a command name another mod has is an error, and two mods that use one action name share it. To have only yours, make a game mode with `content = "included"` that lists yours in `includes` and leaves `inspector` out. See [Change a mod](https://truedocs.studioblack.dev/start/change-a-mod/).

## Files

- `client/inspector.luau`: the card, the commands, and the lines on what you look at.
- `client/modules/pinned.luau`: the pinned window and its tree.
