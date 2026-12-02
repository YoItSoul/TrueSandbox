# Use Prompt

Look at something you can use, like a door or a vehicle, and a small box under the middle of the screen says which key to press and what it does: **E to open**. Each thing's `useText` says what using it does, like `Open` or `Get in`, and the prompt puts "to" before it. It shows the key you've actually set for use, so changing it in the settings window changes the prompt too.

## For modders

- Game modes turn it on with `includes = ["use_prompt"]`.
- To make your own things show up here, set `entity.usable = true` and `entity.useText = "Press"` on the server, or `usable = true` and `use_text = "Press"` in models.toml. See the [Use](https://truedocs.studioblack.dev/api/use/) page.
- It follows the player's settings: with hints off it stays hidden, and with high contrast on its box goes solid.

## Files

- `client/prompt.luau`: asks [`Use.targetOf(LocalPlayer)`](https://truedocs.studioblack.dev/api/use/target-of/) each frame for what you'd use, reads its `useText`, names the key bound to `use` with its `keyText`, and paints the box with a `UI.canvas` (measuring the text with `UI.measure` so the box fits).
