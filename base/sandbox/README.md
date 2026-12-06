# Sandbox

The sandbox game mode: build, push things around, and try out every mod you have. It works on every map and starts on the Training Yard.

## For modders

- Don't edit or copy this folder; it's replaced when the game updates.
- Its `mod.toml` says `rating = "16+"` for its blood (`server/blood.luau` turns it on) and the weapons that look real: a label for the Mods window and the main menu's card, which changes nothing else (decision 0030). A server's host gives their server a rating of their own, if they want one (`rating` in `server.toml`).
- A game mode of your own built on Sandbox (`derives_from = "sandbox"`) can turn blood off with `Damage.setBlood({ enabled = false })`, or make hits splash paint with `Damage.setBlood({ style = "paint" })`, in a server script: its scripts run after Sandbox's. See [Damage](https://truedocs.studioblack.dev/api/damage/).
- Hold Q (Back on a controller) for the spawn menu: search, favorites, what you spawned lately, tools, undo, and more. It comes from the `spawn_menu` addon, which Sandbox turns on with `includes`; see that mod's README.
- Every player starts with the hand on 1 and the tool gun on 6 (`server/starting_tools.luau`).
- Each player may have 150 things out at once: `sandbox:props`, a limit (see [Permissions](https://truedocs.studioblack.dev/api/permissions/#limits)), which a host raises or lowers for a rank or role in admin.toml with `limits = { "sandbox:props" = 400 }`. A spawn from the menu past it is refused with a sentence, and anything else that would take someone past it (a tool's balloon, thruster, or camera, or another mod's spawn for them) is removed as it appears, with the same sentence (`server/props.luau`). Each player's own game is told how many things they have out (`sandbox:propsOut`), so the spawn menu shows "12 of 150 props."
- Everyone may noclip (N), unless the host switches it off on the spawn menu's Server tab or in server.toml's `[freedoms]`. God (`/god`) is off until the host switches it on (`server/freedoms.luau`, `Freedoms.setDefault`; see [Freedoms](https://truedocs.studioblack.dev/api/freedoms/)).

## Files

- `server/blood.luau`: turns blood on.
- `server/starting_tools.luau`: the hand on 1 and the tool gun on 6.
- `server/props.luau`: the props limit.
- `server/freedoms.luau`: who may noclip and use god to start with.
