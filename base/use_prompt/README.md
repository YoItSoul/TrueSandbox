# Use Prompt

Look at something you can use, like a door or a vehicle, and four corners close round the crosshair. There are no words and no key: the corners only show when pressing use would do something, and players can see and change the use key in the game's settings.

## For modders

- Game modes turn it on with `includes = ["use_prompt"]`. Base does, so every mode has it unless it says `excludes = ["use_prompt"]`.
- To make your own things show the corners, set `entity.usable = true` on the server, or `usable = true` in models.toml. See the [Use](https://truedocs.studioblack.dev/api/use/) page.
- The corners belong to the crosshair, so they hide with it: while you aim down your sights, sit in a seat, or have the pointer free for a menu.
- Things still say what using them does with `useText`, like `Open` or `Get in`. This prompt doesn't show it, so a mode that wants words, like "E to open", can exclude this addon and word its own from `useText` and the use action's `keyText`.

## Files

- `client/prompt.luau`: asks [`Use.targetOf(LocalPlayer)`](https://truedocs.studioblack.dev/api/use/target-of/) each frame for what you'd use, and shows or hides one `UI.canvas` that paints the four corners once.
