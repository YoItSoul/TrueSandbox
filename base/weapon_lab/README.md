# Weapon Lab

Line up any gun live instead of guessing numbers: move its hold, sight, muzzle, and casing port while you play, then copy the result as code. Changes last until you leave the game; the code is how you keep them.

## For modders

**Using it**

1. Take out a gun, open the console (the key under **Escape**), type `weapon_lab`, and press **Enter**. It's also an action with no key to start with (**Mod tools** in Settings, Keys), if you'd like one.
2. Pick what to move: **Hold position**, **Hold turn**, **Sight**, **Muzzle**, or **Casing port**. The one you picked is highlighted, and the window shows where it is now.
3. Nudge it with **X- X+ Y- Y+ Z- Z+**, and pick how far each press moves it (or turns it, for the hold turn). Or close the window (`weapon_lab` again, or B on a controller) and use the **arrow keys** (left/right, up/down) and **Page Up / Page Down** (forward/back); those keys can be changed in the settings window. You can aim with the right mouse button while you nudge, to line up the sight.
4. Colored crosses show the sight (blue), muzzle (red), and casing port (yellow) on the gun.
5. Press **Copy as code**; it goes on your clipboard. Paste the line into your `Weapons.define`.
6. **Stop the Lab** closes the window and turns the nudge keys back into plain keys.

**How it works**

- It's built only from the public API.
- [`Weapons.positionsOf`](https://truedocs.studioblack.dev/api/weapons/positions-of/) and [`Weapons.tune`](https://truedocs.studioblack.dev/api/weapons/tune/) read and change a gun's hold, sight, muzzle, and casing port while you play.
- [`Weapons.viewModelPoint`](https://truedocs.studioblack.dev/api/weapons/view-model-point/) turns a point on the gun model into a place in the world, for the markers (`Lines.draw`, in the theme's blue, red, and yellow).
- [`Console.command("weapon_lab", ...)`](https://truedocs.studioblack.dev/api/console/command/) and [`Input.action("weapon_lab")`](https://truedocs.studioblack.dev/api/input/action/) (no key to start with) open it, and the named nudge actions are the nudge keys.

**Changing it**

- Don't edit this folder (it's replaced when the game updates), and don't copy it. It listens for no messages, and any mod can move a gun's points the way it does, with `Weapons.positionsOf` and `Weapons.tune`, so a tool of your own needs nothing from it.
- To make one, press **Make a new mod** in the game's **Mods** window (Escape, then **Mods**), and take what you need from these files. A script you save reloads right away. This is a content mod, so it loads in every game and yours runs next to it.
- Give yours its own command and action names, like `my_weapon_lab` and `my_weapon_lab_left`: a command name another mod has is an error, and two mods that use one action name share it, so the arrow keys would nudge with both. To have only yours, make a game mode with `content = "included"` that lists yours in `includes` and leaves `weapon_lab` out. See [Change a mod](https://truedocs.studioblack.dev/start/change-a-mod/).

## Files

The files are commented.

- `client/weapon_lab.luau`: does the work.
- `client/modules/lab_window.luau`: makes the window in the game's soft look.
