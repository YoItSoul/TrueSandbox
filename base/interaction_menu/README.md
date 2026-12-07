# Interaction Menu

Look at something and hold **G** (the left shoulder button on a controller) to see a small menu of what you can do with it, like **Freeze** or **Unfreeze**. Let go of G with the pointer over one, or click it, and it happens; tap G instead of holding it and the menu stays open until you pick one, tap G again, or press Escape (B on a controller). On a controller the last row, **Pick more…**, starts picking several things with the crosshair, this one first. It shows even when you aim at nothing, so picking can start anywhere (the context menu does the picking, on `"context_menu:pick"` { id? }).

## For modders

- This mod only draws the menu. What's in it comes from other mods, which add their own with `Interactions.add` on the server. The server decides what you're offered and checks everything again before anything happens, so a menu can only ask. See [Interactions](https://truedocs.studioblack.dev/api/interactions/).
- To put your own things in this menu, see the hand mod's `server/interactions.luau`: Freeze and Unfreeze.
- Sandbox turns it on with `includes = ["interaction_menu"]`. Players move the key in the settings window (Keys, Menus).
- Change it from a client script of your own with `interaction_menu:setup`. For example, the menu right under the crosshair, and open only while G is held:

```lua
Messages.post("interaction_menu:setup", { offset = { x = 0, y = 120 }, tapSeconds = 0 })
```

- `interaction_menu:setup` takes `offset` (where the menu sits from the middle of the screen, in pixels on a 1920 x 1080 screen: `x` from -960 to 960 and `y` from -540 to 540; `{ x = 260, y = 0 }` to start with, right of the crosshair), `mostRows` (1 to 30, 8 to start with: more and the list scrolls), `tapSeconds` (0 to 2, 0.25: let go of G sooner than this and the menu stays open; 0 keeps it open only while G is held), and `emptySeconds` (0 to 10, 1.5: how long "You can't do anything with this." stays after a tap). Any you leave out stay as they were. A value that doesn't fit is ignored, and one line in the log says which and why. See [How the base mods talk to each other](https://truedocs.studioblack.dev/start/base-mod-contracts/).
- It's posted on the client, where the menu is. A game mode posts it from its `client/` scripts.
- Don't edit the files in this folder (they're replaced when the game updates), and don't copy the mod.
- To make your own menu (a wheel, a list by the crosshair, buttons on a tablet prop), make a mod that asks and runs the same way, and a game mode that includes it instead of this one.

## Files

- `client/menu.luau`: asks `Interactions.ask(callback)` when the key goes down, and draws what comes back with `UI.panel`, `UI.card`, `UI.image`, and `UI.label`. Picking one calls `Interactions.run(name)`.
- `lang/en.toml`, `lang/de.toml`, `lang/es.toml`, `lang/fr.toml`: what it says when there's nothing to list goes through `Translations.text`. The keys are English, and `lang/en.toml` gives the words English players see, so the keys never change under the other languages. See [Translations](https://truedocs.studioblack.dev/api/translations/).
