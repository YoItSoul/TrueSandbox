# Use Prompt

Look at something you can use, like a door or a vehicle, and a small box under the middle of the screen says which key to press and what it does: **E  Open**. It shows the key you've actually set for use, so changing it in the settings window changes the prompt too. Turn hints off in the game's settings and it stays hidden; turn on high contrast and its box goes solid.

Game modes turn it on with `includes = ["use_prompt"]`.

## Learning from it

- `client/prompt.luau` asks `Use.targetOf(LocalPlayer)` each frame for what you'd use, reads its `useText`, names the key bound to `use` with its `keyText`, and paints the box with a `UI.canvas` (measuring the text with `UI.measure` so the box fits).
- To make your own things show up here, set `entity.usable = true` and `entity.useText = "Press"` on the server, or `usable = true` and `use_text = "Press"` in models.toml. See the [Use](https://truedocs.studioblack.dev/api/use/) page.
