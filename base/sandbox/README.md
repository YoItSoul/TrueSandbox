# Sandbox

The sandbox game mode. It works on every map and starts on the Training Yard. Its `mod.toml` says `rating = "16+"` for its blood (`server/blood.luau` turns it on) and the weapons that look real: a label for the Mods window and the main menu's card, which changes nothing else (decision 0030). A game mode of your own built on Sandbox (`derives_from = "sandbox"`) can turn blood off with `Damage.setBlood({ enabled = false })`, or make hits splash paint with `Damage.setBlood({ style = "paint" })`, in a server script: its scripts run after Sandbox's. A server's host gives their server a rating of their own, if they want one (`rating` in `server.toml`). Don't edit or copy this folder; it's replaced when the game updates.

Hold Q (Back on a controller) for the spawn menu: search, favorites, what you spawned lately, tools, undo, and more. It comes from the `spawn_menu` addon, which Sandbox turns on with `includes`; see that mod's README.

Every player starts with the hand on 1 and the tool gun on 6 (`server/starting_tools.luau`).

Everyone may fly through walls (noclip, N), unless the host unticks it on the hosting card or says otherwise in server.toml's `[freedoms]`. God (turning off damage to yourself, `/god`) is off until the host ticks it (`server/freedoms.luau`, `Freedoms.setDefault`).

## The first-game card

Until a player has opened the spawn menu once, a card near the top of the screen says so: "Hold Q to spawn things", what the menu holds, and the keys for the hand, the tool gun, and the player list. It never stops the game or catches the pointer, and it goes away for good the first time the spawn menu opens (it listens for `"spawn_menu:opened"` and saves that in the player's own `Storage`). With hints off in the game's settings it never shows.

The keys are read from the player's settings (an action's `keyText`), so a player who moved the spawn menu to another key sees that key. On a controller it names the buttons instead ("Hold the Back button to spawn things"). There's no "which device" setting to read, so it goes by what you last pressed: a move or jump with no key behind it means a controller, and any key press means the keyboard. See `client/first_game.luau`.
