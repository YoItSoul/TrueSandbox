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
- The first-game card: until a player has opened the spawn menu once, a card near the top of the screen says so: "Hold Q to spawn things", what the menu holds, and the keys for the hand, the tool gun, and the player list. It never stops the game or catches the pointer, and it goes away for good the first time the spawn menu opens (it listens for `"spawn_menu:opened"` and saves that in the player's own `Storage`). With hints off in the game's settings it never shows.
- The card's keys are read from the player's settings (an action's `keyText`), so a player who moved the spawn menu to another key sees that key. On a controller it names the buttons instead ("Hold the Back button to spawn things"). There's no "which device" setting to read, so it goes by what you last pressed: a move or jump with no key behind it means a controller, and any key press means the keyboard.

## Files

- `server/blood.luau`: turns blood on.
- `server/starting_tools.luau`: the hand on 1 and the tool gun on 6.
- `server/props.luau`: the props limit.
- `server/freedoms.luau`: who may noclip and use god to start with.
- `client/first_game.luau`: the first-game card.
