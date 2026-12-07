# Context Menu

Tap **C** (or hold it) for a pointer, and pick things with it:

- The thing under the pointer gets a thin white outline.
- **Left click** selects it, and only it. Left click on nothing clears what you've selected.
- **Ctrl + left click** adds it to what you've selected, or takes it off again. You can select up to 64 things.
- **Press on nothing and drag** a box to select everything you can see whose middle is inside it (Ctrl adds them to what you have). The floor and the rest of the map count as nothing, and what the box will take is outlined as you drag. Things hidden behind others are left out.
- **Right click** shows what you can do with everything selected, like **Freeze (5)**. On a thing you haven't selected, it selects that thing first; on the floor, it keeps what you have. Pick one and it happens to each of them. Things nothing on the list works on are greyed out.
- Hold C, select, and let go to see the list straight away.
- Tap C again, or press Escape, to put the pointer away. You can keep walking while it's out.

On a controller, which has no pointer, the crosshair is one: **Pick more…** in the interaction menu (LB) starts picking, with what you looked at already picked if there was something. A small bar in the corner takes the buttons while you pick: **A** on Pick picks or unpicks what the crosshair is on, **What to do** opens the menu for everything picked, and **Done** (or B) stops. You keep walking and looking while you pick.

## For modders

- This mod only draws and asks. What's in the menu is the same list as the interaction menu's (G): interactions other mods add on the server with `Interactions.add`. It asks with `Interactions.ask(callback, { targets = selected })`, and the server checks each thing as if you were looking at it (its kind, the interaction's reach, whose it is, permissions, `canRun`) and that you can see it, offers only what passes, and checks everything again before running it. So the pointer reaches farther than any interaction does, but nothing happens out of reach or through a wall. See [Interactions](https://truedocs.studioblack.dev/api/interactions/).
- Its keys are actions of its own, under Menus in the settings window: `context_menu` (C), `context_select` (left click), `context_add` (Ctrl), and `context_actions` (right click). The mouse buttons and Ctrl only do anything here while the pointer is out. Ctrl is also crouch, so you crouch while you hold it.
- Sandbox turns it on with `includes = ["context_menu"]`.
- Change it from a client script of your own with `context_menu:setup`: `tapSeconds` (0 to 2, 0.25: let go of C sooner and the pointer stays out; 0 keeps it out only while C is held), `pickRange` (5 to 200 meters, 60: how far the pointer picks things), and `mostRows` (1 to 30, 10: more and the list scrolls). Any you leave out stay as they were; a value that doesn't fit is ignored, and one line in the log says which.

```lua
Messages.post("context_menu:setup", { tapSeconds = 0, pickRange = 30 })
```

- Outlines are drawn only on your screen, with `entity:setHighlight`. A thing another mod had highlighted gets that highlight back when you let go of it.
- Don't edit the files in this folder (they're replaced when the game updates). To make your own, make a mod that asks the same way, and a game mode that includes it instead of this one.

## Files

- `client/context_menu.luau`: the keys, the pointer, what's selected and how it's outlined, and the menu.
